package com.spotmybrew.app

import com.spotmybrew.app.data.DeepLink
import com.spotmybrew.app.data.Invite
import com.spotmybrew.app.data.InviteRef
import com.spotmybrew.app.data.LinkAction
import com.spotmybrew.app.data.Me
import com.spotmybrew.app.data.RefStore
import com.spotmybrew.app.data.Suggestion
import com.spotmybrew.app.data.SuggestionLogic
import com.spotmybrew.app.data.SuggestionsPage
import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.data.verifyBody
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Contrato v8 §2 y §3: sugerencias, invitaciones y links de spotmybrew.com. */
class DiscoveryTest {
    private fun page(json: String) = apiJson.decodeFromString(SuggestionsPage.serializer(), json)

    @Test fun decodesSuggestionsWithFullAndShortUsers() {
        val p = page(
            """{"items":[
              {"user":{"id":7,"username":"ana","display_name":"Ana","avatar_url":null,"checkins_count":12,"followers_count":3,"following":false,"follows_you":true,"private":true,"follow_status":"none"},
               "reason":"friends_of_friends","mutuals_count":4,"mutuals":[{"id":2,"username":"beto"},{"id":3,"username":"caro"}]},
              {"user":{"id":8,"username":"luis"},"reason":"nearby"},
              {"user":{"id":9,"username":"dani"},"reason":"algo_nuevo","mutuals_count":0,"mutuals":[]}
            ]}""",
        )
        assertEquals(3, p.items.size)
        val ana = p.items[0]
        assertTrue(ana.user.privateAccount)
        assertEquals("none", ana.user.followStatus)
        assertEquals(4, ana.mutualsCount)
        assertEquals(listOf("beto", "caro"), ana.mutuals.map { it.username })
        assertEquals(0, p.items[1].mutuals.size)
        assertFalse(p.items[1].user.privateAccount)
    }

    @Test fun reasonTexts() {
        fun s(reason: String?, count: Int?, vararg names: String) = Suggestion(
            com.spotmybrew.app.data.User(1, "x"), reason, count, names.mapIndexed { i, n -> com.spotmybrew.app.data.CheckinUser(i, n) },
        )
        assertEquals(UiText.res(R.string.suggest_reason_fof_none), SuggestionLogic.reasonText(s("friends_of_friends", 0)))
        assertEquals(UiText.res(R.string.suggest_reason_fof_one, "@ana"), SuggestionLogic.reasonText(s("friends_of_friends", 1, "ana")))
        assertEquals(UiText.res(R.string.suggest_reason_fof_two, "@ana", "@beto"), SuggestionLogic.reasonText(s("friends_of_friends", 2, "ana", "beto")))
        assertEquals(UiText.plural(R.plurals.suggest_reason_fof_more, 3, "@ana", 3), SuggestionLogic.reasonText(s("friends_of_friends", 4, "ana", "beto")))
        // Sin mutuals_count cuenta los nombres que vinieron.
        assertEquals(UiText.res(R.string.suggest_reason_fof_two, "@ana", "@beto"), SuggestionLogic.reasonText(s("friends_of_friends", null, "ana", "beto")))
        assertEquals(UiText.res(R.string.suggest_reason_same_places), SuggestionLogic.reasonText(s("same_places", 0)))
        assertEquals(UiText.res(R.string.suggest_reason_nearby), SuggestionLogic.reasonText(s("nearby", 0)))
        assertEquals(UiText.res(R.string.suggest_reason_popular), SuggestionLogic.reasonText(s("popular", 0)))
        assertEquals(UiText.res(R.string.suggest_reason_popular), SuggestionLogic.reasonText(s("nueva", 0)))
    }

    @Test fun carouselGoesAfterThirdCardOrOnTop() {
        assertEquals(3, SuggestionLogic.carouselIndex(following = 10, items = 20))
        assertEquals(2, SuggestionLogic.carouselIndex(following = 10, items = 2))
        assertEquals(0, SuggestionLogic.carouselIndex(following = 2, items = 20))
        assertEquals(0, SuggestionLogic.carouselIndex(following = 0, items = 0))
        assertEquals(3, SuggestionLogic.carouselIndex(following = null, items = 5))
    }

    @Test fun visibleHidesDismissedMeAndNoUsername() {
        val items = listOf("ana", "rafa", "beto", null).mapIndexed { i, n -> Suggestion(com.spotmybrew.app.data.User(i, n), "popular") }
        assertEquals(listOf("ana"), SuggestionLogic.visible(items, dismissed = setOf("beto"), me = "rafa").map { it.user.username })
    }

