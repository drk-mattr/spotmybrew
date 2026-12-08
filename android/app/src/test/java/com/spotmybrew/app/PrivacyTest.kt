package com.spotmybrew.app

import com.spotmybrew.app.data.AppNotification
import com.spotmybrew.app.data.BlocksPage
import com.spotmybrew.app.data.FollowButtonState
import com.spotmybrew.app.data.FollowRequestsPage
import com.spotmybrew.app.data.FollowStatus
import com.spotmybrew.app.data.FollowTap
import com.spotmybrew.app.data.Notifications
import com.spotmybrew.app.data.PrivacyRules
import com.spotmybrew.app.data.Push
import com.spotmybrew.app.data.PushTarget
import com.spotmybrew.app.data.TabReselect
import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.User
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.data.privateBody
import com.spotmybrew.app.data.tap
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Contrato v10: cuenta privada, solicitudes, bloqueados y volver arriba. */
class PrivacyTest {
    private fun user(json: String) = apiJson.decodeFromString(User.serializer(), json)

    @Test fun followStatusFromApiAndFallbacks() {
        assertEquals(FollowStatus.Requested, FollowStatus.of(user("""{"id":1,"follow_status":"requested","following":false}""")))
        assertEquals(FollowStatus.Following, FollowStatus.of(user("""{"id":1,"follow_status":"following"}""")))
        // API viejo: solo `following`.
        assertEquals(FollowStatus.Following, FollowStatus.of(user("""{"id":1,"following":true}""")))
        assertEquals(FollowStatus.None, FollowStatus.of(user("""{"id":1}""")))
        assertEquals(FollowStatus.None, FollowStatus.of(user("""{"id":1,"follow_status":"raro"}""")))
    }

    @Test fun followResultUsesStatusFirst() {
        assertEquals(FollowStatus.Requested, FollowStatus.result(user("""{"id":1,"status":"requested","following":false}"""), on = true))
        assertEquals(FollowStatus.Following, FollowStatus.result(user("""{"id":1,"status":"following"}"""), on = true))
        assertEquals(FollowStatus.None, FollowStatus.result(user("""{"id":1,"status":"none","follow_status":"requested"}"""), on = false))
        assertEquals(FollowStatus.Following, FollowStatus.result(user("""{"id":1,"following":true}"""), on = true))
        assertEquals(FollowStatus.Following, FollowStatus.result(null, on = true))
        assertEquals(FollowStatus.None, FollowStatus.result(null, on = false))
    }

    @Test fun optimisticFollowOnPrivateIsRequested() {
        assertEquals(FollowStatus.Requested, FollowStatus.optimistic(user("""{"id":1,"private":true}"""), on = true))
        assertEquals(FollowStatus.Following, FollowStatus.optimistic(user("""{"id":1,"private":false}"""), on = true))
        assertEquals(FollowStatus.None, FollowStatus.optimistic(user("""{"id":1,"private":true}"""), on = false))
    }

    @Test fun buttonStatesAndTaps() {
        assertEquals(FollowButtonState.Follow, FollowButtonState.of(FollowStatus.None, followBack = false))
        assertEquals(FollowButtonState.FollowBack, FollowButtonState.of(FollowStatus.None, followBack = true))
        assertEquals(FollowButtonState.Requested, FollowButtonState.of(FollowStatus.Requested, followBack = true))
        assertEquals(FollowButtonState.Following, FollowButtonState.of(FollowStatus.Following, followBack = false))
        assertTrue(FollowButtonState.Follow.filled)
        assertFalse(FollowButtonState.Requested.filled)
        assertEquals(R.string.privacy_requested, FollowButtonState.Requested.label)
        assertEquals(FollowTap.Follow, FollowButtonState.FollowBack.tap())
        assertEquals(FollowTap.CancelRequest, FollowButtonState.Requested.tap())
        assertEquals(FollowTap.ConfirmUnfollow, FollowButtonState.Following.tap())
    }

