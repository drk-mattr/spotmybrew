package com.spotmybrew.app

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.spotmybrew.app.data.CableClient
import com.spotmybrew.app.data.CableEvent
import com.spotmybrew.app.data.CheckinUser
import com.spotmybrew.app.data.ReadResult
import com.spotmybrew.app.data.UnreadFolders
import kotlinx.coroutines.Job
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * Estado compartido del chat (contrato v7 §2): no leídos (badges), la conexión en tiempo real y quién está
 * escribiendo. Las pantallas (bandeja, chat) reciben los eventos con [listen]. Igual que `ChatStore` de iOS.
 */
class ChatStore(private val session: Session) {
    /** Conversaciones con no leídos en cada bandeja. */
    var unread by mutableStateOf(UnreadFolders())

    /** El socket está conectado y suscrito (si no, la conversación abierta se consulta cada 5 s). */
    var live by mutableStateOf(false)
        private set

    /** Conversación abierta en pantalla (no cuenta como no leída; el API no manda push de ella). */
    var openConversation by mutableStateOf<Int?>(null)
        private set

    data class TypingEntry(val user: CheckinUser, val until: Long)

    /** Quién está escribiendo en cada conversación (se borra a los 5 s sin otro aviso). */
    private val typing = mutableStateMapOf<Int, Map<Int, TypingEntry>>()

    private val scope = MainScope()
    private val cable by lazy { CableClient(session.client.sockets, scope) }
    private val listeners = mutableMapOf<Long, (CableEvent) -> Unit>()
    private var nextListener = 0L
    private var viewingJob: Job? = null
    private var unreadJob: Job? = null
    private val lastTypingSent = mutableMapOf<Int, Long>()
    private var wired = false

    private fun wire() {
        if (wired) return
        wired = true
        cable.onEvent = { handle(it) }
        cable.onState = { state ->
            live = state == CableClient.State.Connected
            // Al reconectar puede haberse perdido algo: no leídos y la conversación abierta se ponen al día.
            if (state == CableClient.State.Connected) {
                sendViewing()
                scheduleUnreadRefresh(0)
                listeners.values.toList().forEach { it(CableEvent.RECONNECTED) }
            }
        }
    }

    // MARK: Conexión

    /** Con sesión y la app al frente: conecta el socket. */
    fun start() {
        if (DebugHooks.mock || !session.signedIn || session.locked) return
        val url = session.client.cableUrl() ?: return
        wire()
        cable.connect(url)
    }

    /** Segundo plano o cerrar sesión: corta el socket. */
    fun stop() {
        if (wired) cable.disconnect()
        live = false
    }

    fun reset() {
        stop()
        unread = UnreadFolders()
        typing.clear()
        openConversation = null
        viewingJob?.cancel()
    }

    // MARK: Suscripciones

    /** Recibe cada evento del canal (y [CableEvent.RECONNECTED] al reconectar). Regresa el id para [unlisten]. */
    fun listen(handler: (CableEvent) -> Unit): Long {
        val id = nextListener++
        listeners[id] = handler
        return id
    }

    fun unlisten(id: Long?) {
        if (id != null) listeners.remove(id)
    }

    /** Un evento del canal (o fingido en el modo de ejemplo). */
    fun handle(event: CableEvent) {
        when (event) {
            is CableEvent.Typing -> if (event.user.id != session.userId) {
                val now = System.currentTimeMillis()
                typing[event.conversationId] = (typing[event.conversationId] ?: emptyMap()) + (event.user.id to TypingEntry(event.user, now + TYPING_MS))
                scope.launch {
                    delay(TYPING_MS + 200)
                    expireTyping()
                }
            }
            is CableEvent.Message -> {
                // Quien escribe ya no está "escribiendo".
                event.message.user?.id?.let { uid -> typing[event.message.conversationId]?.let { typing[event.message.conversationId] = it - uid } }
                scheduleUnreadRefresh()
            }
            is CableEvent.Read, is CableEvent.ConversationChanged, is CableEvent.Removed -> scheduleUnreadRefresh()
            is CableEvent.Unknown -> Unit
        }
        listeners.values.toList().forEach { it(event) }
    }

    /** Solo modo de ejemplo: "escribiendo…" que no se borra (capturas). */
    fun simulateTyping(conversationId: Int, user: CheckinUser) {
        typing[conversationId] = (typing[conversationId] ?: emptyMap()) + (user.id to TypingEntry(user, System.currentTimeMillis() + 600_000))
    }

    private fun expireTyping() {
        val now = System.currentTimeMillis()
        typing.keys.toList().forEach { cid ->
            val alive = typing[cid].orEmpty().filterValues { it.until > now }
            if (alive.isEmpty()) typing.remove(cid) else typing[cid] = alive
        }
    }

    /** Quién escribe en esta conversación (sin mí). */
    fun typingUsers(conversationId: Int): List<CheckinUser> {
        val now = System.currentTimeMillis()
        return typing[conversationId].orEmpty().values.filter { it.until > now }.map { it.user }.sortedBy { it.id }
    }

    // MARK: Acciones del canal

    /** Avisa que estoy escribiendo (como mucho cada 3 s). */
    fun sendTyping(conversationId: Int) {
        val now = System.currentTimeMillis()
        val last = lastTypingSent[conversationId]
        if (last != null && now - last < 3_000) return
        lastTypingSent[conversationId] = now
        if (wired) cable.perform("typing", mapOf("conversation_id" to conversationId))
    }

    /** La conversación abierta en pantalla (null al salir). Se repite cada 60 s mientras siga abierta. */
    fun setOpen(conversationId: Int?) {
        openConversation = conversationId
        sendViewing()
        viewingJob?.cancel()
        if (conversationId == null) return
        viewingJob = scope.launch {
            while (true) {
                delay(60_000)
                sendViewing()
            }
        }
    }

    private fun sendViewing() {
        if (wired) cable.perform("viewing", mapOf("conversation_id" to openConversation))
    }

    // MARK: No leídos

    suspend fun refreshUnread() {
        if (!session.signedIn || session.locked) return
        runCatching { session.client.api.chatUnread() }.onSuccess { unread = it }
    }

    /** Junta varios eventos seguidos en una sola consulta. */
    fun scheduleUnreadRefresh(afterMs: Long = 600) {
        unreadJob?.cancel()
        unreadJob = scope.launch {
            delay(afterMs)
            refreshUnread()
        }
    }

    /** Lo que regresó `POST …/read`. */
    fun apply(result: ReadResult) {
        result.unread?.let { unread = it }
    }

    private companion object {
        const val TYPING_MS = 5_000L
    }
}
