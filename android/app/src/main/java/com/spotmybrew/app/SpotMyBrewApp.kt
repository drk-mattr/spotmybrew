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
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.data.AppLanguage
import com.spotmybrew.app.data.Comment
import com.spotmybrew.app.data.PushTarget
import com.spotmybrew.app.data.RepostState
import com.spotmybrew.app.data.UserSettings
import com.spotmybrew.app.data.deviceBody
import com.spotmybrew.app.data.settingsBody
import com.spotmybrew.app.push.PushManager

class SpotMyBrewApp : Application() {
    lateinit var session: Session
        private set
    lateinit var language: AppLanguage
        private set
    lateinit var push: PushManager
        private set

    override fun onCreate() {
        super.onCreate()
        language = AppLanguage(this).also { it.applyAtStart() }
        push = PushManager(this, language)
        session = Session(TokenStore(this), language, push, com.spotmybrew.app.data.InviteRef.prefs(this))
        // Contrato v9: cerrar sesión (o que el API la cierre) apaga "Lugares cerca de ti" en este teléfono.
        session.onSignedOut = { com.spotmybrew.app.nearby.NearbyMonitor.stopOnSignOut(this) }
    }
}

/** Qué pantalla toca según el estado de la sesión (función pura para poder probarla). */
enum class SessionRoute {
    Login, Lock, Loading, Username, Main;

    companion object {
        /**
         * `hasProfile`: ya sabemos quién es (GET /v1/me o el último guardado). Sin perfil no se entra a la app:
         * después de desbloquear con huella o rostro se espera a /v1/me igual que tras entrar con el código.
         */
        fun of(signedIn: Boolean, locked: Boolean, hasProfile: Boolean, needsUsername: Boolean): SessionRoute = when {
            !signedIn -> Login
            locked -> Lock
            !hasProfile -> Loading
            needsUsername -> Username
            else -> Main
        }
    }
}

/** El último GET /v1/me en JSON (null si no hay o está dañado). */
object MeCache {
    fun encode(me: Me): String = apiJson.encodeToString(Me.serializer(), me)
    fun decode(json: String?): Me? = json?.let { runCatching { apiJson.decodeFromString(Me.serializer(), it) }.getOrNull() }
}

