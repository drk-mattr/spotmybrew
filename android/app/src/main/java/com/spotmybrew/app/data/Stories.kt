package com.spotmybrew.app.data

import com.spotmybrew.app.R
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

// MARK: - Stories (contrato v7 §3 y Notas del API: Archivo, sin purga)

/** Lugar etiquetado en una story. */
@Serializable
data class StoryCafe(val id: Int, val name: String, val kind: Kind = Kind.Coffee)

/** Una story (foto o video corto). Dura 24 h en el rail; después queda en el Archivo de su autor. */
@Serializable
data class Story(
    val id: Int,
    val user: CheckinUser,
    /** "photo" | "video" (desconocido = foto). */
    val mediaType: String = TYPE_PHOTO,
    val mediaUrl: String? = null,
    val posterUrl: String? = null,
    val durationMs: Int? = null,
    val caption: String? = null,
    @Serializable(with = LenientStoryCafe::class) val cafe: StoryCafe? = null,
    val drink: String? = null,
    val createdAt: String? = null,
    val expiresAt: String? = null,
    /** Si yo ya la vi. */
    val viewed: Boolean = false,
    /** Solo para el autor. */
    val viewsCount: Int? = null,
    /** Ya pasaron sus 24 h (solo la ve el autor, en el Archivo o en una destacada). */
    val expired: Boolean? = null,
    /** v8, solo para el autor: en qué destacadas está. */
    val highlightIds: List<Int>? = null,
) {
    val isVideo: Boolean get() = mediaType == TYPE_VIDEO

    /** La imagen para cuadrículas y portadas (el póster si es video). */
    val thumbUrl: String? get() = if (isVideo) posterUrl else mediaUrl

    val createdInstant: Instant get() = ChatDates.parse(createdAt) ?: Instant.EPOCH
    val expiresInstant: Instant get() = ChatDates.parse(expiresAt) ?: createdInstant.plusSeconds(StoryLogic.LIFETIME_SECONDS)

    fun isExpired(now: Instant = Instant.now()): Boolean = expired == true || !expiresInstant.isAfter(now)

    companion object {
        const val TYPE_PHOTO = "photo"
        const val TYPE_VIDEO = "video"
    }
}

object LenientStoryCafe : Lenient<StoryCafe>(StoryCafe.serializer())

/** Un círculo del rail: una persona y sus stories vivas (de la más vieja a la más nueva). */
@Serializable
data class StoryGroup(
    val user: CheckinUser,
    val stories: List<Story> = emptyList(),
    /** Si falta se calcula con [StoryLogic.live]. */
    val hasUnseen: Boolean = false,
) {
    val id: Int get() = user.id
}

@Serializable
data class StoryRail(val items: List<StoryGroup> = emptyList())

/** `GET /v1/me/stories/archive`: tus stories que ya pasaron sus 24 h (más nuevas primero). */
@Serializable
data class StoryArchivePage(val items: List<Story> = emptyList(), val nextBefore: Int? = null)

@Serializable
data class StoryViewer(val user: CheckinUser, val viewedAt: String? = null) {
    val viewedInstant: Instant? get() = ChatDates.parse(viewedAt)
}

@Serializable
data class StoryViewersPage(val items: List<StoryViewer> = emptyList(), val nextBefore: Int? = null, val viewsCount: Int? = null)

/** Lo que se manda en POST /v1/stories (con los signed_id ya subidos). */
data class StoryUpload(
    val media: String,
    val mediaType: String,
    val poster: String? = null,
    val durationMs: Int? = null,
    val caption: String? = null,
    val cafeId: Int? = null,
    val drink: String? = null,
)

object StoryBodies {
    const val CAPTION_MAX = 200
    const val DRINK_MAX = 60
    const val REPLY_MAX = 2000

    /** POST /v1/stories: el video lleva `duration_ms` (1…30 000); texto y bebida recortados y solo si traen algo. */
    fun create(draft: StoryUpload): JsonObject = buildJsonObject {
        put("media", draft.media)
        put("media_type", draft.mediaType)
        draft.poster?.let { put("poster", it) }
        if (draft.mediaType == Story.TYPE_VIDEO) put("duration_ms", (draft.durationMs ?: 1).coerceIn(1, VideoLimits.STORY_MAX_MS))
        draft.caption?.trim()?.takeIf { it.isNotEmpty() }?.let { put("caption", it.take(CAPTION_MAX)) }
        draft.cafeId?.let { put("cafe_id", it) }
        draft.drink?.trim()?.takeIf { it.isNotEmpty() }?.let { put("drink", it.take(DRINK_MAX)) }
    }

    /** POST /v1/stories/:id/reply (manda un DM `story_reply` al autor). */
    fun reply(body: String): JsonObject = buildJsonObject { put("body", body.trim().take(REPLY_MAX)) }
}

/** Lo que abre el visor: los grupos del rail y desde dónde empezar. */
data class StorySession(
    val groups: List<StoryGroup>,
    val start: StoryLogic.Position,
    /** Abierto desde el Archivo (stories pasadas tuyas). */
    val archive: Boolean = false,
    /** v8: abierto desde una destacada (no cuenta como vista ni se contesta). */
    val highlight: Highlight? = null,
)

// MARK: - Lógica pura (probada en StoriesTest)

object StoryLogic {
    /** 24 h. */
    const val LIFETIME_SECONDS = 24L * 3600
    /** Cuánto dura una foto en pantalla. */
    const val PHOTO_SECONDS = 5.0

