package com.spotmybrew.app.data

import java.util.Locale

/**
 * Idiomas de la app: la ÚNICA lista. Agregar un idioma = agregar res/values-xx/ con sus strings y una
 * entrada aquí (locales_config.xml se genera solo a partir de las carpetas values-xx).
 * `name` va en su propio idioma ("English" se ve igual aunque la app esté en español).
 */
object Languages {
    data class Language(val code: String, val name: String)

    val all: List<Language> = listOf(
        Language("es", "Español"),
        Language("en", "English"),
    )

    /** Idioma fuente (res/values) y el que usamos si el del sistema no está soportado. */
    const val DEFAULT = "es"

    val codes: List<String> get() = all.map { it.code }

    /** "es-MX" / "en_US" / "EN" → "es" / "en"; null si no lo soportamos. */
    fun supported(tag: String?): String? {
        val code = tag?.trim()?.replace('_', '-')?.substringBefore('-')?.lowercase()?.takeIf { it.isNotEmpty() } ?: return null
        return code.takeIf { it in codes }
    }

    /** El primero soportado de las preferencias del sistema (en orden), o [DEFAULT]. */
    fun preferred(systemTags: List<String>): String = systemTags.firstNotNullOfOrNull { supported(it) } ?: DEFAULT

    fun nameOf(code: String): String = all.firstOrNull { it.code == code }?.name ?: code

    fun locale(code: String): Locale = Locale.forLanguageTag(supported(code) ?: DEFAULT)
}
