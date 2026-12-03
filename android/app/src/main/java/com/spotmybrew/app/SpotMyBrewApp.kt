package com.spotmybrew.app

import android.app.Application
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.spotmybrew.app.data.ApiClient
import com.spotmybrew.app.data.Me
import com.spotmybrew.app.data.TokenStore
import com.spotmybrew.app.data.LockPolicy
import javax.crypto.Cipher
import com.spotmybrew.app.data.User
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.LikeState
import com.spotmybrew.app.data.FavoriteKey
import com.spotmybrew.app.data.FavoriteType

class SpotMyBrewApp : Application() {
    lateinit var session: Session
        private set

    override fun onCreate() {
        super.onCreate()
        session = Session(TokenStore(this))
    }
}

/** Estado de sesión compartido por toda la app. */
class Session(private val tokens: TokenStore) {
    var signedIn by mutableStateOf(tokens.hasSession)
        private set

    /** "Entrar con huella o rostro" activado en este teléfono. */
    var biometricEnabled by mutableStateOf(tokens.biometricEnabled)
        private set

    /** Hay que desbloquear con huella o rostro (al abrir en frío o tras 5 min en segundo plano). */
    var locked by mutableStateOf(LockPolicy.lockedAtColdStart(tokens.biometricEnabled, tokens.sealedToken != null))
        private set

    /** Ofrecer activarlo (una vez, justo después de entrar con el código del correo). */
    var offerBiometric by mutableStateOf(false)

    /** Aviso en Entrar cuando hubo que volver al correo (p. ej. cambiaron las huellas). */
    var loginNotice by mutableStateOf<String?>(null)

    private var backgroundedAt: Long? = null
    var username by mutableStateOf<String?>(null)
        private set
    var displayName by mutableStateOf<String?>(null)
        private set
    var needsUsername by mutableStateOf(false)
        private set
    var userId by mutableStateOf<Int?>(null)
        private set
    var avatarUrl by mutableStateOf<String?>(null)
        private set
    /** Solo si GET /v1/me dice `admin: true`; si no, nada de admin se ve. */
    var admin by mutableStateOf(false)
        private set
    /** Avisos sin leer (badge de la campana). */
    var unread by mutableIntStateOf(0)

    /** Cómo saludar: nombre si lo hay, si no el @usuario. */
    val greetingName: String? get() = displayName?.takeIf { it.isNotBlank() } ?: username

    val client = ApiClient(tokens) { signedIn = false; biometricEnabled = false; locked = false }

    fun signedIn(me: Me) {
        userId = me.id
        username = me.username
        displayName = me.displayName
        needsUsername = me.needsUsername
        avatarUrl = me.avatarUrl
        admin = me.admin
        unread = me.unreadNotifications
        signedIn = true
    }

    /** Después de entrar con el código: ofrecemos la huella o el rostro una sola vez si el teléfono lo permite. */
    fun afterEmailLogin(me: Me, canUseBiometric: Boolean) {
        signedIn(me)
        loginNotice = null
        if (canUseBiometric && !tokens.biometricOffered) {
            tokens.biometricOffered = true
            offerBiometric = true
        }
    }

    fun onBackground(now: Long) {
        backgroundedAt = now
    }

    fun onForeground(now: Long) {
        if (signedIn && LockPolicy.shouldLockOnResume(tokens.biometricEnabled, backgroundedAt, now)) {
            tokens.lock()
            locked = true
        }
        backgroundedAt = null
    }

    /** Cipher para el BiometricPrompt al activar (null si no hay token que cifrar). */
    fun biometricEncryptCipher(): Cipher? = if (tokens.token == null) null else tokens.vault.encryptCipher()

    /** Cipher para desbloquear; lanza si la llave se invalidó (huellas o rostro nuevos). */
    fun biometricDecryptCipher(): Cipher {
        val sealed = tokens.sealedToken ?: throw IllegalStateException("Sin token")
        return tokens.vault.decryptCipher(LockPolicy.ivOf(sealed))
    }

    fun enableBiometric(authorized: Cipher) {
        val token = tokens.token ?: return
        tokens.sealWith(authorized, token)
        biometricEnabled = true
    }

    fun disableBiometric() {
        tokens.disableBiometric()
        biometricEnabled = tokens.biometricEnabled
    }

    fun unlock(authorized: Cipher) {
        tokens.unsealWith(authorized)
        locked = false
    }

    /** "Usar mi correo" o llave invalidada: se borra todo y se entra con el código; el toggle queda apagado. */
    fun useEmailInstead(notice: String? = null) {
        tokens.token = null
        clear()
        loginNotice = notice
    }

    suspend fun refresh() {
        if (!signedIn || locked) return
        runCatching { client.api.me() }.onSuccess { signedIn(it) }
    }

    /** GET /v1/notifications/unread_count (barato: se llama cada minuto con la app al frente). */
    suspend fun refreshUnread() {
        if (!signedIn) return
        runCatching { client.api.unreadCount() }.onSuccess { unread = it.unreadCount }
    }

    /**
     * Likes que cambiaron en esta sesión, por id de check-in: así el feed, el lugar, el perfil y el visor
     * muestran lo mismo aunque cada pantalla tenga su copia del check-in.
     */
    val likes = mutableStateMapOf<Int, LikeState>()

    fun likeState(checkin: Checkin): LikeState = likes[checkin.id] ?: LikeState.of(checkin)

    /** Toque al corazón: cambio optimista y, si el API falla, regresa a como estaba. */
    suspend fun toggleLike(checkin: Checkin) {
        val before = likeState(checkin)
        val next = before.toggled()
        likes[checkin.id] = next
        runCatching { client.call { if (next.liked) client.api.like(checkin.id) else client.api.unlike(checkin.id) } }
            .onSuccess { likes[checkin.id] = LikeState.of(it) }
            .onFailure { likes[checkin.id] = before; throw it }
    }

    /** Favoritos que cambiaron en esta sesión (lugar o bebida → guardado). */
    val favorites = mutableStateMapOf<FavoriteKey, Boolean>()

    fun isFavorite(key: FavoriteKey, fromApi: Boolean?): Boolean = favorites[key] ?: (fromApi == true)

    /** Toque al marcador: cambio optimista y, si el API falla, regresa a como estaba. */
    suspend fun toggleFavorite(key: FavoriteKey, fromApi: Boolean?) {
        val before = isFavorite(key, fromApi)
        favorites[key] = !before
        runCatching {
            client.call {
                val api = client.api
                when (key.type) {
                    FavoriteType.Cafe -> if (before) api.unfavoriteCafe(key.id) else api.favoriteCafe(key.id)
                    FavoriteType.Drink -> if (before) api.unfavoriteDrink(key.id) else api.favoriteDrink(key.id)
                }
            }
        }
            .onSuccess { favorites[key] = it.favorited }
            .onFailure { favorites[key] = before; throw it }
    }

    /** Seguir o dejar de seguir; regresa el usuario como lo deja el API. */
    suspend fun setFollowing(username: String, follow: Boolean): User = client.call {
        if (follow) client.api.follow(username) else client.api.unfollow(username)
    }

    suspend fun logout() {
        client.logout()
        clear()
    }

    /** Elimina la cuenta en el API y cierra la sesión local igual que [logout]. */
    suspend fun deleteAccount() {
        client.deleteAccount()
        clear()
    }

    private fun clear() {
        signedIn = false
        locked = false
        biometricEnabled = false
        offerBiometric = false
        userId = null
        username = null
        displayName = null
        needsUsername = false
        avatarUrl = null
        admin = false
        unread = 0
        likes.clear()
        favorites.clear()
    }
}
