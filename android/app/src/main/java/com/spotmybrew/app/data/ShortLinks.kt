package com.spotmybrew.app.data

import kotlinx.coroutines.withTimeoutOrNull
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

/** Link corto `https://spotmybrew.com/s/<code>` (cuenta los clics) y el link público al que lleva. */
@Serializable
data class ShortLink(val code: String, val url: String, val path: String)

/** POST /v1/links: el destino como ruta ("/cafeterias/<slug>?checkin=…", "/i/<username>"); canal = la app. */
fun shortLinkBody(url: String): JsonObject {
    val uri = runCatching { java.net.URI(url) }.getOrNull()
    val path = uri?.rawPath.orEmpty() + (uri?.rawQuery?.let { "?$it" } ?: "")
    return buildJsonObject {
        put("path", path.ifEmpty { url })
        put("channel", "android")
    }
}

/** POST /v1/links/:code/open: cuenta el clic como abierto en la app. */
fun openShortLinkBody(): JsonObject = buildJsonObject {
    put("via", "app")
    put("platform", "android")
}

object ShortLinks {
    private val cache = java.util.concurrent.ConcurrentHashMap<String, String>()

    /** `/s/<code>` de spotmybrew.com → code; cualquier otro link → null. */
    fun code(url: String?): String? {
        val uri = url?.let { runCatching { java.net.URI(it.trim()) }.getOrNull() } ?: return null
        if (uri.scheme?.lowercase() != "https" && uri.scheme?.lowercase() != "http") return null
        val host = uri.host?.lowercase() ?: return null
        if (host != Invite.HOST && host != "www.${Invite.HOST}") return null
        val parts = (uri.path ?: "").split('/').filter { it.isNotEmpty() }
        if (parts.size != 2 || parts[0] != "s") return null
        return parts[1].takeIf { c -> c.length in 4..12 && c.all { it.code < 128 && it.isLetterOrDigit() } }
    }

    /**
     * El corto de un link público para compartirlo; si el API no contesta pronto, el mismo link largo (compartir
     * nunca se queda esperando).
     */
    suspend fun shorten(api: SpotMyBrewApi, url: String, timeoutMs: Long = 2500): String {
        cache[url]?.let { return it }
        val short = withTimeoutOrNull(timeoutMs) { runCatching { api.createShortLink(shortLinkBody(url)).url }.getOrNull() }
        return short?.also { cache[url] = it } ?: url
    }
}
