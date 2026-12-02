package com.spotmybrew.app

import com.spotmybrew.app.data.LockPolicy
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LockPolicyTest {
    private val min = 60_000L

    @Test fun coldStartLocksOnlyWhenEnabledWithSealedToken() {
        assertTrue(LockPolicy.lockedAtColdStart(enabled = true, hasSealedToken = true))
        assertFalse(LockPolicy.lockedAtColdStart(enabled = true, hasSealedToken = false))
        assertFalse(LockPolicy.lockedAtColdStart(enabled = false, hasSealedToken = true))
    }

    @Test fun locksAfterMoreThanFiveMinutesInBackground() {
        val t0 = 1_000_000L
        assertEquals(5 * min, LockPolicy.BACKGROUND_LIMIT_MS)
        assertFalse(LockPolicy.shouldLockOnResume(true, t0, t0 + 30_000))
        assertFalse(LockPolicy.shouldLockOnResume(true, t0, t0 + 5 * min)) // justo 5 min: todavía no
        assertTrue(LockPolicy.shouldLockOnResume(true, t0, t0 + 5 * min + 1))
        assertTrue(LockPolicy.shouldLockOnResume(true, t0, t0 + 60 * min))
    }

    @Test fun neverLocksWhenDisabledOrWithoutBackgroundTime() {
        assertFalse(LockPolicy.shouldLockOnResume(false, 0L, 60 * min))
        assertFalse(LockPolicy.shouldLockOnResume(true, null, 60 * min))
    }

    @Test fun sealKeepsIvAndCipherText() {
        val iv = ByteArray(12) { it.toByte() }
        val text = byteArrayOf(9, 8, 7, 6, 5)
        val sealed = LockPolicy.seal(iv, text)
        assertArrayEquals(iv, LockPolicy.ivOf(sealed))
        assertArrayEquals(text, LockPolicy.cipherTextOf(sealed))
    }
}
