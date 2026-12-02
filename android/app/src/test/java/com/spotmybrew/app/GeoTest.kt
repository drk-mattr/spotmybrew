package com.spotmybrew.app

import com.spotmybrew.app.data.Geo
import com.spotmybrew.app.data.LatLng
import com.spotmybrew.app.data.Mercator
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class GeoTest {
    private val me = LatLng(32.5297, -117.0373) // Tijuana

    @Test fun pointInsideRadiusIsUntouched() {
        val near = LatLng(me.lat + 0.0005, me.lng + 0.0005) // ~70 m
        assertTrue(Geo.distanceM(me, near) < 150)
        assertSame(near, Geo.clamp(me, near))
    }

    @Test fun farPointIsPulledTo150mInSameDirection() {
        val far = LatLng(me.lat + 0.01, me.lng) // ~1.1 km al norte
        val clamped = Geo.clamp(me, far)
        assertEquals(150.0, Geo.distanceM(me, clamped), 0.01)
        assertEquals(me.lng, clamped.lng, 1e-12) // sigue al norte
        assertTrue(clamped.lat > me.lat)
    }

    @Test fun diagonalClampKeepsBearing() {
        val far = LatLng(me.lat - 0.004, me.lng + 0.006)
        val (dx0, dy0) = Geo.offsetM(me, far)
        val clamped = Geo.clamp(me, far)
        val (dx, dy) = Geo.offsetM(me, clamped)
        assertEquals(150.0, Geo.distanceM(me, clamped), 0.01)
        assertEquals(dy0 / dx0, dy / dx, 1e-9)
    }

    @Test fun pointOnTheEdgeStays() {
        val edge = Geo.clamp(me, LatLng(me.lat, me.lng + 0.01))
        assertEquals(edge, Geo.clamp(me, edge))
    }

    @Test fun mercatorRoundTrip() {
        assertEquals(me.lat, Mercator.lat(Mercator.y(me.lat)), 1e-9)
        assertEquals(me.lng, Mercator.lng(Mercator.x(me.lng)), 1e-9)
        assertEquals(0.5, Mercator.y(0.0), 1e-12)
    }
}
