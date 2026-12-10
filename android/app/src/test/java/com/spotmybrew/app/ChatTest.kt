package com.spotmybrew.app

import com.spotmybrew.app.data.CableEvent
import com.spotmybrew.app.data.ChatBodies
import com.spotmybrew.app.data.ChatFolder
import com.spotmybrew.app.data.ChatLogic
import com.spotmybrew.app.data.ChatMember
import com.spotmybrew.app.data.ChatMessage
import com.spotmybrew.app.data.ChatPerson
import com.spotmybrew.app.data.CheckinUser
import com.spotmybrew.app.data.Conversation
import com.spotmybrew.app.data.ConversationsPage
import com.spotmybrew.app.data.MessagesPage
import com.spotmybrew.app.data.PublicLinks
import com.spotmybrew.app.data.ShareDestination
import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.apiJson
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate
import java.util.Locale

class ChatTest {
    private fun msg(id: Int, user: Int? = 2, kind: String = "text", body: String? = "hola", at: String = "2026-12-05T10:00:00.123Z", conv: Int = 1) =
        ChatMessage(id = id, conversationId = conv, rawKind = kind, body = body, user = user?.let { CheckinUser(it, "u$it") }, createdAt = at)

    private fun conv(id: Int, at: String, folder: ChatFolder = ChatFolder.Inbox, kind: String = "direct", unread: Int = 0) =
        Conversation(id = id, kind = kind, lastMessageAt = at, folder = folder, unreadCount = unread, otherUser = CheckinUser(10 + id, "p$id"))

    // MARK: Decodificar

    @Test fun decodesMessageWithAllKinds() {
        val json = """{"id":5,"conversation_id":3,"kind":"checkin","body":"mira","photo_url":null,"video_url":null,"poster_url":null,
            "duration_ms":null,"checkin":{"id":9,"rating":4.5,"created_at":"2026-12-05T10:00:00Z","user":{"id":2,"username":"ana"},
            "cafe":{"id":1,"name":"La Mesa","kind":"coffee"}},"story":null,"user":{"id":2,"username":"ana"},"system":null,
            "created_at":"2026-12-05T10:00:00.123Z","deleted":false,"extra":"x"}"""
        val m = apiJson.decodeFromString(ChatMessage.serializer(), json)
        assertEquals(ChatMessage.KIND_CHECKIN, m.kind)
        assertEquals(9, m.checkin?.id)
        assertEquals(3, m.conversationId)
        assertFalse(m.checkinUnavailable)
    }

    @Test fun badCheckinShapeIsNullNotAnError() {
        val json = """{"id":5,"conversation_id":3,"kind":"checkin","checkin":{"id":"raro"},"checkin_unavailable":true,"created_at":"2026-12-05T10:00:00Z"}"""
        val m = apiJson.decodeFromString(ChatMessage.serializer(), json)
        assertNull(m.checkin)
        assertTrue(m.checkinUnavailable)
    }

    @Test fun deletedUserAndSystemMessages() {
        val del = apiJson.decodeFromString(ChatMessage.serializer(), """{"id":1,"kind":"text","body":null,"user":null,"deleted":true,"created_at":"2026-12-05T10:00:00Z"}""")
        assertTrue(del.deleted)
        assertNull(del.user)
        val sys = apiJson.decodeFromString(
            ChatMessage.serializer(),
            """{"id":2,"kind":"system","body":"@ana agregó a @beto","system":{"event":"added","target":{"id":3,"username":"beto"}},"created_at":"2026-12-05T10:00:00Z"}""",
        )
        assertTrue(sys.isSystem)
        assertEquals("added", sys.system?.event)
        assertEquals("beto", sys.system?.target?.username)
    }

    @Test fun storyReplyThumbnail() {
        val m = apiJson.decodeFromString(
            ChatMessage.serializer(),
            """{"id":2,"kind":"story_reply","body":"jaja","story":{"id":7,"media_type":"video","media_url":"m.mp4","poster_url":"p.jpg"},"created_at":"2026-12-05T10:00:00Z"}""",
        )
        assertEquals("p.jpg", m.story?.thumbnailUrl)
    }

