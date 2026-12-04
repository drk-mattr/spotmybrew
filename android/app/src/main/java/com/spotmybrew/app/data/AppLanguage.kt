package com.spotmybrew.app.data

import android.content.Context
import android.content.res.Configuration
import android.content.res.Resources
import android.os.Build
import android.os.LocaleList
import androidx.appcompat.app.AppCompatDelegate
import androidx.core.os.LocaleListCompat
import java.util.Locale

/** Idioma activo para formatear fechas y números (lo actualiza [AppLanguage]). */
object AppLocale {
    @Volatile var current: Locale = Locale.forLanguageTag(Languages.DEFAULT)
    val code: String get() = Languages.supported(current.language) ?: Languages.DEFAULT
}

/**
 * Idioma de la app. Nuestras preferencias son la fuente de verdad; AppCompatDelegate lo aplica al instante
 * (recrea la Activity, la sesión sigue viva). En Android 13+ el sistema también lo guarda y deja cambiarlo en
 * Ajustes → Apps → Idioma: si el usuario lo cambió ahí, gana el del sistema.
 */
class AppLanguage(context: Context) {
    private val app = context.applicationContext
    private val prefs = app.getSharedPreferences("language", Context.MODE_PRIVATE)

    /** Ya eligió idioma en el primer arranque (o en Configuración). */
    val chosen: Boolean get() = prefs.contains("code")

    /** Código activo ("es", "en"). */
    var code: String = resolveAtStart()
        private set

    /** Al abrir: aplica el idioma guardado (o el del sistema si lo soportamos). */
    fun applyAtStart() = apply(code, persist = chosen)

    /** Cambia el idioma al instante (sin cerrar sesión). */
    fun set(newCode: String) = apply(Languages.supported(newCode) ?: Languages.DEFAULT, persist = true)

    private fun apply(newCode: String, persist: Boolean) {
        code = newCode
        if (persist) prefs.edit().putString("code", newCode).apply()
        val locale = Languages.locale(newCode)
        AppLocale.current = locale
        Locale.setDefault(locale)
        if (AppCompatDelegate.getApplicationLocales().toLanguageTags().substringBefore('-') != newCode) {
            AppCompatDelegate.setApplicationLocales(LocaleListCompat.forLanguageTags(newCode))
        }
    }

    private fun resolveAtStart(): String {
        val fromSystemSetting = if (Build.VERSION.SDK_INT >= 33) {
            Languages.supported(AppCompatDelegate.getApplicationLocales()[0]?.toLanguageTag())
        } else null
        return fromSystemSetting
            ?: Languages.supported(prefs.getString("code", null))
            ?: Languages.preferred(systemTags())
    }

    /** Recursos en el idioma de la app para lo que no es una Activity (servicio de push, errores del API). */
    fun resources(): Resources {
        val config = Configuration(app.resources.configuration)
        config.setLocales(LocaleList(Languages.locale(code)))
        return app.createConfigurationContext(config).resources
    }

    companion object {
        /** Idiomas del sistema en orden de preferencia (no los de la app). */
        fun systemTags(): List<String> {
            val list = Resources.getSystem().configuration.locales
            return (0 until list.size()).map { list[it].toLanguageTag() }
        }
    }
}
