package com.spotmybrew.app

import android.app.Application
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.spotmybrew.app.data.ApiClient
import com.spotmybrew.app.data.Me
import com.spotmybrew.app.data.TokenStore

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
    var needsUsername by mutableStateOf(false)
        private set

    val client = ApiClient(tokens) { signedIn = false }

    fun signedIn(me: Me) {
        username = me.username
        needsUsername = me.needsUsername
        signedIn = true
    }

    suspend fun refresh() {
        if (!signedIn) return
        runCatching { client.api.me() }.onSuccess { signedIn(it) }
    }

    suspend fun logout() {
        client.logout()
        signedIn = false
        username = null
    }
}
