package com.spotmybrew.app.car

import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.Kind
import java.net.URLEncoder

/** Qué lugares se ven en el coche y cómo se abre la ruta (sin Android, para poder probarlo). */
object CarPlaces {
    /** Primero a 5 km; si no hay nada, lo más lejos que acepta el API. */
    val RADII_M = listOf(5_000, 20_000)

    /** Solo cafeterías (nada de cerveza manejando), de la más cercana a la más lejana y sin pasar el límite del coche. */
    fun visible(items: List<Cafe>, limit: Int): List<Cafe> =
        items.filter { it.kind == Kind.Coffee && it.distanceM != null }.sortedBy { it.distanceM }.take(limit)

    /** Calificación solo si alguien ya lo calificó. */
    fun rating(cafe: Cafe): Double? = cafe.ratingAvg?.takeIf { cafe.checkinsCount > 0 }

    /** Destino para la app de mapas que el conductor use en el coche. */
    fun navigationUri(cafe: Cafe): String {
        val name = URLEncoder.encode(cafe.name, "UTF-8").replace("+", "%20")
        return "geo:${cafe.lat},${cafe.lng}?q=${cafe.lat},${cafe.lng}($name)"
    }
}
