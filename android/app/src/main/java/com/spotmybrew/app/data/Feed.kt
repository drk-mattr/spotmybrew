package com.spotmybrew.app.data

/** Feed de Inicio "Para ti" (contrato v6): una sola lista con cursor opaco. */
object Feed {
    const val SCOPE = "for_you"
    const val REASON_REPOST = "repost"

    /** Siguiente página: `next_cursor` (opaco); un API viejo que solo manda `next_before` también sirve. */
    sealed interface Next {
        data class Cursor(val value: String) : Next
        data class Before(val id: Int) : Next
    }

    fun next(page: FeedPage): Next? = when {
        !page.nextCursor.isNullOrBlank() -> Next.Cursor(page.nextCursor)
        page.nextBefore != null -> Next.Before(page.nextBefore)
        else -> null
    }

    /** Agrega una página sin repetir renglones (un check-in sale una vez aunque llegue por varias vías). */
    fun append(current: List<Checkin>, page: List<Checkin>): List<Checkin> {
        val seen = current.mapTo(HashSet()) { it.rowKey }
        return current + page.filter { seen.add(it.rowKey) }
    }

    /** Botón de comentarios: si el autor los acepta o ya hay alguno que leer. */
    fun showsComments(checkin: Checkin, count: Int = checkin.commentsCount): Boolean = checkin.commentsEnabled || count > 0

    /** Repost: no en lo tuyo (y sin sesión no hay a quién atribuirlo). */
    fun canRepost(checkin: Checkin, myUserId: Int?): Boolean = myUserId != null && checkin.user.id != myUserId
}

/** Estado de repost de un check-in (como [LikeState]). */
data class RepostState(val reposted: Boolean, val count: Int) {
    fun toggled() = RepostState(!reposted, (count + if (reposted) -1 else 1).coerceAtLeast(0))

    companion object {
        fun of(checkin: Checkin) = RepostState(checkin.reposted == true, checkin.repostsCount)
        fun of(result: RepostResult) = RepostState(result.reposted, result.repostsCount)
    }
}
