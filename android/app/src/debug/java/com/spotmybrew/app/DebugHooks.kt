package com.spotmybrew.app

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.os.Handler
import android.os.Looper
import com.spotmybrew.app.data.CheckinUser
import com.spotmybrew.app.data.Me
import com.spotmybrew.app.data.PhotoAdjustments
import com.spotmybrew.app.data.PhotoEdit
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.data.Checkin
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import okhttp3.Interceptor
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.Protocol
import okhttp3.Response
import okhttp3.ResponseBody.Companion.toResponseBody
import okio.Buffer
import java.io.File
import java.time.Instant

/**
 * Solo en debug: con `--ez mock true` el app responde con datos de ejemplo (sin backend ni cuenta real) y
 * `--es screen <nombre>` abre directo una pantalla. Sirve para capturas y para revisar el diseño (como `-mock YES` de iOS).
 *
 *     adb shell am start -n com.spotmybrew.app/.MainActivity --ez mock true --es screen chat --ei conversation 2
 *
 * Pantallas: feed, filters (`--es filter espresso`, `--ez adjust true`), inbox (`--es folder strangers`),
 * chat (`--ei conversation 1|2|3`, `--ez typing true`), chatInfo, newConversation, share.
 */
object DebugHooks {
    @Volatile
    var mock: Boolean = false
        private set

    fun interceptor(): Interceptor = Interceptor { chain ->
        if (!mock) chain.proceed(chain.request()) else MockApi.respond(chain)
    }

    fun configure(activity: Activity, intent: Intent?, session: Session) {
        val extras = intent?.extras ?: return
        if (!extras.getBoolean("mock")) return
        mock = true
        MockPhotos.prepare(activity.cacheDir)
        session.languageChosen()
        session.signedIn(apiJson.decodeFromString(Me.serializer(), MockApi.me))
        val conversation = extras.getInt("conversation", 0)
        when (extras.getString("screen") ?: "feed") {
            "inbox" -> session.debugRoutes = listOf(if (extras.getString("folder") == "strangers") "mensajes?folder=strangers" else "mensajes")
            "chat" -> {
                val id = conversation.takeIf { it > 0 } ?: 1
                session.debugRoutes = listOf("mensajes", "chat/$id")
                if (extras.getBoolean("typing")) {
                    Handler(Looper.getMainLooper()).postDelayed({
                        session.chat.simulateTyping(id, CheckinUser(MockApi.userId("ana"), if (id == 2) "caro" else "ana"))
                    }, 1200)
                }
            }
            "chatInfo" -> {
                val id = conversation.takeIf { it > 0 } ?: 2
                session.debugRoutes = listOf("mensajes", "chat/$id", "chat/$id/info")
            }
            "newConversation" -> session.debugRoutes = listOf("mensajes", "mensajes/nuevo")
            "share" -> session.debugShare = apiJson.decodeFromString(Checkin.serializer(), MockApi.checkin(1, "ana", 4.5, "Latte", "El arte latte bien bonito.", 2, 12, photo = 1))
            "filters" -> {
                val adjust = extras.getBoolean("adjust")
                session.debugPhoto = MockPhotos.bitmap(1, beer = false, w = 1200, h = 1600) to PhotoEdit(
                    filterId = extras.getString("filter") ?: "original",
                    adjustments = if (adjust) PhotoAdjustments(brightness = 0.2, contrast = 0.1, warmth = 0.35, saturation = -0.15) else PhotoAdjustments.ZERO,
                )
                session.debugRoutes = listOf("rate?name=Café%20La%20Mesa&address=&cafeId=2&placeId=&kind=coffee")
            }
        }
    }
}

/** Fotos de ejemplo generadas en el teléfono (sin red): un degradado con taza o tarro. */
internal object MockPhotos {
    private var dir: File? = null

    fun prepare(cache: File) {
        val folder = File(cache, "mock").apply { mkdirs() }
        dir = folder
        for (i in 0 until 8) for (beer in listOf(false, true)) {
            val file = File(folder, "$i${if (beer) "b" else "c"}.jpg")
            if (!file.exists()) file.outputStream().use { bitmap(i, beer, 800, 800).compress(Bitmap.CompressFormat.JPEG, 82, it) }
        }
    }

