package com.spotmybrew.app

import com.spotmybrew.app.data.VideoLimits
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class VideoLimitsTest {
    @Test fun limitsMatchIosAndApi() {
        assertEquals(30_000, VideoLimits.STORY_MAX_MS)
        assertEquals(60_000, VideoLimits.CHAT_MAX_MS)
        assertEquals(50L * 1024 * 1024, VideoLimits.MAX_BYTES)
    }

    @Test fun clipsToMax() {
        assertEquals(12_000L, VideoLimits.clipEndMs(12_000, VideoLimits.STORY_MAX_MS))
        assertEquals(30_000L, VideoLimits.clipEndMs(95_000, VideoLimits.STORY_MAX_MS))
        assertEquals(60_000L, VideoLimits.clipEndMs(null, VideoLimits.CHAT_MAX_MS))
        assertTrue(VideoLimits.needsTrim(30_001, VideoLimits.STORY_MAX_MS))
        assertFalse(VideoLimits.needsTrim(30_000, VideoLimits.STORY_MAX_MS))
    }

    @Test fun durationSentToApi() {
        assertEquals(7_250, VideoLimits.durationMs(7.25, VideoLimits.CHAT_MAX_MS))
        assertEquals(30_000, VideoLimits.durationMs(30.4, VideoLimits.STORY_MAX_MS))
        assertEquals(1, VideoLimits.durationMs(0.0, VideoLimits.STORY_MAX_MS))
        assertEquals(1, VideoLimits.durationMs(Double.NaN, VideoLimits.STORY_MAX_MS))
    }

    @Test fun scalesTo720pWithoutUpscaling() {
        assertEquals(720, VideoLimits.shortSideTarget(1080, 1920))
        assertEquals(720, VideoLimits.shortSideTarget(3840, 2160))
        assertNull(VideoLimits.shortSideTarget(720, 1280))
        assertNull(VideoLimits.shortSideTarget(480, 640))
    }

    @Test fun scaledSizeKeepsOrientationAndEvenSides() {
        assertEquals(720 to 1280, VideoLimits.scaledSize(1080, 1920))
        assertEquals(1280 to 720, VideoLimits.scaledSize(1920, 1080))
        assertEquals(720 to 1280, VideoLimits.scaledSize(2160, 3840))
        assertEquals(720 to 960, VideoLimits.scaledSize(1081, 1441))
        assertNull(VideoLimits.scaledSize(720, 1280))
    }

    @Test fun sizeLimit() {
        assertTrue(VideoLimits.fits(10))
        assertTrue(VideoLimits.fits(VideoLimits.MAX_BYTES))
        assertFalse(VideoLimits.fits(VideoLimits.MAX_BYTES + 1))
        assertFalse(VideoLimits.fits(0))
    }
}
