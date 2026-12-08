package com.spotmybrew.app.push

import android.app.PendingIntent
import android.content.Intent
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import com.spotmybrew.app.MainActivity
import com.spotmybrew.app.R
import com.spotmybrew.app.SpotMyBrewApp
import com.spotmybrew.app.data.Push
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

/**
 * FCM: token nuevo → POST /v1/devices; mensaje con la app abierta (o solo `data`) → notificación propia.
 * Con la app en segundo plano y `notification` en el payload, Android la muestra solo y al tocarla abre
 * MainActivity con el `data` en los extras (lo lee [MainActivity]).
 */
class PushService : FirebaseMessagingService() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    override fun onNewToken(token: String) {
        val app = application as? SpotMyBrewApp ?: return
        scope.launch { app.session.onNewPushToken(token) }
    }

    override fun onMessageReceived(message: RemoteMessage) {
        val app = application as? SpotMyBrewApp ?: return
        val data = message.data
        val title = message.notification?.title ?: data["title"] ?: getString(R.string.app_name)
        val body = message.notification?.body ?: data["body"] ?: return
        // Contrato v7: un mensaje de la conversación que estás viendo no se muestra (ya lo ves); el badge se pone al día.
        if (data["kind"] == Push.MESSAGE) {
            val target = Push.target(data) as? com.spotmybrew.app.data.PushTarget.Conversation
            android.os.Handler(mainLooper).post { app.session.chat.scheduleUnreadRefresh(0) }
            if (target != null && target.id == app.session.chat.openConversation) return
        }
        app.push.ensureChannels()
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            data.forEach { (k, v) -> putExtra(k, v) }
        }
        val id = data["notification_id"]?.toIntOrNull() ?: System.currentTimeMillis().toInt()
        val pending = PendingIntent.getActivity(this, id, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val notification = NotificationCompat.Builder(this, Push.channelFor(data["kind"]))
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(0xFFFF6A2B.toInt())
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(pending)
            .build()
        val manager = NotificationManagerCompat.from(this)
        if (manager.areNotificationsEnabled()) {
            try {
                manager.notify(id, notification)
            } catch (_: SecurityException) {
                // Sin POST_NOTIFICATIONS (Android 13+): no se muestra.
            }
        }
    }
}
