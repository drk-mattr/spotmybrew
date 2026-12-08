package com.spotmybrew.app.nearby

import android.Manifest
import android.annotation.SuppressLint
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import androidx.core.content.ContextCompat
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.location.Geofence
import com.google.android.gms.location.GeofencingClient
import com.google.android.gms.location.GeofencingRequest
import com.google.android.gms.location.LocationServices
import com.spotmybrew.app.SpotMyBrewApp
import com.spotmybrew.app.data.LatLng
import com.spotmybrew.app.data.NearbyEntry
import com.spotmybrew.app.data.NearbyLimits
import com.spotmybrew.app.data.NearbyLogic
import com.spotmybrew.app.data.NearbyStore
import com.spotmybrew.app.data.NearbyWatchlist
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.data.currentPosition
import com.spotmybrew.app.data.settingsBody
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.tasks.await
import kotlinx.coroutines.withTimeoutOrNull

/**
 * Contrato v9: "Lugares cerca de ti" con geofences de Google Play services. Un solo dueño para todo el proceso
 * (este objeto) y todo pasa por un Mutex: prender, apagar, refrescar y atender eventos nunca corren a la vez
 * (en iOS dos inicializaciones juntas tronaban). Con el interruptor apagado nunca se crea ni se toca el
 * GeofencingClient. 19 lugares (radio 150 m) + 1 región de 3 km alrededor de ti para refrescar, como iOS.
 */
object NearbyMonitor {
    private const val TAG = "nearby"
    private const val PREFS = "nearby"
    private const val ENABLED = "enabled"
    /** Hay geofences registradas (o pudo haberlas): solo entonces `disable` llama al cliente. */
    private const val REGISTERED = "registered"
    private const val WATCHLIST = "watchlist"
    private const val CENTER = "center"
    private const val LAST_REFRESH = "lastRefresh"
    private const val LAST_SYNC = "lastSync"
    private const val GEOFENCE_REQUEST = 4100
    private const val REMINDER_REQUEST = 4101

    private val mutex = Mutex()
    private val scope = kotlinx.coroutines.CoroutineScope(kotlinx.coroutines.SupervisorJob() + kotlinx.coroutines.Dispatchers.Main.immediate)
    @Volatile private var client: GeofencingClient? = null

    private fun prefs(context: Context): SharedPreferences = context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun store(context: Context): NearbyStore {
        val p = prefs(context)
        return object : NearbyStore {
            override fun getLong(key: String): Long? = if (p.contains(key)) p.getLong(key, 0) else null
            override fun putLong(key: String, value: Long?) { p.edit().apply { if (value == null) remove(key) else putLong(key, value) }.apply() }
            override fun getString(key: String): String? = p.getString(key, null)
            override fun putString(key: String, value: String?) { p.edit().apply { if (value == null) remove(key) else putString(key, value) }.apply() }
        }
    }

    fun limits(context: Context) = NearbyLimits(store(context))

    /** Interruptor prendido en este teléfono (con todos los permisos). */
    fun isEnabled(context: Context): Boolean = prefs(context).getBoolean(ENABLED, false)

    private fun setEnabled(context: Context, on: Boolean) = prefs(context).edit().putBoolean(ENABLED, on).apply()

    // MARK: Permisos

    fun hasFine(context: Context) =
        ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED

