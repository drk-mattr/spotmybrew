package com.spotmybrew.app.push

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.content.ContextCompat
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import com.spotmybrew.app.BuildConfig
import com.spotmybrew.app.data.AppLanguage
import com.spotmybrew.app.data.Push
import kotlinx.coroutines.tasks.await

/**
 * Push con Firebase Cloud Messaging. Sin google-services.json (BuildConfig.PUSH_ENABLED = false) o si Firebase
 * no arrancó, todo esto no hace nada: la app funciona igual, solo sin push.
 */
class PushManager(context: Context, private val language: AppLanguage) {
    private val app = context.applicationContext
    private val prefs = app.getSharedPreferences("push", Context.MODE_PRIVATE)

    val available: Boolean
        get() = BuildConfig.PUSH_ENABLED && runCatching { FirebaseApp.getApps(app).isNotEmpty() }.getOrDefault(false)

    /** Android 13+ pide POST_NOTIFICATIONS; antes ya está concedido. */
    val needsPermission: Boolean get() = Build.VERSION.SDK_INT >= 33

    val permissionGranted: Boolean
        get() = Build.VERSION.SDK_INT < 33 ||
            ContextCompat.checkSelfPermission(app, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    /** Ya mostramos la pantalla previa (una sola vez). */
    var asked: Boolean
        get() = prefs.getBoolean("asked", false)
        set(value) = prefs.edit().putBoolean("asked", value).apply()

    /** Último token registrado en el API (para borrarlo al cerrar sesión). */
    var registeredToken: String?
        get() = prefs.getString("token", null)
        set(value) = prefs.edit().apply { if (value == null) remove("token") else putString("token", value) }.apply()

    /** Ya lanzamos el diálogo del sistema alguna vez (para saber si lo negó para siempre). */
    var requested: Boolean
        get() = prefs.getBoolean("requested", false)
        set(value) = prefs.edit().putBoolean("requested", value).apply()

    /**
     * Mostrar la pantalla previa: hay push, nunca la vimos, falta el permiso y no lo negó para siempre.
     * `showRationale` = Activity.shouldShowRequestPermissionRationale(POST_NOTIFICATIONS).
     */
    fun shouldOffer(showRationale: Boolean): Boolean = Push.shouldOfferPermission(
        available = available,
        alreadyShown = asked,
        needsPermission = needsPermission,
        granted = permissionGranted,
        deniedPermanently = Push.deniedPermanently(requested, permissionGranted, showRationale),
    )

    suspend fun token(): String? = if (!available) null else runCatching { FirebaseMessaging.getInstance().token.await() }.getOrNull()

    /** Canales de notificación con nombres en el idioma de la app (se pueden recrear: Android solo cambia el nombre). */
    fun ensureChannels() {
        val manager = app.getSystemService(NotificationManager::class.java) ?: return
        val res = language.resources()
        Push.channels.forEach {
            manager.createNotificationChannel(NotificationChannel(it.id, res.getString(it.name), NotificationManager.IMPORTANCE_DEFAULT))
        }
    }
}