    @Test fun lockedProfile() {
        val lockedPrivate = user("""{"id":1,"private":true,"locked":true,"follow_status":"none"}""")
        assertTrue(PrivacyRules.isLocked(lockedPrivate, isMe = false))
        assertFalse(PrivacyRules.isLocked(lockedPrivate, isMe = true))
        assertFalse(PrivacyRules.canOpenFollows(lockedPrivate, isMe = false))
        // El API manda: si dice locked:false (ya la sigues / eres admin) no hay candado.
        assertFalse(PrivacyRules.isLocked(user("""{"id":1,"private":true,"locked":false}"""), isMe = false))
        // En listas (sin locked) se deduce.
        assertTrue(PrivacyRules.isLocked(user("""{"id":1,"private":true,"follow_status":"requested"}"""), isMe = false))
        assertFalse(PrivacyRules.isLocked(user("""{"id":1,"private":true,"follow_status":"following"}"""), isMe = false))
        assertFalse(PrivacyRules.isLocked(user("""{"id":1,"private":false}"""), isMe = false))
        // 403 private_account aunque el perfil no dijera locked.
        assertTrue(PrivacyRules.isLocked(user("""{"id":1}"""), isMe = false, lockedByServer = true))
        assertTrue(PrivacyRules.isPrivateAccountError(403, """{"error":"Esta cuenta es privada","code":"private_account"}"""))
        assertFalse(PrivacyRules.isPrivateAccountError(404, """{"code":"private_account"}"""))
        assertTrue(com.spotmybrew.app.data.ApiException("x", 403, "private_account").isPrivateAccount)
        assertFalse(com.spotmybrew.app.data.ApiException("x", 403, null).isPrivateAccount)
    }

    @Test fun makingPublicConfirmsOnlyWithPending() {
        assertTrue(PrivacyRules.confirmMakingPublic(turningOn = false, pending = 2))
        assertFalse(PrivacyRules.confirmMakingPublic(turningOn = false, pending = 0))
        assertFalse(PrivacyRules.confirmMakingPublic(turningOn = true, pending = 5))
        assertTrue(PrivacyRules.showRequestsEntry(1))
        assertFalse(PrivacyRules.showRequestsEntry(0))
        assertEquals("true", privateBody(true)["private"]?.jsonPrimitive?.content)
    }

    @Test fun decodesRequestsAndBlocks() {
        val r = apiJson.decodeFromString(FollowRequestsPage.serializer(), """{"items":[{"id":12,"user":{"id":7,"username":"ana","follow_status":"none","follows_you":true},"created_at":"2026-12-07T20:00:00Z"}],"next_before":11}""")
        assertEquals(12, r.items[0].id)
        assertEquals(11, r.nextBefore)
        val b = apiJson.decodeFromString(BlocksPage.serializer(), """{"items":[{"user":{"id":7,"username":"ana","blocked":true},"blocked_at":"2026-12-07T20:00:00Z"}],"next_before":null}""")
        assertEquals(true, b.items[0].user.blocked)
        assertNull(b.nextBefore)
    }

    private fun n(kind: String, extra: String = "") = apiJson.decodeFromString(
        AppNotification.serializer(),
        """{"id":1,"kind":"$kind","created_at":"2026-12-01T10:00:00Z","actor":{"id":7,"username":"ana","private":true},"subject":null$extra}""",
    )

    @Test fun newNotificationKinds() {
        val items = listOf(n("follow_request", ""","follow_request_id":5"""), n("follow_accepted"), n("invite_joined"), n("otro_kind"))
        assertEquals(3, Notifications.visible(items).size)
        assertEquals(5, Notifications.pendingRequestId(items[0]))
        assertNull(Notifications.pendingRequestId(n("follow_request")))
        assertNull(Notifications.pendingRequestId(items[1]))
        assertEquals(UiText.res(R.string.notif_follow_request), Notifications.messageText(items[0]))
        assertEquals(UiText.res(R.string.notif_follow_accepted), Notifications.messageText(items[1]))
        assertEquals(UiText.res(R.string.notif_invite_joined), Notifications.messageText(items[2]))
        assertEquals(PushTarget.User("ana"), Push.target(items[0]))
        assertEquals(PushTarget.User("ana"), Push.target(items[2]))
    }

    @Test fun followRequestPushOpensRequests() {
        assertEquals(PushTarget.FollowRequests, Push.target(mapOf("kind" to "follow_request", "target" to """{"type":"user","id":7,"username":"ana"}""")))
        assertEquals(PushTarget.User("ana"), Push.target(mapOf("kind" to "follow_accepted", "target" to """{"type":"user","id":7,"username":"ana"}""")))
        assertEquals(PushTarget.User("beto"), Push.target(mapOf("kind" to "invite_joined", "target" to """{"type":"user","id":8,"username":"beto"}""")))
    }

    @Test fun tabReselectRule() {
        assertEquals(TabReselect.Switch, TabReselect.of("perfil", active = "inicio", pushed = true))
        assertEquals(TabReselect.PopToRoot, TabReselect.of("inicio", active = "inicio", pushed = true))
        assertEquals(TabReselect.ScrollToTop, TabReselect.of("inicio", active = "inicio", pushed = false))
        assertEquals(TabReselect.ScrollToTop, TabReselect.of("mapa", active = "mapa", pushed = false))
        assertTrue(TabReselect.refreshes("inicio"))
        assertTrue(TabReselect.refreshes("perfil"))
        assertFalse(TabReselect.refreshes("explorar"))
        assertFalse(TabReselect.refreshes("mapa"))
    }
}