    @Test fun inviteUrlAndMeFields() {
        assertEquals("https://spotmybrew.com/i/rafa", Invite.url(null, "rafa"))
        assertEquals("https://spotmybrew.com/i/otro", Invite.url("https://spotmybrew.com/i/otro", "rafa"))
        assertNull(Invite.url(null, null))
        assertNull(Invite.url("", ""))
        val me = apiJson.decodeFromString(Me.serializer(), """{"id":1,"email":"a@b.c","username":"rafa","invite_url":"https://spotmybrew.com/i/rafa","invited_count":3,"private":true,"pending_follow_requests":2}""")
        assertEquals("https://spotmybrew.com/i/rafa", me.inviteUrl)
        assertEquals(3, me.invitedCount)
        assertEquals(true, me.isPrivate)
        assertEquals(2, me.pendingFollowRequests)
        assertEquals(UiText.res(R.string.invite_share_text, "https://spotmybrew.com/i/rafa"), Invite.text("https://spotmybrew.com/i/rafa"))
        assertEquals(UiText.res(R.string.invite_count_none), Invite.countText(0))
        assertEquals(UiText.plural(R.plurals.invite_count, 2, 2), Invite.countText(2))
    }

    private class MemoryStore : RefStore {
        var value: Pair<String, Long>? = null
        override fun get() = value
        override fun put(username: String, at: Long) { value = username to at }
        override fun clear() { value = null }
    }

    @Test fun inviteRefLastsThirtyDaysAndIsCleaned() {
        val store = MemoryStore()
        val ref = InviteRef(store)
        ref.save("  @Ana_1 ", now = 1_000)
        assertEquals("Ana_1", ref.current(now = 1_000 + InviteRef.LIFETIME_MS - 1))
        assertNull(ref.current(now = 1_000 + InviteRef.LIFETIME_MS))
        assertNull(store.value)
        ref.save("no válido!", now = 0)
        assertNull(ref.current(now = 0))
        ref.save("beto", now = 5)
        ref.clear()
        assertNull(ref.current(now = 5))
    }

    @Test fun verifySendsRefOnlyWhenPresent() {
        assertEquals("ana", verifyBody("a@b.c", "123456", "ana")["ref"]?.jsonPrimitive?.content)
        assertNull(verifyBody("a@b.c", "123456", null)["ref"])
        assertNull(verifyBody("a@b.c", "123456", " ")["ref"])
    }

    @Test fun parsesProfileAndInviteLinks() {
        assertEquals(DeepLink.User("ana"), DeepLink.parse("https://spotmybrew.com/u/ana"))
        assertEquals(DeepLink.User("ana.b"), DeepLink.parse("https://www.spotmybrew.com/u/ana.b/"))
        assertEquals(DeepLink.Invite("rafa"), DeepLink.parse("https://spotmybrew.com/i/rafa?utm=x"))
        assertNull(DeepLink.parse("https://otro.com/u/ana"))
        assertNull(DeepLink.parse("https://spotmybrew.com/u/"))
        assertNull(DeepLink.parse("https://spotmybrew.com/u/ana%20b"))
        assertNull(DeepLink.parse("https://spotmybrew.com/x/ana"))
        assertNull(DeepLink.parse("ftp://spotmybrew.com/u/ana"))
        assertNull(DeepLink.parse(null))
        assertNull(DeepLink.parse("no es un link"))
    }

    @Test fun inviteWithoutSessionSavesRefOtherwiseOpens() {
        val invite = DeepLink.Invite("rafa")
        assertEquals(LinkAction.SaveRef("rafa"), LinkAction.of(invite, signedIn = false))
        assertTrue(LinkAction.of(invite, signedIn = true) is LinkAction.Open)
        assertTrue(LinkAction.of(DeepLink.User("ana"), signedIn = false) is LinkAction.Open)
    }

    @Test fun parsesShortLinks() {
        assertEquals(DeepLink.ShortCode("Xk7pQ2a"), DeepLink.parse("https://spotmybrew.com/s/Xk7pQ2a"))
        assertEquals(DeepLink.ShortCode("Xk7pQ2a"), DeepLink.parse("https://www.spotmybrew.com/s/Xk7pQ2a?utm=x"))
        assertNull(DeepLink.parse("https://spotmybrew.com/s/"))
        assertNull(DeepLink.parse("https://spotmybrew.com/s/Xk7pQ2a/extra"))
        assertNull(DeepLink.parse("https://spotmybrew.com/s/no-vale"))
        assertNull(DeepLink.parse("https://otro.com/s/Xk7pQ2a"))
        assertNull(DeepLink.parse("ftp://spotmybrew.com/s/Xk7pQ2a"))
        // Un link corto sin sesión se abre al entrar (como un lugar).
        assertTrue(LinkAction.of(DeepLink.ShortCode("Xk7pQ2a"), signedIn = false) is LinkAction.Open)
    }

    @Test fun shortLinkBodyIsThePathOfThePublicLink() {
        val body = com.spotmybrew.app.data.shortLinkBody("https://spotmybrew.com/cafeterias/praga-cafe?checkin=AbCdEfGhJk")
        assertEquals("/cafeterias/praga-cafe?checkin=AbCdEfGhJk", body["path"]?.jsonPrimitive?.content)
        assertEquals("android", body["channel"]?.jsonPrimitive?.content)
        val parsed = apiJson.decodeFromString(com.spotmybrew.app.data.ShortLink.serializer(), """{"code":"Xk7pQ2a","url":"https://spotmybrew.com/s/Xk7pQ2a","path":"/u/ana"}""")
        assertEquals("/u/ana", parsed.path)
    }
}
