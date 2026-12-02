package com.spotmybrew.app

import com.spotmybrew.app.data.Photos
import org.junit.Assert.assertEquals
import org.junit.Test

class PhotosTest {
    @Test fun largePhotosShrinkTo2000OnTheLongSide() {
        assertEquals(2000 to 1500, Photos.targetSize(4032, 3024))
        assertEquals(1500 to 2000, Photos.targetSize(3024, 4032))
        assertEquals(2000 to 2000, Photos.targetSize(6000, 6000))
    }

    @Test fun smallPhotosAreNotEnlarged() {
        assertEquals(1200 to 900, Photos.targetSize(1200, 900))
        assertEquals(2000 to 10, Photos.targetSize(2000, 10))
    }

    @Test fun sampleSizeKeepsAtLeastTheTarget() {
        assertEquals(2, Photos.sampleSize(4032, 3024)) // 2016 ≥ 2000
        assertEquals(4, Photos.sampleSize(8064, 6048))
        assertEquals(1, Photos.sampleSize(3000, 2000))
        assertEquals(1, Photos.sampleSize(800, 600))
    }
}
