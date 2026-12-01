package com.spotmybrew.app

import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.ui.Format
import org.junit.Assert.assertEquals
import org.junit.Test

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
}
