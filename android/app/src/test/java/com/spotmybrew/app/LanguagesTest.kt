package com.spotmybrew.app

import com.spotmybrew.app.data.Languages
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class LanguagesTest {
    @Test fun shipsSpanishAndEnglish() {
        assertEquals(listOf("es", "en"), Languages.codes)
        assertEquals("es", Languages.DEFAULT)
        assertEquals("English", Languages.nameOf("en"))
        assertEquals("Español", Languages.nameOf("es"))
    }

    @Test fun normalizesTags() {
        assertEquals("es", Languages.supported("es-MX"))
        assertEquals("en", Languages.supported("en_US"))
        assertEquals("en", Languages.supported("EN"))
        assertNull(Languages.supported("fr-FR"))
        assertNull(Languages.supported(""))
        assertNull(Languages.supported(null))
    }

    @Test fun preferredUsesFirstSupportedSystemLanguage() {
        assertEquals("en", Languages.preferred(listOf("fr-FR", "en-GB", "es-MX")))
        assertEquals("es", Languages.preferred(listOf("de-DE")))
        assertEquals("es", Languages.preferred(emptyList()))
    }

    /** Agregar un idioma = carpeta values-xx + entrada en la lista: que no falte ninguna de las dos. */
    @Test fun everyLanguageHasItsResourceFolder() {
        val res = File("src/main/res")
        Languages.codes.filter { it != Languages.DEFAULT }.forEach { code ->
            assertTrue("falta res/values-$code", File(res, "values-$code").isDirectory)
        }
        val folders = res.listFiles().orEmpty().map { it.name }
            .filter { Regex("values-[a-z]{2}").matches(it) }.map { it.removePrefix("values-") }
        folders.forEach { assertTrue("values-$it no está en Languages.all", it in Languages.codes) }
        assertEquals("unqualifiedResLocale=es", File(res, "resources.properties").readText().trim())
    }
}
