package com.spotmybrew.app

import com.spotmybrew.app.data.AdminReport
import com.spotmybrew.app.data.AdminSummary
import com.spotmybrew.app.data.AdminUser
import com.spotmybrew.app.data.Claim
import com.spotmybrew.app.data.ClaimRole
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.Me
import com.spotmybrew.app.data.Page
import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.data.avatarBody
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AdminTest {
    private val user = """{"id":7,"username":"ana","display_name":"Ana","avatar_url":null,"checkins_count":3,"cafes_count":2,"following_count":0,"followers_count":0}"""

    @Test fun meAdminIsOptional() {
        assertFalse(apiJson.decodeFromString(Me.serializer(), """{"id":1,"email":"a@b.c"}""").admin)
        val me = apiJson.decodeFromString(Me.serializer(), """{"id":1,"email":"a@b.c","admin":true,"avatar_url":"https://x/a.jpg"}""")
        assertTrue(me.admin)
        assertEquals("https://x/a.jpg", me.avatarUrl)
    }

    @Test fun summary() {
        val s = apiJson.decodeFromString(AdminSummary.serializer(), """{"open_reports":3,"pending_claims":1,"users":50,"cafes":20,"checkins":400,"checkins_today":7}""")
        assertEquals(3, s.openReports)
        assertEquals(7, s.checkinsToday)
        assertEquals(0, apiJson.decodeFromString(AdminSummary.serializer(), "{}").users)
    }

    @Test fun reportsDecodeTargets() {
        val page = apiJson.decodeFromString(
            Page.serializer(AdminReport.serializer()),
            """{"items":[
              {"id":3,"reason":"spam","details":"vende cosas","created_at":"2026-12-01T10:00:00Z","reviewed_at":null,"reporter":$user,"reports_count":2,
               "target_type":"checkin","target":{"id":9,"rating":1,"created_at":"2026-12-01T09:00:00Z",
                 "user":{"id":8,"username":"spammer"},"cafe":{"id":2,"name":"La Mesa","kind":"coffee"}}},
              {"id":2,"reason":"ofensivo","reporter":$user,"target_type":"user","target":{"id":8,"username":"spammer","email":"s@x.com"}},
              {"id":1,"reason":"otro","target_type":"checkin","target":null},
              {"id":0,"reason":"nuevo","target_type":"cafe","target":{"id":1}}
            ],"next_before":0}""",
        )
        val (ck, us, gone, unknown) = page.items
        assertEquals(9, ck.checkin?.id)
        assertNull(ck.user)
        assertEquals("spammer", ck.authorUsername)
        assertEquals(UiText.res(R.string.mod_reason_spam), ck.reasonLabel)
        assertEquals(2, ck.reportsCount)
        assertEquals("s@x.com", us.user?.email)
        assertNull(us.checkin)
        assertEquals("spammer", us.authorUsername)
        assertNull(gone.checkin)
        assertNull(gone.authorUsername)
        assertNull(unknown.checkin)
        assertNull(unknown.user)
        assertEquals(UiText.Raw("nuevo"), unknown.reasonLabel)
        assertNull(apiJson.decodeFromString(AdminReport.serializer(), """{"id":5}""").reasonLabel)
        assertEquals(1, apiJson.decodeFromString(AdminReport.serializer(), """{"id":5}""").reportsCount)
    }

    @Test fun adminUsers() {
        val page = apiJson.decodeFromString(
            Page.serializer(AdminUser.serializer()),
            """{"items":[{"id":1,"username":"ana","email":"a@b.c","admin":true,"banned_at":null,"created_at":"2026-01-01T00:00:00Z"},
                        {"id":2,"email":"x@y.z","banned_at":"2026-12-01T00:00:00Z"}],"next_before":null}""",
        )
        assertTrue(page.items[0].admin)
        assertFalse(page.items[0].banned)
        assertEquals("@ana", page.items[0].handle)
        assertTrue(page.items[1].banned)
        assertEquals("x@y.z", page.items[1].handle)
        assertNull(page.nextBefore)
    }

    @Test fun claims() {
        val claim = apiJson.decodeFromString(
            Claim.serializer(),
            """{"id":4,"status":"pending","role":"gerente","contact_phone":"664 123 4567","message":"Soy el gerente",
               "created_at":"2026-12-01T00:00:00Z","reviewed_at":null,"reject_reason":null,
               "cafe":{"id":2,"name":"Insurgente","kind":"beer","address":"Av. Revolución","city_name":"Tijuana"},
               "user":{"id":7,"username":"ana","email":"a@b.c"}}""",
        )
        assertEquals(UiText.res(R.string.claim_role_manager), claim.roleLabel)
        assertEquals(Kind.Beer, claim.cafe?.kind)
        assertEquals("a@b.c", claim.user?.email)
        assertEquals(ClaimRole.Owner, ClaimRole.of("dueño"))
        assertEquals(UiText.Raw("Otro rol"), apiJson.decodeFromString(Claim.serializer(), """{"id":1,"role":"Otro rol"}""").roleLabel)
    }

    @Test fun avatarBodies() {
        assertEquals(JsonPrimitive("abc"), avatarBody("abc")["avatar"])
        val remove = avatarBody(null)
        assertEquals(JsonNull, remove["avatar"])
        assertEquals(JsonPrimitive(true), remove["remove_avatar"])
    }
}
