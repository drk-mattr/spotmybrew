package com.spotmybrew.app

import android.app.Application
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.spotmybrew.app.data.ApiClient
import com.spotmybrew.app.data.Me
import com.spotmybrew.app.data.TokenStore
import com.spotmybrew.app.data.User

class SpotMyBrewApp : Application() {
    lateinit var session: Session
        private set

    override fun onCreate() {
        super.onCreate()
        session = Session(TokenStore(this))
    }
}

/** Estado de sesión compartido por toda la app. */
class Session(tokens: TokenStore) {
    var signedIn by mutableStateOf(tokens.token != null)
        private set
    var username by mutableStateOf<String?>(null)
        private set
    var displayName by mutableStateOf<String?>(null)
        private set
    var needsUsername by mutableStateOf(false)
        private set
    /** Avisos sin leer (badge de la campana). */
    var unread by mutableIntStateOf(0)

    /** Cómo saludar: nombre si lo hay, si no el @usuario. */
    val greetingName: String? get() = displayName?.takeIf { it.isNotBlank() } ?: username

    val client = ApiClient(tokens) { signedIn = false }

    fun signedIn(me: Me) {
        username = me.username
        displayName = me.displayName
        needsUsername = me.needsUsername
        unread = me.unreadNotifications
        signedIn = true
    }

    suspend fun refresh() {
        if (!signedIn) return
        runCatching { client.api.me() }.onSuccess { signedIn(it) }
    }

    /** GET /v1/notifications/unread_count (barato: se llama cada minuto con la app al frente). */
    suspend fun refreshUnread() {
        if (!signedIn) return
        runCatching { client.api.unreadCount() }.onSuccess { unread = it.unreadCount }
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
        username = null
        displayName = null
        needsUsername = false
        unread = 0
    }
}
