package com.spotmybrew.app

import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.Items
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.Place
import com.spotmybrew.app.data.PlaceSearch
import com.spotmybrew.app.data.apiJson
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PlaceSearchTest {
    private val response = apiJson.decodeFromString(
        Items.serializer(Place.serializer()),
        """{"items":[
          {"source_item":"spotmybrew","id":2,"place_id":"p2","kind":"coffee","name":"Café Calendula","lat":32.5,"lng":-117.0,
           "rating_avg":4.5,"checkins_count":3,"rank":4,"favorited":true},
          {"source_item":"google","id":null,"place_id":"g1","kind":"coffee","name":"Calendula Bakery","address":"Playas","lat":32.52,"lng":-117.11,"distance_m":8200},
          {"source_item":"google","id":null,"place_id":"p2","kind":"coffee","name":"Café Calendula","lat":32.5,"lng":-117.0},
          {"source_item":"google","id":null,"place_id":"g2","kind":"beer","name":"Calendula Taproom","lat":32.5,"lng":-117.0},
          {"source_item":"google","id":null,"place_id":"g1","kind":"coffee","name":"Calendula Bakery","lat":32.52,"lng":-117.11}
        ],"source":"google"}""",
    )

    @Test fun splitsOursAndGoogleWithoutDuplicates() {
        val groups = PlaceSearch.split(response.items)
        assertEquals(listOf(2), groups.ours.map { it.id })
        assertEquals(true, groups.ours.single().favorited)
        assertEquals(listOf("g1", "g2"), groups.google.map { it.placeId })
        assertEquals(Kind.Beer, groups.google[1].kind)
        assertEquals("Playas", groups.google[0].address)
    }

    @Test fun oursFromAnyCityKeepApiOrder() {
        // Tyne Coffee Co. (El Cajon, a 34 km de Tijuana) sale aunque esté fuera del radio del mapa.
        val far = apiJson.decodeFromString(
            Items.serializer(Place.serializer()),
            """{"items":[
              {"id":7,"kind":"coffee","place_id":"ChIJYeEi8l5Z2YAR_eFfrPwHHvk","name":"Tyne Coffee Co.","lat":32.81,"lng":-116.97,
               "city_name":"El Cajon","checkins_count":1,"rating_avg":5.0,"distance_m":34006,"source_item":"spotmybrew"},
              {"id":9,"kind":"coffee","name":"Tyne Roasters","lat":40.0,"lng":-3.7,"distance_m":9000000,"source_item":"spotmybrew"},
              {"id":7,"kind":"coffee","place_id":"ChIJYeEi8l5Z2YAR_eFfrPwHHvk","name":"Tyne Coffee Co.","lat":32.81,"lng":-116.97,"source_item":"spotmybrew"}
            ],"source":"local"}""",
        )
        val groups = PlaceSearch.split(far.items)
        assertEquals(listOf(7, 9), groups.ours.map { it.id })
        assertEquals(34006, groups.ours[0].distanceM)
        assertTrue(groups.google.isEmpty())
    }

    @Test fun oldResponsesWithoutSourceItem() {
        // Antes de source_item: sin id y con place_id era de Google.
        val legacy = apiJson.decodeFromString(Place.serializer(), """{"id":null,"place_id":"x","name":"Nuevo","lat":0,"lng":0}""")
        assertTrue(legacy.fromGoogle)
        assertFalse(apiJson.decodeFromString(Place.serializer(), """{"id":5,"place_id":"x","name":"Nuestro","lat":0,"lng":0}""").fromGoogle)
    }

    @Test fun thresholdsAndCopy() {
        assertEquals(1, PlaceSearch.MIN_QUERY)
        assertEquals(3, PlaceSearch.GOOGLE_MIN_QUERY)
        assertTrue(PlaceSearch.DEBOUNCE_MS >= 300)
        assertEquals(UiText.Res(R.string.place_added, listOf("Calendula Café")), PlaceSearch.addedMessage("Calendula Café"))
    }
}
