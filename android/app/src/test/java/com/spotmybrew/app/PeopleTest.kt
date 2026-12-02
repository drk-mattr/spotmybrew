package com.spotmybrew.app

import com.spotmybrew.app.data.Items
import com.spotmybrew.app.data.Page
import com.spotmybrew.app.data.People
import com.spotmybrew.app.data.User
import com.spotmybrew.app.data.apiJson
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Test

class PeopleTest {
    @Test fun decodesListWithRelationshipFlags() {
        val page = apiJson.decodeFromString(
            Page.serializer(User.serializer()),
            """{"items":[{"id":7,"username":"ana","display_name":"Ana","avatar_url":null,"checkins_count":12,"cafes_count":9,
              "followers_count":10,"following_count":4,"following":true,"follows_you":true,"blocked":false,"follow_id":991}],"next_before":991}""",
        )
        val ana = page.items.single()
        assertEquals(true, ana.following)
        assertEquals(true, ana.followsYou)
        assertEquals(false, ana.blocked)
        assertEquals(991, ana.followId)
        assertEquals(991, page.nextBefore)
        // Sin sesión no vienen las banderas.
        val search = apiJson.decodeFromString(Items.serializer(User.serializer()), """{"items":[{"id":8,"username":"beto"}]}""")
        assertNull(search.items.single().followsYou)
        assertNull(search.items.single().following)
    }

    @Test fun optimisticFollowAdjustsCounts() {
        val u = User(id = 1, username = "ana", followersCount = 0, following = false)
        val followed = People.withFollowing(u, true)
        assertEquals(true, followed.following)
        assertEquals(1, followed.followersCount)
        assertEquals(0, People.withFollowing(followed, false).followersCount)
        // Nunca baja de 0 y no cambia si ya estaba igual.
        assertEquals(0, People.withFollowing(u.copy(following = true), false).followersCount)
        assertSame(followed, People.withFollowing(followed, true))
    }

    @Test fun pagesDoNotRepeatPeople() {
        val a = User(id = 1, username = "a"); val b = User(id = 2, username = "b"); val c = User(id = 3, username = "c")
        assertEquals(listOf(c), People.dedupe(listOf(a, b), listOf(b, c, c)))
    }
}