    fun url(i: Int, beer: Boolean): String = "file://" + File(dir, "${i % 8}${if (beer) "b" else "c"}.jpg").absolutePath

    fun bitmap(index: Int, beer: Boolean, w: Int, h: Int): Bitmap {
        val palettes = listOf(
            0xFF6B3A1F to 0xFF2A1A10, 0xFFC27A3A to 0xFF4A2614, 0xFF3D5A4A to 0xFF1C241E, 0xFF8A4B2A to 0xFF24140C,
            0xFFB8862E to 0xFF3A2408, 0xFF5B3B5E to 0xFF1E1420, 0xFFD49A5A to 0xFF5A3418, 0xFF2F4A5C to 0xFF121C24,
        )
        val (top, bottom) = palettes[Math.floorMod(index, palettes.size)]
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.shader = LinearGradient(0f, 0f, w * 0.3f, h.toFloat(), top.toInt(), bottom.toInt(), Shader.TileMode.CLAMP)
        c.drawRect(0f, 0f, w.toFloat(), h.toFloat(), p)
        p.shader = null
        p.color = 0x8C1A120C.toInt()
        c.drawRect(0f, h * 0.68f, w.toFloat(), h.toFloat(), p)
        val s = minOf(w, h).toFloat()
        val cx = w * (0.42f + (index % 3) * 0.08f)
        val cy = h * 0.5f
        if (beer) {
            p.color = 0xFFF2A93B.toInt()
            c.drawRoundRect(RectF(cx - s * 0.16f, cy - s * 0.24f, cx + s * 0.16f, cy + s * 0.22f), s * 0.04f, s * 0.04f, p)
            p.color = 0xFFFFF3DC.toInt()
            c.drawRoundRect(RectF(cx - s * 0.17f, cy - s * 0.3f, cx + s * 0.17f, cy - s * 0.2f), s * 0.05f, s * 0.05f, p)
        } else {
            p.color = 0xFFF6EBDD.toInt()
            c.drawOval(RectF(cx - s * 0.3f, cy + s * 0.08f, cx + s * 0.3f, cy + s * 0.2f), p)
            c.drawRoundRect(RectF(cx - s * 0.2f, cy - s * 0.16f, cx + s * 0.2f, cy + s * 0.14f), s * 0.08f, s * 0.08f, p)
            p.color = 0xFF7A4526.toInt()
            c.drawOval(RectF(cx - s * 0.17f, cy - s * 0.16f, cx + s * 0.17f, cy - s * 0.08f), p)
            p.color = 0xFFE9D3B8.toInt()
            c.drawOval(RectF(cx - s * 0.07f, cy - s * 0.14f, cx + s * 0.07f, cy - s * 0.1f), p)
        }
        return bmp
    }
}

/** Respuestas de ejemplo del API (mismos datos que el modo de ejemplo de iOS: DebugChat.swift). */
internal object MockApi {
    private val people = listOf(
        "ana" to "Ana Robles", "beto" to "Beto Ruiz", "caro" to "Carolina Vega", "luis" to "Luis Ochoa",
        "dani" to "Daniela Paz", "pau" to "Paulina Soto", "sofi" to "Sofía Lara", "misa" to "Misael Cruz",
    )
    private val cafes = mapOf(1 to ("Tostador Norte" to "coffee"), 2 to ("Café La Mesa" to "coffee"), 11 to ("Cervecería Lupulosa" to "beer"), 12 to ("Patio Cervecero" to "beer"))

    private val sent = mutableMapOf<Int, MutableList<String>>()
    private val deleted = mutableSetOf<Int>()
    private val moved = mutableSetOf<Int>()
    private val mutedOverride = mutableMapOf<Int, Boolean>()
    private var nextId = 900

    fun userId(name: String): Int = if (name == "rafa") 1 else 200 + (people.indexOfFirst { it.first == name }.takeIf { it >= 0 } ?: name.length * 7) * 13

    private fun display(name: String) = people.firstOrNull { it.first == name }?.second ?: name.replaceFirstChar { it.uppercase() }

    private fun at(minutes: Double): String = Instant.now().minusMillis((minutes * 60_000).toLong()).toString()

    private fun q(s: String?): String = s?.let { JsonPrimitive(it).toString() } ?: "null"

    fun short(name: String) = """{"id":${userId(name)},"username":"$name","display_name":"${display(name)}","avatar_url":null}"""

