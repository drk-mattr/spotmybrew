package com.spotmybrew.app

import android.os.Bundle
import android.os.SystemClock
import androidx.appcompat.app.AppCompatActivity
import androidx.activity.compose.setContent
import androidx.activity.SystemBarStyle
import androidx.activity.enableEdgeToEdge
import com.spotmybrew.app.ui.SpotMyBrewRoot

/** AppCompatActivity (es FragmentActivity): BiometricPrompt y cambio de idioma al instante. */
class MainActivity : AppCompatActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // La app siempre es oscura: íconos claros en las barras aunque el sistema esté en modo claro.
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
        )
        setContent { SpotMyBrewRoot(session) }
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
