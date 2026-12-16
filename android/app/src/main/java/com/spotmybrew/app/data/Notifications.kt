package com.spotmybrew.app.data

import androidx.compose.runtime.Composable
import com.spotmybrew.app.R
import java.time.Duration
import java.time.Instant

/**
 * Reglas de los avisos: qué kinds sabemos pintar, el texto de cada uno y el badge de la campana.
 * Los textos salen como [UiText] (`*Text`, probados en JVM); `message`/`text`/`ago` los resuelven en Compose.
 * Para un kind nuevo: constante, entrada en KNOWN (y en `visible` si pide algo más) y su rama en [messageText].
 */
object Notifications {
    const val FOLLOW = "follow"
    const val LIKE = "like"
    /** Contrato v5: tu solicitud para un lugar fue aprobada o rechazada (sin actor). */
    const val CLAIM = "claim"
    /** Contrato v6: comentaron / repostearon tu calificación; un amigo (follow mutuo) publicó. */
    const val COMMENT = "comment"
    const val REPOST = "repost"
    const val FRIEND_POST = "friend_post"
    /** Contrato v8: alguien se unió con tu invitación. */
    const val INVITE_JOINED = "invite_joined"
    /** Contrato v10: alguien pidió seguir tu cuenta privada / aceptó tu solicitud. */
    const val FOLLOW_REQUEST = "follow_request"
    const val FOLLOW_ACCEPTED = "follow_accepted"
    /** Contrato v11: te mencionaron (o a un lugar tuyo) en un comentario o en la nota de una calificación. */
    const val MENTION = "mention"
    private val KNOWN = setOf(FOLLOW, LIKE, CLAIM, COMMENT, REPOST, FRIEND_POST, INVITE_JOINED, FOLLOW_REQUEST, FOLLOW_ACCEPTED, MENTION)

    /** Kinds de personas: tocar la fila abre su perfil. */
    val ABOUT_PERSON = setOf(FOLLOW, INVITE_JOINED, FOLLOW_REQUEST, FOLLOW_ACCEPTED)

    /** En `follow_request`: Aceptar / Rechazar mientras haya `follow_request_id`; si no, "Seguir también". */
    fun pendingRequestId(n: AppNotification): Int? = if (n.kind == FOLLOW_REQUEST) n.followRequestId else null

    /** Kinds que apuntan a una calificación (necesitan el lugar para pintarse). */
    private val ABOUT_CHECKIN = setOf(LIKE, COMMENT, REPOST, FRIEND_POST, MENTION)

    /** Largo máximo del extracto del comentario en el aviso. */
    const val EXCERPT_MAX = 60

    /** Kinds sin actor: el texto va solo, sin "@usuario" adelante. */
    private val WITHOUT_ACTOR = setOf(CLAIM)

    /** Cada cuánto preguntamos unread_count mientras la app está al frente. */
    const val POLL_MS = 60_000L

    /** Solo los kinds conocidos y con actor (una app vieja no debe romperse con kinds nuevos). */
    fun visible(items: List<AppNotification>): List<AppNotification> = items.filter {
        when (it.kind) {
            CLAIM -> it.subject?.id != null && !it.subject.name.isNullOrBlank() &&
                (it.subject.status == "approved" || it.subject.status == "rejected")
            in KNOWN -> it.actor?.username != null && (it.kind !in ABOUT_CHECKIN || it.subject?.cafe != null)
            else -> false
        }
    }

    /** Lugar del aviso (like → el del check-in; claim → el reclamado). */
    fun cafeId(n: AppNotification): Int? = when (n.kind) {
        CLAIM -> n.subject?.id
        in ABOUT_CHECKIN -> n.subject?.cafe?.id
        else -> null
    }

    /** "texto…" recortado a [EXCERPT_MAX] (sin saltos de línea). */
    fun excerpt(body: String?): String? {
        val flat = body?.replace(Regex("\\s+"), " ")?.trim()?.takeIf { it.isNotEmpty() } ?: return null
        return if (flat.length <= EXCERPT_MAX) flat else flat.take(EXCERPT_MAX - 1).trimEnd() + "…"
    }