    /** Segundos en pantalla: el video lo que dura (máx. 30 s), la foto 5 s. */
    fun seconds(story: Story): Double {
        val ms = story.durationMs
        if (!story.isVideo || ms == null || ms <= 0) return PHOTO_SECONDS
        return minOf(ms, VideoLimits.STORY_MAX_MS) / 1000.0
    }

    /** Quita lo que ya expiró (y los grupos vacíos) y recalcula "sin ver". El tuyo (`me`) va primero. */
    fun live(groups: List<StoryGroup>, now: Instant = Instant.now(), me: Int? = null): List<StoryGroup> {
        val result = groups.mapNotNull { g ->
            val alive = g.stories.filter { !it.isExpired(now) }
            if (alive.isEmpty()) null
            else g.copy(stories = alive, hasUnseen = g.user.id != me && alive.any { !it.viewed })
        }.toMutableList()
        val mine = result.indexOfFirst { it.user.id == me }
        if (me != null && mine > 0) result.add(0, result.removeAt(mine))
        return result
    }

    /** Dónde empezar a ver a alguien: la primera que no he visto (si ya vi todas, la primera). */
    fun startIndex(group: StoryGroup): Int = group.stories.indexOfFirst { !it.viewed }.takeIf { it >= 0 } ?: 0

    /** Relleno de cada barra: las anteriores llenas, la actual en `fraction`, las siguientes vacías. */
    fun bars(count: Int, current: Int, fraction: Double): List<Double> =
        (0 until maxOf(0, count)).map { i -> if (i < current) 1.0 else if (i > current) 0.0 else fraction.coerceIn(0.0, 1.0) }

    /** "quedan 5 h" / "quedan 12 min" / "Archivada". */
    fun remaining(story: Story, now: Instant = Instant.now()): UiText {
        if (story.isExpired(now)) return UiText.res(R.string.story_archived)
        val s = maxOf(0L, story.expiresInstant.epochSecond - now.epochSecond)
        if (s >= 3600) return UiText.res(R.string.story_left_hours, (s / 3600).toInt())
        return UiText.res(R.string.story_left_minutes, maxOf(1L, s / 60).toInt())
    }

    /** Posición en el visor: grupo y story. */
    data class Position(val group: Int, val story: Int)

    /** Qué sigue al tocar a la derecha o al terminar: la siguiente story, el siguiente grupo o cerrar (null). */
    fun next(p: Position, groups: List<StoryGroup>): Position? {
        if (p.group !in groups.indices) return null
        if (p.story + 1 < groups[p.group].stories.size) return Position(p.group, p.story + 1)
        val g = p.group + 1
        if (g !in groups.indices) return null
        return Position(g, startIndex(groups[g]))
    }

    /** Al tocar a la izquierda: la anterior, la última del grupo anterior o la misma (reinicia). */
    fun previous(p: Position, groups: List<StoryGroup>): Position {
        if (p.story > 0) return Position(p.group, p.story - 1)
        val g = p.group - 1
        if (g !in groups.indices) return p
        return Position(g, maxOf(0, groups[g].stories.size - 1))
    }

    /** Deslizar a los lados: la siguiente persona (null = cerrar) o la anterior (la misma si es la primera). */
    fun skipGroup(p: Position, groups: List<StoryGroup>, forward: Boolean): Position? {
        val g = if (forward) p.group + 1 else p.group - 1
        if (g !in groups.indices) return if (forward) null else p
        return Position(g, startIndex(groups[g]))
    }

    /** Marca como vista una story en los grupos (y recalcula "sin ver"). */
    fun markViewed(id: Int, groups: List<StoryGroup>, me: Int?): List<StoryGroup> = groups.map { g ->
        val stories = g.stories.map { if (it.id == id) it.copy(viewed = true) else it }
        g.copy(stories = stories, hasUnseen = g.user.id != me && stories.any { !it.viewed })
    }

    /** Lo que se ve en el visor después de quitar una story (borrada o sacada de la destacada); null = cerrar. */
    fun removing(id: Int, groups: List<StoryGroup>, at: Position): Pair<List<StoryGroup>, Position>? {
        if (at.group !in groups.indices) return null
        val left = groups[at.group].stories.filter { it.id != id }
        if (left.isEmpty()) {
            val rest = groups.filterIndexed { i, _ -> i != at.group }
            if (at.group !in rest.indices) return null
            return rest to Position(at.group, startIndex(rest[at.group]))
        }
        val next = groups.mapIndexed { i, g -> if (i == at.group) g.copy(stories = left) else g }
        return next to Position(at.group, minOf(at.story, left.size - 1))
    }

    /** El archivo agrupado por día (más nuevo primero) para la cuadrícula. */
    fun archiveDays(stories: List<Story>, zone: ZoneId = ZoneId.systemDefault()): List<Pair<LocalDate, List<Story>>> {
        val result = mutableListOf<Pair<LocalDate, MutableList<Story>>>()
        for (s in stories.sortedByDescending { it.createdInstant }) {
            val day = s.createdInstant.atZone(zone).toLocalDate()
            if (result.lastOrNull()?.first == day) result.last().second += s else result += day to mutableListOf(s)
        }
        return result
    }

    /** Zona del toque en el visor: el tercio izquierdo regresa, el resto avanza. */
    fun tapGoesBack(x: Float, width: Float): Boolean = width > 0 && x < width / 3
}