    @Test fun decodesConversationAndUnknownFolder() {
        val json = """{"id":4,"kind":"group","title":null,"members":[{"id":2,"username":"ana","role":"admin"},{"id":3,"username":"beto"}],
            "members_count":5,"last_message":{"id":9,"kind":"photo","created_at":"2026-12-05T10:00:00Z"},"unread_count":2,"folder":"archivo","muted":null,
            "role":"admin","seen_message_id":null}"""
        val c = apiJson.decodeFromString(Conversation.serializer(), json)
        assertTrue(c.isGroup)
        assertTrue(c.isAdmin)
        assertEquals(ChatFolder.Inbox, c.folder)
        assertFalse(c.muted)
        assertEquals(9, c.lastMessage?.id)
        assertEquals(UiText.Raw("ana, beto"), ChatLogic.title(c))
    }

    @Test fun pagesAcceptCursorAsNumberOrText() {
        assertEquals("abc", apiJson.decodeFromString(ConversationsPage.serializer(), """{"items":[],"next_cursor":"abc"}""").nextCursor)
        assertEquals("12", apiJson.decodeFromString(ConversationsPage.serializer(), """{"items":[],"next_cursor":12}""").nextCursor)
        assertNull(apiJson.decodeFromString(ConversationsPage.serializer(), """{"items":[],"next_cursor":""}""").nextCursor)
        assertNull(apiJson.decodeFromString(ConversationsPage.serializer(), """{"items":[],"next_cursor":null}""").nextCursor)
        assertEquals(40, apiJson.decodeFromString(MessagesPage.serializer(), """{"items":[],"next_before":40}""").nextBefore)
    }

    // MARK: Lógica

    @Test fun titles() {
        assertEquals(UiText.Raw("Café"), ChatLogic.title(Conversation(1, kind = "group", title = " Café ")))
        assertEquals(UiText.Raw("@ana"), ChatLogic.title(Conversation(1, otherUser = CheckinUser(2, "ana"))))
        assertTrue(ChatLogic.title(Conversation(1)) is UiText.Res)
        assertTrue(ChatLogic.title(Conversation(1, kind = "group")) is UiText.Res)
    }

    @Test fun previews() {
        assertEquals(UiText.Raw("hola"), ChatLogic.preview(msg(1), me = 1))
        assertTrue(ChatLogic.preview(msg(1, user = 1), me = 1) is UiText.Res)
        val sender = ChatLogic.preview(msg(1, user = 2), me = 1, group = true) as UiText.Res
        assertEquals("u2", sender.args[0])
        assertEquals(UiText.Raw("sistema"), ChatLogic.preview(msg(1, kind = "system", body = "sistema"), me = 1, group = true))
        assertTrue(ChatLogic.preview(msg(1).copy(deleted = true), me = 1) is UiText.Res)
        assertEquals(UiText.Raw(""), ChatLogic.preview(null, me = 1))
    }

    @Test fun mergeKeepsOrderAndPendingLast() {
        val merged = ChatLogic.merge(listOf(msg(3), msg(-1), msg(1), msg(-2)), listOf(msg(2), msg(3, body = "nuevo")))
        assertEquals(listOf(1, 2, 3, -1, -2), merged.map { it.id })
        assertEquals("nuevo", merged[2].body)
    }

    @Test fun daysGroupMessages() {
        val zone = java.time.ZoneOffset.UTC
        val sections = ChatLogic.days(listOf(msg(1, at = "2026-12-04T23:00:00Z"), msg(2, at = "2026-12-05T01:00:00Z"), msg(3, at = "2026-12-05T02:00:00Z")), zone)
        assertEquals(2, sections.size)
        assertEquals(listOf(2, 3), sections[1].messages.map { it.id })
        val today = LocalDate.of(2026, 12, 7)
        assertTrue(ChatLogic.dayLabel(today, today, Locale.US) is UiText.Res)
        assertTrue(ChatLogic.dayLabel(today.minusDays(1), today, Locale.US) is UiText.Res)
        assertEquals(UiText.Raw("Wednesday"), ChatLogic.dayLabel(LocalDate.of(2026, 12, 2), today, Locale.US))
        assertEquals(UiText.Raw("Nov 3"), ChatLogic.dayLabel(LocalDate.of(2026, 11, 3), today, Locale.US))
        assertEquals(UiText.Raw("Nov 3, 2025"), ChatLogic.dayLabel(LocalDate.of(2025, 11, 3), today, Locale.US))
    }

