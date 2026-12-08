package com.spotmybrew.app

import com.spotmybrew.app.data.CheckinUser
import com.spotmybrew.app.data.Highlight
import com.spotmybrew.app.data.HighlightBodies
import com.spotmybrew.app.data.HighlightChange
import com.spotmybrew.app.data.HighlightDetail
import com.spotmybrew.app.data.HighlightLogic
import com.spotmybrew.app.data.Items
import com.spotmybrew.app.data.Story
import com.spotmybrew.app.data.apiJson
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class HighlightsTest {
    private fun story(id: Int, at: String) = Story(id, CheckinUser(1, "rafa"), createdAt = at)

    @Test fun decodesListAndDetail() {
        val list = apiJson.decodeFromString(
            Items.serializer(Highlight.serializer()),
            """{"items":[{"id":1,"title":"Cafés","cover_story_id":7,"cover_url":"https://x/c.jpg","stories_count":3,"updated_at":"2026-12-07T10:00:00.123Z"},
                {"id":2,"title":"Vacía","cover_url":null,"stories_count":0}]}""",
        )
        assertEquals(2, list.items.size)
        assertEquals(7, list.items[0].coverStoryId)
        assertNull(list.items[1].coverUrl)
        val detail = apiJson.decodeFromString(
            HighlightDetail.serializer(),
            """{"highlight":{"id":1,"title":"Cafés","stories_count":1},"stories":[{"id":7,"user":{"id":1},"media_type":"photo",
                "created_at":"2026-11-01T10:00:00Z","expired":true,"viewed":false,"highlight_ids":[1]}]}""",
        )
        assertEquals(true, detail.stories[0].expired)
        assertEquals(listOf(1), detail.stories[0].highlightIds)
    }

    @Test fun decodesWrappedOrBare() {
        val bare = apiJson.parseToJsonElement("""{"id":3,"title":"Nueva","stories_count":1}""") as JsonObject
        val wrapped = apiJson.parseToJsonElement("""{"highlight":{"id":4,"title":"Otra","stories_count":2}}""") as JsonObject
        assertEquals(3, HighlightBodies.decode(bare).id)
        assertEquals(4, HighlightBodies.decode(wrapped).id)
    }

    @Test fun bodies() {
        val create = HighlightBodies.create("   Cafés de Tijuana y algo más largo   ", listOf(3, 1), cover = 1)
        assertEquals(30, create["title"]!!.jsonPrimitive.content.length)
        assertEquals(listOf("3", "1"), create["story_ids"]!!.jsonArray.map { it.jsonPrimitive.content })
        assertEquals("1", create["cover_story_id"]!!.jsonPrimitive.content)
        assertFalse(HighlightBodies.create("x", listOf(1), null).containsKey("cover_story_id"))

        val change = HighlightChange(title = " Nuevo ", removeStoryIds = listOf(5)).json()
        assertEquals("Nuevo", change["title"]!!.jsonPrimitive.content)
        assertEquals(listOf("5"), change["remove_story_ids"]!!.jsonArray.map { it.jsonPrimitive.content })
        assertFalse(change.containsKey("add_story_ids"))
        assertFalse(change.containsKey("cover_story_id"))
        assertTrue(HighlightChange().isEmpty)
        assertEquals(listOf("2", "1"), HighlightBodies.order(listOf(2, 1))["ids"]!!.jsonArray.map { it.jsonPrimitive.content })
    }

    @Test fun titleRules() {
        assertFalse(HighlightLogic.canSave("   "))
        assertTrue(HighlightLogic.canSave(" a "))
        assertEquals("a", HighlightLogic.clean(" a "))
    }

    @Test fun toggleSelectionKeepsOrderAndLimit() {
        assertEquals(listOf(1, 3), HighlightLogic.toggle(3, listOf(1)))
        assertEquals(listOf(3), HighlightLogic.toggle(1, listOf(1, 3)))
        val full = (1..100).toList()
        assertEquals(full, HighlightLogic.toggle(101, full))
    }

    @Test fun coverFallsBackToFirst() {
        assertEquals(3, HighlightLogic.cover(3, listOf(1, 3)))
        assertEquals(1, HighlightLogic.cover(9, listOf(1, 3)))
        assertNull(HighlightLogic.cover(null, emptyList()))
    }

    @Test fun pickableMergesLiveAndArchiveNewestFirst() {
        val live = listOf(story(5, "2026-12-08T10:00:00Z"))
        val archive = listOf(story(2, "2026-12-01T10:00:00Z"), story(5, "2026-12-08T10:00:00Z"), story(3, "2026-12-04T10:00:00Z"))
        assertEquals(listOf(5, 3, 2), HighlightLogic.pickable(live, archive).map { it.id })
    }

    @Test fun changeOnlySendsDifferences() {
        val original = Highlight(1, "Cafés", coverStoryId = 2)
        val stories = listOf(story(2, "2026-12-01T10:00:00Z"), story(3, "2026-12-02T10:00:00Z"))
        assertTrue(HighlightLogic.change(original, stories, "Cafés ", 2, emptySet()).isEmpty)
        val renamed = HighlightLogic.change(original, stories, "Mis cafés", null, emptySet())
        assertEquals("Mis cafés", renamed.title)
        assertNull(renamed.coverStoryId)
        // Quitar la portada: la nueva portada es la primera que queda.
        val removed = HighlightLogic.change(original, stories, "Cafés", 2, setOf(2))
        assertEquals(listOf(2), removed.removeStoryIds)
        assertEquals(3, removed.coverStoryId)
    }

    @Test fun moveReorders() {
        assertEquals(listOf(2, 1, 3), HighlightLogic.move(listOf(1, 2, 3), 1, 0))
        assertEquals(listOf(1, 2, 3), HighlightLogic.move(listOf(1, 2, 3), 0, 5))
    }

    @Test fun unusedSerializerImportGuard() {
        // El detalle también se puede decodificar como lista de stories sueltas.
        val list = apiJson.decodeFromString(ListSerializer(Story.serializer()), """[{"id":1,"user":{"id":1}}]""")
        assertEquals(1, list.size)
        assertTrue(apiJson.parseToJsonElement("""{"a":{}}""").jsonObject.containsKey("a"))
    }
}
