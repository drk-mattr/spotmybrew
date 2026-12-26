package com.spotmybrew.app

import com.spotmybrew.app.car.CarPlaces
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.Kind
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class CarPlacesTest {
    private fun cafe(id: Int, distance: Int?, kind: Kind = Kind.Coffee, rating: Double? = null, count: Int = 0, name: String = "Uno") =
        Cafe(id = id, kind = kind, name = name, lat = 33.45, lng = -112.07, ratingAvg = rating, checkinsCount = count, distanceM = distance)

    @Test fun onlyCoffeeNearestFirstWithinTheCarLimit() {
        val items = listOf(cafe(1, 900), cafe(2, 50, Kind.Beer), cafe(3, 120), cafe(4, null), cafe(5, 400))
        assertEquals(listOf(3, 5), CarPlaces.visible(items, 2).map { it.id })
    }

    @Test fun ratingNeedsAtLeastOneCheckin() {
        assertEquals(4.6, CarPlaces.rating(cafe(1, 1, rating = 4.6, count = 3))!!, 0.0)
        assertNull(CarPlaces.rating(cafe(1, 1, rating = 0.0, count = 0)))
    }

    @Test fun navigationUriEscapesTheName() {
        assertEquals(
            "geo:33.45,-112.07?q=33.45,-112.07(Caf%C3%A9%20%26%20Pan)",
            CarPlaces.navigationUri(cafe(1, 1, name = "Café & Pan")),
        )
    }
}