/** Estado de sesión compartido por toda la app. */
class Session(
    private val tokens: TokenStore,
    /** Null solo en pruebas. */
    val language: AppLanguage? = null,
    val push: PushManager? = null,
    /** Contrato v8: quién te invitó (link `/i/x` abierto sin sesión). Null en pruebas. */
    val inviteRefs: com.spotmybrew.app.data.InviteRef? = null,
) {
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

    /** /v1/me falló y todavía no sabemos quién es (pantalla de carga con "Reintentar"). */
    var profileError by mutableStateOf<String?>(null)
        private set

    /** Ya sabemos quién es: hay datos de /v1/me (o del último guardado). */
    val hasProfile: Boolean get() = userId != null

    val route: SessionRoute get() = SessionRoute.of(signedIn, locked, hasProfile, needsUsername)

    val client = ApiClient(
        tokens,
        language = { language?.code ?: com.spotmybrew.app.data.Languages.DEFAULT },
        strings = { id, args -> language?.resources()?.getString(id, *args).orEmpty() },
    ) { signedIn = false; biometricEnabled = false; locked = false; onSignedOut?.invoke() }

    /** Idioma activo ("es", "en"). */
    val languageCode: String get() = language?.code ?: com.spotmybrew.app.data.Languages.DEFAULT

    /** Contrato v6: si acepto comentarios en mis posts (de /v1/me o de Configuración). */
    var commentsEnabled by mutableStateOf(false)
        private set

    /** GET /v1/me/settings (se carga al abrir Configuración). */
    var settings by mutableStateOf<UserSettings?>(null)
        private set

    /** Mostrar la pantalla previa al permiso de notificaciones (una vez, ya dentro de la app). */
    var offerPush by mutableStateOf(false)

    /** Primer arranque: falta elegir idioma (se pide antes del correo). */
    var needsLanguage by mutableStateOf(language?.chosen == false)
        private set

    /** Push tocado (o aviso) que falta abrir cuando la navegación esté lista. */
    var pendingTarget by mutableStateOf<PushTarget?>(null)

    /** Link de spotmybrew.com que falta abrir: lugar y calificación se resuelven con el API (slug / public_id). */
    var pendingLink by mutableStateOf<com.spotmybrew.app.data.DeepLink?>(null)

    /** Solo en el modo de ejemplo (debug): foto de ejemplo para abrir el editor de filtros en Calificar. */
    var debugPhoto: Pair<android.graphics.Bitmap, com.spotmybrew.app.data.PhotoEdit>? = null

    /** Contrato v7: chat (no leídos, tiempo real, quién escribe). */
    val chat = ChatStore(this)

    /** Solo en el modo de ejemplo (debug): rutas a abrir al entrar y el check-in para "Enviar a…". */
    var debugRoutes by mutableStateOf<List<String>>(emptyList())
    var debugShare by mutableStateOf<Checkin?>(null)

    // Contrato v7 §3 y v8 §1: stories y destacadas.
    /** Visor de stories abierto (pantalla completa). */
    var storyViewer by mutableStateOf<com.spotmybrew.app.data.StorySession?>(null)
    /** Cámara/editor para publicar una story. */
    var composingStory by mutableStateOf(false)
    /** Sube al publicar o borrar una story, para que el rail y el Archivo se recarguen. */
    var storiesVersion by mutableIntStateOf(0)
    /** Stories que viste en esta sesión (el rail las pinta como vistas sin volver a pedirlas). */
    val viewedStories = mutableStateMapOf<Int, Boolean>()
    /** Stories que borraste en esta sesión (el Archivo y las destacadas las quitan sin recargar). */
    val deletedStories = mutableStateMapOf<Int, Boolean>()
    /** Sube al crear, editar o borrar destacadas. */
    var highlightsVersion by mutableIntStateOf(0)
    /** Solo en el modo de ejemplo (debug): qué abrir dentro de stories/destacadas ("viewers", "destacar", "editHighlight"…). */
    var debugStoryFlag by mutableStateOf<String?>(null)
    /** Solo en el modo de ejemplo (debug): banderas para abrir diálogos en las capturas ("nearbyDenied"…). */
    val debugFlags = androidx.compose.runtime.mutableStateListOf<String>()
    /** Solo en el modo de ejemplo: imagen en lugar de la cámara y foto para el paso de texto. */
    var debugCameraImage: android.graphics.Bitmap? = null
    var debugStoryPhoto: android.graphics.Bitmap? = null

    // Contrato v8: invitar amigos y sugerencias.
    var inviteUrl by mutableStateOf<String?>(null)
        private set
    /** A cuántas personas sigues (de /v1/me): el carrusel de sugerencias va arriba si son menos de 3. */
    var followingCount by mutableStateOf<Int?>(null)
        private set
    var invitedCount by mutableIntStateOf(0)
        private set
    /** Quién te invitó (link `/i/x` abierto sin sesión); se manda como `ref` al verificar. Null en pruebas. */
    var inviteRef by mutableStateOf(inviteRefs?.current())
    /** Sugerencias que descartaste en esta sesión (por @usuario). */
    val dismissedSuggestions = mutableStateMapOf<String, Boolean>()

    // Contrato v10: cuenta privada, solicitudes y estado de seguir compartido entre pantallas.
    var isPrivate by mutableStateOf(false)
    var pendingFollowRequests by mutableIntStateOf(0)
    /** @usuario → estado de seguir que cambió en esta sesión (gana sobre lo que trajo cada lista). */
    val follows = mutableStateMapOf<String, com.spotmybrew.app.data.FollowStatus>()
    /** Sube al bloquear/desbloquear o cambiar la privacidad: feeds y perfiles se recargan. */
    var publishes by mutableIntStateOf(0)

    /** Contrato v12: la calificación tuya que se está editando (la pinta Root encima de todo). */
    var editingCheckin by mutableStateOf<Checkin?>(null)
    /** Contrato v10: pestaña → veces que se volvió a tocar estando en su raíz (sube y, en Inicio/Perfil, recarga). */
    val scrollTop = mutableStateMapOf<String, Int>()

    fun followStatus(user: User): com.spotmybrew.app.data.FollowStatus =
        user.username?.let { follows[it] } ?: com.spotmybrew.app.data.FollowStatus.of(user)

    /**
     * Seguir / dejar de seguir / cancelar solicitud con cambio optimista ("Solicitado" a una cuenta privada).
     * Regresa el estado final o lanza (y deja el de antes) si el API falla.
     */
    suspend fun toggleFollow(user: User, on: Boolean): com.spotmybrew.app.data.FollowStatus {
        val name = user.username ?: return followStatus(user)
        val before = followStatus(user)
        follows[name] = com.spotmybrew.app.data.FollowStatus.optimistic(user, on)
        return runCatching { client.call { if (on) client.api.follow(name) else client.api.unfollow(name) } }
            .map { com.spotmybrew.app.data.FollowStatus.result(it, on) }
            .onSuccess { follows[name] = it }
            .onFailure { follows[name] = before }
            .getOrThrow()
    }

    /** Aceptar o rechazar una solicitud; baja el número de pendientes. */
    suspend fun answerFollowRequest(id: Int, approve: Boolean) {
        if (approve) client.call { client.api.approveFollowRequest(id) }
        else client.expectOk { declineFollowRequest(id) }
        pendingFollowRequests = (pendingFollowRequests - 1).coerceAtLeast(0)
    }

    /** "Cuenta privada": PATCH /v1/me { private }. Al volverla pública el API aprueba las pendientes. */
    suspend fun setPrivate(on: Boolean) {
        val was = isPrivate
        isPrivate = on
        runCatching { client.call { client.api.updateMe(com.spotmybrew.app.data.privateBody(on)) } }
            .onSuccess { me ->
                isPrivate = me.isPrivate ?: on
                if (!on) pendingFollowRequests = me.pendingFollowRequests ?: 0
                publishes++
            }
            .onFailure { isPrivate = was; throw it }
    }

    /** ✕ en una sugerencia: se quita al instante y se avisa al API (no vuelve en 90 días). */
    suspend fun dismissSuggestion(username: String) {
        dismissedSuggestions[username] = true
        runCatching { client.expectOkRaw { dismissSuggestion(username) } }
    }

    /** Un link de spotmybrew.com: `/i/x` sin sesión guarda a quien invitó; lo demás se abre (al entrar si hace falta). */
    fun handleLink(url: String?): Boolean {
        val link = com.spotmybrew.app.data.DeepLink.parse(url) ?: return false
        when (val action = com.spotmybrew.app.data.LinkAction.of(link, signedIn)) {
            is com.spotmybrew.app.data.LinkAction.SaveRef -> {
                inviteRefs?.save(action.username)
                inviteRef = inviteRefs?.current() ?: action.username
            }
            is com.spotmybrew.app.data.LinkAction.Open -> pendingLink = action.link
        }
        return true
    }

    init {
        // Abrir en frío (con o sin huella): el usuario ya está desde el primer cuadro y /v1/me lo actualiza.
        if (signedIn) MeCache.decode(tokens.cachedMe)?.let { show(it) }
    }

    private fun show(me: Me) {
        userId = me.id
        username = me.username
        displayName = me.displayName
        needsUsername = me.needsUsername
        avatarUrl = me.avatarUrl
        admin = me.admin
        unread = me.unreadNotifications
        commentsEnabled = me.commentsEnabled
        chat.unread = chat.unread.copy(inbox = me.unreadMessages)
        inviteUrl = me.inviteUrl
        followingCount = me.followingCount
        me.invitedCount?.let { invitedCount = it }
        isPrivate = me.isPrivate == true
        me.pendingFollowRequests?.let { pendingFollowRequests = it }
    }

    fun signedIn(me: Me) {
        show(me)
        profileError = null
        tokens.cachedMe = MeCache.encode(me)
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

    /**
     * GET /v1/me al abrir y al desbloquear. Solo con el token ya en memoria (después de la huella): antes de
     * desbloquear no hay token que mandar. Si falla y no tenemos perfil, la pantalla de carga ofrece reintentar.
     */
    suspend fun refresh() {
        if (!signedIn || locked || tokens.token == null) return
        profileError = null
        runCatching { client.call { client.api.me() } }
            .onSuccess {
                if (signedIn) {
                    signedIn(it)
                    afterProfile(it)
                }
            }
            .onFailure { if (signedIn && !hasProfile) profileError = it.message ?: language?.resources()?.getString(R.string.profile_load_failed).orEmpty() }
    }

    /** GET /v1/notifications/unread_count (barato: se llama cada minuto con la app al frente). */
    suspend fun refreshUnread() {
        if (!signedIn || locked) return
        runCatching { client.api.unreadCount() }.onSuccess { unread = it.unreadCount }
        chat.refreshUnread()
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

    /** Ya dentro: el idioma del teléfono manda (se eligió antes del correo) y se registra el push. */
    private suspend fun afterProfile(me: Me) {
        if (me.locale != languageCode) runCatching { client.call { client.api.updateSettings(settingsBody(locale = languageCode)) } }
        registerPush()
    }

    /** Primer arranque: ya eligió idioma (sigue al correo). */
    fun languageChosen() {
        language?.let { if (!it.chosen) it.set(it.code) }
        needsLanguage = false
    }

    /** Cambia el idioma al instante y lo guarda en el API (si hay sesión). */
    suspend fun setLanguage(code: String) {
        language?.set(code)
        push?.ensureChannels()
        if (!signedIn || locked) return
        runCatching { client.call { client.api.updateSettings(settingsBody(locale = languageCode)) } }
            .onSuccess { settings = it }
        registerPush(force = true)
    }

    suspend fun loadSettings() {
        val s = client.call { client.api.settings() }
        settings = s
        commentsEnabled = s.commentsEnabled
    }

    /** PATCH parcial; cambio optimista y regresa a como estaba si falla. */
    suspend fun updateSettings(next: UserSettings, commentsEnabled: Boolean? = null, push: Map<String, Boolean>? = null) {
        val before = settings
        settings = next
        commentsEnabled?.let { this.commentsEnabled = it }
        runCatching { client.call { client.api.updateSettings(settingsBody(commentsEnabled = commentsEnabled, push = push)) } }
            .onSuccess { settings = it; this.commentsEnabled = it.commentsEnabled }
            .onFailure { settings = before; before?.let { b -> this.commentsEnabled = b.commentsEnabled }; throw it }
    }

    /** POST /v1/devices con el token de FCM (si hay push y permiso). `force`: aunque ya esté registrado. */
    suspend fun registerPush(force: Boolean = false) {
        val push = push ?: return
        if (!signedIn || locked || !push.available || !push.permissionGranted) return
        val token = push.token() ?: return
        if (!force && token == push.registeredToken) return
        runCatching { client.call { client.expectOkRaw { registerDevice(deviceBody(token, BuildConfig.VERSION_NAME, languageCode)) } } }
            .onSuccess { push.registeredToken = token }
    }

    /** FCM rotó el token: se registra el nuevo. */
    suspend fun onNewPushToken(token: String) {
        if (token != push?.registeredToken) registerPush(force = true)
    }

    /**
     * Ya dentro de la app (desbloqueada, pantalla principal visible): la pantalla previa al permiso, una sola
     * vez. Sirve también para quien ya tenía sesión desde 1.2 (nunca pasa por Entrar). Se marca como vista al
     * mostrarla, así no vuelve aunque cierren la app con ella abierta.
     */
    fun maybeOfferPush(showRationale: Boolean) {
        val push = push ?: return
        if (!signedIn || locked || offerPush || offerBiometric) return
        if (!push.shouldOffer(showRationale)) return
        push.asked = true
        offerPush = true
    }

    /** Después de la pantalla previa (aceptó o no): ya no se vuelve a mostrar. */
    suspend fun pushPromptDone() {
        push?.asked = true
        offerPush = false
        push?.ensureChannels()
        registerPush(force = true)
    }

    /** Reposts que cambiaron en esta sesión, por id de check-in (como [likes]). */
    val reposts = mutableStateMapOf<Int, RepostState>()

    fun repostState(checkin: Checkin): RepostState = reposts[checkin.id] ?: RepostState.of(checkin)

    suspend fun toggleRepost(checkin: Checkin) {
        val before = repostState(checkin)
        val next = before.toggled()
        reposts[checkin.id] = next
        runCatching { client.call { if (next.reposted) client.api.repost(checkin.id) else client.api.unrepost(checkin.id) } }
            .onSuccess { reposts[checkin.id] = RepostState.of(it) }
            .onFailure { reposts[checkin.id] = before; throw it }
    }

    /** Número de comentarios que cambió en esta sesión (al comentar o borrar desde la hoja). */
    val commentCounts = mutableStateMapOf<Int, Int>()

    fun commentCount(checkin: Checkin): Int = commentCounts[checkin.id] ?: checkin.commentsCount

    suspend fun addComment(checkinId: Int, body: String, countBefore: Int): Comment {
        val comment = client.call { client.api.addComment(checkinId, com.spotmybrew.app.data.commentBody(body)) }
        commentCounts[checkinId] = (commentCounts[checkinId] ?: countBefore) + 1
        return comment
    }

    suspend fun editComment(commentId: Int, body: String): Comment =
        client.call { client.api.editComment(commentId, com.spotmybrew.app.data.commentBody(body)) }

    suspend fun deleteComment(checkinId: Int, commentId: Int, countBefore: Int) {
        client.expectOk { deleteComment(commentId) }
        commentCounts[checkinId] = ((commentCounts[checkinId] ?: countBefore) - 1).coerceAtLeast(0)
    }

    suspend fun logout() {
        // Primero el device (necesita la sesión), luego la sesión.
        push?.registeredToken?.let { token -> runCatching { client.api.unregisterDevice(token) } }
        push?.registeredToken = null
        client.logout()
        clear()
    }

    /** Elimina la cuenta en el API y cierra la sesión local igual que [logout]. */
    suspend fun deleteAccount() {
        client.deleteAccount()
        push?.registeredToken = null
        clear()
    }

    private fun clear() {
        tokens.cachedMe = null
        profileError = null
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
        reposts.clear()
        commentCounts.clear()
        commentsEnabled = false
        settings = null
        offerPush = false
        pendingTarget = null
        pendingLink = null
        chat.reset()
        storyViewer = null
        composingStory = false
        viewedStories.clear()
        deletedStories.clear()
        inviteUrl = null
        followingCount = null
        invitedCount = 0
        dismissedSuggestions.clear()
        isPrivate = false
        pendingFollowRequests = 0
        follows.clear()
        scrollTop.clear()
        onSignedOut?.invoke()
    }

    /** Contrato v9: al cerrar sesión (o eliminar la cuenta) se apaga "Lugares cerca de ti" en este teléfono. */
    var onSignedOut: (() -> Unit)? = null
}
