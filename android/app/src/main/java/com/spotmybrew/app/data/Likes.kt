package com.spotmybrew.app.data

/** Estado del corazón de un check-in. */
data class LikeState(val liked: Boolean, val count: Int) {
    /** El toque optimista: cambia el corazón y suma o resta uno (nunca baja de 0). */
    fun toggled(): LikeState = LikeState(!liked, (count + if (liked) -1 else 1).coerceAtLeast(0))

    companion object {
        fun of(checkin: Checkin) = LikeState(checkin.liked == true, checkin.likesCount)
        fun of(result: LikeResult) = LikeState(result.liked, result.likesCount)
    }
}

/** "1 like", "12 likes" (lector de pantalla), en el idioma activo. */
fun likesText(count: Int): UiText = UiText.plural(com.spotmybrew.app.R.plurals.fmt_likes, count)

/** Versión sin traducir que sigue usando el botón de like; preferir [likesText]. */
fun likesLabel(count: Int): String = if (count == 1) "1 like" else "$count likes"
