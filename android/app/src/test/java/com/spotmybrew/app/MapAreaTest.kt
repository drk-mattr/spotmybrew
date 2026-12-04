package com.spotmybrew.app

import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.Geo
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.LatLng
import com.spotmybrew.app.data.MapArea
import com.spotmybrew.app.data.MapResponse
import com.spotmybrew.app.data.apiJson
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.pow

class MapAreaTest {
    private val center = LatLng(32.5315, -117.0375)

    @Test fun radiusChipsAndDefault() {
        assertEquals(listOf(500, 1000, 2000, 5000, 10000), MapArea.RADII_M)
        assertEquals(2000, MapArea.DEFAULT_RADIUS_M)
        assertEquals(listOf("500 m", "1 km", "2 km", "5 km", "10 km"), MapArea.RADII_M.map(MapArea::label))
        assertEquals("2.5 km", MapArea.label(2500))
        assertEquals(100, MapArea.clampRadius(10))
        assertEquals(20_000, MapArea.clampRadius(50_000))
    }

    @Test fun countLabelPlurals() {
        assertEquals(UiText.Res(R.string.map_no_places_in, listOf("2 km")), MapArea.countLabel(0, 2000))
        assertEquals(UiText.Plural(R.plurals.map_places_in, 1, listOf(1, "500 m")), MapArea.countLabel(1, 500))
        assertEquals(UiText.Plural(R.plurals.map_places_in, 37, listOf(37, "10 km")), MapArea.countLabel(37, 10000))
    }

    @Test fun zoomFitsTheCircleAndShrinksAsRadiusGrows() {
        val z2 = MapArea.zoomFor(2000, center.lat, 400f)
        val z1 = MapArea.zoomFor(1000, center.lat, 400f)
        // El doble de radio es exactamente un nivel de zoom menos.
        assertEquals(1.0, z1 - z2, 1e-9)
        // A ese zoom el diámetro ocupa el 80 % de 400 dp.
        val metersPerDp = 40_075_016.686 * cos(Math.toRadians(center.lat)) / (512 * 2.0.pow(z2))
        assertEquals(320.0, 4000 / metersPerDp, 1e-6)
        assertTrue(MapArea.zoomFor(500, center.lat, 400f) in 13.0..16.0)
    }

    @Test fun searchHereOnlyAfterRealPan() {
        val near = LatLng(center.lat + 0.001, center.lng) // ~110 m
        val far = LatLng(center.lat + 0.01, center.lng) // ~1.1 km
        assertFalse(MapArea.movedEnough(center, near, 2000))
        assertTrue(MapArea.movedEnough(center, far, 2000))
        assertTrue(MapArea.movedEnough(center, near, 100))
    }

    @Test fun visibleFiltersKindAndRadiusAndSortsByDistance() {
        fun cafe(id: Int, kind: Kind, dLat: Double, distance: Int? = null) =
            Cafe(id = id, kind = kind, name = "L$id", lat = center.lat + dLat, lng = center.lng, distanceM = distance)
        val items = listOf(
            cafe(1, Kind.Coffee, 0.009, 1000),
            cafe(2, Kind.Beer, 0.002, 220),
            cafe(3, Kind.Coffee, 0.003), // sin distance_m: se calcula (~330 m)
            cafe(4, Kind.Coffee, 0.05, 5500), // fuera de 2 km
        )
        assertEquals(listOf(2, 3, 1), MapArea.visible(items, center, 2000, null).map { it.id })
        assertEquals(listOf(3, 1), MapArea.visible(items, center, 2000, Kind.Coffee).map { it.id })
        assertTrue(abs(MapArea.visible(items, center, 2000, Kind.Coffee).first().distanceM!! - 331) < 5)
    }

    @Test fun circleStaysOnTheRadius() {
        val ring = MapArea.circle(center, 2000)
        assertEquals(73, ring.size)
        ring.forEach { assertEquals(2000.0, Geo.distanceM(center, it), 1.0) }
    }

    @Test fun decodesMapResponse() {
        val json = """{"items":[{"id":3,"kind":"beer","name":"Taproom","address":null,"lat":32.53,"lng":-117.03,
            "rating_avg":null,"checkins_count":0,"rank":null,"photo_url":null,"distance_m":217,"extra":1}],
            "center":{"lat":32.53,"lng":-117.037},"radius_m":2000}"""
        val r = apiJson.decodeFromString(MapResponse.serializer(), json)
        assertEquals(2000, r.radiusM)
        assertEquals(32.53, r.center!!.lat, 1e-9)
        val c = r.items.single()
        assertEquals(Kind.Beer, c.kind)
        assertNull(c.ratingAvg)
        assertEquals(217, c.distanceM)
        // Respuesta vieja (sin radio): solo items.
        assertNull(apiJson.decodeFromString(MapResponse.serializer(), """{"items":[]}""").center)
    }
}
