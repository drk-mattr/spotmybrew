package com.spotmybrew.app

import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.ui.Format
import org.junit.Assert.assertEquals
import org.junit.Test
import java.time.Instant
import java.time.ZoneOffset

class FormatTest {
    @Test fun rating() {
        assertEquals("4.5", Format.rating(4.5))
        assertEquals("—", Format.rating(null))
    }

    @Test fun distance() {
        assertEquals("40 m", Format.distance(40))
        assertEquals("1.5 km", Format.distance(1500))
    }

    @Test fun decodesCheckinFromApi() {
        val json = """
            {"id":1,"rating":4.5,"drink":"Latte","created_at":"2026-12-01T10:00:00Z",
             "user":{"id":2,"username":"ana"},"cafe":{"id":7,"name":"Tostador Norte","rating_avg":4.6}}
        """
        val checkin = apiJson.decodeFromString(Checkin.serializer(), json)
        assertEquals("Tostador Norte", checkin.cafe.name)
        assertEquals(4.6, checkin.cafe.ratingAvg!!, 0.0)
    }

    @Test fun ratingWordUsesFloorWithMinimumOne() {
        assertEquals("Nel", Format.ratingWord(0.5))
        assertEquals("Nel", Format.ratingWord(1.5))
        assertEquals("Meh", Format.ratingWord(2.0))
        assertEquals("Está bien", Format.ratingWord(3.5))
        assertEquals("Muy bueno", Format.ratingWord(4.5))
        assertEquals("¡Brutal!", Format.ratingWord(5.0))
    }

    @Test fun plurals() {
        assertEquals("1 calificación", Format.ratings(1))
        assertEquals("21 calificaciones", Format.ratings(21))
        assertEquals("1 cafetería", Format.cafes(1))
        assertEquals("12 cafeterías", Format.cafes(12))
    }

    @Test fun historyDay() {
        val now = Instant.parse("2026-12-10T18:00:00Z")
        val utc = ZoneOffset.UTC
        assertEquals("Hoy", Format.day("2026-12-10T08:00:00Z", now, utc))
        assertEquals("Ayer", Format.day("2026-12-09T23:00:00Z", now, utc))
        assertEquals("Hace 3 días", Format.day("2026-12-07T12:00:00Z", now, utc))
    }

    @Test fun decodesCafeWithRankAndPhoto() {
        val json = """{"id":7,"name":"Tostador Norte","lat":32.5,"lng":-117.0,"rating_avg":4.6,"checkins_count":39,
            "rank":2,"photo_url":"https://x/y.jpg","distance_m":40}"""
        val cafe = apiJson.decodeFromString(Cafe.serializer(), json)
        assertEquals(2, cafe.rank)
        assertEquals("https://x/y.jpg", cafe.photoUrl)
        assertEquals(40, cafe.distanceM)
        val bare = apiJson.decodeFromString(Cafe.serializer(), """{"id":1,"name":"X","lat":0,"lng":0}""")
        assertEquals(null, bare.rank)
    }
}
