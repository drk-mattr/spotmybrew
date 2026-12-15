package com.spotmybrew.app

import com.spotmybrew.app.data.AppNotification
import com.spotmybrew.app.data.Push
import com.spotmybrew.app.data.PushPrefs
import com.spotmybrew.app.data.PushTarget
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.data.deviceBody
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PushTest {
    @Test fun targetFromJsonString() {
        assertEquals(
            PushTarget.Checkin(5, openComments = true),
            Push.target(mapOf("kind" to "comment", "target" to """{"type":"checkin","id":5}""")),
        )
        assertEquals(PushTarget.Checkin(5), Push.target(mapOf("kind" to "like", "target" to """{"type":"checkin","id":"5"}""")))
        assertEquals(PushTarget.User("ana"), Push.target(mapOf("kind" to "follow", "target" to """{"type":"user","username":"ana"}""")))
        assertEquals(PushTarget.Cafe(12), Push.target(mapOf("kind" to "claim", "target" to """{"type":"cafe","id":12}""")))
    }

    @Test fun targetFromFlatKeys() {
        assertEquals(PushTarget.Checkin(9, cafeId = 3), Push.target(mapOf("kind" to "repost", "target_type" to "checkin", "target_id" to "9", "cafe_id" to "3")))
        assertEquals(PushTarget.User("beto"), Push.target(mapOf("target_type" to "user", "target_username" to "beto")))
    }

    @Test fun badOrUnknownTargetsAreIgnored() {
        assertNull(Push.target(emptyMap()))
        assertNull(Push.target(mapOf("target" to "{no json")))
        assertNull(Push.target(mapOf("target_type" to "checkin", "target_id" to "x")))
        assertNull(Push.target(mapOf("target_type" to "user", "target_username" to " ")))
        assertNull(Push.target(mapOf("target_type" to "planet", "target_id" to "1")))
    }

    private fun notification(json: String) = apiJson.decodeFromString(AppNotification.serializer(), json)

    @Test fun inAppNotificationTargets() {
        val comment = notification("""{"id":1,"kind":"comment","created_at":"x","actor":{"id":2,"username":"ana"},
            "subject":{"type":"checkin","id":40,"cafe":{"id":3,"name":"Café X"}}}""")
        assertEquals(PushTarget.Checkin(40, openComments = true, cafeId = 3), Push.target(comment))
        val repost = notification("""{"id":1,"kind":"repost","created_at":"x","actor":{"id":2,"username":"ana"},
            "subject":{"type":"checkin","id":40,"cafe":{"id":3,"name":"Café X"}}}""")
        assertEquals(PushTarget.Checkin(40, cafeId = 3), Push.target(repost))
        val follow = notification("""{"id":1,"kind":"follow","created_at":"x","actor":{"id":2,"username":"ana"}}""")
        assertEquals(PushTarget.User("ana"), Push.target(follow))
        assertNull(Push.target(notification("""{"id":1,"kind":"mystery","created_at":"x"}""")))
    }

    @Test fun channelsByKind() {
        assertEquals("friends", Push.channelFor("friend_post"))
        assertEquals("places", Push.channelFor("claim"))
        assertEquals("social", Push.channelFor("comment"))
        assertEquals("social", Push.channelFor(null))
        assertTrue(Push.channels.map { it.id }.contains(Push.channelFor("like")))
    }

    @Test fun prefsToggleEachKind() {
        val all = PushPrefs()
        assertEquals(listOf("follow", "invite_joined", "follow_request", "like", "comment", "mention", "repost", "friend_post", "claim", "message"), Push.prefs.map { it.key })
        Push.prefs.forEach { pref ->
            assertTrue(Push.isOn(all, pref.key))
            val off = Push.with(all, pref.key, false)
            assertFalse(Push.isOn(off, pref.key))
            // Solo cambia esa llave.
            assertEquals(Push.prefs.size - 1, Push.prefs.count { Push.isOn(off, it.key) })
        }
    }

    @Test fun messagePushOpensConversation() {
        assertEquals(PushTarget.Conversation(7), Push.target(mapOf("kind" to "message", "target" to """{"type":"conversation","id":7}""")))
        assertEquals(PushTarget.Conversation(8), Push.target(mapOf("kind" to "message", "target_type" to "conversation", "target_id" to "8")))
        assertEquals(PushTarget.Conversation(9), Push.target(mapOf("kind" to "message", "conversation_id" to "9", "message_id" to "100")))
        assertEquals("messages", Push.channelFor("message"))
    }

    @Test fun deviceBodyForAndroid() {
        val body = deviceBody("tok", "1.3.0", "en")
        assertEquals("""{"token":"tok","platform":"android","app_version":"1.3.0","locale":"en"}""", body.toString())
    }
}
