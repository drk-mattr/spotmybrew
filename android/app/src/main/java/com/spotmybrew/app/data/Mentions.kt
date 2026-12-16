package com.spotmybrew.app.data

import kotlinx.serialization.Serializable

/**
 * Contrato v11: una @mención dentro de un texto (comentario, nota de la calificación o mensaje).
 * `handle` es como se escribió (sin @, minúsculas). Persona → `username` actual; lugar → `id` para abrirlo.
 */
@Serializable
data class Mention(
    val handle: String,
    val type: String,
    val username: String? = null,
    val displayName: String? = null,
    val id: Int? = null,
    val slug: String? = null,
    val name: String? = null,
)

/** GET /v1/mentions/suggestions?q=: persona o lugar para el autocompletado. */
@Serializable
data class MentionSuggestion(
    val type: String,
    val handle: String,
    val username: String? = null,
    val displayName: String? = null,
    val avatarUrl: String? = null,
    val slug: String? = null,
    val name: String? = null,
    val kind: Kind = Kind.Coffee,
    val cityName: String? = null,
) {
    val key: String get() = "$type-$handle"
    val subtitle: String get() = if (type == "cafe") listOfNotNull(name, cityName).joinToString(" · ") else displayName.orEmpty()
}

object Mentions {
    // Igual que el API: no cuenta pegado a letras (correos) y no termina en guion.
    private val PATTERN = Regex("(?<![\\p{L}\\p{N}_@.\\-])@([a-z0-9](?:[a-z0-9_\\-]*[a-z0-9_])?)", RegexOption.IGNORE_CASE)
    // "@caf" al final de lo que se está escribiendo.
    private val TRAILING = Regex("(?:^|[^\\p{L}\\p{N}_@.\\-])@([\\p{L}\\p{N}_\\-]{1,40})$")

    /** Un pedazo del texto: suelto (`mention == null`) o una mención resuelta. */
    data class Part(val text: String, val mention: Mention? = null)

    /** Parte el texto en pedazos; las "@algo" que no están en `mentions` quedan como texto. */
    fun parts(text: String, mentions: List<Mention>?): List<Part> {
        if (mentions.isNullOrEmpty()) return listOf(Part(text))
        val byHandle = mentions.associateBy { it.handle.lowercase() }
        val parts = mutableListOf<Part>()
        var last = 0
        PATTERN.findAll(text).forEach { match ->
            val mention = byHandle[match.groupValues[1].lowercase()] ?: return@forEach
            if (match.range.first > last) parts += Part(text.substring(last, match.range.first))
            parts += Part(match.value, mention)
            last = match.range.last + 1
        }
        if (last < text.length) parts += Part(text.substring(last))
        return parts
    }

    /** "Vamos a @caf" → "caf". null si no se está escribiendo una mención al final. */
    fun trailingQuery(text: String): String? = TRAILING.find(text)?.groupValues?.get(1)

    /** Cambia el "@caf" del final por "@cafe-imelda ". */
    fun complete(text: String, handle: String): String {
        val query = trailingQuery(text) ?: return text
        return text.dropLast(query.length + 1) + "@$handle "
    }
}
