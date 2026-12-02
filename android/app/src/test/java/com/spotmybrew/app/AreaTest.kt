package com.spotmybrew.app

import com.spotmybrew.app.data.Area
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.FeedPage
import com.spotmybrew.app.data.LatLng
import com.spotmybrew.app.data.TopResponse
import com.spotmybrew.app.data.apiJson
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class AreaTest {
    @Test fun decodesAreaAndCity() {
        val top = apiJson.decodeFromString(
            TopResponse.serializer(),
            """{"items":[{"id":60,"kind":"coffee","name":"Cartel","lat":33.44,"lng":-112.07,"rank":1,"city_name":"Phoenix","country_code":"US"}],"area_name":"Phoenix"}""",
        )
        assertEquals("Phoenix", top.areaName)
        assertEquals("Phoenix", top.items.single().cityName)
        assertEquals("US", top.items.single().countryCode)
        // API de antes: sin area_name ni city_name.
        assertNull(apiJson.decodeFromString(TopResponse.serializer(), """{"items":[]}""").areaName)
        assertNull(apiJson.decodeFromString(Cafe.serializer(), """{"id":1,"name":"X","lat":0,"lng":0}""").cityName)
        val feed = apiJson.decodeFromString(FeedPage.serializer(), """{"items":[],"next_before":null,"area_name":"Tijuana"}""")
        assertEquals("Tijuana", feed.areaName)
    }

    @Test fun copyWithoutHardcodedCity() {
        assertEquals("Lo mejor de Phoenix", Area.bestTitle("Phoenix"))
        assertEquals("Lo mejor cerca de ti", Area.bestTitle(null))
        assertEquals("Lo mejor cerca de ti", Area.bestTitle("  "))
        assertEquals("#2 EN PHOENIX", Area.rankBadge(2, "Phoenix"))
        assertEquals("#1 EN SAN DIEGO", Area.rankBadge(1, "San Diego"))
        assertEquals("#3", Area.rankBadge(3, null))
        assertEquals("Ya llevas 1 lugar.", Area.doneLine(1))
        assertEquals("Ya llevas 12 lugares.", Area.doneLine(12))
    }

    @Test fun feedScope() {
        val phx = LatLng(33.4484, -112.074)
        assertEquals("friends", Area.feedScope(true, phx))
        assertEquals("nearby", Area.feedScope(false, phx))
        assertEquals("city", Area.feedScope(false, null))
    }

    @Test fun commonArea() {
        assertEquals("Phoenix", Area.commonArea("Phoenix", null))
        assertEquals("Phoenix", Area.commonArea("Phoenix", "Phoenix", "Tempe"))
        assertNull(Area.commonArea(null, ""))
    }
}
