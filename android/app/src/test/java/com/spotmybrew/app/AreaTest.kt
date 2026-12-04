package com.spotmybrew.app

import com.spotmybrew.app.data.UiText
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
        assertEquals(UiText.Res(R.string.area_best_in, listOf("Phoenix")), Area.bestTitle("Phoenix"))
        assertEquals(UiText.Res(R.string.area_best_near_you), Area.bestTitle(null))
        assertEquals(UiText.Res(R.string.area_best_near_you), Area.bestTitle("  "))
        assertEquals(UiText.Res(R.string.area_rank_in, listOf(2, "PHOENIX")), Area.rankBadgeText(2, "Phoenix"))
        assertEquals(UiText.Res(R.string.area_rank_in, listOf(1, "SAN DIEGO")), Area.rankBadgeText(1, " San Diego "))
        assertEquals(UiText.Res(R.string.area_rank, listOf(3)), Area.rankBadgeText(3, null))
        assertEquals(UiText.Plural(R.plurals.area_done_line, 1, listOf(1)), Area.doneLine(1))
        assertEquals(UiText.Plural(R.plurals.area_done_line, 12, listOf(12)), Area.doneLine(12))
        assertEquals(UiText.Res(R.string.area_ask_location), Area.ASK_LOCATION)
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
