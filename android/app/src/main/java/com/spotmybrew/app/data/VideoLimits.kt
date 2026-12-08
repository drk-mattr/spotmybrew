package com.spotmybrew.app.data

import kotlin.math.roundToInt

/**
 * Límites del video corto (iguales a VideoPrep de iOS): stories ≤ 30 s, chat ≤ 60 s, ≤ 50 MB, H.264 720p MP4.
 * El API confía en `duration_ms` del cliente, así que aquí se respeta el máximo. Lógica pura (VideoLimitsTest);
 * la compresión con Media3 está en [VideoPrep].
 */
object VideoLimits {
    const val STORY_MAX_MS = 30_000
    const val CHAT_MAX_MS = ChatBodies.VIDEO_MAX_MS
    /** Lo que acepta el API. */
    const val MAX_BYTES = 50L * 1024 * 1024
    /** Lado corto del video exportado (720p, respeta la orientación). */
    const val SHORT_SIDE = 720
    /** ~3.5 Mbps: 60 s caben de sobra en 50 MB. */
    const val VIDEO_BITRATE = 3_500_000
    /** Lado largo del póster y su calidad JPEG. */
    const val POSTER_MAX_SIDE = 1280
    const val POSTER_QUALITY = 80

    /** Hasta dónde exportar: lo que dure, o el máximo si dura más (null = no se sabe, se recorta al máximo). */
    fun clipEndMs(durationMs: Long?, maxMs: Int): Long = if (durationMs != null && durationMs in 1 until maxMs) durationMs else maxMs.toLong()

    /** Si hay que recortar. */
    fun needsTrim(durationMs: Long?, maxMs: Int): Boolean = durationMs == null || durationMs > maxMs

    /** Duración en ms que se manda al API (recortada al máximo, al menos 1). */
    fun durationMs(seconds: Double, maxMs: Int): Int {
        if (!seconds.isFinite() || seconds <= 0) return 1
        return (seconds * 1000).roundToInt().coerceIn(1, maxMs)
    }

    /** Lado corto al que se reduce (null = ya es 720p o menos: no se agranda). */
    fun shortSideTarget(width: Int, height: Int): Int? {
        val short = minOf(width, height)
        return if (short > SHORT_SIDE) SHORT_SIDE else null
    }

    /**
     * Tamaño de salida (ya derecho) con el lado corto en 720 y lados pares; null = no hace falta reducir.
     * `width`/`height` son los que se ven (con la rotación ya aplicada).
     */
    fun scaledSize(width: Int, height: Int): Pair<Int, Int>? {
        val target = shortSideTarget(width, height) ?: return null
        val scale = target.toDouble() / minOf(width, height)
        fun even(v: Double) = maxOf(2, (v / 2).roundToInt() * 2)
        return even(width * scale) to even(height * scale)
    }

    /** El archivo cabe en lo que acepta el API. */
    fun fits(bytes: Long): Boolean = bytes in 1..MAX_BYTES
}
