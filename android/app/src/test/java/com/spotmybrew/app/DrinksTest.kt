package com.spotmybrew.app

import com.spotmybrew.app.data.Drink
import com.spotmybrew.app.data.DrinkHit
import com.spotmybrew.app.data.DrinkSuggestion
import com.spotmybrew.app.data.Items
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.data.normalizeDrink
import com.spotmybrew.app.ui.screens.menuChips
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class DrinksTest {
    @Test fun decodesDrinkSearch() {
        // Ejemplo del contrato en design/README.md.
        val json = """
            { "items": [ { "drink": { "id": 12, "name": "Honey Cinnamon Latte", "category": "coffee", "rating_avg": 4.25, "checkins_count": 2 },
                           "cafe": { "id": 3, "kind": "coffee", "place_id": "ChIJ…", "name": "Milo & Rocco", "address": "…", "lat": 32.52, "lng": -117.03, "city": "tijuana",
                                     "rating_avg": 4.4, "checkins_count": 9, "score": 4.21, "distance_m": 350, "rank": null, "photo_url": "https://x/y.jpg" } } ] }
        """
        val hit = apiJson.decodeFromString(Items.serializer(DrinkHit.serializer()), json).items.single()
        assertEquals("Honey Cinnamon Latte", hit.drink.name)
        assertEquals(Kind.Coffee, hit.drink.category)
        assertEquals(4.25, hit.drink.ratingAvg!!, 0.0)
        assertEquals(2, hit.drink.checkinsCount)
        assertEquals("Milo & Rocco", hit.cafe.name)
        assertEquals(350, hit.cafe.distanceM)
        assertNull(hit.cafe.rank)
    }

    @Test fun decodesBeerDrinkWithoutRating() {
        val drink = apiJson.decodeFromString(
            Drink.serializer(),
            """{"id":5,"name":"Hazy IPA","category":"beer","rating_avg":null,"checkins_count":0}""",
        )
        assertEquals(Kind.Beer, drink.category)
        assertNull(drink.ratingAvg)
    }

    @Test fun decodesSuggestions() {
        val json = """{ "items": [ { "name": "Honey Cinnamon Latte", "places_count": 3 }, { "name": "Cinnamon Roll Latte", "places_count": 1 } ] }"""
        val items = apiJson.decodeFromString(Items.serializer(DrinkSuggestion.serializer()), json).items
        assertEquals(listOf("Honey Cinnamon Latte" to 3, "Cinnamon Roll Latte" to 1), items.map { it.name to it.placesCount })
    }

    @Test fun normalizesLikeTheApi() {
        assertEquals("latte", normalizeDrink(" LATTÉ "))
        assertEquals(normalizeDrink("Latte"), normalizeDrink("latté"))
        assertEquals("cold brew", normalizeDrink("Cold   Brew"))
    }

    @Test fun menuChipsSkipDefaultsAndDuplicates() {
        val menu = listOf(
            Drink(1, "Latte"), Drink(2, "Honey Cinnamon Latte"), Drink(3, "honey cinnamon latte"),
            Drink(4, "Cold Brew"), Drink(5, "Flat white"), Drink(6, "x"),
        )
        assertEquals(listOf("Honey Cinnamon Latte", "Flat white"), menuChips(Kind.Coffee, menu))
        assertEquals(listOf("Latte"), menuChips(Kind.Beer, menu, max = 1))
    }
}