    @Test fun runsJoinWithinFiveMinutes() {
        assertTrue(ChatLogic.sameRun(msg(1, at = "2026-12-05T10:00:00Z"), msg(2, at = "2026-12-05T10:04:00Z")))
        assertFalse(ChatLogic.sameRun(msg(1, at = "2026-12-05T10:00:00Z"), msg(2, at = "2026-12-05T10:06:00Z")))
        assertFalse(ChatLogic.sameRun(msg(1, user = 2), msg(2, user = 3)))
        assertFalse(ChatLogic.sameRun(msg(1, kind = "system"), msg(2)))
    }

    @Test fun seenOnlyInDirectWhenMyLastWasRead() {
        val c = Conversation(1, seenMessageId = 5)
        assertTrue(ChatLogic.seen(c, listOf(msg(4), msg(5, user = 1)), me = 1))
        assertFalse(ChatLogic.seen(c, listOf(msg(5, user = 1), msg(6, user = 1)), me = 1))
        assertFalse(ChatLogic.seen(c, listOf(msg(5, user = 2)), me = 1))
        assertFalse(ChatLogic.seen(c.copy(kind = "group"), listOf(msg(5, user = 1)), me = 1))
    }

    @Test fun upsertSortsAndMovesBetweenFolders() {
        val list = listOf(conv(1, "2026-12-05T10:00:00Z"), conv(2, "2026-12-04T10:00:00Z"))
        val next = ChatLogic.upsert(conv(3, "2026-12-04T12:00:00Z"), list, ChatFolder.Inbox)
        assertEquals(listOf(1, 3, 2), next.map { it.id })
        assertEquals(listOf(2), ChatLogic.upsert(conv(1, "2026-12-06T10:00:00Z", ChatFolder.Strangers), list, ChatFolder.Inbox).map { it.id })
    }

    @Test fun applyEvents() {
        val list = listOf(conv(1, "2026-12-05T10:00:00Z"), conv(2, "2026-12-04T10:00:00Z"))
        // Mensaje sin conversación: sube y cuenta como no leído (si no es mío ni la abierta).
        val bumped = ChatLogic.apply(CableEvent.Message(msg(9, conv = 2, at = "2026-12-06T10:00:00Z"), null), list, ChatFolder.Inbox, me = 1)
        assertEquals(listOf(2, 1), bumped.map { it.id })
        assertEquals(1, bumped[0].unreadCount)
        val open = ChatLogic.apply(CableEvent.Message(msg(9, conv = 2, at = "2026-12-06T10:00:00Z"), null), list, ChatFolder.Inbox, me = 1, open = 2)
        assertEquals(0, open[0].unreadCount)
        // Con la conversación (ya vista por mí), mía: no leídos en 0.
        val withConv = ChatLogic.apply(CableEvent.Message(msg(9, user = 1, conv = 2), conv(2, "2026-12-06T10:00:00Z", unread = 3)), list, ChatFolder.Inbox, me = 1)
        assertEquals(0, withConv.first { it.id == 2 }.unreadCount)
        assertEquals(listOf(1), ChatLogic.apply(CableEvent.Removed(2), list, ChatFolder.Inbox, me = 1).map { it.id })
        val read = ChatLogic.apply(CableEvent.Read(1, userId = 11, messageId = 40), list, ChatFolder.Inbox, me = 1)
        assertEquals(40, read[0].seenMessageId)
        val mine = ChatLogic.apply(CableEvent.Read(1, userId = 1, messageId = 40), list.map { it.copy(unreadCount = 4) }, ChatFolder.Inbox, me = 1)
        assertEquals(0, mine[0].unreadCount)
    }

    @Test fun mergeConversationKeepsFullMembers() {
        val full = Conversation(1, kind = "group", members = (1..8).map { ChatMember(it, "u$it") })
        val event = Conversation(1, kind = "group", title = "Nuevo", members = (2..6).map { ChatMember(it, "u$it") })
        val merged = ChatLogic.mergeConversation(full, event)
        assertEquals("Nuevo", merged.title)
        assertEquals(8, merged.members.size)
    }

