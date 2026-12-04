package com.spotmybrew.app

import com.spotmybrew.app.data.COMMENT_MAX
import com.spotmybrew.app.data.CommentsPage
import com.spotmybrew.app.data.Me
import com.spotmybrew.app.data.UserSettings
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.data.commentBody
import com.spotmybrew.app.data.settingsBody
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SettingsTest {
    @Test fun decodesSettings() {
        val s = apiJson.decodeFromString(
            UserSettings.serializer(),
            """{"locale":"en","comments_enabled":true,"push":{"follow":false,"like":true,"comment":true,"repost":false,"friend_post":false,"claim":true}}""",
        )
        assertEquals("en", s.locale)
        assertTrue(s.commentsEnabled)
        assertFalse(s.push.follow)
        assertFalse(s.push.friendPost)
        assertTrue(s.push.claim)
    }

    @Test fun missingKeysDefaultOn() {
        val s = apiJson.decodeFromString(UserSettings.serializer(), """{"push":{"like":false}}""")
        assertFalse(s.commentsEnabled)
        assertFalse(s.push.like)
        assertTrue(s.push.follow && s.push.comment && s.push.repost && s.push.friendPost && s.push.claim)
    }

    @Test fun patchOnlySendsWhatChanged() {
        assertEquals("""{"locale":"en"}""", settingsBody(locale = "en").toString())
        assertEquals("""{"comments_enabled":true}""", settingsBody(commentsEnabled = true).toString())
        assertEquals("""{"push":{"friend_post":false}}""", settingsBody(push = mapOf("friend_post" to false)).toString())
        assertEquals("{}", settingsBody(push = emptyMap()).toString())
    }

    @Test fun meHasV6FieldsWithDefaults() {
        val old = apiJson.decodeFromString(Me.serializer(), """{"id":1,"email":"a@b.c"}""")
        assertEquals(null, old.locale)
        assertFalse(old.commentsEnabled)
        assertFalse(old.superadmin)
        val new = apiJson.decodeFromString(Me.serializer(), """{"id":1,"email":"a@b.c","locale":"en","comments_enabled":true,"superadmin":true}""")
        assertEquals("en", new.locale)
        assertTrue(new.commentsEnabled)
    }

    @Test fun decodesComments() {
        val page = apiJson.decodeFromString(
            CommentsPage.serializer(),
            """{"items":[{"id":1,"body":"¡Rico!","created_at":"2026-12-01T10:00:00Z","user":{"id":2,"username":"ana"},"can_delete":true},
                {"id":2,"body":"Sí","created_at":"2026-12-01T11:00:00Z","user":{"id":3,"username":"beto"}}],"next_before":1}""",
        )
        assertEquals(listOf(1, 2), page.items.map { it.id })
        assertTrue(page.items[0].canDelete)
        assertFalse(page.items[1].canDelete)
        assertEquals(1, page.nextBefore)
    }

    @Test fun commentBodyIsTrimmedAndCapped() {
        assertEquals("""{"body":"hola"}""", commentBody("  hola \n").toString())
        assertEquals(COMMENT_MAX, commentBody("x".repeat(900))["body"].toString().trim('"').length)
    }
}