    val me = """{"id":1,"email":"rafa@example.com","username":"rafa","display_name":"Rafael","needs_username":false,"following_count":12,
        "unread_notifications":2,"avatar_url":null,"admin":false,"locale":"es","comments_enabled":true,"unread_messages":1}"""

    fun checkin(id: Int, user: String, rating: Double, drink: String?, note: String?, cafe: Int, minutesAgo: Int, photo: Int? = null): String {
        val (name, kind) = cafes[cafe] ?: ("Café" to "coffee")
        return """{"id":$id,"rating":$rating,"drink":${q(drink)},"note":${q(note)},"photo_url":${photo?.let { q(MockPhotos.url(it, kind == "beer")) } ?: "null"},
            "created_at":"${at(minutesAgo.toDouble())}","user":${short(user)},"cafe":{"id":$cafe,"name":"$name","kind":"$kind","rating_avg":4.4},
            "likes_count":${3 + id},"liked":false,"comments_count":2,"comments_enabled":true,"reposts_count":1,"reposted":false}"""
    }

    private fun message(
        id: Int, conv: Int, who: String?, minutes: Double, kind: String = "text", body: String? = null, photo: Int? = null,
        checkin: String? = null, system: String? = null, story: Boolean = false, duration: Int? = null, unavailable: Boolean = false,
    ): String {
        val del = id in deleted
        val photoUrl = photo?.let { q(MockPhotos.url(it, it % 2 == 1)) } ?: "null"
        val storyJson = if (story) """{"id":71,"user_id":1,"media_type":"photo","media_url":${q(MockPhotos.url(2, false))},"poster_url":null,"expires_at":"${at(-600.0)}"}""" else "null"
        return """{"id":$id,"conversation_id":$conv,"kind":"$kind","body":${if (del) "null" else q(body)},
            "photo_url":${if (del || kind != "photo") "null" else photoUrl},"video_url":${if (kind == "video" && !del) "\"https://example.invalid/v.mp4\"" else "null"},
            "poster_url":${if (kind == "video" && !del) photoUrl else "null"},"duration_ms":${duration ?: "null"},
            "checkin":${if (del) "null" else checkin ?: "null"},"checkin_unavailable":$unavailable,"story":$storyJson,"user":${who?.let(::short) ?: "null"},
            "system":${system?.let { """{"event":"$it","target":null}""" } ?: "null"},"created_at":"${at(minutes)}","deleted":$del}"""
    }

    private fun messages(conv: Int): List<String> {
        val items = when (conv) {
            2 -> listOf(
                message(20, 2, "rafa", 60 * 26.0, "system", "@rafa creó el grupo “Café de los viernes”", system = "created"),
                message(21, 2, "beto", 60 * 25.0, body = "¿Quién se apunta el viernes?"),
                message(22, 2, "caro", 60 * 24.9, body = "Yo! ¿A qué hora?"),
                message(23, 2, "rafa", 60 * 24.5, body = "Como a las 9 en Tostador Norte"),
                message(24, 2, "beto", 45.0, "checkin", "Miren lo que probé hoy 👇", checkin = checkin(2, "beto", 5.0, "IPA", "La Lupulosa recién salida. Brutal.", 11, 50, photo = 3)),
                message(25, 2, "caro", 30.0, "photo", photo = 4),
                message(26, 2, "caro", 29.0, body = "Así quedó el latte de hoy"),
            )
            3 -> listOf(
                message(30, 3, "pau", 90.0, body = "¡Hola! Vi tu calificación de Café La Mesa, ¿qué me recomiendas pedir?"),
                message(31, 3, "pau", 88.0, "checkin", unavailable = true),
            )
            4 -> listOf(message(40, 4, "luis", 60 * 30.0, body = "Va, nos vemos ahí"))
            else -> listOf(
                message(10, 1, "ana", 60 * 28.0, body = "¿Ya fuiste al nuevo de Zona Río?"),
                message(11, 1, "rafa", 60 * 27.9, body = "Todavía no, ¿qué tal está?"),
                message(12, 1, "ana", 60 * 27.8, body = "Muy bueno, el cold brew está brutal"),
                message(13, 1, "ana", 60 * 3.0, "checkin", checkin = checkin(1, "ana", 4.5, "Latte", "El arte latte bien bonito.", 2, 12, photo = 6)),
                message(14, 1, "ana", 60 * 2.9, "story_reply", "Jajaja yo también quiero 😍", story = true),
                message(15, 1, "rafa", 12.0, "video", photo = 6, duration = 7000),
                message(16, 1, "rafa", 11.0, body = "Mañana vamos, te aviso 🙌"),
            )
        }
        return items + sent[conv].orEmpty()
    }

