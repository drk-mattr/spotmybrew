package com.spotmybrew.app.data

import android.content.Context
import com.spotmybrew.app.R
import kotlinx.serialization.Serializable
import java.net.URI

// Contrato v8 §2 y §3: sugerencias de gente a seguir, invitar amigos y links de spotmybrew.com (App Links).

/** Una sugerencia de GET /v1/suggestions. `reason` queda como texto: una razón nueva se pinta como "popular". */
@Serializable
data class Suggestion(
    val user: User,
    val reason: String? = null,
    val mutualsCount: Int? = null,
    val mutuals: List<CheckinUser> = emptyList(),
)

@Serializable
data class SuggestionsPage(val items: List<Suggestion> = emptyList())

object SuggestionLogic {
    const val FRIENDS_OF_FRIENDS = "friends_of_friends"
    const val SAME_PLACES = "same_places"
    const val NEARBY = "nearby"
    const val POPULAR = "popular"

    /** "Lo siguen @ana y 3 más" · "Calificó en lugares donde tú has estado" · "Cerca de ti" · "Popular en SpotMyBrew". */
    fun reasonText(s: Suggestion): UiText = when (s.reason) {
        FRIENDS_OF_FRIENDS -> {
            val names = s.mutuals.mapNotNull { it.username?.takeIf(String::isNotBlank) }.map { "@$it" }
            val count = maxOf(s.mutualsCount ?: names.size, names.size)
            when {
                names.isEmpty() -> UiText.res(R.string.suggest_reason_fof_none)
                count <= 1 -> UiText.res(R.string.suggest_reason_fof_one, names[0])
                count == 2 && names.size >= 2 -> UiText.res(R.string.suggest_reason_fof_two, names[0], names[1])
                else -> UiText.plural(R.plurals.suggest_reason_fof_more, count - 1, names[0], count - 1)
            }
        }
        SAME_PLACES -> UiText.res(R.string.suggest_reason_same_places)
        NEARBY -> UiText.res(R.string.suggest_reason_nearby)
        else -> UiText.res(R.string.suggest_reason_popular)
    }

    /** Después de la 3.ª tarjeta; hasta arriba si sigues a menos de 3 personas. */
    fun carouselIndex(following: Int?, items: Int): Int =
        if (following != null && following < 3) 0 else minOf(3, items)

    /** Lo que se muestra: sin descartados (en esta sesión), sin tu propio usuario ni cuentas sin @. */
    fun visible(items: List<Suggestion>, dismissed: Set<String>, me: String?): List<Suggestion> = items.filter { s ->
        val name = s.user.username ?: return@filter false
        name != me && name !in dismissed
    }
}

object Invite {
    const val HOST = "spotmybrew.com"

    /** `invite_url` de /v1/me o, si no viene, el link armado con tu @usuario. */
    fun url(inviteUrl: String?, username: String?): String? {
        inviteUrl?.takeIf { it.isNotBlank() }?.let { return it }
        val name = username?.takeIf { it.isNotBlank() } ?: return null
        return "https://$HOST/i/$name"
    }

    /** "Únete a SpotMyBrew, yo ahí califico mi café y mi cerveza: <link>". */
    fun text(url: String): UiText = UiText.res(R.string.invite_share_text, url)

    /** Subtítulo de la tarjeta: cuántos se unieron con tu link. */
    fun countText(count: Int): UiText =
        if (count <= 0) UiText.res(R.string.invite_count_none) else UiText.plural(R.plurals.invite_count, count, count)
}

/** Dónde se guarda quién te invitó (SharedPreferences en la app; un mapa en las pruebas). */
interface RefStore {
    fun get(): Pair<String, Long>?
    fun put(username: String, at: Long)
    fun clear()
}

/** Quién te invitó (de un link `/i/<username>` abierto sin sesión). Se manda como `ref` al verificar el código. */
class InviteRef(private val store: RefStore) {
    /** Lo guarda (limpio: sin @ ni espacios) si es un @usuario válido. */
    fun save(username: String, now: Long = System.currentTimeMillis()) {
        val clean = clean(username) ?: return
        store.put(clean, now)
    }

    /** El ref vigente (30 días, como la cookie de la web) o null. */
    fun current(now: Long = System.currentTimeMillis()): String? {
        val (name, at) = store.get() ?: return null
        if (name.isBlank() || now - at >= LIFETIME_MS || now < at - LIFETIME_MS) {
            store.clear()
            return null
        }
        return name
    }

    fun clear() = store.clear()

