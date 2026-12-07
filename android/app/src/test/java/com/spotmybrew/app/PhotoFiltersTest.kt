package com.spotmybrew.app

import com.spotmybrew.app.data.PhotoAdjustments
import com.spotmybrew.app.data.PhotoEdit
import com.spotmybrew.app.data.PhotoFilters
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PhotoFiltersTest {
    private val identity = floatArrayOf(1f, 0f, 0f, 0f, 0f, 0f, 1f, 0f, 0f, 0f, 0f, 0f, 1f, 0f, 0f, 0f, 0f, 0f, 1f, 0f)

    private fun px(id: String, r: Double, g: Double, b: Double, adjust: PhotoAdjustments = PhotoAdjustments.ZERO) =
        PhotoFilters.apply(PhotoFilters.normalizedMatrix(PhotoEdit(id, adjust)), doubleArrayOf(r, g, b))

    /** Mismo set, ids y nombres que iOS (contrato v7 §1), en el orden de la tira. */
    @Test fun sameFiltersAsIos() {
        assertEquals(listOf("original", "espresso", "latte", "coldbrew", "lager", "stout", "hazy", "roast"), PhotoFilters.all.map { it.id })
        assertEquals(listOf("Original", "Espresso", "Latte", "Cold Brew", "Lager", "Stout", "Hazy", "Roast"), PhotoFilters.all.map { it.name })
        assertEquals(PhotoFilters.all.size, PhotoFilters.all.map { it.id }.toSet().size)
    }

    @Test fun parametersMatchIos() {
        val espresso = PhotoFilters.named("espresso")
        assertEquals(1.1, espresso.saturation, 0.0)
        assertEquals(1.22, espresso.contrast, 0.0)
        assertEquals(-0.02, espresso.brightness, 0.0)
        assertEquals(0.45, espresso.warmth, 0.0)
        assertEquals(listOf(0.96, 1.0, 1.06), PhotoFilters.named("coldbrew").gains)
        assertEquals(0.16, PhotoFilters.named("hazy").fade, 0.0)
        assertEquals(0.85, PhotoFilters.named("roast").sepia, 0.0)
        assertTrue(PhotoFilters.named("stout").noir)
    }

    @Test fun unknownIdFallsBackToOriginal() {
        assertTrue(PhotoFilters.named("polaroid").isOriginal)
        assertTrue(PhotoFilters.named(null).isOriginal)
    }

    @Test fun originalWithoutAdjustmentsIsIdentity() {
        val edit = PhotoEdit()
        assertTrue(edit.isIdentity)
        assertArrayEquals(identity, PhotoFilters.matrix(edit), 1e-6f)
        assertFalse(PhotoEdit(adjustments = PhotoAdjustments(brightness = 0.1)).isIdentity)
        assertFalse(PhotoEdit("latte").isIdentity)
    }

    @Test fun androidMatrixHasOffsetsIn255AndKeepsAlpha() {
        val m = PhotoFilters.matrix(PhotoEdit("lager"))
        assertEquals(20, m.size)
        // Lager sube el brillo: desplazamiento positivo en 0…255.
        assertTrue(m[4] > 1f)
        assertArrayEquals(floatArrayOf(0f, 0f, 0f, 1f, 0f), m.copyOfRange(15, 20), 0f)
    }

    @Test fun warmthMatchesIosGains() {
        val warm = PhotoFilters.channelGains(1.0)
        assertEquals(1.12, warm[0], 1e-9)
        assertEquals(1.02, warm[1], 1e-9)
        assertEquals(0.84, warm[2], 1e-9)
        assertEquals(listOf(1.0, 1.0, 1.0), PhotoFilters.channelGains(0.0))
        // Se topa en ±1.5.
        assertEquals(PhotoFilters.channelGains(1.5), PhotoFilters.channelGains(9.0))
    }

    @Test fun midGrayStaysPutWithContrast() {
        // Contraste con pivote en gris medio: 0.5 se queda (sin brillo ni calidez).
        val out = PhotoFilters.apply(
            PhotoFilters.normalizedMatrix(PhotoEdit(adjustments = PhotoAdjustments(contrast = 1.0))),
            doubleArrayOf(0.5, 0.5, 0.5),
        )
        out.forEach { assertEquals(0.5, it, 1e-9) }
    }

    @Test fun looksGoTheRightWay() {
        // Cold Brew enfría (más azul que rojo en un gris); Espresso y Lager calientan.
        px("coldbrew", 0.5, 0.5, 0.5).let { assertTrue(it[2] > it[0]) }
        px("espresso", 0.5, 0.5, 0.5).let { assertTrue(it[0] > it[2]) }
        px("lager", 0.5, 0.5, 0.5).let { assertTrue(it[0] > it[2]) }
        // Stout es blanco y negro: los tres canales iguales con cualquier color.
        px("stout", 0.8, 0.3, 0.1).let { assertEquals(it[0], it[1], 1e-9); assertEquals(it[1], it[2], 1e-9) }
        // Hazy levanta los negros y baja los blancos.
        assertTrue(px("hazy", 0.0, 0.0, 0.0)[0] > 0.05)
        assertTrue(px("hazy", 1.0, 1.0, 1.0)[0] < 0.97)
        // Roast es sepia: el blanco queda cálido.
        px("roast", 0.6, 0.6, 0.6).let { assertTrue(it[0] > it[1] && it[1] > it[2]) }
    }

    @Test fun adjustmentsStackOnTopOfFilter() {
        val base = px("latte", 0.4, 0.4, 0.4)
        val brighter = px("latte", 0.4, 0.4, 0.4, PhotoAdjustments(brightness = 1.0))
        assertTrue(brighter[1] > base[1])
        val desaturated = px("original", 0.9, 0.2, 0.2, PhotoAdjustments(saturation = -1.0))
        assertTrue(desaturated[0] - desaturated[1] < 0.9 - 0.2)
    }

    @Test fun sliderLabelAndClamp() {
        assertEquals("+20", PhotoAdjustments.label(0.2))
        assertEquals("-35", PhotoAdjustments.label(-0.35))
        assertEquals("0", PhotoAdjustments.label(0.001))
        assertEquals(1.0, PhotoAdjustments.clamp(3.0), 0.0)
        assertEquals(-1.0, PhotoAdjustments.clamp(-3.0), 0.0)
    }
}
