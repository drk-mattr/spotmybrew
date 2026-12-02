package com.spotmybrew.app

import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.LikeResult
import com.spotmybrew.app.data.LikeState
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.data.likesLabel
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class LikesTest {
    private fun checkin(extra: String) = apiJson.decodeFromString(
        Checkin.serializer(),
        """{"id":9,"rating":4.5,"created_at":"2026-12-01T10:00:00Z","user":{"id":1,"username":"ana"},
            "cafe":{"id":2,"name":"La Mesa","kind":"coffee"}$extra}""",
    )

    @Test fun decodesLikesOnCheckins() {
        val signedIn = checkin(""","likes_count":3,"liked":true""")
        assertEquals(3, signedIn.likesCount)
        assertEquals(true, signedIn.liked)
        // Sin sesión no viene `liked`; un API viejo tampoco trae likes_count.
        val anonymous = checkin(""","likes_count":3""")
        assertNull(anonymous.liked)
        assertEquals(LikeState(false, 3), LikeState.of(anonymous))
        assertEquals(LikeState(false, 0), LikeState.of(checkin("")))
    }

    @Test fun decodesLikeResult() {
        val r = apiJson.decodeFromString(LikeResult.serializer(), """{"liked":false,"likes_count":2}""")
        assertEquals(LikeState(false, 2), LikeState.of(r))
    }

    @Test fun optimisticToggle() {
        assertEquals(LikeState(true, 4), LikeState(false, 3).toggled())
        assertEquals(LikeState(false, 2), LikeState(true, 3).toggled())
        assertEquals(LikeState(false, 0), LikeState(true, 0).toggled())
        assertEquals(LikeState(false, 3), LikeState(false, 3).toggled().toggled())
    }

    @Test fun labels() {
        assertEquals("1 like", likesLabel(1))
        assertEquals("5 likes", likesLabel(5))
    }
}
