package com.spotmybrew.app.ui

import java.time.Duration
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

object Format {
    fun rating(value: Double?): String = value?.let { String.format(Locale.US, "%.1f", it) } ?: "—"

    fun distance(meters: Int?): String = when {
        meters == null -> ""
        meters < 1000 -> "$meters m"
        else -> String.format(Locale.US, "%.1f km", meters / 1000.0)
    }

    fun timeAgo(iso: String): String {
        val then = runCatching { Instant.parse(iso) }.getOrNull() ?: return ""
        val minutes = Duration.between(then, Instant.now()).toMinutes()
        return when {
            minutes < 1 -> "hace un momento"
            minutes < 60 -> "hace $minutes min"
            minutes < 60 * 24 -> "hace ${minutes / 60} h"
            minutes < 60 * 48 -> "ayer"
            minutes < 60 * 24 * 7 -> "hace ${minutes / (60 * 24)} días"
            else -> DateTimeFormatter.ofPattern("d MMM", Locale("es", "MX")).withZone(ZoneId.systemDefault()).format(then)
        }
    }

    fun initials(name: String?): String = (name ?: "?").take(2).uppercase()
}
