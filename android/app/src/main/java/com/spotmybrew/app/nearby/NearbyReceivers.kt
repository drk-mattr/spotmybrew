package com.spotmybrew.app.nearby

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.google.android.gms.location.Geofence
import com.google.android.gms.location.GeofencingEvent
import com.spotmybrew.app.data.LatLng
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull

/** Corre `block` fuera del hilo principal con goAsync (máx. ~25 s, antes de que Android lo corte). */
private fun BroadcastReceiver.async(block: suspend () -> Unit) {
    val pending = goAsync()
    CoroutineScope(SupervisorJob() + Dispatchers.Default).launch {
        try {
            withTimeoutOrNull(25_000) { block() }
        } finally {
            pending.finish()
        }
    }
}

/** Entrada/salida de una geofence (la manda Google Play services, aunque la app esté cerrada). */
class NearbyGeofenceReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION) return
        val event = GeofencingEvent.fromIntent(intent) ?: return
        if (event.hasError()) return
        val enter = when (event.geofenceTransition) {
            Geofence.GEOFENCE_TRANSITION_ENTER -> true
            Geofence.GEOFENCE_TRANSITION_EXIT -> false
            else -> return
        }
        val ids = event.triggeringGeofences?.map { it.requestId }.orEmpty()
        if (ids.isEmpty()) return
        val at = event.triggeringLocation?.let { LatLng(it.latitude, it.longitude) }
        val app = context.applicationContext
        async { NearbyMonitor.handle(app, ids, enter, at) }
    }

    companion object {
        const val ACTION = "com.spotmybrew.app.nearby.GEOFENCE"
    }
}

/** "¿Sigues en…?": la alarma de 15 min. */
class NearbyReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val place = intent.getIntExtra(EXTRA_PLACE, 0).takeIf { it > 0 } ?: return
        val app = context.applicationContext
        async { NearbyMonitor.fireReminder(app, place) }
    }

    companion object {
        const val EXTRA_PLACE = "place"
    }
}

/** Android borra las geofences al reiniciar (y al actualizar la app): se vuelven a registrar con la lista guardada. */
class NearbyBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED && intent.action != Intent.ACTION_MY_PACKAGE_REPLACED &&
            intent.action != "android.intent.action.QUICKBOOT_POWERON"
        ) return
        val app = context.applicationContext
        // Con el interruptor apagado no se toca nada.
        if (!NearbyMonitor.isEnabled(app)) return
        async { NearbyMonitor.reRegister(app) }
    }
}
