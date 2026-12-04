package com.spotmybrew.app.data

import com.spotmybrew.app.R

/** Resultados de GET /v1/places/search separados como los pinta la app. */
data class PlaceGroups(val ours: List<Place>, val google: List<Place>)

object PlaceSearch {
    /**
     * La búsqueda es global (cualquier ciudad, no un radio): desde la primera letra el API regresa
     * nuestros lugares que coinciden en nombre, ordenados por distancia; con 3 o más también Google Maps.
     */
    const val MIN_QUERY = 1
    const val GOOGLE_MIN_QUERY = 3
    const val DEBOUNCE_MS = 350L

    /** LUGARES (nuestros) y EN GOOGLE MAPS (los que todavía no tenemos), sin repetir un place_id que ya es nuestro. */
    fun split(items: List<Place>): PlaceGroups {
        val ours = items.filterNot { it.fromGoogle }.distinctBy { it.key }
        val known = ours.mapNotNull { it.placeId }.toSet()
        val google = items.filter { it.fromGoogle && it.placeId != null && it.placeId !in known }.distinctBy { it.placeId }
        return PlaceGroups(ours, google)
    }

    /** Toast al agregar desde Google. */
    fun addedMessage(name: String): UiText = UiText.res(R.string.place_added, name)
}
