package com.spotmybrew.app

import com.spotmybrew.app.data.Me
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SessionRouteTest {
    @Test fun coldStartWithBiometricShowsLockFirst() {
        assertEquals(SessionRoute.Lock, SessionRoute.of(signedIn = true, locked = true, hasProfile = false, needsUsername = false))
        assertEquals(SessionRoute.Lock, SessionRoute.of(signedIn = true, locked = true, hasProfile = true, needsUsername = false))
    }

    /** El bug: después de la huella se entraba a la app sin usuario; ahora se espera a /v1/me. */
    @Test fun unlockWithoutProfileWaitsForMe() {
        assertEquals(SessionRoute.Loading, SessionRoute.of(signedIn = true, locked = false, hasProfile = false, needsUsername = false))
    }

    @Test fun unlockWithProfileGoesStraightIn() {
        assertEquals(SessionRoute.Main, SessionRoute.of(signedIn = true, locked = false, hasProfile = true, needsUsername = false))
        assertEquals(SessionRoute.Username, SessionRoute.of(signedIn = true, locked = false, hasProfile = true, needsUsername = true))
    }

    @Test fun signedOutAlwaysLogin() {
        assertEquals(SessionRoute.Login, SessionRoute.of(signedIn = false, locked = true, hasProfile = true, needsUsername = true))
    }

    @Test fun meCacheRoundTripsEverythingTheAppShows() {
        val me = Me(
            id = 7, email = "a@b.mx", username = "greg", displayName = "Greg", needsUsername = false,
            unreadNotifications = 3, avatarUrl = "https://x/y.jpg", admin = true,
        )
        assertEquals(me, MeCache.decode(MeCache.encode(me)))
    }

    @Test fun meCacheIgnoresMissingOrBrokenJson() {
        assertNull(MeCache.decode(null))
        assertNull(MeCache.decode("{nope"))
    }
}
