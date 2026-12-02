package com.spotmybrew.app.data

import kotlin.math.PI
import kotlin.math.atan
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.ln
import kotlin.math.sinh
import kotlin.math.tan

/** Cuentas de distancia en metros con aproximación plana (sobra para unos cientos de metros). */
object Geo {
    /** Alta manual: hasta dónde puedes mover el pin desde tu ubicación (el API acepta hasta 300 m). */
    const val ADD_RADIUS_M = 150.0

    private const val METERS_PER_LAT = 110_540.0
    private fun metersPerLng(lat: Double) = 111_320.0 * cos(Math.toRadians(lat))

    /** Desplazamiento (este, norte) en metros de `center` a `p`. */
    fun offsetM(center: LatLng, p: LatLng): Pair<Double, Double> =
        (p.lng - center.lng) * metersPerLng(center.lat) to (p.lat - center.lat) * METERS_PER_LAT

    fun distanceM(a: LatLng, b: LatLng): Double = offsetM(a, b).let { (dx, dy) -> hypot(dx, dy) }

    /** Recorta `p` para que quede a máximo `radiusM` de `center` (en la misma dirección). */
    fun clamp(center: LatLng, p: LatLng, radiusM: Double = ADD_RADIUS_M): LatLng {
        val (dx, dy) = offsetM(center, p)
        val d = hypot(dx, dy)
        if (d <= radiusM) return p
        val f = radiusM / d
        return LatLng(center.lat + dy * f / METERS_PER_LAT, center.lng + dx * f / metersPerLng(center.lat))
    }
}

/** Web Mercator normalizado a [0, 1] (como los tiles z/x/y). */
object Mercator {
    /** Metros de ecuador; los metros por unidad normalizada a una latitud son esto × cos(lat). */
    const val EARTH_CIRCUMFERENCE_M = 40_075_016.686

    fun x(lng: Double): Double = (lng + 180.0) / 360.0
    fun y(lat: Double): Double {
        val r = Math.toRadians(lat)
        return (1.0 - ln(tan(r) + 1.0 / cos(r)) / PI) / 2.0
    }
    fun lng(x: Double): Double = x * 360.0 - 180.0
    fun lat(y: Double): Double = Math.toDegrees(atan(sinh(PI * (1.0 - 2.0 * y))))
}
