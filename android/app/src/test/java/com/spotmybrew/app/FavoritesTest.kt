package com.spotmybrew.app

import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.Drink
import com.spotmybrew.app.data.FavoriteKey
import com.spotmybrew.app.data.FavoriteResult
import com.spotmybrew.app.data.FavoriteRules
import com.spotmybrew.app.data.FavoriteType
import com.spotmybrew.app.data.Favorites
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.MapArea
import com.spotmybrew.app.data.apiJson
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class FavoritesTest {
    @Test fun decodesFavoritesAndFlags() {
        val f = apiJson.decodeFromString(
            Favorites.serializer(),
            """{"cafes":[{"id":2,"kind":"coffee","name":"La Mesa","lat":32.5,"lng":-117.0,"rating_avg":4.8,"checkins_count":21,
                 "favorited":true,"favorited_at":"2026-12-01T10:00:00Z","distance_m":220}],
               "drinks":[{"drink":{"id":11,"name":"Cold brew","category":"coffee","rating_avg":4.9,"checkins_count":8,"favorited":true},
                 "cafe":{"id":2,"kind":"coffee","name":"La Mesa","lat":32.5,"lng":-117.0},"favorited_at":"2026-12-01T09:00:00Z"}]}""",
        )
        assertEquals(true, f.cafes.single().favorited)
        assertEquals(220, f.cafes.single().distanceM)
        assertEquals("Cold brew", f.drinks.single().drink.name)
        assertEquals(true, f.drinks.single().drink.favorited)
        assertEquals(Kind.Coffee, f.drinks.single().cafe.kind)
        assertEquals(false, apiJson.decodeFromString(FavoriteResult.serializer(), """{"favorited":false}""").favorited)
        // Sin sesión no viene `favorited`.
        assertNull(apiJson.decodeFromString(Drink.serializer(), """{"id":1,"name":"Latte"}""").favorited)
        assertEquals(Favorites(), apiJson.decodeFromString(Favorites.serializer(), "{}"))
    }

    @Test fun mapChipKeepsOnlySavedWithSessionChanges() {
        fun cafe(id: Int, fav: Boolean?) = Cafe(id = id, name = "L$id", lat = 0.0, lng = 0.0, favorited = fav)
        val items = listOf(cafe(1, true), cafe(2, false), cafe(3, null), cafe(4, true))
        assertEquals(listOf(1, 4), FavoriteRules.onlySaved(items, emptyMap()).map { it.id })
        val changed = mapOf(FavoriteKey(FavoriteType.Cafe, 2) to true, FavoriteKey(FavoriteType.Cafe, 4) to false, FavoriteKey(FavoriteType.Drink, 1) to false)
        assertEquals(listOf(1, 2), FavoriteRules.onlySaved(items, changed).map { it.id })
    }

    @Test fun copy() {
        assertEquals(R.string.fav_save, FavoriteRules.label(false))
        assertEquals(R.string.fav_saved, FavoriteRules.label(true))
        assertEquals(UiText.Res(R.string.map_no_favorites_in, listOf("2 km")), MapArea.favoritesLabel(0, 2000))
        assertEquals(UiText.Plural(R.plurals.map_favorites_in, 1, listOf(1, "500 m")), MapArea.favoritesLabel(1, 500))
        assertEquals(UiText.Plural(R.plurals.map_favorites_in, 3, listOf(3, "5 km")), MapArea.favoritesLabel(3, 5000))
    }
}
