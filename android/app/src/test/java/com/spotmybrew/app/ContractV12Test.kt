package com.spotmybrew.app

import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.CheckinPhoto
import com.spotmybrew.app.data.Comment
import com.spotmybrew.app.data.Comments
import com.spotmybrew.app.data.Translation
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.data.checkinEditBody
import com.spotmybrew.app.ui.screens.PhotoSet
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Contrato v12: editar, varias fotos, borrar avisos y traducir. */
class ContractV12Test {
    private fun checkin(extra: String) = apiJson.decodeFromString(
        Checkin.serializer(),
        """{"id":1,"rating":4.5,"created_at":"2026-12-28T18:00:00.000Z","user":{"id":7,"username":"ana"},
            "cafe":{"id":2,"name":"Tostador Norte","kind":"coffee"}$extra}""",
    )

    @Test fun checkinPhotosFallBackToTheCover() {
        val many = checkin(""","photo_url":"https://x/a.jpg","edited_at":"2026-12-28T19:00:00.000Z","photos":[{"id":"41","url":"https://x/a.jpg"},{"id":"42","url":"https://x/b.jpg"}]""")
        assertEquals(listOf("https://x/a.jpg", "https://x/b.jpg"), many.allPhotoUrls)
        assertNotNull(many.editedAt)
        // Un API anterior solo manda `photo_url`.
        assertEquals(listOf("https://x/a.jpg"), checkin(""","photo_url":"https://x/a.jpg"""").allPhotoUrls)
        assertEquals(emptyList<String>(), checkin("").allPhotoUrls)
    }

    @Test fun editBodyKeepsOrClears() {
        val kept = checkinEditBody(3.5, "", " hola ", null)
        assertEquals("", kept["drink"]!!.jsonPrimitive.content)
        assertEquals("hola", kept["note"]!!.jsonPrimitive.content)
        assertNull(kept["photos"])
        assertEquals(0, checkinEditBody(3.5, "", "", emptyList())["photos"]!!.jsonArray.size)
        assertEquals(listOf("41", "signed"), checkinEditBody(3.5, "", "", listOf("41", "signed"))["photos"]!!.jsonArray.map { it.jsonPrimitive.content })
    }

    @Test fun photoSetOrdersAndKeepsIds() {
        val set = PhotoSet(listOf(CheckinPhoto("41", "https://x/a.jpg"), CheckinPhoto("42", "https://x/b.jpg")))
        assertEquals(listOf("41", "42"), set.remoteIds)
        assertEquals(4, set.room)
        set.makeCover(set.items[1])
        assertEquals(listOf("42", "41"), set.remoteIds)
        set.remove(set.items[0])
        assertEquals(listOf("41"), set.remoteIds)
        assertEquals("41", set.selected?.remote?.id)
        set.remove(set.items[0])
        assertNull(set.selected)
    }

    @Test fun editedCommentStaysInPlace() {
        val list = listOf(5, 6, 7).map { Comment(it, "c$it", "2026-12-01T10:00:00Z") }
        assertEquals(listOf("c5", "nuevo", "c7"), Comments.replace(list, list[1].copy(body = "nuevo")).map { it.body })
    }

    @Test fun translationOnlyForOtherLanguages() {
        assertTrue(Translation.offers("en", "es"))
        assertFalse(Translation.offers("es", "es"))
        assertFalse(Translation.offers("en-US", "en"))
        assertFalse(Translation.offers("und", "es"))
        assertFalse(Translation.offers(null, "es"))
    }

    @Test fun doesNotGuessShortTextsMentionsOrLinks() {
        for (text in listOf("Top", "@thecoffeelover @bestbrews", "https://example.com/the-best-coffee-in-town")) assertNull(text, Translation.detectable(text))
        assertEquals("The coffee is great", Translation.detectable("The coffee is great @ana"))
    }
}
