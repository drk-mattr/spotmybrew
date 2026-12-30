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
import com.spotmybrew.app.data.StoryLogic
import com.spotmybrew.app.data.StoryRail
import com.spotmybrew.app.data.StorySession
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
 * Stories y destacadas (contrato v7 §3, v8 §1): storyViewer (`--es user ana|caro|rafa`), storyViewers, destacar,
 * storyCamera, storyEditor, archive, highlights (tu perfil), userHighlights (perfil de @ana), newHighlight,
 * openHighlight, editHighlight.
 * Tienda (Google Play): rate (Calificar sin foto). Explorar y Mapa se abren desde la barra; sus lugares de ejemplo están en
 * Guadalajara (`adb emu geo fix -103.3745 20.6676`).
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
            "storyViewer", "storyViewers", "destacar" -> {
                val who = if (extras.getString("screen") == "storyViewer") extras.getString("user") ?: "ana" else "rafa"
                if (extras.getString("screen") == "storyViewers") session.debugStoryFlag = "viewers"
                if (extras.getString("screen") == "destacar") session.debugStoryFlag = "destacar"
                val rail = apiJson.decodeFromString(StoryRail.serializer(), MockApi.rail())
                val groups = StoryLogic.live(rail.items, me = 1)
                val index = groups.indexOfFirst { it.user.username == who }.coerceAtLeast(0)
                session.storyViewer = StorySession(groups, StoryLogic.Position(index, StoryLogic.startIndex(groups[index])))
            }
            "storyCamera" -> {
                session.debugCameraImage = MockPhotos.bitmap(4, beer = true, w = 900, h = 1600)
                session.composingStory = true
            }
            "storyEditor" -> {
                session.debugStoryPhoto = MockPhotos.bitmap(2, beer = false, w = 1080, h = 1920)
                session.debugCameraImage = MockPhotos.bitmap(4, beer = true, w = 900, h = 1600)
                session.debugStoryFlag = "storyEditor"
                session.composingStory = true
            }
            "archive" -> session.debugRoutes = listOf("perfil", "stories/archivo")
            "highlights" -> session.debugRoutes = listOf("perfil")
            "userHighlights" -> session.debugRoutes = listOf("user/ana")
            "newHighlight", "openHighlight", "editHighlight" -> {
                session.debugStoryFlag = extras.getString("screen")
                session.debugRoutes = listOf("perfil")
            }
            // 1.5.0 (contratos v8–v10).
            "profile" -> session.debugRoutes = listOf("perfil")
            "otherProfile" -> session.debugRoutes = listOf("user/${extras.getString("user") ?: "ana"}")
            "lockedProfile" -> session.debugRoutes = listOf("user/sofi")
            "suggestions" -> session.debugRoutes = listOf("sugerencias")
            "peopleSearch" -> session.debugRoutes = listOf("personas")
            "notifications" -> session.debugRoutes = listOf("avisos")
            // 1.7.0 (contrato v12): `--ei checkin 5` es tuya.
            "checkin", "editCheckin" -> {
                val id = extras.getInt("checkin", 5)
                session.debugRoutes = listOf("checkin/$id?comments=false&cafeId=2")
                if (extras.getString("screen") == "editCheckin") session.editingCheckin = apiJson.decodeFromString(
                    Checkin.serializer(), MockApi.checkin(5, "rafa", 4.0, "Flat white de la casa", "Muy buen lugar para trabajar.", 2, 30, photo = 2),
                )
            }
            "requests" -> session.debugRoutes = listOf("avisos", "solicitudes")
            "blocked" -> session.debugRoutes = listOf("perfil", "ajustes", "bloqueadas")
            "settings" -> {
                extras.getString("flag")?.let { session.debugFlags.add(it) }
                session.debugRoutes = listOf("perfil", "ajustes")
            }
            "share" -> session.debugShare = apiJson.decodeFromString(Checkin.serializer(), MockApi.checkin(1, "ana", 4.5, "Latte", "El arte latte bien bonito.", 2, 12, photo = 1))
            "rate" -> session.debugRoutes = listOf("rate?name=Café%20La%20Mesa&address=&cafeId=2&placeId=&kind=coffee")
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

    /** Video de ejemplo: cache/mock/story.mp4 si lo pusiste (adb + run-as); si no, una URL que falla y se ve el póster. */
    fun videoUrl(): String = File(dir, "story.mp4").takeIf { it.exists() }?.let { "file://" + it.absolutePath } ?: "https://example.invalid/story.mp4"

    /** Fotos verticales 9:16 para stories (se generan al pedirlas). */
    fun storyUrl(i: Int, beer: Boolean): String {
        val file = File(dir, "s${i % 8}${if (beer) "b" else "c"}.jpg")
        if (!file.exists()) file.outputStream().use { bitmap(i, beer, 720, 1280).compress(Bitmap.CompressFormat.JPEG, 82, it) }
        return "file://" + file.absolutePath
    }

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
        "unread_notifications":2,"avatar_url":null,"admin":false,"locale":"es","comments_enabled":true,"unread_messages":1,
        "invite_url":"https://spotmybrew.com/i/rafa","invited_count":3,"private":true,"pending_follow_requests":2}"""

    fun checkin(id: Int, user: String, rating: Double, drink: String?, note: String?, cafe: Int, minutesAgo: Int, photo: Int? = null): String {
        val (name, kind) = cafes[cafe] ?: ("Café" to "coffee")
        return """{"id":$id,"rating":$rating,"drink":${q(drink)},"note":${q(note)},"photo_url":${photo?.let { q(MockPhotos.url(it, kind == "beer")) } ?: "null"},
            "photos":[${photo?.let { n -> (0 until if (id == 1) 3 else 1).joinToString(",") { """{"id":"${id * 10 + it}","url":${q(MockPhotos.url((n + it - 1) % 4 + 1, kind == "beer"))}}""" } }.orEmpty()}],
            "edited_at":${if (id == 5) "\"${at(3.0)}\"" else "null"},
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
                message(10, 1, "ana", 60 * 28.0, body = "¿Ya fuiste al café nuevo del centro?"),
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

    // MARK: Stories y destacadas (mismos datos que DebugV8.swift de iOS, más o menos)

    private val deletedStories = mutableSetOf<Int>()
    private val deletedHighlights = mutableSetOf<Int>()
    private val highlightTitles = mutableMapOf(1 to "Cafés favoritos", 2 to "Cervezas", 3 to "Viaje a CDMX")
    private val highlightItems = mutableMapOf(1 to mutableListOf(101, 103, 104), 2 to mutableListOf(102, 105), 3 to mutableListOf(106))
    private val highlightOrder = mutableListOf(1, 2, 3)

    private fun story(
        id: Int, who: String, minutesAgo: Double, image: Int, beer: Boolean = false, viewed: Boolean = false, caption: String? = null,
        cafe: Int? = null, drink: String? = null, video: Boolean = false, expired: Boolean = false, views: Int? = null,
    ): String {
        val (cafeName, kind) = cafe?.let { cafes[it] } ?: (null to null)
        val mine = who == "rafa"
        val ids = highlightItems.filterKeys { it !in deletedHighlights }.filterValues { id in it }.keys.sorted()
        return """{"id":$id,"user":${short(who)},"media_type":"${if (video) "video" else "photo"}",
            "media_url":${if (video) q(MockPhotos.videoUrl()) else q(MockPhotos.storyUrl(image, beer))},
            "poster_url":${if (video) q(MockPhotos.storyUrl(image, beer)) else "null"},"duration_ms":${if (video) 12000 else "null"},
            "caption":${q(caption)},"cafe":${cafe?.let { """{"id":$it,"name":"$cafeName","kind":"$kind"}""" } ?: "null"},"drink":${q(drink)},
            "created_at":"${at(minutesAgo)}","expires_at":"${at(minutesAgo - 24 * 60)}","viewed":$viewed,
            "views_count":${if (mine) views ?: 0 else "null"},"expired":$expired${if (mine) ""","highlight_ids":$ids""" else ""}}"""
    }

    private fun liveStories(who: String): List<String> = when (who) {
        "rafa" -> listOf(story(90, "rafa", 95.0, 1, caption = "Primer café del día ☕", cafe = 2, drink = "Flat white", views = 14))
        "ana" -> listOf(
            story(91, "ana", 300.0, 0, viewed = true, cafe = 1, drink = "Cold brew"),
            story(92, "ana", 40.0, 6, caption = "Este latte está brutal", cafe = 2, drink = "Latte"),
        )
        "beto" -> listOf(story(93, "beto", 120.0, 3, beer = true, caption = "Viernes de IPA 🍺", cafe = 11, drink = "IPA"))
        "caro" -> listOf(story(94, "caro", 200.0, 5, video = true, caption = "Así se hace un V60"))
        "luis" -> listOf(story(95, "luis", 600.0, 7, beer = true, viewed = true, cafe = 12))
        else -> emptyList()
    }.filter { s -> deletedStories.none { s.startsWith("{\"id\":$it,") } }

    fun rail(): String {
        val groups = listOf("rafa", "ana", "beto", "caro", "luis").mapNotNull { who ->
            val items = liveStories(who)
            if (items.isEmpty()) null else """{"user":${short(who)},"stories":[${items.joinToString(",")}],"has_unseen":${who != "rafa" && items.any { it.contains("\"viewed\":false") }}}"""
        }
        return """{"items":[${groups.joinToString(",")}]}"""
    }

    private fun archiveStories(): List<String> = listOf(
        story(101, "rafa", 60 * 30.0, 1, caption = "Domingo de pan dulce", cafe = 2, drink = "Café de olla", expired = true, views = 22),
        story(102, "rafa", 60 * 34.0, 3, beer = true, cafe = 11, drink = "Stout", expired = true, views = 9),
        story(103, "rafa", 60 * 52.0, 0, expired = true, views = 31),
        story(104, "rafa", 60 * 54.0, 6, caption = "Latte art nivel 100", cafe = 1, expired = true, views = 18),
        story(105, "rafa", 60 * 80.0, 5, beer = true, cafe = 12, drink = "Lager", expired = true, views = 12),
        story(106, "rafa", 60 * 24 * 6.0, 2, caption = "Café en Coyoacán", expired = true, views = 40),
        story(107, "rafa", 60 * 24 * 9.0, 4, video = true, expired = true, views = 7),
    ).filter { s -> deletedStories.none { s.startsWith("{\"id\":$it,") } }

    private fun storyById(id: Int): String? = (liveStories("rafa") + archiveStories()).firstOrNull { it.startsWith("{\"id\":$id,") }

    private fun highlight(id: Int): String {
        val items = highlightItems[id].orEmpty().filter { it !in deletedStories }
        val cover = items.firstOrNull()
        val coverUrl = cover?.let { c -> storyById(c)?.let { s -> Regex("\"(poster_url|media_url)\":\"(file://[^\"]+)\"").find(s)?.groupValues?.get(2) } }
        return """{"id":$id,"title":${q(highlightTitles[id])},"cover_story_id":${cover ?: "null"},"cover_url":${q(coverUrl)},"stories_count":${items.size},"updated_at":"${at(60.0)}"}"""
    }

    private fun viewers(): String {
        val list = listOf("ana" to 12.0, "beto" to 25.0, "caro" to 31.0, "luis" to 50.0, "dani" to 64.0, "pau" to 80.0, "sofi" to 91.0)
        return """{"items":[${list.joinToString(",") { (n, m) -> """{"user":${short(n)},"viewed_at":"${at(m)}"}""" }}],"next_before":null,"views_count":14}"""
    }

    private val follows = mutableMapOf("ana" to "following", "beto" to "following", "sofi" to "none", "misa" to "none")
    private val blocked = mutableSetOf("misa", "luis")

    /** Perfil: @sofi es privada y no la sigues (candado); @rafa eres tú. */
    private fun profile(name: String, extra: String = ""): String {
        val me = name == "rafa"
        val status = follows[name] ?: "following"
        val private = name == "sofi" || me
        val locked = name == "sofi" && status != "following"
        val tail = if (me) "" else ""","follow_status":"$status","locked":$locked"""
        return """{"id":${userId(name)},"username":"$name","display_name":"${if (me) "Rafael" else display(name)}","avatar_url":${if (name == "ana") q(MockPhotos.url(1, false)) else "null"},
            "checkins_count":${if (me) 42 else 27},"cafes_count":${if (me) 18 else 11},"following_count":${if (me) 12 else 40},"followers_count":${if (me) 31 else 58},
            "following":${!me && status == "following"},"blocked":${name in blocked && !me},"follows_you":${name == "ana"},
            "private":$private$tail$extra}"""
    }

    private fun suggestions(): String {
        val items = listOf(
            Triple("dani", "friends_of_friends", """"mutuals_count":3,"mutuals":[${short("ana")},${short("beto")}]"""),
            Triple("pau", "friends_of_friends", """"mutuals_count":1,"mutuals":[${short("caro")}]"""),
            Triple("sofi", "popular", """"mutuals_count":0,"mutuals":[]"""),
            Triple("caro", "same_places", """"mutuals_count":0,"mutuals":[]"""),
            Triple("luis", "nearby", """"mutuals_count":0,"mutuals":[]"""),
        )
        return """{"items":[${items.joinToString(",") { (n, r, m) ->
            if (n !in follows) follows[n] = "none"
            """{"user":${profile(n)},"reason":"$r",$m}"""
        }}]}"""
    }

    private val requests = mutableListOf(12 to "pau", 11 to "dani")

    /** Contrato v12: avisos borrados, comentarios corregidos y la calificación editada. */
    private val deletedNotifications = mutableSetOf<Int>()
    private val editedComments = mutableMapOf<Int, String>()
    private val deletedComments = mutableSetOf<Int>()
    private var editedCheckin: String? = null

    private fun comments(): List<String> = listOf(
        Triple(71, "beto", "The coffee here is really good and the staff is very friendly"),
        Triple(72, "caro", "Yo pedí el cortado y también muy bien."),
        Triple(73, "rafa", "Vamos el sábado, yo invito."),
    ).filter { it.first !in deletedComments }.map { (id, who, text) -> comment(id, who, text) }

    private fun comment(id: Int, who: String, text: String) =
        """{"id":$id,"body":${q(editedComments[id] ?: text)},"created_at":"${at(40.0 - id % 70)}","edited_at":${if (id in editedComments) "\"${at(0.0)}\"" else "null"},
            "can_edit":${who == "rafa"},"can_delete":${who == "rafa"},"mentions":[],"user":${short(who)}}"""

    private fun notifications(): String {
        val items = mutableListOf<String>()
        requests.firstOrNull()?.let { (id, n) ->
            items += """{"id":301,"kind":"follow_request","created_at":"${at(14.0)}","read":false,"actor":${profile(n)},"subject":null,"follow_request_id":$id}"""
        }
        items += """{"id":302,"kind":"invite_joined","created_at":"${at(60.0 * 3)}","read":false,"actor":${profile("beto")},"subject":null}"""
        items += """{"id":303,"kind":"follow_accepted","created_at":"${at(60.0 * 20)}","read":true,"actor":${profile("caro")},"subject":null}"""
        items += """{"id":304,"kind":"like","created_at":"${at(60.0 * 26)}","read":true,"actor":${profile("ana")},
            "subject":{"type":"checkin","id":1,"cafe":{"id":2,"name":"Café La Mesa","kind":"coffee"},"drink":"Latte","photo_url":${q(MockPhotos.url(1, false))}}}"""
        val left = items.filterNot { json -> deletedNotifications.any { json.startsWith("{\"id\":$it,") } }
        return """{"items":[${left.joinToString(",")}],"next_before":null,"unread_count":0}"""
    }

    private fun stories(method: String, p: List<String>, body: JsonObject?): Pair<Int, String>? {
        when {
            // Subidas: POST /v1/uploads y el PUT "a R2".
            p == listOf("uploads") && method == "POST" -> return 200 to """{"signed_id":"mock-${nextId++}","direct_upload":{"url":"https://r2.example.invalid/put","headers":{}}}"""
            p == listOf("put") && method == "PUT" -> return 200 to ""
            p == listOf("stories") && method == "GET" -> return 200 to rail()
            p == listOf("stories") && method == "POST" -> return 201 to story(nextId++, "rafa", 0.0, 2, caption = body?.get("caption")?.jsonPrimitive?.contentOrNull)
            p == listOf("me", "stories", "archive") -> return 200 to """{"items":[${archiveStories().joinToString(",")}],"next_before":null}"""
            p.size == 3 && p[0] == "users" && p[2] == "stories" -> return 200 to """{"items":[${liveStories(p[1]).joinToString(",")}]}"""
            p.size == 3 && p[0] == "users" && p[2] == "highlights" -> {
                val ids = if (p[1] == "rafa" || p[1] == "ana") highlightOrder.filter { it !in deletedHighlights } else emptyList()
                return 200 to """{"items":[${ids.joinToString(",") { highlight(it) }}]}"""
            }
            p.size == 2 && p[0] == "users" && p[1] != "search" -> return 200 to profile(p[1])
            p.size == 3 && p[0] == "users" && p[2] == "checkins" && p[1] == "sofi" && follows["sofi"] != "following" ->
                return 403 to """{"error":"Esta cuenta es privada","code":"private_account"}"""
            p.size == 3 && p[0] == "users" && p[2] == "checkins" -> {
                // Con un repost (la línea "↻ Reposteaste" / "↻ @x reposteó" va arriba de la tarjeta en el perfil).
                val repost = checkin(5, "beto", 5.0, "IPA", "La Lupulosa recién salida. Brutal.", 11, 90, photo = 3).dropLast(1) +
                    ""","reposted_by":${short(p[1])},"feed_id":"r5"}"""
                val photos = (6..12).joinToString(",") { i -> checkin(i, p[1], 4.0 + (i % 2) * 0.5, if (i % 2 == 0) "Cappuccino" else "Stout", null, if (i % 2 == 0) 1 else 12, 60 * i * 5, photo = i) }
                return 200 to """{"items":[${checkin(1, p[1], 4.5, "Latte", "El arte latte bien bonito.", 2, 12, photo = 1)},$repost,
                ${checkin(4, p[1], 4.0, "IPA", null, 11, 600, photo = 3)},$photos],"next_cursor":null}"""
            }
            p == listOf("me", "favorites") -> return 200 to """{"cafes":[],"drinks":[]}"""
            p.size >= 2 && p[0] == "stories" -> {
                val id = p[1].toIntOrNull() ?: return null
                when (p.getOrNull(2)) {
                    null -> if (method == "DELETE") { deletedStories += id; return 204 to "" } else return storyById(id)?.let { 200 to it }
                    "view" -> return 200 to """{"viewed":true,"viewed_at":"${at(0.0)}"}"""
                    "viewers" -> return 200 to viewers()
                    "reply" -> return 201 to message(nextId++, 1, "rafa", 0.0, "story_reply", body?.get("body")?.jsonPrimitive?.contentOrNull, story = true)
                }
            }
            p == listOf("highlights") && method == "POST" -> {
                val id = (highlightTitles.keys.maxOrNull() ?: 0) + 1
                highlightTitles[id] = body?.get("title")?.jsonPrimitive?.contentOrNull ?: "Nueva"
                highlightItems[id] = body?.get("story_ids")?.jsonArray?.mapNotNull { it.jsonPrimitive.contentOrNull?.toIntOrNull() }.orEmpty().toMutableList()
                highlightOrder.add(0, id)
                return 201 to highlight(id)
            }
            p == listOf("me", "highlights", "order") -> {
                val ids = body?.get("ids")?.jsonArray?.mapNotNull { it.jsonPrimitive.contentOrNull?.toIntOrNull() }.orEmpty()
                highlightOrder.removeAll(ids); highlightOrder.addAll(0, ids)
                return 200 to """{"ok":true}"""
            }
            p.size == 2 && p[0] == "highlights" -> {
                val id = p[1].toIntOrNull() ?: return null
                when (method) {
                    "DELETE" -> { deletedHighlights += id; return 204 to "" }
                    "PATCH" -> {
                        body?.get("title")?.jsonPrimitive?.contentOrNull?.let { highlightTitles[id] = it }
                        val items = highlightItems.getOrPut(id) { mutableListOf() }
                        body?.get("remove_story_ids")?.jsonArray?.forEach { e -> e.jsonPrimitive.contentOrNull?.toIntOrNull()?.let { items.remove(it) } }
                        body?.get("add_story_ids")?.jsonArray?.forEach { e -> e.jsonPrimitive.contentOrNull?.toIntOrNull()?.let { if (it !in items) items.add(it) } }
                        return 200 to highlight(id)
                    }
                    else -> {
                        val items = highlightItems[id].orEmpty().filter { it !in deletedStories }.mapNotNull { storyById(it) }
                        return 200 to """{"highlight":${highlight(id)},"stories":[${items.joinToString(",")}]}"""
                    }
                }
            }
        }
        return null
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

    /** Lugares de ejemplo para Explorar y Mapa (centro de Guadalajara). */
    private class Spot(val id: Int, val name: String, val kind: String, val rating: Double, val count: Int, val meters: Int, val lat: Double, val lng: Double, val photo: Int? = null)

    private val spots = listOf(
        Spot(2, "Café La Mesa", "coffee", 4.8, 121, 220, 20.6692, -103.3761, photo = 1),
        Spot(1, "Tostador Norte", "coffee", 4.6, 89, 540, 20.6719, -103.3710),
        Spot(21, "Grano Fino", "coffee", 4.4, 46, 910, 20.6630, -103.3812),
        Spot(22, "Barra Lenta", "coffee", 4.2, 31, 1300, 20.6752, -103.3832),
        Spot(11, "Cervecería Lupulosa", "beer", 4.7, 97, 350, 20.6658, -103.3718, photo = 3),
        Spot(12, "Patio Cervecero", "beer", 4.5, 64, 780, 20.6607, -103.3731),
        Spot(23, "La Malta", "beer", 4.3, 38, 1100, 20.6700, -103.3851),
    )

    private fun spots(kind: String?): String = spots.filter { kind == null || it.kind == kind }.mapIndexed { i, s ->
        """{"id":${s.id},"kind":"${s.kind}","name":"${s.name}","lat":${s.lat},"lng":${s.lng},"rating_avg":${s.rating},"checkins_count":${s.count},
            "distance_m":${s.meters},"rank":${i + 1},"score":${s.rating},"favorited":${s.id == 2},"city_name":"Guadalajara","country_code":"MX",
            "photo_url":${s.photo?.let { q(MockPhotos.url(it, s.kind == "beer")) } ?: "null"}}"""
    }.joinToString(",")

    private fun route(method: String, p: List<String>, query: Map<String, String?>, body: JsonObject?): Pair<Int, String>? {
        stories(method, p, body)?.let { return it }
        when {
            p == listOf("me") && method == "PATCH" -> return 200 to me
            p == listOf("me") -> return 200 to me.replace("\"pending_follow_requests\":2", "\"pending_follow_requests\":${requests.size}")
            p == listOf("me", "settings") -> return 200 to """{"locale":"es","comments_enabled":true,"push":{"nearby":false}}"""
            p == listOf("suggestions") -> return 200 to suggestions()
            p.size == 3 && p[0] == "suggestions" && p[2] == "dismiss" -> return 200 to """{"ok":true}"""
            p == listOf("me", "follow_requests") ->
                return 200 to """{"items":[${requests.joinToString(",") { (id, n) -> """{"id":$id,"user":${profile(n)},"created_at":"${at(14.0 + id)}"}""" }}],"next_before":null}"""
            p.size == 4 && p[0] == "me" && p[1] == "follow_requests" -> {
                val id = p[2].toIntOrNull()
                val who = requests.firstOrNull { it.first == id }?.second
                requests.removeAll { it.first == id }
                return 200 to (if (p[3] == "approve") """{"ok":true,"user":${profile(who ?: "pau")}}""" else """{"ok":true}""")
            }
            p == listOf("me", "blocks") ->
                return 200 to """{"items":[${blocked.joinToString(",") { n -> """{"user":${profile(n)},"blocked_at":"${at(60.0 * 24 * 3)}"}""" }}],"next_before":null}"""
            p.size == 3 && p[0] == "users" && p[2] == "block" -> {
                if (method == "DELETE") blocked.remove(p[1]) else blocked.add(p[1])
                return 200 to profile(p[1])
            }
            p.size == 3 && p[0] == "users" && p[2] == "follow" -> {
                val name = p[1]
                val status = if (method == "DELETE") "none" else if (name == "sofi") "requested" else "following"
                follows[name] = status
                return (if (method == "DELETE") 200 else 201) to profile(name, ""","status":"$status"""")
            }
            p == listOf("notifications", "unread_count") -> return 200 to """{"unread_count":2}"""
            p.firstOrNull() == "notifications" && method == "DELETE" -> {
                if (p.size == 2) p[1].toIntOrNull()?.let { deletedNotifications += it } else deletedNotifications += 301..304
                return 200 to """{"unread_count":0}"""
            }
            p == listOf("notifications") -> return 200 to notifications()
            p == listOf("feed") -> return 200 to """{"items":[${checkin(1, "ana", 4.5, "Latte", "El arte latte bien bonito.", 2, 12, photo = 1)},
                ${checkin(2, "beto", 5.0, "IPA", "La Lupulosa recién salida. Brutal.", 11, 50, photo = 3)},
                ${checkin(3, "caro", 4.0, "Cold brew", null, 1, 180, photo = 4)}],"next_cursor":null,"area_name":"Guadalajara"}"""
            p == listOf("users", "search") -> return 200 to users(query["q"])
            p.size == 3 && p[0] == "checkins" && p[2] == "comments" -> {
                if (method == "POST") return 201 to comment(++nextId, "rafa", body?.get("body")?.jsonPrimitive?.contentOrNull.orEmpty())
                return 200 to """{"items":[${comments().joinToString(",")}],"next_before":null}"""
            }
            p.size == 2 && p[0] == "comments" -> {
                val id = p[1].toIntOrNull() ?: 0
                if (method == "DELETE") { deletedComments += id; return 204 to "" }
                editedComments[id] = body?.get("body")?.jsonPrimitive?.contentOrNull.orEmpty()
                return 200 to comment(id, "rafa", "")
            }
            // `-checkin 5`: una calificación tuya, para probar "Editar".
            p == listOf("checkins", "5") -> {
                if (method == "PATCH") editedCheckin = checkin(
                    5, "rafa", body?.get("rating")?.jsonPrimitive?.contentOrNull?.toDoubleOrNull() ?: 4.0, body?.get("drink")?.jsonPrimitive?.contentOrNull?.ifEmpty { null },
                    body?.get("note")?.jsonPrimitive?.contentOrNull?.ifEmpty { null }, 2, 30, photo = 2,
                )
                val mine = editedCheckin ?: checkin(5, "rafa", 4.0, "Flat white de la casa", "Muy buen lugar para trabajar.", 2, 30, photo = 2)
                return 200 to if (method == "PATCH") """{"checkin":$mine}""" else mine
            }
            p.size == 2 && p[0] == "checkins" -> return 200 to checkin(p[1].toIntOrNull() ?: 1, "ana", 4.5, "Latte", "El arte latte bien bonito.", 2, 12, photo = 1)
            p.size == 3 && p[0] == "checkins" && p[2] == "share" -> return 201 to """{"conversation_ids":[1]}"""
            p == listOf("cafes", "top") -> return 200 to """{"items":[${spots(query["kind"] ?: "coffee")}],"area_name":"Guadalajara"}"""
            p == listOf("cafes", "map") -> return 200 to """{"items":[${spots(query["kind"])}]}"""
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
