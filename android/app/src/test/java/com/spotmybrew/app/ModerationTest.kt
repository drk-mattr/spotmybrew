package com.spotmybrew.app

import com.spotmybrew.app.data.DELETE_CONFIRM_WORD
import com.spotmybrew.app.data.ReportReason
import com.spotmybrew.app.data.ReportTarget
import com.spotmybrew.app.data.User
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.data.deleteConfirmed
import com.spotmybrew.app.data.reportBody
import com.spotmybrew.app.ui.screens.LegalLinks
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ModerationTest {
    private fun user(json: String) = apiJson.decodeFromString(User.serializer(), json)

    @Test fun decodesBlocked() {
        assertEquals(true, user("""{"id":7,"username":"ana","following":false,"blocked":true}""").blocked)
        assertEquals(false, user("""{"id":7,"username":"ana","following":true,"blocked":false}""").blocked)
    }

    @Test fun blockedIsNullWhenAbsentOrNull() {
        assertNull(user("""{"id":7,"username":"ana"}""").blocked)
        assertNull(user("""{"id":7,"username":"ana","blocked":null}""").blocked)
    }

    @Test fun reportReasonsMapToApi() {
        assertEquals(listOf("spam", "ofensivo", "inapropiado", "otro"), ReportReason.entries.map { it.api })
        assertEquals(
            listOf(R.string.mod_reason_spam, R.string.mod_reason_offensive, R.string.mod_reason_inappropriate, R.string.mod_reason_other),
            ReportReason.entries.map { it.labelRes },
        )
        assertEquals(ReportReason.Offensive, ReportReason.of("ofensivo"))
        assertNull(ReportReason.of("raro"))
    }

    @Test fun reportBodyForCheckin() {
        val body = reportBody(ReportTarget.CheckinTarget(42), ReportReason.Spam, "  publicidad  ")
        assertEquals("checkin", body["target_type"]!!.jsonPrimitive.content)
        assertEquals(42, body["target_id"]!!.jsonPrimitive.int)
        assertEquals("spam", body["reason"]!!.jsonPrimitive.content)
        assertEquals("publicidad", body["details"]!!.jsonPrimitive.content)
    }

    @Test fun reportBodyForUserOmitsBlankDetailsAndCapsLength() {
        val blank = reportBody(ReportTarget.UserTarget(3), ReportReason.Other, "   ")
        assertEquals("user", blank["target_type"]!!.jsonPrimitive.content)
        assertFalse(blank.containsKey("details"))
        assertFalse(reportBody(ReportTarget.UserTarget(3), ReportReason.Other, null).containsKey("details"))
        val long = reportBody(ReportTarget.UserTarget(3), ReportReason.Other, "x".repeat(600))
        assertEquals(500, long["details"]!!.jsonPrimitive.content.length)
    }

    @Test fun deleteNeedsExactWord() {
        assertEquals("ELIMINAR", DELETE_CONFIRM_WORD)
        assertTrue(deleteConfirmed("ELIMINAR"))
        assertTrue(deleteConfirmed(" ELIMINAR "))
        assertFalse(deleteConfirmed("eliminar"))
        assertFalse(deleteConfirmed("ELIMINA"))
        assertFalse(deleteConfirmed(""))
        assertTrue(deleteConfirmed(" DELETE ", word = "DELETE"))
        assertFalse(deleteConfirmed("ELIMINAR", word = "DELETE"))
    }

    @Test fun legalLinksPointToTheWeb() {
        assertEquals(
            listOf("https://spotmybrew.com/privacidad", "https://spotmybrew.com/terminos", "https://spotmybrew.com/soporte"),
            LegalLinks.map { it.second },
        )
    }
}