    private fun member(name: String, role: String = "member") = short(name).dropLast(1) + ""","role":"$role"}"""

    private fun conversation(id: Int, all: Boolean = false): String {
        val meMember = """{"id":1,"username":"rafa","display_name":"Rafael","avatar_url":null,"role":"admin"}"""
        val last = messages(id).last()
        val muted = mutedOverride[id]
        return when (id) {
            2 -> {
                val members = (if (all) listOf(meMember) else emptyList()) + listOf("beto", "caro", "luis", "dani").map { member(it) }
                """{"id":2,"kind":"group","title":"Café de los viernes","avatar_url":null,"other_user":null,"members":[${members.joinToString(",")}],
                    "members_count":5,"last_message":$last,"unread_count":${if (sent[2] == null) 2 else 0},"folder":"inbox","muted":${muted ?: false},"role":"admin",
                    "seen_message_id":null,"created_at":"${at(60 * 26.0)}","last_message_at":"${at(29.0)}"}"""
            }
            3 -> {
                val folder = if (3 in moved || sent[3] != null) "inbox" else "strangers"
                """{"id":3,"kind":"direct","title":"Paulina Soto","avatar_url":null,"other_user":${short("pau")},
                    "members":[${((if (all) listOf(meMember) else emptyList()) + member("pau")).joinToString(",")}],"members_count":2,"last_message":$last,
                    "unread_count":${if (folder == "strangers") 1 else 0},"folder":"$folder","muted":${muted ?: false},"role":"member","seen_message_id":null,
                    "created_at":"${at(90.0)}","last_message_at":"${at(88.0)}"}"""
            }
            4 -> """{"id":4,"kind":"direct","title":"Luis Ochoa","avatar_url":null,"other_user":${short("luis")},"members":[${member("luis")}],"members_count":2,
                    "last_message":$last,"unread_count":0,"folder":"inbox","muted":${muted ?: true},"role":"member","seen_message_id":40,
                    "created_at":"${at(60 * 40.0)}","last_message_at":"${at(60 * 30.0)}"}"""
            else -> """{"id":1,"kind":"direct","title":"Ana Robles","avatar_url":null,"other_user":${short("ana")},
                    "members":[${((if (all) listOf(meMember) else emptyList()) + member("ana")).joinToString(",")}],"members_count":2,"last_message":$last,
                    "unread_count":0,"folder":"inbox","muted":${muted ?: false},"role":"member","seen_message_id":${if (sent[1] == null) 16 else 0},
                    "created_at":"${at(60 * 28.0)}","last_message_at":"${at(11.0)}"}"""
        }
    }

    private fun users(query: String?): String {
        val q = query.orEmpty().trim().removePrefix("@").lowercase()
        val found = people.filter { q.isEmpty() || it.first.contains(q) || it.second.lowercase().contains(q) }
        return """{"items":[${found.joinToString(",") { (n, d) -> """{"id":${userId(n)},"username":"$n","display_name":"$d","avatar_url":null,"following":true}""" }}]}"""
    }