    companion object {
        const val LIFETIME_MS = 30L * 24 * 3600 * 1000

        fun clean(username: String): String? = username.trim().removePrefix("@").trim().takeIf { DeepLink.validUsername(it) }

        fun prefs(context: Context): InviteRef {
            val prefs = context.applicationContext.getSharedPreferences("invite", Context.MODE_PRIVATE)
            return InviteRef(object : RefStore {
                override fun get(): Pair<String, Long>? = prefs.getString("ref", null)?.let { it to prefs.getLong("at", 0L) }
                override fun put(username: String, at: Long) { prefs.edit().putString("ref", username).putLong("at", at).apply() }
                override fun clear() { prefs.edit().remove("ref").remove("at").apply() }
            })
        }
    }
}

/**
 * Lo que abre un link de spotmybrew.com (App Links): `/u/<username>`, `/i/<username>`, un lugar
 * `/cafeterias/<slug>` o una calificación `/cafeterias/<slug>?checkin=<public_id>`. Los links públicos no llevan
 * ids numéricos: el slug y el public_id se resuelven con el API ([resolve]), que también acepta los links viejos
 * con número (`/cafeterias/123`, `/checkins/123`).
 */
sealed interface DeepLink {
    data class User(val username: String) : DeepLink
    data class Invite(val username: String) : DeepLink
    /** `ref`: public_id de la calificación (o el id de un link viejo). */
    data class Checkin(val ref: String) : DeepLink
    /** `ref`: slug del lugar (o el id de un link viejo). */
    data class Cafe(val ref: String) : DeepLink
    /** Link corto `/s/<code>`: el API cuenta el clic y dice a qué link público lleva. */
    data class ShortCode(val code: String) : DeepLink

    companion object {
        fun parse(url: String?): DeepLink? {
            ShortLinks.code(url)?.let { return ShortCode(it) }
            val uri = url?.let { runCatching { URI(it.trim()) }.getOrNull() } ?: return null
            val scheme = uri.scheme?.lowercase()
            if (scheme != "https" && scheme != "http") return null
            val host = uri.host?.lowercase() ?: return null
            if (host != com.spotmybrew.app.data.Invite.HOST && host != "www.${com.spotmybrew.app.data.Invite.HOST}") return null
            val parts = (uri.path ?: "").split('/').filter { it.isNotEmpty() }
            if (parts.size < 2) return null
            val value = parts[1]
            return when (parts[0].lowercase()) {
                "u" -> value.takeIf(::validUsername)?.let { User(it) }
                "i" -> value.takeIf(::validUsername)?.let { Invite(it) }
                "checkins", "c" -> value.takeIf(::validRef)?.let { Checkin(it) }
                "cafeterias" -> query(uri, "checkin")?.takeIf(::validRef)?.let { Checkin(it) }
                    ?: value.takeIf(::validRef)?.let { Cafe(it) }
                else -> null
            }
        }

        fun validUsername(s: String): Boolean =
            s.isNotEmpty() && s.length <= 30 && s.all { it.code < 128 && (it.isLetterOrDigit() || it == '_' || it == '.') }

        /** Slug, public_id o id: letras, números, `-` y `_` (va tal cual en la ruta del API). */
        fun validRef(s: String): Boolean =
            s.isNotEmpty() && s.length <= 120 && s.all { it.code < 128 && (it.isLetterOrDigit() || it == '-' || it == '_') }

        private fun query(uri: URI, name: String): String? =
            uri.rawQuery?.split('&')?.firstNotNullOfOrNull { pair ->
                val (k, v) = pair.split('=', limit = 2).let { it[0] to it.getOrNull(1) }
                v?.takeIf { k == name && it.isNotEmpty() }
            }
    }
}

/** La pantalla que abre el link. Lugar y calificación preguntan al API su id (null si ya no existe). */
suspend fun DeepLink.resolve(api: SpotMyBrewApi): PushTarget? = when (this) {
    is DeepLink.User -> PushTarget.User(username)
    is DeepLink.Invite -> PushTarget.User(username)
    is DeepLink.Cafe -> ref.toIntOrNull()?.let { PushTarget.Cafe(it) }
        ?: runCatching { PushTarget.Cafe(api.cafeByRef(ref).id) }.getOrNull()
    is DeepLink.Checkin -> runCatching { api.checkinByRef(ref).let { PushTarget.Checkin(it.id, cafeId = it.cafe.id) } }.getOrNull()
    is DeepLink.ShortCode -> runCatching { api.openShortLink(code, openShortLinkBody()).path }.getOrNull()
        ?.let { DeepLink.parse(PublicLinks.BASE + it) }
        ?.takeIf { it !is DeepLink.ShortCode }
        ?.resolve(api)
}

/** Qué hacer con un link según haya sesión: `/i/x` sin sesión guarda el ref; lo demás se abre (al entrar si hace falta). */
sealed interface LinkAction {
    data class SaveRef(val username: String) : LinkAction
    data class Open(val link: DeepLink) : LinkAction

    companion object {
        fun of(link: DeepLink, signedIn: Boolean): LinkAction =
            if (link is DeepLink.Invite && !signedIn) SaveRef(link.username) else Open(link)
    }
}
