package com.spotmybrew.app.data

/** Qué se guarda en favoritos: un lugar o una bebida de un lugar. */
enum class FavoriteType { Cafe, Drink }

data class FavoriteKey(val type: FavoriteType, val id: Int)

/** Reglas de favoritos que no dependen de la UI. */
object FavoriteRules {
    /** Etiqueta del marcador (también para el lector de pantalla). */
    fun label(saved: Boolean): String = if (saved) "En favoritos" else "Guardar en favoritos"

    /** Lo que muestra el chip "Mis favoritos" del mapa: solo los guardados (con los cambios de esta sesión). */
    fun onlySaved(items: List<Cafe>, overrides: Map<FavoriteKey, Boolean>): List<Cafe> =
        items.filter { overrides[FavoriteKey(FavoriteType.Cafe, it.id)] ?: (it.favorited == true) }
}
