package com.spotmybrew.app.data

/** Estado de la pantalla de una calificación (GET /v1/checkins/:id). */
sealed interface CheckinLoad {
    data object Loading : CheckinLoad
    data class Ready(val checkin: Checkin) : CheckinLoad
    /** 404/410: se borró, el autor está bloqueado o baneado (o el API todavía no tiene el endpoint). */
    data object Gone : CheckinLoad
    data class Failed(val message: String?) : CheckinLoad
}

/** Reglas de la pantalla de una calificación (puras, para probarlas en JVM). */
object CheckinDetail {
    /** Ruta del NavHost. `comments`: baja directo a los comentarios. `cafeId`: para "Ver el lugar" si ya no está. */
    const val ROUTE = "checkin/{id}?comments={comments}&cafeId={cafeId}"

    fun route(id: Int, comments: Boolean = false, cafeId: Int? = null): String =
        "checkin/$id?comments=$comments&cafeId=${cafeId ?: -1}"

    /** El API dice que ya no está (o que no conoce la ruta: mismo trato hasta que se despliegue). */
    fun isGone(httpCode: Int?): Boolean = httpCode == 404 || httpCode == 410

    /** Lo que se pinta según cómo terminó la carga. */
    fun outcome(checkin: Checkin?, httpCode: Int?, message: String?): CheckinLoad = when {
        checkin != null -> CheckinLoad.Ready(checkin)
        isGone(httpCode) -> CheckinLoad.Gone
        else -> CheckinLoad.Failed(message)
    }

    /** Lista de la pantalla: encabezado (0), tarjeta (1) y luego "Comentarios" (2). */
    const val COMMENTS_INDEX = 2
}
