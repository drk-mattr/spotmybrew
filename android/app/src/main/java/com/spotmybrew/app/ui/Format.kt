package com.spotmybrew.app.ui

import androidx.compose.runtime.Composable
import com.spotmybrew.app.R
import com.spotmybrew.app.data.AppLocale
import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.text
import java.time.Duration
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Locale
import kotlin.math.floor

/**
 * Formatos de la UI. Los que llevan palabras tienen un núcleo puro que regresa [UiText] (probado en JVM)
 * y un envoltorio @Composable con el mismo nombre de siempre que lo resuelve en el idioma activo.
 * Calificación y distancia usan punto decimal ("4.5", "1.5 km") en todos los idiomas, como la marca.
 */
object Format {
    private val words = listOf(
        R.string.fmt_word_1, R.string.fmt_word_2, R.string.fmt_word_3, R.string.fmt_word_4, R.string.fmt_word_5,
    )

    fun rating(value: Double?): String = value?.let { String.format(Locale.US, "%.1f", it) } ?: "—"

    /** Palabra de la calificación: piso, mínimo 1 (4.5 → "Muy bueno"). */
    fun ratingWordText(value: Double): UiText = UiText.res(words[floor(value).toInt().coerceIn(1, 5) - 1])

    @Composable fun ratingWord(value: Double): String = ratingWordText(value).text()

    fun distance(meters: Int?): String = when {
        meters == null -> ""
        meters < 1000 -> "$meters m"
        else -> String.format(Locale.US, "%.1f km", meters / 1000.0)
    }

    /** "1 calificación", "21 calificaciones". */
    fun ratingsText(count: Int): UiText = UiText.plural(R.plurals.fmt_ratings, count)

    @Composable fun ratings(count: Int): String = ratingsText(count).text()

    /** "1 lugar", "12 lugares" (café y cerveza). */
    fun placesText(count: Int): UiText = UiText.plural(R.plurals.fmt_places, count)

    @Composable fun places(count: Int): String = placesText(count).text()

    /** "hace un momento", "hace 5 min", "hace 2 h", "ayer", "hace 3 días" o "4 dic". */
    fun timeAgoText(iso: String, now: Instant = Instant.now(), locale: Locale = AppLocale.current): UiText {
        val then = runCatching { Instant.parse(iso) }.getOrNull() ?: return UiText.Raw("")
        val minutes = Duration.between(then, now).toMinutes()
        return when {
            minutes < 1 -> UiText.res(R.string.fmt_just_now)
            minutes < 60 -> UiText.res(R.string.fmt_minutes_ago, minutes)
            minutes < 60 * 24 -> UiText.res(R.string.fmt_hours_ago, minutes / 60)
            minutes < 60 * 48 -> UiText.res(R.string.fmt_yesterday)
            minutes < 60 * 24 * 7 -> UiText.plural(R.plurals.fmt_days_ago, (minutes / (60 * 24)).toInt())
            else -> UiText.Raw(shortDate(then, ZoneId.systemDefault(), locale))
        }
    }

    @Composable fun timeAgo(iso: String, now: Instant = Instant.now()): String = timeAgoText(iso, now).text()

    /** Día del historial: "Hoy", "Ayer", "Hace 3 días" o "4 dic". */
    fun dayText(
        iso: String,
        now: Instant = Instant.now(),
        zone: ZoneId = ZoneId.systemDefault(),
        locale: Locale = AppLocale.current,
    ): UiText {
        val then = runCatching { Instant.parse(iso) }.getOrNull() ?: return UiText.Raw("")
        val days = ChronoUnit.DAYS.between(then.atZone(zone).toLocalDate(), now.atZone(zone).toLocalDate())
        return when {
            days <= 0 -> UiText.res(R.string.fmt_today)
            days == 1L -> UiText.res(R.string.fmt_yesterday_title)
            days < 7 -> UiText.plural(R.plurals.fmt_days_ago_title, days.toInt())
            else -> UiText.Raw(shortDate(then, zone, locale))
        }
    }

    @Composable fun day(iso: String, now: Instant = Instant.now(), zone: ZoneId = ZoneId.systemDefault()): String =
        dayText(iso, now, zone).text()

    /** "4 dic" / "Dec 4": día y mes corto en el orden del idioma. */
    fun shortDate(then: Instant, zone: ZoneId, locale: Locale): String {
        val pattern = if (locale.language == "en") "MMM d" else "d MMM"
        return DateTimeFormatter.ofPattern(pattern, locale).withZone(zone).format(then)
    }

    fun initials(name: String?): String = (name ?: "?").take(2).uppercase()

    fun initial(name: String?): String = (name ?: "?").take(1).uppercase()
}