    /**
     * Lo que va después del @usuario en la fila, con el espacio inicial (" te empezó a seguir").
     * En los kinds sin actor es la frase completa.
     */
    fun messageText(n: AppNotification): UiText = when (n.kind) {
        FOLLOW -> UiText.res(R.string.notif_follow)
        INVITE_JOINED -> UiText.res(R.string.notif_invite_joined)
        FOLLOW_REQUEST -> UiText.res(R.string.notif_follow_request)
        FOLLOW_ACCEPTED -> UiText.res(R.string.notif_follow_accepted)
        LIKE -> {
            val cafe = n.subject?.cafe?.name.orEmpty()
            val drink = n.subject?.drink?.takeIf { it.isNotBlank() }
            if (drink != null) UiText.res(R.string.notif_like_drink, drink, cafe) else UiText.res(R.string.notif_like, cafe)
        }
        COMMENT -> {
            val cafe = n.subject?.cafe?.name.orEmpty()
            val excerpt = excerpt(n.subject?.comment?.body)
            if (excerpt != null) UiText.res(R.string.notif_comment_excerpt, cafe, excerpt) else UiText.res(R.string.notif_comment, cafe)
        }
        MENTION -> {
            val cafe = n.subject?.cafe?.name.orEmpty()
            val inComment = n.subject?.comment != null
            val excerpt = excerpt(n.subject?.comment?.body ?: n.subject?.note)
            val place = n.subject?.mentionedPlace?.name
            val lead = when {
                place != null && inComment -> UiText.res(R.string.notif_mention_place_comment, place, cafe)
                place != null -> UiText.res(R.string.notif_mention_place_checkin, place, cafe)
                inComment -> UiText.res(R.string.notif_mention_comment, cafe)
                else -> UiText.res(R.string.notif_mention_checkin, cafe)
            }
            if (excerpt != null) UiText.res(R.string.notif_mention_excerpt, lead, excerpt) else lead
        }
        REPOST -> UiText.res(R.string.notif_repost, n.subject?.cafe?.name.orEmpty())
        FRIEND_POST -> {
            val cafe = n.subject?.cafe?.name.orEmpty()
            val drink = n.subject?.drink?.takeIf { it.isNotBlank() }
            val rating = n.subject?.rating?.let { String.format(java.util.Locale.US, "%.1f", it) }
            when {
                drink != null && rating != null -> UiText.res(R.string.notif_friend_post_drink, drink, cafe, rating)
                rating != null -> UiText.res(R.string.notif_friend_post, cafe, rating)
                else -> UiText.res(R.string.notif_friend_post_plain, cafe)
            }
        }
        CLAIM -> {
            val name = n.subject?.name.orEmpty()
            if (n.subject?.status == "approved") UiText.res(R.string.notif_claim_approved, name)
            else UiText.res(R.string.notif_claim_rejected, name)
        }
        else -> UiText.Raw("")
    }

    /** Texto completo (lector de pantalla y pruebas): "@ana te empezó a seguir". Los de claim no tienen actor. */
    fun textText(n: AppNotification): UiText =
        if (n.kind in WITHOUT_ACTOR) messageText(n)
        else UiText.res(R.string.notif_with_actor, "@${n.actor?.username}", messageText(n))

    @Composable fun message(n: AppNotification): String = messageText(n).text()

    @Composable fun text(n: AppNotification): String = textText(n).text()

    /** Badge: nada si es 0, el número hasta 9 y luego "9+". */
    fun badge(count: Int): String? = when {
        count <= 0 -> null
        count > 9 -> "9+"
        else -> "$count"
    }

    /** Ids no leídos de lo que se ve (se marcan al abrir la lista). */
    fun unreadIds(items: List<AppNotification>): List<Int> = items.filter { !it.read }.map { it.id }

    /** "hace un momento", "hace 5 min", "hace 2 h", "hace 3 d" (vacío si la fecha no se entiende). */
    fun agoText(iso: String, now: Instant = Instant.now()): UiText {
        val then = runCatching { Instant.parse(iso) }.getOrNull()
            ?: runCatching { java.time.OffsetDateTime.parse(iso).toInstant() }.getOrNull()
            ?: return UiText.Raw("")
        val minutes = Duration.between(then, now).toMinutes()
        return when {
            minutes < 1 -> UiText.res(R.string.fmt_just_now)
            minutes < 60 -> UiText.res(R.string.fmt_minutes_ago, minutes)
            minutes < 60 * 24 -> UiText.res(R.string.fmt_hours_ago, minutes / 60)
            else -> UiText.res(R.string.notif_days_ago_short, minutes / (60 * 24))
        }
    }

    @Composable fun ago(iso: String, now: Instant = Instant.now()): String = agoText(iso, now).text()
}
