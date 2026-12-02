package com.spotmybrew.app.data

/** Resultados de GET /v1/places/search separados como los pinta la app. */
data class PlaceGroups(val ours: List<Place>, val google: List<Place>)

object PlaceSearch {
    /** Con 2 letras el API solo busca en nuestra base; con 3 o más también en Google Maps. */
    const val MIN_QUERY = 2
    const val GOOGLE_MIN_QUERY = 3
    const val DEBOUNCE_MS = 350L

    /** LUGARES (nuestros) y EN GOOGLE MAPS (los que todavía no tenemos), sin repetir un place_id que ya es nuestro. */
    fun split(items: List<Place>): PlaceGroups {
        val ours = items.filterNot { it.fromGoogle }
        val known = ours.mapNotNull { it.placeId }.toSet()
        val google = items.filter { it.fromGoogle && it.placeId != null && it.placeId !in known }.distinctBy { it.placeId }
        return PlaceGroups(ours, google)
    }

    /** Toast al agregar desde Google. */
    fun addedMessage(name: String) = "Agregamos $name a SpotMyBrew"
}