    @Test fun typingLabelsAndDurations() {
        assertNull(ChatLogic.typingLabel(emptyList(), group = false))
        assertTrue(ChatLogic.typingLabel(listOf(CheckinUser(2, "ana")), group = false) is UiText.Res)
        assertEquals("@ana", (ChatLogic.typingLabel(listOf(CheckinUser(2, "ana")), group = true) as UiText.Res).args[0])
        assertTrue(ChatLogic.typingLabel(listOf(CheckinUser(2, "ana"), CheckinUser(3, "beto")), group = true) is UiText.Plural)
        assertEquals("0:07", ChatLogic.duration(7000))
        assertEquals("1:00", ChatLogic.duration(59_600))
        assertNull(ChatLogic.duration(0))
        assertEquals("9+", ChatLogic.badge(12))
        assertNull(ChatLogic.badge(0))
    }

    // MARK: Cuerpos

    @Test fun requestBodies() {
        assertEquals("""{"user_ids":[2]}""", ChatBodies.createConversation(listOf(2, 2), "Ignorado").toString())
        assertEquals("""{"user_ids":[2,3],"title":"Café"}""", ChatBodies.createConversation(listOf(2, 3), "  Café ").toString())
        assertEquals("""{"title":"${"a".repeat(60)}"}""", ChatBodies.update(ChatBodies.Change.Title("a".repeat(80))).toString())
        assertEquals("""{"avatar":null}""", ChatBodies.update(ChatBodies.Change.Avatar(null)).toString())
        assertEquals("""{"muted":true}""", ChatBodies.update(ChatBodies.Change.Muted(true)).toString())
        assertEquals("""{"folder":"inbox"}""", ChatBodies.update(ChatBodies.Change.MoveToInbox).toString())
        assertEquals("""{"body":"hola"}""", ChatBodies.send(ChatBodies.Outgoing.Text("  hola ")).toString())
        assertEquals("""{"photo":"s1"}""", ChatBodies.send(ChatBodies.Outgoing.Photo("s1", " ")).toString())
        assertEquals("""{"video":"v","poster":"p","duration_ms":60000}""", ChatBodies.send(ChatBodies.Outgoing.Video("v", "p", 90_000)).toString())
        assertEquals("""{"checkin_id":9,"body":"mira"}""", ChatBodies.send(ChatBodies.Outgoing.Checkin(9, "mira")).toString())
        assertEquals("""{"message_id":5}""", ChatBodies.read(5).toString())
        assertEquals("{}", ChatBodies.read(null).toString())
        assertEquals("""{"user_ids":[2],"conversation_ids":[7],"body":"ve"}""", ChatBodies.share(listOf(2), listOf(7), " ve ").toString())
        assertEquals("ana", ChatBodies.memberPath("@ana"))
    }

    @Test fun shareDestinationsSendDirectsAsPeople() {
        val direct = Conversation(1, otherUser = CheckinUser(5, "ana"))
        val group = Conversation(2, kind = "group")
        val (users, convs) = ShareDestination.request(
            listOf(ShareDestination.Chat(direct), ShareDestination.Chat(group), ShareDestination.Person(ChatPerson(5, "ana")), ShareDestination.Person(ChatPerson(6, "beto"))),
        )
        assertEquals(listOf(5, 6), users)
        assertEquals(listOf(2), convs)
        // El direct y la persona son el mismo destino (misma llave).
        assertEquals(ShareDestination.Chat(direct).key, ShareDestination.Person(ChatPerson(5, "ana")).key)
        assertEquals("https://spotmybrew.com/cafeterias/praga-cafe-tijuana?checkin=aB3dE5fG7h", PublicLinks.checkin("aB3dE5fG7h", "praga-cafe-tijuana"))
    }

    @Test fun recentsSkipMeAndDuplicates() {
        val list = listOf(
            Conversation(1, otherUser = CheckinUser(5, "ana")),
            Conversation(2, kind = "group", members = listOf(ChatMember(1, "yo"), ChatMember(5, "ana"), ChatMember(6, "beto"), ChatMember(7, null))),
        )
        assertEquals(listOf(5, 6), ChatPerson.recents(list, me = 1).map { it.id })
        assertNotNull(ChatPerson.recents(emptyList(), me = 1))
    }
}
