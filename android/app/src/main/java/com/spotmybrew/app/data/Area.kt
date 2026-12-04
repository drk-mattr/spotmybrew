package com.spotmybrew.app.data

import androidx.compose.runtime.Composable
import com.spotmybrew.app.R

/**
 * SpotMyBrew es global: los textos usan la zona que manda el API (`area_name`, `city_name`)
 * y nunca dicen "Tijuana" fijo. Tijuana solo es el centro por defecto sin ubicación.
 */
object Area {
    /** Radio del ranking (el API usa 25 km por defecto, máximo 100). */
    const val TOP_RADIUS_KM = 25

    val ASK_LOCATION: UiText = UiText.res(R.string.area_ask_location)

    private fun clean(name: String?) = name?.trim()?.takeIf { it.isNotEmpty() }

    /** Título de Explorar: "Lo mejor de Phoenix" o "Lo mejor cerca de ti". */
    fun bestTitle(areaName: String?): UiText =
        clean(areaName)?.let { UiText.res(R.string.area_best_in, it) } ?: UiText.res(R.string.area_best_near_you)

    /** Badge de la ficha: "#2 EN PHOENIX" (sin ciudad: solo "#2"). */
    fun rankBadgeText(rank: Int, cityName: String?): UiText =
        clean(cityName)?.let { UiText.res(R.string.area_rank_in, rank, it.uppercase(AppLocale.current)) } ?: UiText.res(R.string.area_rank, rank)

    /** [rankBadgeText] ya resuelto en el idioma de la pantalla. */
    @Composable
    fun rankBadge(rank: Int, cityName: String?): String = rankBadgeText(rank, cityName).text()

    /** Feed: con ubicación pide lo de cerca; sin ella, lo de la ciudad por defecto (compatibilidad). */
    fun feedScope(friends: Boolean, position: LatLng?): String = when {
        friends -> "friends"
        position != null -> "nearby"
        else -> "city"
    }

    /** Pantalla Listo: "Ya llevas 12 lugares." */
    fun doneLine(count: Int): UiText = UiText.plural(R.plurals.area_done_line, count)

    /** Zona más común entre lugares (cuando el API no manda area_name al juntar café y cerveza). */
    fun commonArea(vararg names: String?): String? =
        names.mapNotNull { clean(it) }.groupingBy { it }.eachCount().maxByOrNull { it.value }?.key
}
