package com.spotmybrew.app

import android.content.Intent
import android.os.Bundle
import com.spotmybrew.app.data.Push
import android.os.SystemClock
import androidx.appcompat.app.AppCompatActivity
import androidx.activity.compose.setContent
import androidx.activity.SystemBarStyle
import androidx.activity.enableEdgeToEdge
import com.spotmybrew.app.ui.SpotMyBrewRoot

/** AppCompatActivity (es FragmentActivity): BiometricPrompt y cambio de idioma al instante. */
class MainActivity : AppCompatActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // El tema de arranque (logo) solo dura mientras abre.
        setTheme(R.style.Theme_SpotMyBrew)
        super.onCreate(savedInstanceState)
        // La app siempre es oscura: íconos claros en las barras aunque el sistema esté en modo claro.
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
        )
        if (savedInstanceState == null) {
            DebugHooks.configure(this, intent, session)
            openPush(intent)
        }
        setContent { SpotMyBrewRoot(session) }
    }

    /** Push tocado con la app abierta (singleTop). */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        openPush(intent)
    }

    /** Extras del push (los pone FCM o [com.spotmybrew.app.push.PushService]) → pantalla a abrir. */
    private fun openPush(intent: Intent?) {
        // Contrato v8: App Links de spotmybrew.com (/u/x → perfil, /i/x → invitación).
        if (intent?.action == Intent.ACTION_VIEW && session.handleLink(intent.dataString)) return
        // Contrato v9: aviso local de "Lugares cerca de ti" (abre el lugar o Calificar con el lugar puesto).
        com.spotmybrew.app.nearby.NearbyNotifier.target(intent)?.let { session.pendingTarget = it; return }
        val extras = intent?.extras ?: return
        @Suppress("DEPRECATION")
        val data = extras.keySet().associateWith { key -> extras.get(key)?.toString() }
        Push.target(data)?.let { session.pendingTarget = it }
    }

    private val session get() = (application as SpotMyBrewApp).session

    // Más de 5 min en segundo plano: vuelve a pedir huella o rostro.
    override fun onStop() {
        super.onStop()
        if (!isChangingConfigurations) session.onBackground(SystemClock.elapsedRealtime())
    }

    override fun onStart() {
        super.onStart()
        session.onForeground(SystemClock.elapsedRealtime())
    }
}
