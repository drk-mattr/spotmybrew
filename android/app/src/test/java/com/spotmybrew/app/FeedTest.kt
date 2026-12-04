package com.spotmybrew.app

import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.Feed
import com.spotmybrew.app.data.FeedPage
import com.spotmybrew.app.data.RepostResult
import com.spotmybrew.app.data.RepostState
import com.spotmybrew.app.data.apiJson
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FeedTest {
    private fun checkin(id: Int, extra: String = "", userId: Int = 1) = apiJson.decodeFromString(
        Checkin.serializer(),
        """{"id":$id,"rating":4.5,"created_at":"2026-12-01T10:00:00Z","user":{"id":$userId,"username":"ana"},
            "cafe":{"id":2,"name":"La Mesa"}$extra}""",
    )

    @Test fun decodesForYouPage() {
        val page = apiJson.decodeFromString(
            FeedPage.serializer(),
            """{"items":[{"id":5,"rating":4,"created_at":"2026-12-01T10:00:00Z","user":{"id":3,"username":"ana"},
                "cafe":{"id":2,"name":"La Mesa"},"feed_id":"r-7-5","feed_reason":"repost",
                "reposted_by":{"id":7,"username":"beto"},"comments_count":2,"comments_enabled":true,
                "reposts_count":4,"reposted":true}],"next_cursor":"abc==","area_name":"Tijuana"}""",
        )
        val c = page.items.single()
        assertEquals("repost", c.feedReason)
        assertEquals("beto", c.repostedBy?.username)
        assertEquals("r-7-5", c.rowKey)
        assertEquals(2, c.commentsCount)
        assertTrue(c.commentsEnabled)
        assertEquals(4, c.repostsCount)
        assertEquals(true, c.reposted)
        assertEquals(Feed.Next.Cursor("abc=="), Feed.next(page))
    }

    @Test fun oldCheckinsGetDefaults() {
        val c = checkin(1)
        assertEquals(0, c.commentsCount)
        assertFalse(c.commentsEnabled)
        assertEquals(0, c.repostsCount)
        assertNull(c.reposted)
        assertNull(c.repostedBy)
        assertEquals("c1", c.rowKey)
    }

    @Test fun nextPagePrefersCursorThenBefore() {
        assertEquals(Feed.Next.Cursor("x"), Feed.next(FeedPage(emptyList(), nextBefore = 9, nextCursor = "x")))
        assertEquals(Feed.Next.Before(9), Feed.next(FeedPage(emptyList(), nextBefore = 9, nextCursor = "")))
        assertNull(Feed.next(FeedPage(emptyList())))
    }

    @Test fun appendSkipsDuplicates() {
        val first = listOf(checkin(1), checkin(2))
        val merged = Feed.append(first, listOf(checkin(2), checkin(3), checkin(3)))
        assertEquals(listOf(1, 2, 3), merged.map { it.id })
        // Un repost del mismo check-in es otro renglón.
        val repost = checkin(1, ""","reposted_by":{"id":8,"username":"x"}""")
        assertEquals(4, Feed.append(merged, listOf(repost)).size)
    }

    @Test fun commentsButtonAndRepostRules() {
        assertFalse(Feed.showsComments(checkin(1)))
        assertTrue(Feed.showsComments(checkin(1, ""","comments_enabled":true""")))
        // Apagados pero con comentarios viejos: se pueden leer.
        assertTrue(Feed.showsComments(checkin(1, ""","comments_count":3""")))
        assertFalse(Feed.canRepost(checkin(1, userId = 4), myUserId = 4))
        assertTrue(Feed.canRepost(checkin(1, userId = 4), myUserId = 5))
        assertFalse(Feed.canRepost(checkin(1), myUserId = null))
    }

    @Test fun repostStateToggles() {
        val s = RepostState.of(checkin(1, ""","reposts_count":2,"reposted":false"""))
        assertEquals(RepostState(true, 3), s.toggled())
        assertEquals(RepostState(false, 0), RepostState(true, 0).toggled())
        assertEquals(RepostState(true, 7), RepostState.of(RepostResult(true, 7)))
    }
}
