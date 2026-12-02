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

/** "1 like", "12 likes" (lector de pantalla). */
fun likesLabel(count: Int): String = if (count == 1) "1 like" else "$count likes"
