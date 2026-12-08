package com.spotmybrew.app.nearby

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.spotmybrew.app.MainActivity
import com.spotmybrew.app.R
import com.spotmybrew.app.SpotMyBrewApp
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.NearbyMessage
import com.spotmybrew.app.data.NearbyWatch
import com.spotmybrew.app.data.Push
import com.spotmybrew.app.data.PushTarget
import com.spotmybrew.app.data.resolve

/** Notificaciones locales de "Lugares cerca de ti" y a dónde llevan al tocarlas. */
object NearbyNotifier {
    private const val REMINDER_ID = 4200
    private const val EXTRA_TYPE = "nearby_type"
    private const val EXTRA_ID = "nearby_id"
    private const val EXTRA_NAME = "nearby_name"
    private const val EXTRA_KIND = "nearby_kind"

    /** Aviso de cercanía: abre la ficha del lugar. */
    fun alert(context: Context, watch: NearbyWatch) {
        val text = NearbyMessage.alert(watch).resolve(resources(context))
        post(context, 4300 + (watch.cafe.id % 1000), text, NearbyMessage.target(watch, reminder = false))
    }

    /** "¿Sigues en…?": abre Calificar con el lugar puesto. */
    fun reminder(context: Context, watch: NearbyWatch) {
        val text = NearbyMessage.reminder(watch.cafe.name).resolve(resources(context))
        post(context, REMINDER_ID, text, NearbyMessage.target(watch, reminder = true))
    }

    fun cancelReminder(context: Context) = NotificationManagerCompat.from(context).cancel(REMINDER_ID)

    /** Textos en el idioma de la app (no el del sistema). */
    private fun resources(context: Context) =
        (context.applicationContext as? SpotMyBrewApp)?.language?.resources() ?: context.resources

    private fun post(context: Context, id: Int, text: String, target: PushTarget) {
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        manager.createNotificationChannel(
            NotificationChannel(Push.NEARBY_CHANNEL, resources(context).getString(R.string.push_channel_nearby), NotificationManager.IMPORTANCE_DEFAULT),
        )
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            when (target) {
                is PushTarget.Rate -> putExtra(EXTRA_TYPE, "rate").putExtra(EXTRA_ID, target.cafeId).putExtra(EXTRA_NAME, target.name).putExtra(EXTRA_KIND, target.kind.api)
                is PushTarget.Cafe -> putExtra(EXTRA_TYPE, "cafe").putExtra(EXTRA_ID, target.id)
                else -> Unit
            }
        }
        val pending = PendingIntent.getActivity(context, id, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val notification = NotificationCompat.Builder(context, Push.NEARBY_CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(0xFFFF6A2B.toInt())
            .setContentTitle(context.getString(R.string.app_name))
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setAutoCancel(true)
            .setContentIntent(pending)
            .build()
        val compat = NotificationManagerCompat.from(context)
        if (!compat.areNotificationsEnabled()) return
        try {
            compat.notify(id, notification)
        } catch (_: SecurityException) {
            // Sin POST_NOTIFICATIONS: no se muestra.
        }
    }

    /** Tocar el aviso: el lugar o Calificar con el lugar puesto (null si el intent no es de aquí). */
    fun target(intent: Intent?): PushTarget? {
        val type = intent?.getStringExtra(EXTRA_TYPE) ?: return null
        val id = intent.getIntExtra(EXTRA_ID, 0).takeIf { it > 0 } ?: return null
        return when (type) {
            "rate" -> PushTarget.Rate(id, intent.getStringExtra(EXTRA_NAME).orEmpty(), Kind.of(intent.getStringExtra(EXTRA_KIND)))
            "cafe" -> PushTarget.Cafe(id)
            else -> null
        }
    }
}
