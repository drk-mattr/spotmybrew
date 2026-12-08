package com.spotmybrew.app.data

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

// MARK: - Destacadas (contrato v8 §1)

/** Una destacada: colección de stories del autor, fija en su perfil. */
@Serializable
data class Highlight(
    val id: Int,
    val title: String = "",
    /** Miniatura de la portada (null si está vacía o la portada no tiene imagen). */
    val coverUrl: String? = null,
    val storiesCount: Int = 0,
    val updatedAt: String? = null,
    val coverStoryId: Int? = null,
)

/** `GET /v1/highlights/:id`. */
@Serializable
data class HighlightDetail(val highlight: Highlight, val stories: List<Story> = emptyList())

/** Lo que cambia al editar una destacada (solo se mandan las llaves con valor). */
data class HighlightChange(
    val title: String? = null,
    val coverStoryId: Int? = null,
    val addStoryIds: List<Int> = emptyList(),
    val removeStoryIds: List<Int> = emptyList(),
    /** Orden completo (opcional). */
    val storyIds: List<Int>? = null,
) {
    val isEmpty: Boolean get() = title == null && coverStoryId == null && addStoryIds.isEmpty() && removeStoryIds.isEmpty() && storyIds == null

    fun json(): JsonObject = buildJsonObject {
        title?.let { put("title", HighlightLogic.clean(it)) }
        coverStoryId?.let { put("cover_story_id", it) }
        if (addStoryIds.isNotEmpty()) put("add_story_ids", ids(addStoryIds))
        if (removeStoryIds.isNotEmpty()) put("remove_story_ids", ids(removeStoryIds))
        storyIds?.let { put("story_ids", ids(it)) }
    }
}

private fun ids(list: List<Int>) = JsonArray(list.map { JsonPrimitive(it) })

object HighlightBodies {
    fun create(title: String, storyIds: List<Int>, cover: Int?): JsonObject = buildJsonObject {
        put("title", HighlightLogic.clean(title))
        put("story_ids", ids(storyIds))
        cover?.let { put("cover_story_id", it) }
    }

    fun order(ids: List<Int>): JsonObject = buildJsonObject { put("ids", ids(ids)) }

    /** POST y PATCH regresan la destacada sola o envuelta en `{ highlight }`. */
    fun decode(json: JsonObject): Highlight {
        val inner = json["highlight"] as? JsonObject ?: json
        return apiJson.decodeFromJsonElement(Highlight.serializer(), inner)
    }
}

// MARK: - Lógica pura (probada en HighlightsTest)

object HighlightLogic {
    const val MAX_TITLE = 30
    const val MAX_HIGHLIGHTS = 50
    const val MAX_STORIES = 100

    /** Título sin espacios de más y a lo mucho 30 caracteres. */
    fun clean(title: String): String = title.trim().take(MAX_TITLE)

    fun canSave(title: String): Boolean = clean(title).isNotEmpty()

    /** Tocar una story en la cuadrícula: la agrega al final o la quita (máx. 100). */
    fun toggle(id: Int, selection: List<Int>): List<Int> = when {
        id in selection -> selection - id
        selection.size >= MAX_STORIES -> selection
        else -> selection + id
    }

    /** Portada: la elegida si sigue en la selección; si no, la primera. */
    fun cover(chosen: Int?, selection: List<Int>): Int? = if (chosen != null && chosen in selection) chosen else selection.firstOrNull()

    /** Las stories para elegir: vivas y del archivo, sin repetir, más nuevas primero. */
    fun pickable(live: List<Story>, archive: List<Story>): List<Story> =
        (live + archive).distinctBy { it.id }.sortedByDescending { it.createdInstant }

    /** Lo que cambia al guardar la edición (solo lo distinto). */
    fun change(original: Highlight, stories: List<Story>, title: String, cover: Int?, removed: Set<Int>): HighlightChange {
        val clean = clean(title)
        val remaining = stories.map { it.id }.filter { it !in removed }
        val originalCover = original.coverStoryId ?: stories.firstOrNull()?.id
        val newCover = cover(cover, remaining)
        return HighlightChange(
            title = clean.takeIf { it.isNotEmpty() && it != original.title },
            coverStoryId = newCover?.takeIf { it != originalCover },
            removeStoryIds = stories.map { it.id }.filter { it in removed },
        )
    }

    /** Mover una destacada (ordenar en el perfil). */
    fun move(ids: List<Int>, from: Int, to: Int): List<Int> {
        if (from !in ids.indices || to !in ids.indices || from == to) return ids
        return ids.toMutableList().apply { add(to, removeAt(from)) }
    }
}