    /** "Permitir todo el tiempo" (Android 10+; antes viene con la de primer plano). */
    fun hasBackground(context: Context) = hasFine(context) && (Build.VERSION.SDK_INT < 29 ||
        ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_BACKGROUND_LOCATION) == PackageManager.PERMISSION_GRANTED)

    fun hasNotifications(context: Context) = Build.VERSION.SDK_INT < 33 ||
        ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    /** Sin Google Play services no hay geofences: el interruptor explica y se queda apagado. */
    fun playServicesAvailable(context: Context): Boolean =
        runCatching { GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(context) == ConnectionResult.SUCCESS }.getOrDefault(false)

    private fun signedIn(context: Context): Boolean =
        (context.applicationContext as? SpotMyBrewApp)?.session?.let { it.signedIn && it.client.signedIn } == true

    // MARK: Prender / apagar

    /** Ya con permisos: prende, guarda y baja la lista. false si algo falta (no queda prendido). */
    suspend fun enable(context: Context): Boolean = mutex.withLock {
        if (!hasBackground(context) || !hasNotifications(context) || !playServicesAvailable(context)) return@withLock false
        setEnabled(context, true)
        refreshLocked(context, force = true, here = null)
        true
    }

    /** Al apagar el interruptor o cerrar sesión: quita todas las geofences y el recordatorio pendiente. */
    suspend fun disable(context: Context) = mutex.withLock { disableLocked(context) }

    private suspend fun disableLocked(context: Context) {
        val p = prefs(context)
        val wasOn = p.getBoolean(ENABLED, false) || p.getBoolean(REGISTERED, false)
        setEnabled(context, false)
        // Apagado de antes (o nunca prendido): no se toca el GeofencingClient.
        if (wasOn) {
            runCatching { geofencing(context).removeGeofences(geofenceIntent(context)).await() }
                .onFailure { Log.w(TAG, "no se pudieron quitar las geofences: ${it.message}") }
            cancelReminderAlarm(context)
            NearbyNotifier.cancelReminder(context)
        }
        limits(context).cancelPendingReminder(System.currentTimeMillis())
        p.edit().remove(REGISTERED).remove(WATCHLIST).remove(CENTER).remove(LAST_REFRESH).apply()
        client = null
        Log.i(TAG, "apagado")
    }

    /** Cerrar sesión: apaga sin esperar (no bloquea la salida). */
    fun stopOnSignOut(context: Context) {
        if (!isEnabled(context) && !prefs(context).getBoolean(REGISTERED, false)) return
        scope.launch { disable(context) }
    }

    /**
     * Con la app al frente y sesión lista: si quitaron permisos, apaga; sincroniza `push.nearby` (como mucho cada 6 h)
     * y refresca la lista cada 6 h.
     */
    suspend fun appBecameActive(context: Context) {
        if (!signedIn(context)) return
        if (mutex.isLocked) return // ya hay algo en curso (p. ej. otra llamada al volver al frente)
        mutex.withLock {
            val enabled = isEnabled(context)
            if (enabled && (!hasBackground(context) || !playServicesAvailable(context))) {
                disableLocked(context) // quitó "Permitir todo el tiempo" en Ajustes: aquí ya no se puede avisar
                return@withLock
            }
            val p = prefs(context)
            val now = System.currentTimeMillis()
            val lastSync = if (p.contains(LAST_SYNC)) p.getLong(LAST_SYNC, 0) else null
            if (NearbyLogic.shouldRefresh(lastSync, now, force = false)) {
                val session = (context.applicationContext as SpotMyBrewApp).session
                val settings = runCatching { session.client.call { session.client.api.settings() } }.getOrNull()
                if (settings != null) {
                    p.edit().putLong(LAST_SYNC, now).apply()
                    when {
                        enabled && !settings.push.nearby -> { disableLocked(context); return@withLock } // lo apagó en otro dispositivo
                        !enabled && settings.push.nearby && hasBackground(context) && hasNotifications(context) && playServicesAvailable(context) -> {
                            setEnabled(context, true) // lo prendió en otro dispositivo y aquí ya hay permisos
                            refreshLocked(context, force = true, here = null)
                            return@withLock
                        }
                    }
                }
            }
            if (isEnabled(context)) refreshLocked(context, force = false, here = null)
        }
    }

    /** Después de reiniciar el teléfono (o actualizar la app): vuelve a registrar lo guardado, sin red. */
    suspend fun reRegister(context: Context) = mutex.withLock {
        if (!isEnabled(context) || !hasBackground(context)) return@withLock
        val list = storedWatchlist(context) ?: return@withLock
        val center = storedCenter(context) ?: return@withLock
        applyLocked(context, list, center)
    }

    // MARK: Lista y geofences

    /** GET /v1/nearby/watchlist y vuelve a armar las geofences. Sin `force` solo si pasaron 6 h. */
    private suspend fun refreshLocked(context: Context, force: Boolean, here: LatLng?) {
        if (!NearbyLogic.mayRun(isEnabled(context), signedIn(context))) return
        val p = prefs(context)
        val last = if (p.contains(LAST_REFRESH)) p.getLong(LAST_REFRESH, 0) else null
        if (!NearbyLogic.shouldRefresh(last, System.currentTimeMillis(), force)) return
        val position = here ?: runCatching { withTimeoutOrNull(15_000) { currentPosition(context) } }.getOrNull() ?: return
        val session = (context.applicationContext as SpotMyBrewApp).session
        val list = runCatching {
            session.client.call { session.client.api.nearbyWatchlist(NearbyLogic.rounded(position.lat), NearbyLogic.rounded(position.lng)) }
        }.onFailure { Log.w(TAG, "no se pudo bajar la lista: ${it.message}") }.getOrNull() ?: return
        if (!isEnabled(context)) return
        p.edit()
            .putString(WATCHLIST, apiJson.encodeToString(NearbyWatchlist.serializer(), list))
            .putString(CENTER, "${position.lat},${position.lng}")
            .putLong(LAST_REFRESH, System.currentTimeMillis())
            .apply()
        applyLocked(context, list, position)
    }

    @SuppressLint("MissingPermission")
    private suspend fun applyLocked(context: Context, list: NearbyWatchlist, center: LatLng) {
        if (!isEnabled(context) || !hasBackground(context)) return
        val fences = list.watched.map { w ->
            Geofence.Builder()
                .setRequestId(NearbyLogic.geofenceId(w.cafe.id))
                .setCircularRegion(w.cafe.lat, w.cafe.lng, w.radius)
                .setExpirationDuration(Geofence.NEVER_EXPIRE)
                .setTransitionTypes(Geofence.GEOFENCE_TRANSITION_ENTER or Geofence.GEOFENCE_TRANSITION_EXIT)
                .build()
        } + Geofence.Builder()
            // La región grande va centrada en ti (ya estás adentro): al salir se refresca.
            .setRequestId(NearbyLogic.REFRESH_ID)
            .setCircularRegion(center.lat, center.lng, list.refreshRadius)
            .setExpirationDuration(Geofence.NEVER_EXPIRE)
            .setTransitionTypes(Geofence.GEOFENCE_TRANSITION_EXIT)
            .build()
        val request = GeofencingRequest.Builder()
            // Sin aviso por estar ya dentro al registrar (como iOS con `assuming: .satisfied` en la grande).
            .setInitialTrigger(0)
            .addGeofences(fences)
            .build()
        val client = geofencing(context)
        runCatching {
            client.removeGeofences(geofenceIntent(context)).await()
            client.addGeofences(request, geofenceIntent(context)).await()
        }
            .onSuccess {
                prefs(context).edit().putBoolean(REGISTERED, true).apply()
                Log.i(TAG, "vigilando ${fences.size - 1} lugares")
            }
            .onFailure { Log.w(TAG, "no se pudieron registrar las geofences: ${it.message}") }
    }

    private fun geofencing(context: Context): GeofencingClient =
        client ?: LocationServices.getGeofencingClient(context.applicationContext).also { client = it }

    private fun geofenceIntent(context: Context): PendingIntent {
        val intent = Intent(context, NearbyGeofenceReceiver::class.java).setAction(NearbyGeofenceReceiver.ACTION)
        // Las geofences necesitan un PendingIntent mutable (Play services agrega los datos del evento).
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
        return PendingIntent.getBroadcast(context.applicationContext, GEOFENCE_REQUEST, intent, flags)
    }

    fun storedWatchlist(context: Context): NearbyWatchlist? =
        prefs(context).getString(WATCHLIST, null)?.let { runCatching { apiJson.decodeFromString(NearbyWatchlist.serializer(), it) }.getOrNull() }

    private fun storedCenter(context: Context): LatLng? = prefs(context).getString(CENTER, null)?.split(',')?.let { parts ->
        val lat = parts.getOrNull(0)?.toDoubleOrNull() ?: return null
        val lng = parts.getOrNull(1)?.toDoubleOrNull() ?: return null
        LatLng(lat, lng)
    }

    // MARK: Eventos

    /** Una transición de geofence (la entrega [NearbyGeofenceReceiver]). */
    suspend fun handle(context: Context, ids: List<String>, enter: Boolean, at: LatLng?) = mutex.withLock {
        if (!NearbyLogic.mayRun(isEnabled(context), true)) return@withLock
        val now = System.currentTimeMillis()
        for (id in ids) {
            if (id == NearbyLogic.REFRESH_ID) {
                if (!enter) refreshLocked(context, force = true, here = at)
                continue
            }
            val placeId = NearbyLogic.placeId(id) ?: continue
            val watch = storedWatchlist(context)?.places?.firstOrNull { it.cafe.id == placeId } ?: continue
            val limits = limits(context)
            if (enter) {
                when (val entry = limits.enter(placeId, now)) {
                    NearbyEntry.Alert -> NearbyNotifier.alert(context, watch)
                    is NearbyEntry.Remind -> scheduleReminder(context, watch.cafe.id, entry.at)
                    NearbyEntry.None -> Unit
                }
            } else if (limits.exit(placeId, now)) {
                cancelReminderAlarm(context)
            }
        }
    }

    /** "¿Sigues en…?" a los 15 min: alarma (sin permiso de alarmas exactas; Doze la puede correr unos minutos). */
    private fun scheduleReminder(context: Context, placeId: Int, at: Long) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, reminderIntent(context, placeId))
    }

    private fun cancelReminderAlarm(context: Context) {
        context.getSystemService(AlarmManager::class.java)?.cancel(reminderIntent(context, 0))
    }

    private fun reminderIntent(context: Context, placeId: Int): PendingIntent {
        val intent = Intent(context, NearbyReminderReceiver::class.java).putExtra(NearbyReminderReceiver.EXTRA_PLACE, placeId)
        return PendingIntent.getBroadcast(context.applicationContext, REMINDER_REQUEST, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    /** La alarma sonó: si sigue prendido y el recordatorio no se canceló, avisa. */
    suspend fun fireReminder(context: Context, placeId: Int) = mutex.withLock {
        if (!isEnabled(context)) return@withLock
        val pending = limits(context).reminder ?: return@withLock
        if (pending.first != placeId) return@withLock
        val watch = storedWatchlist(context)?.places?.firstOrNull { it.cafe.id == placeId } ?: return@withLock
        NearbyNotifier.reminder(context, watch)
    }

    /** Solo modo de ejemplo (debug): prende/apaga sin permisos ni geofences (para capturas). */
    fun mockSetEnabled(context: Context, on: Boolean) = setEnabled(context, on)

    /** PATCH /v1/me/settings { push: { nearby } } para sincronizar entre dispositivos. */
    suspend fun saveSetting(context: Context, on: Boolean) {
        val session = (context.applicationContext as SpotMyBrewApp).session
        session.client.call { session.client.api.updateSettings(settingsBody(push = mapOf("nearby" to on))) }
        prefs(context).edit().putLong(LAST_SYNC, System.currentTimeMillis()).apply()
    }
}
