package com.spotmybrew.app.data

import com.spotmybrew.app.R
import kotlinx.serialization.Serializable
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import java.util.Locale

// Contrato v9: avisos de lugares cerca. Todo se decide en el teléfono con geofences de Google Play services:
// 19 lugares + 1 región grande alrededor de ti para refrescar la lista (como iOS, aunque Android deje 100).
// El aviso es una notificación local. El server solo recibe una ubicación redondeada a ~1 km y no la guarda.

/** Por qué está un lugar en la lista (de más a menos peso). */
object NearbyReason {
    const val FAVORITE = "favorite"
    const val FRIEND = "friend"
    const val TOP = "top"
    val known = setOf(FAVORITE, FRIEND, TOP)
}

@Serializable
data class NearbyPlace(
    val id: Int,
    val name: String,
    val kind: Kind = Kind.Coffee,
    val lat: Double,
    val lng: Double,
    val rating: Double? = null,
    val cityName: String? = null,
)

/** Un lugar a vigilar. */
@Serializable
data class NearbyWatch(
    val cafe: NearbyPlace,
    val reason: String,
    val friend: CheckinUser? = null,
    val friendCheckinAt: String? = null,
    val radiusM: Int? = null,
) {
    /** Radio de la geofence (150 m si no viene). */
    val radius: Float get() = (radiusM ?: NearbyLogic.DEFAULT_RADIUS_M).toFloat()
}

/** GET /v1/nearby/watchlist. */
@Serializable
data class NearbyWatchlist(val refreshRadiusM: Int? = null, val places: List<NearbyWatch> = emptyList()) {
    /** Radio de la región para refrescar (3 km si no viene). */
    val refreshRadius: Float get() = (refreshRadiusM ?: NearbyLogic.DEFAULT_REFRESH_M).toFloat()

    /** Lo que se vigila: razones conocidas, sin repetir lugar, máximo 19 (como iOS: 19 + la de refrescar). */
    val watched: List<NearbyWatch>
        get() {
            val seen = HashSet<Int>()
            return places.filter { it.reason in NearbyReason.known && seen.add(it.cafe.id) }.take(NearbyLogic.MAX_PLACES)
        }
}

object NearbyLogic {
    const val MAX_PLACES = 19
    const val DEFAULT_RADIUS_M = 150
    const val DEFAULT_REFRESH_M = 3000
    const val REFRESH_ID = "refresh"
    const val REFRESH_INTERVAL_MS = 6L * 3600 * 1000
    const val REMINDER_DELAY_MS = 15L * 60 * 1000
    const val PLACE_COOLDOWN_MS = 7L * 86_400 * 1000

    fun geofenceId(placeId: Int) = "place-$placeId"
    fun placeId(geofenceId: String): Int? = if (geofenceId.startsWith("place-")) geofenceId.removePrefix("place-").toIntOrNull() else null

    /** "32.53": 2 decimales (~1 km), siempre con punto. */
    fun rounded(value: Double): String {
        val r = Math.round(value * 100) / 100.0
        return String.format(Locale.US, "%.2f", if (r == 0.0) 0.0 else r)
    }

    /** Sin `force`, solo si pasaron 6 h desde la última vez. */
    fun shouldRefresh(last: Long?, now: Long, force: Boolean): Boolean =
        force || last == null || now - last >= REFRESH_INTERVAL_MS || now < last

    /**
     * Guardia: con el interruptor apagado (o sin sesión) nunca se toca el GeofencingClient ni se avisa. Solo
     * `disable` limpia, y solo si algo estuvo prendido.
     */
    fun mayRun(enabled: Boolean, signedIn: Boolean): Boolean = enabled && signedIn
}

/** Qué hacer al entrar a la geofence de un lugar. */
sealed interface NearbyEntry {
    data object Alert : NearbyEntry
    data class Remind(val at: Long) : NearbyEntry
    data object None : NearbyEntry
}

/** Dónde se guardan los límites (SharedPreferences en la app; un mapa en las pruebas). */
interface NearbyStore {
    fun getLong(key: String): Long?
    fun putLong(key: String, value: Long?)
    fun getString(key: String): String?
    fun putString(key: String, value: String?)
}

/**
 * Límites (iguales a iOS):
 * - Aviso de cercanía: máximo 1 al día y el mismo lugar no repite en 7 días.
 * - Recordar calificar: cuenta aparte, máximo 1 al día (y uno pendiente a la vez).
 * - Nunca dos avisos del mismo lugar el mismo día.
 */
class NearbyLimits(private val store: NearbyStore, private val zone: ZoneId = ZoneId.systemDefault()) {
    private fun day(ms: Long): LocalDate = Instant.ofEpochMilli(ms).atZone(zone).toLocalDate()
    private fun sameDay(a: Long, b: Long) = day(a) == day(b)

    var lastAlert: Long?
        get() = store.getLong(LAST_ALERT)
        set(value) = store.putLong(LAST_ALERT, value)

    /** Último aviso por lugar: "12:1700000000000,30:…". */
    var placeAlerts: Map<Int, Long>
        get() = store.getString(PLACES).orEmpty().split(',').mapNotNull { e ->
            val (k, v) = e.split(':').takeIf { it.size == 2 } ?: return@mapNotNull null
            val id = k.toIntOrNull() ?: return@mapNotNull null
            val at = v.toLongOrNull() ?: return@mapNotNull null
            id to at
        }.toMap()
        set(value) = store.putString(PLACES, value.entries.joinToString(",") { "${it.key}:${it.value}" }.ifEmpty { null })

