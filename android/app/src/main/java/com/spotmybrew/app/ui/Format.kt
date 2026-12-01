package com.spotmybrew.app.ui

import java.time.Duration
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Locale
import kotlin.math.floor

object Format {
    private val words = listOf("Nel", "Meh", "Está bien", "Muy bueno", "¡Brutal!")

    fun rating(value: Double?): String = value?.let { String.format(Locale.US, "%.1f", it) } ?: "—"

    /** Palabra de la calificación: piso, mínimo 1 (4.5 → "Muy bueno"). */
    fun ratingWord(value: Double): String = words[floor(value).toInt().coerceIn(1, 5) - 1]

    fun distance(meters: Int?): String = when {
        meters == null -> ""
        meters < 1000 -> "$meters m"
        else -> String.format(Locale.US, "%.1f km", meters / 1000.0)
    }

    /** "1 calificación", "21 calificaciones". */
    fun ratings(count: Int): String = if (count == 1) "1 calificación" else "$count calificaciones"

    /** "1 lugar", "12 lugares" (café y cerveza). */
    fun places(count: Int): String = if (count == 1) "1 lugar" else "$count lugares"

    fun timeAgo(iso: String, now: Instant = Instant.now()): String {
        val then = runCatching { Instant.parse(iso) }.getOrNull() ?: return ""
        val minutes = Duration.between(then, now).toMinutes()
        return when {
            minutes < 1 -> "hace un momento"
            minutes < 60 -> "hace $minutes min"
            minutes < 60 * 24 -> "hace ${minutes / 60} h"
            minutes < 60 * 48 -> "ayer"
            minutes < 60 * 24 * 7 -> "hace ${minutes / (60 * 24)} días"
            else -> DateTimeFormatter.ofPattern("d MMM", Locale("es", "MX")).withZone(ZoneId.systemDefault()).format(then)
        }
    }

    /** Día del historial: "Hoy", "Ayer", "Hace 3 días" o "4 dic". */
    fun day(iso: String, now: Instant = Instant.now(), zone: ZoneId = ZoneId.systemDefault()): String {
        val then = runCatching { Instant.parse(iso) }.getOrNull() ?: return ""
        val days = ChronoUnit.DAYS.between(then.atZone(zone).toLocalDate(), now.atZone(zone).toLocalDate())
        return when {
            days <= 0 -> "Hoy"
            days == 1L -> "Ayer"
            days < 7 -> "Hace $days días"
            else -> DateTimeFormatter.ofPattern("d MMM", Locale("es", "MX")).withZone(zone).format(then)
        }
    }

    fun initials(name: String?): String = (name ?: "?").take(2).uppercase()

    fun initial(name: String?): String = (name ?: "?").take(1).uppercase()
}
