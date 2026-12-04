package com.spotmybrew.app

import com.spotmybrew.app.data.COMMENT_MAX
import com.spotmybrew.app.data.Comment
import com.spotmybrew.app.data.CommentTarget
import com.spotmybrew.app.data.Comments
import com.spotmybrew.app.data.ReportReason
import com.spotmybrew.app.data.reportBody
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class CommentsTest {
    private fun c(id: Int) = Comment(id, "c$id", "2026-12-01T10:00:00Z")

    @Test fun olderPagesGoOnTopWithoutRepeats() {
        val current = listOf(c(5), c(6))
        assertEquals(listOf(3, 4, 5, 6), Comments.prependOlder(current, listOf(c(3), c(4), c(5))).map { it.id })
    }

    @Test fun newCommentGoesLast() {
        assertEquals(listOf(5, 6, 7), Comments.appendNew(listOf(c(5), c(6)), c(7)).map { it.id })
        assertEquals(listOf(5, 6), Comments.appendNew(listOf(c(5), c(6)), c(6)).map { it.id })
    }

    @Test fun writeAndSendRules() {
        assertTrue(Comments.canWrite(signedIn = true, enabled = true))
        assertTrue(Comments.canWrite(signedIn = true, enabled = null))
        assertFalse(Comments.canWrite(signedIn = true, enabled = false))
        assertFalse(Comments.canWrite(signedIn = false, enabled = true))
        assertFalse(Comments.canSend("   "))
        assertTrue(Comments.canSend(" hola "))
        assertFalse(Comments.canSend("x".repeat(COMMENT_MAX + 1)))
    }

    @Test fun reportsAComment() {
        val body = reportBody(CommentTarget(12), ReportReason.Spam, null)
        assertEquals("comment", body["target_type"].toString().trim('"'))
        assertEquals("12", body["target_id"].toString())
    }
}
