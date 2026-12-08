package com.spotmybrew.app

import com.spotmybrew.app.data.Backoff
import com.spotmybrew.app.data.CableCommand
import com.spotmybrew.app.data.CableEvent
import com.spotmybrew.app.data.CableFrame
import com.spotmybrew.app.data.CableUrl
import com.spotmybrew.app.data.apiJson
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ActionCableTest {
    @Test fun parsesControlFrames() {
        assertEquals(CableFrame.Welcome, CableFrame.parse("""{"type":"welcome"}"""))
        assertEquals(CableFrame.Ping, CableFrame.parse("""{"type":"ping","message":1733400000}"""))
        assertEquals(CableFrame.Confirm(CableCommand.USER_CHANNEL), CableFrame.parse("""{"identifier":"{\"channel\":\"UserChannel\"}","type":"confirm_subscription"}"""))
        assertEquals(CableFrame.Reject("x"), CableFrame.parse("""{"identifier":"x","type":"reject_subscription"}"""))
        assertEquals(CableFrame.Disconnect("unauthorized", false), CableFrame.parse("""{"type":"disconnect","reason":"unauthorized","reconnect":false}"""))
        assertEquals(CableFrame.Disconnect("server_restart", true), CableFrame.parse("""{"type":"disconnect","reason":"server_restart"}"""))
        assertNull(CableFrame.parse("no es json"))
        assertNull(CableFrame.parse("""{"identifier":"x"}"""))
    }

    @Test fun parsesChannelMessage() {
        val frame = CableFrame.parse("""{"identifier":"{\"channel\":\"UserChannel\"}","message":{"type":"conversation_removed","conversation_id":4}}""")
        assertTrue(frame is CableFrame.Message)
        assertEquals(CableEvent.Removed(4), CableEvent.decode((frame as CableFrame.Message).payload))
    }

    private fun event(json: String) = CableEvent.decode(apiJson.parseToJsonElement(json).jsonObject)

    @Test fun decodesEvents() {
        val message = event(
            """{"type":"message","message":{"id":9,"conversation_id":2,"kind":"text","body":"hola","user":{"id":3,"username":"ana"},
                "created_at":"2026-12-05T10:00:00.123Z","deleted":false},"conversation":{"id":2,"kind":"direct","unread_count":1,"folder":"strangers"}}""",
        ) as CableEvent.Message
        assertEquals(9, message.message.id)
        assertEquals(1, message.conversation?.unreadCount)
        assertEquals(2, message.conversationId)
        assertEquals(CableEvent.Read(2, 3, 9), event("""{"type":"read","conversation_id":2,"user_id":3,"message_id":9}"""))
        assertEquals(CableEvent.Read(2, 3, 9), event("""{"type":"read","conversation_id":"2","user_id":"3","message_id":"9"}"""))
        assertEquals(5, (event("""{"type":"conversation","conversation":{"id":5,"kind":"group","title":"Café"}}""") as CableEvent.ConversationChanged).conversation.id)
        val typing = event("""{"type":"typing","conversation_id":2,"user":{"id":3,"username":"ana"}}""") as CableEvent.Typing
        assertEquals("ana", typing.user.username)
        assertEquals(CableEvent.Unknown("algo_nuevo"), event("""{"type":"algo_nuevo"}"""))
        // Incompletos: se ignoran.
        assertNull(event("""{"type":"message"}"""))
        assertNull(event("""{"type":"read"}"""))
        assertNull(event("""{"type":"typing","conversation_id":2}"""))
        assertNull(event("""{"conversation_id":2}"""))
    }

    @Test fun deletedMessageComesAgainAsMessage() {
        val e = event("""{"type":"message","message":{"id":9,"conversation_id":2,"kind":"photo","body":null,"deleted":true,"created_at":"2026-12-05T10:00:00Z"}}""") as CableEvent.Message
        assertTrue(e.message.deleted)
        assertNull(e.conversation)
    }

    @Test fun commandsMatchIos() {
        assertEquals("""{"command":"subscribe","identifier":"{\"channel\":\"UserChannel\"}"}""", CableCommand.subscribe())
        assertEquals(
            """{"command":"message","data":"{\"action\":\"typing\",\"conversation_id\":5}","identifier":"{\"channel\":\"UserChannel\"}"}""",
            CableCommand.perform("typing", mapOf("conversation_id" to 5)),
        )
        assertEquals(
            """{"command":"message","data":"{\"action\":\"viewing\",\"conversation_id\":null}","identifier":"{\"channel\":\"UserChannel\"}"}""",
            CableCommand.perform("viewing", mapOf("conversation_id" to null)),
        )
    }

    @Test fun backoffGrowsAndCaps() {
        val b = Backoff()
        assertEquals(listOf(1.0, 2.0, 4.0, 8.0, 16.0, 30.0, 30.0), (0..6).map { b.delay(it) })
        assertEquals(1.2, b.delay(0, jitter = 0.2), 1e-9)
        assertEquals(30.0, b.delay(99), 0.0)
    }

    @Test fun cableUrl() {
        assertEquals("wss://api.spotmybrew.com/cable?token=abc", CableUrl.make("https://api.spotmybrew.com/", "abc"))
        assertEquals("ws://10.0.2.2:3000/cable?token=a%2Bb", CableUrl.make("http://10.0.2.2:3000/", "a+b"))
        assertNull(CableUrl.make("no es url", "x"))
    }
}
