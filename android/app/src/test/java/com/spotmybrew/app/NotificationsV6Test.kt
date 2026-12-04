package com.spotmybrew.app

import com.spotmybrew.app.data.AppNotification
import com.spotmybrew.app.data.Notifications
import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.apiJson
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** Contrato v6: avisos comment, repost y friend_post. */
class NotificationsV6Test {
    private val actor = """{"id":7,"username":"ana"}"""
    private val cafe = """"cafe":{"id":2,"name":"Café X","kind":"coffee"}"""

    private fun n(kind: String, subject: String?) = apiJson.decodeFromString(
        AppNotification.serializer(),
        """{"id":1,"kind":"$kind","created_at":"2026-12-01T10:00:00Z","actor":$actor,"subject":${subject ?: "null"}}""",
    )

    @Test fun newKindsAreVisibleWithTheirPlace() {
        val items = listOf(
            n("comment", """{"type":"checkin","id":9,$cafe,"comment":{"id":3,"body":"¡Qué rico!"}}"""),
            n("repost", """{"type":"checkin","id":9,$cafe}"""),
            n("friend_post", """{"type":"checkin","id":9,$cafe,"drink":"Latte","rating":4.5}"""),
            n("repost", null),
        )
        assertEquals(3, Notifications.visible(items).size)
        assertEquals(2, Notifications.cafeId(items[0]))
    }

    @Test fun commentCopyWithExcerpt() {
        val c = n("comment", """{"type":"checkin","id":9,$cafe,"comment":{"id":3,"body":"¡Qué rico!"}}""")
        assertEquals(UiText.res(R.string.notif_comment_excerpt, "Café X", "¡Qué rico!"), Notifications.messageText(c))
        val noBody = n("comment", """{"type":"checkin","id":9,$cafe}""")
        assertEquals(UiText.res(R.string.notif_comment, "Café X"), Notifications.messageText(noBody))
    }

    @Test fun excerptIsCutAt60() {
        val long = "a".repeat(80)
        val cut = Notifications.excerpt(long)!!
        assertEquals(60, cut.length)
        assertEquals('…', cut.last())
        assertEquals("hola mundo", Notifications.excerpt("  hola\n\nmundo "))
        assertNull(Notifications.excerpt("   "))
    }

    @Test fun repostAndFriendPostCopy() {
        assertEquals(UiText.res(R.string.notif_repost, "Café X"), Notifications.messageText(n("repost", """{"type":"checkin","id":9,$cafe}""")))
        assertEquals(
            UiText.res(R.string.notif_friend_post_drink, "Latte", "Café X", "4.5"),
            Notifications.messageText(n("friend_post", """{"type":"checkin","id":9,$cafe,"drink":"Latte","rating":4.5}""")),
        )
        assertEquals(
            UiText.res(R.string.notif_friend_post, "Café X", "4.0"),
            Notifications.messageText(n("friend_post", """{"type":"checkin","id":9,$cafe,"rating":4}""")),
        )
        assertEquals(
            UiText.res(R.string.notif_with_actor, "@ana", UiText.res(R.string.notif_repost, "Café X")),
            Notifications.textText(n("repost", """{"type":"checkin","id":9,$cafe}""")),
        )
    }
}
