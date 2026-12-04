package com.spotmybrew.app

import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.Me
import com.spotmybrew.app.data.Notifications
import com.spotmybrew.app.data.NotificationsPage
import com.spotmybrew.app.data.UnreadCount
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.data.Kind
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.Instant

class NotificationsTest {
    private val actor = """{"id":7,"username":"ana","display_name":"Ana","avatar_url":null,"checkins_count":12,"cafes_count":9,
        "following_count":4,"followers_count":10,"following":false}"""
    private val page = apiJson.decodeFromString(
        NotificationsPage.serializer(),
        """{"items":[
          {"id":50,"kind":"like","created_at":"2026-12-01T10:32:00-08:00","read":false,"actor":$actor,
           "subject":{"type":"checkin","id":9,"cafe":{"id":2,"name":"Café La Mesa","kind":"coffee"},"drink":"Latte","rating":4.5,"photo_url":null}},
          {"id":49,"kind":"like","created_at":"2026-12-01T10:00:00Z","read":true,"actor":$actor,
           "subject":{"type":"checkin","id":8,"cafe":{"id":15,"name":"Insurgente","kind":"beer"},"drink":null,"rating":5,"photo_url":"https://x/y.jpg"}},
          {"id":48,"kind":"checkin_at_your_place","created_at":"2026-12-01T09:00:00Z","read":false,"actor":$actor,"subject":{"type":"checkin","id":1}},
          {"id":41,"kind":"follow","created_at":"2026-12-01T08:00:00Z","read":false,"actor":$actor,"subject":null},
          {"id":40,"kind":"claim","created_at":"2026-12-01T07:00:00Z","read":false,"actor":null,
           "subject":{"type":"cafe","id":15,"name":"Insurgente","kind":"beer","status":"approved"}},
          {"id":39,"kind":"claim","created_at":"2026-12-01T06:00:00Z","read":true,
           "subject":{"type":"cafe","id":2,"name":"Café La Mesa","kind":"rarito","status":"rejected"}},
          {"id":38,"kind":"claim","created_at":"2026-12-01T06:00:00Z","read":true,"subject":{"type":"cafe","id":3}}
        ],"next_before":12,"unread_count":3}""",
    )

    @Test fun decodesPageAndSubjects() {
        assertEquals(12, page.nextBefore)
        assertEquals(3, page.unreadCount)
        val like = page.items[0]
        assertEquals("ana", like.actor?.username)
        assertEquals(false, like.actor?.following)
        assertEquals(Kind.Coffee, like.subject?.cafe?.kind)
        assertEquals(4.5, like.subject?.rating!!, 0.0)
        assertEquals(Kind.Beer, page.items[1].subject?.cafe?.kind)
        assertNull(page.items[3].subject)
    }

    @Test fun ignoresUnknownKinds() {
        assertEquals(listOf(50, 49, 41, 40, 39), Notifications.visible(page.items).map { it.id })
    }

    @Test fun copyMatchesContract() {
        assertEquals(
            UiText.res(R.string.notif_with_actor, "@ana", UiText.res(R.string.notif_like_drink, "Latte", "Café La Mesa")),
            Notifications.textText(page.items[0]),
        )
        assertEquals(UiText.res(R.string.notif_like, "Insurgente"), Notifications.messageText(page.items[1]))
        assertEquals(UiText.res(R.string.notif_with_actor, "@ana", UiText.res(R.string.notif_follow)), Notifications.textText(page.items[3]))
        // Sin actor: la frase va sola.
        assertEquals(UiText.res(R.string.notif_claim_approved, "Insurgente"), Notifications.textText(page.items[4]))
        assertEquals(UiText.res(R.string.notif_claim_rejected, "Café La Mesa"), Notifications.textText(page.items[5]))
        assertEquals(15, Notifications.cafeId(page.items[4]))
        assertEquals(Kind.Beer, page.items[4].subject?.kind)
        assertEquals(2, Notifications.cafeId(page.items[0]))
        assertNull(Notifications.cafeId(page.items[3]))
    }

    @Test fun badge() {
        assertNull(Notifications.badge(0))
        assertEquals("1", Notifications.badge(1))
        assertEquals("9", Notifications.badge(9))
        assertEquals("9+", Notifications.badge(10))
    }

    @Test fun unreadIdsOfShown() {
        assertEquals(listOf(50, 41, 40), Notifications.unreadIds(Notifications.visible(page.items)))
    }

    @Test fun relativeTimeWithOffsets() {
        val now = Instant.parse("2026-12-01T18:37:00Z")
        assertEquals(UiText.res(R.string.fmt_minutes_ago, 5L), Notifications.agoText("2026-12-01T10:32:00-08:00", now))
        assertEquals(UiText.res(R.string.fmt_hours_ago, 2L), Notifications.agoText("2026-12-01T16:30:00Z", now))
        assertEquals(UiText.res(R.string.notif_days_ago_short, 3L), Notifications.agoText("2026-11-28T10:00:00Z", now))
        assertEquals(UiText.res(R.string.fmt_just_now), Notifications.agoText("2026-12-01T18:36:40Z", now))
        assertEquals(UiText.Raw(""), Notifications.agoText("ayer", now))
    }

    @Test fun meAndUnreadCount() {
        val me = apiJson.decodeFromString(Me.serializer(), """{"id":1,"email":"a@b.c","unread_notifications":4}""")
        assertEquals(4, me.unreadNotifications)
        assertEquals(0, apiJson.decodeFromString(Me.serializer(), """{"id":1,"email":"a@b.c"}""").unreadNotifications)
        assertEquals(1, apiJson.decodeFromString(UnreadCount.serializer(), """{"unread_count":1}""").unreadCount)
        assertFalse(Notifications.POLL_MS != 60_000L)
    }
}
