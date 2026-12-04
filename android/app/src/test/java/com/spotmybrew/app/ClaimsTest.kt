package com.spotmybrew.app

import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.CafeLink
import com.spotmybrew.app.data.ClaimRole
import com.spotmybrew.app.data.Claims
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.ClaimStatus
import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.apiJson
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ClaimsTest {
    private fun cafe(extra: String = "") =
        apiJson.decodeFromString(Cafe.serializer(), """{"id":1,"name":"La Mesa","lat":32.5,"lng":-117.0$extra}""")

    @Test fun oldCafeJsonStillDecodes() {
        val c = cafe()
        assertFalse(c.claimed)
        assertFalse(c.canEdit)
        assertNull(c.owner)
        assertNull(c.myClaim)
        assertTrue(Claims.canClaim(c))
        assertNull(Claims.ownerLine(c))
        assertEquals(emptyList<CafeLink>(), Claims.links(c))
    }

    @Test fun claimStates() {
        assertTrue(Claims.pending(cafe(""","my_claim":"pending"""")))
        assertFalse(Claims.canClaim(cafe(""","my_claim":"pending"""")))
        assertTrue(Claims.canClaim(cafe(""","my_claim":"rejected"""")))
        val owned = cafe(""","claimed":true,"owner":{"id":7,"username":"ana"},"can_edit":true,"my_claim":"approved"""")
        assertFalse(Claims.canClaim(owned))
        assertTrue(owned.canEdit)
        assertEquals(UiText.res(R.string.cafe_verified_by, "ana"), Claims.ownerLine(owned))
        assertEquals(UiText.res(R.string.cafe_verified), Claims.ownerLine(cafe(""","claimed":true""")))
        assertEquals(UiText.res(R.string.claim_status_pending), ClaimStatus.label(ClaimStatus.PENDING))
        assertEquals(UiText.Raw("raro"), ClaimStatus.label("raro"))
        assertTrue(Claims.isOwner(owned, 7))
        assertFalse(Claims.isOwner(owned, 8))
        assertFalse(Claims.isOwner(cafe(), 7))
    }

    @Test fun formValidation() {
        assertFalse(Claims.formValid(null, "6641234567"))
        assertFalse(Claims.formValid(ClaimRole.Owner, "123"))
        assertTrue(Claims.formValid(ClaimRole.Owner, "+52 664 123 4567"))
        // El teléfono es opcional en el API.
        assertTrue(Claims.formValid(ClaimRole.Employee, " "))
        assertNull(Claims.claimBody(ClaimRole.Employee, "", "")["contact_phone"])
        val body = Claims.claimBody(ClaimRole.Manager, " 664 123 4567 ", "  ")
        assertEquals(JsonPrimitive("gerente"), body["role"])
        assertEquals(JsonPrimitive("664 123 4567"), body["contact_phone"])
        assertNull(body["message"])
        assertEquals(500, (Claims.claimBody(ClaimRole.Owner, "6641234567", "x".repeat(600))["message"] as JsonPrimitive).content.length)
    }

    @Test fun ownerBadge() {
        val ck = """{"id":1,"rating":5,"created_at":"x","user":{"id":7},"cafe":{"id":1,"name":"La Mesa"}"""
        val plain = apiJson.decodeFromString(Checkin.serializer(), "$ck}")
        assertNull(plain.byOwner)
        assertFalse(Claims.byOwner(plain))
        assertTrue(Claims.byOwner(apiJson.decodeFromString(Checkin.serializer(), "$ck,\"by_owner\":true}")))
        assertTrue(Claims.byOwner(plain, cafe(""","owner":{"id":7}""")))
    }

    @Test fun editBodies() {
        val body = Claims.editBody(" La Mesa ", "", "d".repeat(400), "lamesa.mx", "", "664")
        assertEquals(JsonPrimitive("La Mesa"), body["name"])
        assertEquals(JsonNull, body["address"])
        assertEquals(300, (body["description"] as JsonPrimitive).content.length)
        assertEquals(JsonNull, body["instagram"])
        val admin = Claims.adminEditBody("X", "Calle 1", Kind.Beer)
        assertEquals(JsonPrimitive("beer"), admin["kind"])
    }

    @Test fun contactLinks() {
        val c = cafe(""","description":"Café de especialidad","website":"lamesa.mx/","instagram":"https://www.instagram.com/lamesa/?hl=es","phone":"+52 664 123 4567"""")
        assertEquals(
            listOf(
                CafeLink("lamesa.mx", "https://lamesa.mx/"),
                CafeLink("@lamesa", "https://instagram.com/lamesa"),
                CafeLink("+52 664 123 4567", "tel:+526641234567"),
            ),
            Claims.links(c),
        )
        assertEquals("https://x.com", Claims.websiteUrl("https://x.com"))
        assertEquals(CafeLink("@cafe", "https://instagram.com/cafe"), Claims.instagram("@cafe"))
        assertEquals(CafeLink("@cafe", "https://instagram.com/cafe"), Claims.instagram("cafe"))
        assertNull(Claims.instagram("  "))
        assertNull(Claims.phoneUri("n/a"))
    }
}
