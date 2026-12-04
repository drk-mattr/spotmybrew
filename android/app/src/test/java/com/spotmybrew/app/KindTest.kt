package com.spotmybrew.app

import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.Items
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.Place
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.ui.screens.mergeTops
import org.junit.Assert.assertEquals
import org.junit.Test

class KindTest {
    private fun cafe(json: String) = apiJson.decodeFromString(Cafe.serializer(), json)

    @Test fun decodesBeerAndCoffee() {
        assertEquals(Kind.Beer, cafe("""{"id":15,"kind":"beer","name":"Insurgente","lat":32.5,"lng":-117.0}""").kind)
        assertEquals(Kind.Coffee, cafe("""{"id":2,"kind":"coffee","name":"La Mesa","lat":32.5,"lng":-117.0}""").kind)
    }

    @Test fun missingNullOrUnknownKindIsCoffee() {
        assertEquals(Kind.Coffee, cafe("""{"id":1,"name":"Viejo","lat":32.5,"lng":-117.0}""").kind)
        assertEquals(Kind.Coffee, cafe("""{"id":1,"kind":null,"name":"Nulo","lat":32.5,"lng":-117.0}""").kind)
        assertEquals(Kind.Coffee, cafe("""{"id":1,"kind":"wine","name":"Vino","lat":32.5,"lng":-117.0}""").kind)
        assertEquals(Kind.Coffee, Kind.of(null))
        assertEquals(Kind.Beer, Kind.of("beer"))
    }

    @Test fun placeAndCheckinCafeCarryKind() {
        val places = apiJson.decodeFromString(
            Items.serializer(Place.serializer()),
            """{"items":[{"id":null,"kind":"beer","place_id":"ChIJ","name":"Bodega 664","lat":32.52,"lng":-117.03,"checkins_count":0,"distance_m":120}]}""",
        )
        assertEquals(Kind.Beer, places.items[0].kind)
        assertEquals(120, places.items[0].distanceM)

        val checkin = apiJson.decodeFromString(
            Checkin.serializer(),
            """{"id":1,"rating":4.5,"drink":"IPA","drink_id":33,"created_at":"2026-12-01T10:00:00Z",
               "user":{"id":2,"username":"ana"},"cafe":{"id":15,"kind":"beer","name":"Insurgente","rating_avg":4.8}}""",
        )
        assertEquals(Kind.Beer, checkin.cafe.kind)
        assertEquals(33, checkin.drinkId)
    }

    @Test fun drinksByKind() {
        assertEquals(listOf("Americano", "Latte", "Cappuccino", "Cold brew", "Otro"), Kind.Coffee.drinks)
        assertEquals(listOf("IPA", "Lager", "Stout", "Pale Ale", "Sour", "Otro"), Kind.Beer.drinks)
        // El nombre visible del tipo viene de recursos (es/en); lo que va al API sigue igual.
        assertEquals(R.string.kind_coffee, Kind.Coffee.labelRes)
        assertEquals(R.string.kind_beer, Kind.Beer.labelRes)
    }

    @Test fun mergedTopSortsByScore() {
        val coffee = listOf(cafe("""{"id":1,"kind":"coffee","name":"A","lat":0,"lng":0,"score":4.2}"""))
        val beer = listOf(cafe("""{"id":2,"kind":"beer","name":"B","lat":0,"lng":0,"score":4.6}"""))
        assertEquals(listOf(2, 1), mergeTops(coffee, beer).map { it.id })
    }
}
