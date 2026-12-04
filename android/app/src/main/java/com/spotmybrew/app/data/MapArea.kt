package com.spotmybrew.app.data

import com.spotmybrew.app.R
import java.util.Locale
import kotlin.math.cos
import kotlin.math.log2

/** Cuentas del mapa con radio: radios disponibles, etiquetas, zoom que encuadra el círculo y cuándo ofrecer "Buscar en esta zona". */
object MapArea {
    /** Chips de radio: 500 m · 1 km · 2 km · 5 km · 10 km. */
    val RADII_M = listOf(500, 1_000, 2_000, 5_000, 10_000)
    const val DEFAULT_RADIUS_M = 2_000

    /** Sin permiso de ubicación el mapa abre en el centro de Tijuana. */
    val TIJUANA = LatLng(32.5149, -117.0382)

    /** El API acepta radius_m de 100 a 20 000. */
    fun clampRadius(radiusM: Int): Int = radiusM.coerceIn(100, 20_000)

    /** "500 m", "1 km", "2.5 km". */
    fun label(radiusM: Int): String = when {
        radiusM < 1_000 -> "$radiusM m"
        radiusM % 1_000 == 0 -> "${radiusM / 1_000} km"
        else -> String.format(Locale.US, "%.1f km", radiusM / 1_000.0)
    }

    /** "1 lugar en 2 km", "37 lugares en 500 m". */
    fun countLabel(count: Int, radiusM: Int): UiText =
        if (count == 0) UiText.res(R.string.map_no_places_in, label(radiusM))
        else UiText.plural(R.plurals.map_places_in, count, count, label(radiusM))

    /** Con el chip "Mis favoritos": "Ningún favorito en 2 km", "3 favoritos en 2 km". */
    fun favoritesLabel(count: Int, radiusM: Int): UiText =
        if (count == 0) UiText.res(R.string.map_no_favorites_in, label(radiusM))
        else UiText.plural(R.plurals.map_favorites_in, count, count, label(radiusM))

    /**
     * Zoom de MapLibre (tiles de 512 dp) para que el diámetro del círculo ocupe `fill` del lado corto visible.
     * metros por dp = C · cos(lat) / (512 · 2^z).
     */
    fun zoomFor(radiusM: Int, lat: Double, shortSideDp: Float, fill: Double = 0.8): Double {
        val metersPerDp = 2.0 * radiusM / (shortSideDp * fill)
        return log2(Mercator.EARTH_CIRCUMFERENCE_M * cos(Math.toRadians(lat)) / (512.0 * metersPerDp)).coerceIn(2.0, 19.0)
    }

    /** Si el centro de la cámara se movió más de un cuarto del radio (o cambió mucho el zoom), ofrecemos buscar ahí. */
    fun movedEnough(searched: LatLng, camera: LatLng, radiusM: Int): Boolean =
        Geo.distanceM(searched, camera) > radiusM * 0.25

    /** Lo que muestra la lista: solo dentro del radio, por tipo y ordenado por distancia (por si el API manda de más). */
    fun visible(items: List<Cafe>, center: LatLng, radiusM: Int, kind: Kind?): List<Cafe> =
        items.asSequence()
            .filter { kind == null || it.kind == kind }
            .map { it.copy(distanceM = it.distanceM ?: Geo.distanceM(center, LatLng(it.lat, it.lng)).toInt()) }
            .filter { (it.distanceM ?: 0) <= radiusM }
            .sortedBy { it.distanceM }
            .toList()

    /** Polígono del círculo (lng, lat) para pintarlo como capa del mapa. */
    fun circle(center: LatLng, radiusM: Int, steps: Int = 72): List<LatLng> {
        val mPerLat = 110_540.0
        val mPerLng = 111_320.0 * cos(Math.toRadians(center.lat))
        return (0..steps).map { i ->
            val a = 2 * Math.PI * i / steps
            LatLng(center.lat + radiusM * kotlin.math.sin(a) / mPerLat, center.lng + radiusM * kotlin.math.cos(a) / mPerLng)
        }
    }
}