    private fun route(method: String, p: List<String>, query: Map<String, String?>, body: JsonObject?): Pair<Int, String>? {
        when {
            p == listOf("me") -> return 200 to me
            p == listOf("me", "settings") -> return 200 to """{"locale":"es","comments_enabled":true,"push":{}}"""
            p == listOf("notifications", "unread_count") -> return 200 to """{"unread_count":2}"""
            p == listOf("notifications") -> return 200 to """{"items":[],"next_before":null,"unread_count":0}"""
            p == listOf("feed") -> return 200 to """{"items":[${checkin(1, "ana", 4.5, "Latte", "El arte latte bien bonito.", 2, 12, photo = 1)},
                ${checkin(2, "beto", 5.0, "IPA", "La Lupulosa recién salida. Brutal.", 11, 50, photo = 3)},
                ${checkin(3, "caro", 4.0, "Cold brew", null, 1, 180, photo = 4)}],"next_cursor":null,"area_name":"Tijuana"}"""
            p == listOf("users", "search") -> return 200 to users(query["q"])
            p.size == 2 && p[0] == "checkins" -> return 200 to checkin(p[1].toIntOrNull() ?: 1, "ana", 4.5, "Latte", "El arte latte bien bonito.", 2, 12, photo = 1)
            p.size == 3 && p[0] == "checkins" && p[2] == "share" -> return 201 to """{"conversation_ids":[1]}"""
            p.size == 3 && p[0] == "cafes" && p[2] == "drinks" -> return 200 to """{"items":[]}"""
            p == listOf("drinks", "suggest") -> return 200 to """{"items":[]}"""
            p == listOf("conversations", "unread_count") ->
                return 200 to """{"inbox":${if (sent[2] == null) 1 else 0},"strangers":${if (3 in moved || sent[3] != null) 0 else 1}}"""
            p == listOf("conversations") && method == "GET" -> {
                val folder = query["folder"] ?: "inbox"
                val ids = if (folder == "strangers") listOf(3) else listOf(2, 1, 4, 3)
                val items = ids.map { conversation(it) }.filter { it.contains("\"folder\":\"$folder\"") }
                return 200 to """{"items":[${items.joinToString(",")}],"next_cursor":null}"""
            }
            p == listOf("conversations") && method == "POST" -> {
                val ids = body?.get("user_ids")?.jsonArray.orEmpty()
                return (if (ids.size > 1) 201 else 200) to conversation(if (ids.size > 1) 2 else 1, all = true)
            }
            p.size >= 2 && p[0] == "conversations" && p[1].toIntOrNull() != null -> {
                val id = p[1].toInt()
                if (p.size == 2) {
                    if (method == "PATCH") {
                        if (body?.containsKey("folder") == true) moved += id
                        body?.get("muted")?.jsonPrimitive?.contentOrNull?.toBooleanStrictOrNull()?.let { mutedOverride[id] = it }
                    }
                    return 200 to conversation(id, all = true)
                }
                when (p[2]) {
                    "messages" -> if (method == "GET") {
                        return 200 to """{"items":[${messages(id).reversed().joinToString(",")}],"next_before":null}"""
                    } else {
                        nextId += 1
                        val kind = when {
                            body?.containsKey("checkin_id") == true -> "checkin"
                            body?.containsKey("video") == true -> "video"
                            body?.containsKey("photo") == true -> "photo"
                            else -> "text"
                        }
                        val json = message(nextId, id, "rafa", 0.0, kind, body?.get("body")?.jsonPrimitive?.contentOrNull, photo = if (kind == "text") null else 4)
                        sent.getOrPut(id) { mutableListOf() } += json
                        return 201 to json
                    }
                    "read" -> return 200 to """{"conversation_id":$id,"message_id":${body?.get("message_id") ?: 0},"unread":{"inbox":0,"strangers":${if (3 in moved) 0 else 1}}}"""
                    "members" -> return if (method == "DELETE") 204 to "" else 200 to conversation(id, all = true)
                }
            }
            p.size == 2 && p[0] == "messages" && method == "DELETE" -> {
                p[1].toIntOrNull()?.let { deleted += it }
                return 204 to ""
            }
        }
        return null
    }

    fun respond(chain: Interceptor.Chain): Response {
        val request = chain.request()
        val segments = request.url.pathSegments.filter { it.isNotEmpty() }
        val path = if (segments.firstOrNull() == "v1") segments.drop(1) else segments
        val query = request.url.queryParameterNames.associateWith { request.url.queryParameter(it) }
        val body = request.body?.let { b ->
            val buffer = Buffer()
            b.writeTo(buffer)
            runCatching { apiJson.parseToJsonElement(buffer.readUtf8()).jsonObject }.getOrNull()
        }
        val (code, json) = synchronized(this) { route(request.method, path, query, body) }
            ?: (404 to """{"error":"No disponible en el modo de ejemplo."}""")
        return Response.Builder()
            .request(request)
            .protocol(Protocol.HTTP_1_1)
            .code(code)
            .message(if (code < 300) "OK" else "Error")
            .body(json.toResponseBody("application/json".toMediaType()))
            .build()
    }
}
