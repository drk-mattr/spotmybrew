package com.spotmybrew.app

import com.spotmybrew.app.data.AppNotification
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.CheckinDetail
import com.spotmybrew.app.data.CheckinLoad
import com.spotmybrew.app.data.Push
import com.spotmybrew.app.data.PushTarget
import com.spotmybrew.app.data.apiJson
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class CheckinDetailTest {
    private val checkinJson = """{"id":40,"rating":4.5,"created_at":"2026-12-01T10:00:00Z",
        "user":{"id":2,"username":"ana"},"cafe":{"id":3,"name":"Café X"},
        "comments_count":2,"comments_enabled":true,"reposts_count":1}"""

    @Test fun decodesSameCheckinJsonAsFeeds() {
        val c = apiJson.decodeFromString(Checkin.serializer(), checkinJson)
        assertEquals(40, c.id)
        assertEquals(3, c.cafe.id)
        assertTrue(c.commentsEnabled)
        assertEquals(2, c.commentsCount)
    }

    @Test fun outcomeByResponse() {
        val c = apiJson.decodeFromString(Checkin.serializer(), checkinJson)
        assertEquals(CheckinLoad.Ready(c), CheckinDetail.outcome(c, null, null))
        assertEquals(CheckinLoad.Gone, CheckinDetail.outcome(null, 404, "No encontrado"))
        assertEquals(CheckinLoad.Gone, CheckinDetail.outcome(null, 410, null))
        assertEquals(CheckinLoad.Failed("Algo salió mal (500)"), CheckinDetail.outcome(null, 500, "Algo salió mal (500)"))
        assertEquals(CheckinLoad.Failed("Sin conexión"), CheckinDetail.outcome(null, null, "Sin conexión"))
    }

    @Test fun goneOnlyFor404And410() {
        assertTrue(CheckinDetail.isGone(404))
        assertTrue(CheckinDetail.isGone(410))
        assertFalse(CheckinDetail.isGone(403))
        assertFalse(CheckinDetail.isGone(500))
        assertFalse(CheckinDetail.isGone(null))
    }

    @Test fun routeMatchesNavPattern() {
        assertEquals("checkin/40?comments=true&cafeId=3", CheckinDetail.route(40, comments = true, cafeId = 3))
        assertEquals("checkin/7?comments=false&cafeId=-1", CheckinDetail.route(7))
        assertTrue(CheckinDetail.ROUTE.startsWith("checkin/{id}"))
        assertTrue(CheckinDetail.ROUTE.contains("comments={comments}") && CheckinDetail.ROUTE.contains("cafeId={cafeId}"))
    }

    private fun notification(kind: String) = apiJson.decodeFromString(
        AppNotification.serializer(),
        """{"id":1,"kind":"$kind","created_at":"x","actor":{"id":2,"username":"ana"},
            "subject":{"type":"checkin","id":40,"cafe":{"id":3,"name":"Café X"}}}""",
    )

    @Test fun inAppCheckinNotificationsOpenTheCheckin() {
        listOf("like", "repost", "friend_post").forEach { kind ->
            assertEquals(kind, PushTarget.Checkin(40, openComments = false, cafeId = 3), Push.target(notification(kind)))
        }
        assertEquals(PushTarget.Checkin(40, openComments = true, cafeId = 3), Push.target(notification("comment")))
    }

    @Test fun pushTapsOpenTheCheckin() {
        listOf("like", "repost", "friend_post").forEach { kind ->
            val target = Push.target(mapOf("kind" to kind, "target" to """{"type":"checkin","id":40}"""))
            assertEquals(kind, PushTarget.Checkin(40), target)
        }
        val comment = Push.target(mapOf("kind" to "comment", "target" to """{"type":"checkin","id":40,"comment_id":9}""", "target_comment_id" to "9"))
        assertEquals(PushTarget.Checkin(40, openComments = true), comment)
    }
}
