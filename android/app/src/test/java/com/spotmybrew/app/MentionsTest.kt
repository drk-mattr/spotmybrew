package com.spotmybrew.app

import com.spotmybrew.app.data.AppNotification
import com.spotmybrew.app.data.Comment
import com.spotmybrew.app.data.Mention
import com.spotmybrew.app.data.Mentions
import com.spotmybrew.app.data.Notifications
import com.spotmybrew.app.data.PushPrefs
import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.apiJson
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Contrato v11: @menciones a personas y lugares. */
class MentionsTest {
    private val mentions = listOf(
        Mention("ana", "user", username = "ana_r", displayName = "Ana"),
        Mention("cafe-imelda", "cafe", id = 12, slug = "cafe-imelda-tijuana", name = "Cafe Imelda"),
    )

    @Test fun commentDecodesMentionsAndOldOnesDefaultEmpty() {
        val json = """{"id":1,"body":"@ana","created_at":"2026-12-15T10:00:00Z","mentions":[{"handle":"ana","type":"user","username":"ana_r","display_name":"Ana"},{"handle":"cafe-imelda","type":"cafe","id":12,"slug":"cafe-imelda-tijuana","name":"Cafe Imelda","kind":"coffee"}]}"""
        val c = apiJson.decodeFromString(Comment.serializer(), json)
        assertEquals(listOf("ana_r", null), c.mentions.map { it.username })
        assertEquals(12, c.mentions[1].id)
        assertTrue(apiJson.decodeFromString(Comment.serializer(), """{"id":1,"body":"x","created_at":"2026-12-15T10:00:00Z"}""").mentions.isEmpty())
    }

    @Test fun partsLinkOnlyKnownMentions() {
        val parts = Mentions.parts("Hola @Ana, vamos a @cafe-imelda con @nadie. rafa@example.com", mentions)
        assertEquals(listOf("@Ana", "@cafe-imelda"), parts.filter { it.mention != null }.map { it.text })
        assertEquals("Hola @Ana, vamos a @cafe-imelda con @nadie. rafa@example.com", parts.joinToString("") { it.text })
    }

    @Test fun trailingQueryAndComplete() {
        assertEquals("caf", Mentions.trailingQuery("Vamos a @caf"))
        assertNull(Mentions.trailingQuery("Vamos a @caf "))
        assertNull(Mentions.trailingQuery("rafa@exam"))
        assertNull(Mentions.trailingQuery("@"))
        assertEquals("Vamos a @cafe-imelda ", Mentions.complete("Vamos a @caf", "cafe-imelda"))
    }

    @Test fun mentionNotificationIsVisibleAndUsesPlaceText() {
        val json = """{"id":9,"kind":"mention","created_at":"2026-12-15T10:00:00Z","actor":{"id":2,"username":"rafa"},"subject":{"type":"checkin","id":5,"cafe":{"id":12,"name":"Cafe Imelda","kind":"coffee"},"rating":4.5,"comment":{"id":3,"body":"Ve a @cafe-imelda"},"mentioned_place":{"slug":"cafe-imelda-tijuana","handle":"cafe-imelda","name":"Cafe Imelda"}}}"""
        val n = apiJson.decodeFromString(AppNotification.serializer(), json)
        assertEquals(1, Notifications.visible(listOf(n)).size)
        val text = Notifications.messageText(n) as UiText.Res
        assertEquals(R.string.notif_mention_excerpt, text.id)
        assertEquals(R.string.notif_mention_place_comment, (text.args[0] as UiText.Res).id)
    }

    @Test fun mentionPushDefaultsOn() {
        assertTrue(apiJson.decodeFromString(PushPrefs.serializer(), """{"like":false}""").mention)
    }
}
