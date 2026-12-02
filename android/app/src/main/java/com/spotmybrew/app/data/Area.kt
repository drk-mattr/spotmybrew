package com.spotmybrew.app.data

/**
 * SpotMyBrew es global: los textos usan la zona que manda el API (`area_name`, `city_name`)
 * y nunca dicen "Tijuana" fijo. Tijuana solo es el centro por defecto sin ubicación.
 */
object Area {
    /** Radio del ranking (el API usa 25 km por defecto, máximo 100). */
    const val TOP_RADIUS_KM = 25

    const val ASK_LOCATION = "Activa tu ubicación para ver lo que hay cerca de ti"

    private fun clean(name: String?) = name?.trim()?.takeIf { it.isNotEmpty() }

    /** Título de Explorar: "Lo mejor de Phoenix" o "Lo mejor cerca de ti". */
    fun bestTitle(areaName: String?): String = clean(areaName)?.let { "Lo mejor de $it" } ?: "Lo mejor cerca de ti"

    /** Badge de la ficha: "#2 EN PHOENIX" (sin ciudad: solo "#2"). */
    fun rankBadge(rank: Int, cityName: String?): String = "#$rank" + (clean(cityName)?.let { " EN ${it.uppercase()}" } ?: "")

    /** Feed: con ubicación pide lo de cerca; sin ella, lo de la ciudad por defecto (compatibilidad). */
    fun feedScope(friends: Boolean, position: LatLng?): String = when {
        friends -> "friends"
        position != null -> "nearby"
        else -> "city"
    }

    /** Pantalla Listo: "Ya llevas 12 lugares." */
    fun doneLine(count: Int): String = "Ya llevas ${if (count == 1) "1 lugar" else "$count lugares"}."

    /** Zona más común entre lugares (cuando el API no manda area_name al juntar café y cerveza). */
    fun commonArea(vararg names: String?): String? =
        names.mapNotNull { clean(it) }.groupingBy { it }.eachCount().maxByOrNull { it.value }?.key
}
