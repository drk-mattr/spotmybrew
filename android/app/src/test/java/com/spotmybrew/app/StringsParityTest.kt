package com.spotmybrew.app

import org.junit.Assert.assertEquals
import org.junit.Test
import java.io.File

/** Cada texto en español (res/values) tiene su versión en inglés (res/values-en) y al revés. */
class StringsParityTest {
    private fun keys(folder: String): Set<String> {
        val pattern = Regex("""<(string|plurals) name="([^"]+)"([^>]*)>""")
        return File("src/main/res/$folder").listFiles { f -> f.extension == "xml" }.orEmpty()
            .flatMap { file -> pattern.findAll(file.readText()).filterNot { "translatable=\"false\"" in it.groupValues[3] }.map { it.groupValues[2] } }
            .toSet()
    }

    @Test fun spanishAndEnglishHaveTheSameKeys() {
        val es = keys("values")
        val en = keys("values-en")
        assertEquals("faltan en inglés", emptySet<String>(), es - en)
        assertEquals("faltan en español", emptySet<String>(), en - es)
    }
}