    /** El último "recordar calificar" programado y no cancelado: lugar y cuándo sale (o salió). */
    var reminder: Pair<Int, Long>?
        get() {
            val place = store.getLong(REMINDER_PLACE)?.toInt() ?: return null
            val fire = store.getLong(REMINDER_FIRE) ?: return null
            return place to fire
        }
        set(value) {
            store.putLong(REMINDER_PLACE, value?.first?.toLong())
            store.putLong(REMINDER_FIRE, value?.second)
        }

    fun canAlert(place: Int, now: Long): Boolean {
        lastAlert?.let { if (sameDay(it, now)) return false }
        placeAlerts[place]?.let { if (now - it < NearbyLogic.PLACE_COOLDOWN_MS) return false }
        // Ya hubo (o va a haber) un "recordar calificar" de este lugar hoy.
        reminder?.let { (p, fire) -> if (p == place && (sameDay(fire, now) || fire > now)) return false }
        return true
    }

    fun canRemind(place: Int, now: Long): Boolean {
        reminder?.let { (_, fire) ->
            if (fire > now) return false // ya hay uno pendiente
            if (sameDay(fire, now)) return false // ya salió uno hoy
        }
        placeAlerts[place]?.let { if (sameDay(it, now)) return false }
        return true
    }

    /** Entraste a la geofence de `place`: decide y guarda. El aviso de cercanía gana; si no se puede, el recordatorio. */
    fun enter(place: Int, now: Long): NearbyEntry {
        if (canAlert(place, now)) {
            lastAlert = now
            placeAlerts = placeAlerts.filterValues { now - it < NearbyLogic.PLACE_COOLDOWN_MS } + (place to now)
            return NearbyEntry.Alert
        }
        if (canRemind(place, now)) {
            val fire = now + NearbyLogic.REMINDER_DELAY_MS
            reminder = place to fire
            return NearbyEntry.Remind(fire)
        }
        return NearbyEntry.None
    }

    /** Saliste (o te quedaste: dwell no aplica). true = el recordatorio pendiente de `place` se cancela y no cuenta. */
    fun exit(place: Int, now: Long): Boolean {
        val (p, fire) = reminder ?: return false
        if (p != place || fire <= now) return false
        reminder = null
        return true
    }

    /** Al apagar: un recordatorio pendiente ya no sale (y no cuenta). Los límites ya usados se quedan. */
    fun cancelPendingReminder(now: Long) {
        val (_, fire) = reminder ?: return
        if (fire > now) reminder = null
    }

    companion object {
        private const val LAST_ALERT = "nearby.lastAlert"
        private const val PLACES = "nearby.placeAlerts"
        private const val REMINDER_PLACE = "nearby.reminderPlace"
        private const val REMINDER_FIRE = "nearby.reminderFire"
    }
}

object NearbyMessage {
    /** El texto del aviso de cercanía según la razón. */
    fun alert(watch: NearbyWatch, now: Instant = Instant.now(), zone: ZoneId = ZoneId.systemDefault()): UiText {
        val name = watch.cafe.name
        val rating = watch.cafe.rating?.let { String.format(Locale.US, "%.1f", it) }
        return when (watch.reason) {
            NearbyReason.FAVORITE ->
                if (rating != null) UiText.res(R.string.nearby_alert_favorite, name, rating) else UiText.res(R.string.nearby_alert_favorite_plain, name)
            NearbyReason.FRIEND -> {
                val whenText = ago(watch.friendCheckinAt, now, zone)
                val username = watch.friend?.username?.takeIf { it.isNotBlank() }
                if (username != null) UiText.res(R.string.nearby_alert_friend, username, name, whenText)
                else UiText.res(R.string.nearby_alert_friend_anon, name, whenText)
            }
            else ->
                if (rating != null) UiText.res(R.string.nearby_alert_top, name, rating) else UiText.res(R.string.nearby_alert_top_plain, name)
        }
    }

    /** "Recordar calificar". */
    fun reminder(name: String): UiText = UiText.res(R.string.nearby_reminder, name)

    /** "hoy", "ayer", "hace 3 días" (días de calendario). */
    fun ago(iso: String?, now: Instant = Instant.now(), zone: ZoneId = ZoneId.systemDefault()): UiText {
        val then = iso?.let { runCatching { Instant.parse(it) }.getOrNull() ?: runCatching { java.time.OffsetDateTime.parse(it).toInstant() }.getOrNull() }
            ?: return UiText.res(R.string.nearby_ago_recently)
        val days = ChronoUnit.DAYS.between(then.atZone(zone).toLocalDate(), now.atZone(zone).toLocalDate()).coerceAtLeast(0)
        return when (days) {
            0L -> UiText.res(R.string.nearby_ago_today)
            1L -> UiText.res(R.string.nearby_ago_yesterday)
            else -> UiText.plural(R.plurals.nearby_ago_days, days.toInt(), days.toInt())
        }
    }

    /** Lo que lleva el intent del aviso: abrir el lugar o "Calificar" con el lugar puesto. */
    fun target(watch: NearbyWatch, reminder: Boolean): PushTarget =
        if (reminder) PushTarget.Rate(watch.cafe.id, watch.cafe.name, watch.cafe.kind) else PushTarget.Cafe(watch.cafe.id)
}
