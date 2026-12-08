package com.spotmybrew.app.data

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonObject
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import kotlin.math.min
import kotlin.math.pow

// MARK: Protocolo de Action Cable (JSON sobre WebSocket) — igual que iOS (ActionCable.swift).

/** Un mensaje del servidor de Action Cable (`actioncable-v1-json`). */
sealed interface CableFrame {
    data object Welcome : CableFrame
    data object Ping : CableFrame
    data class Confirm(val identifier: String) : CableFrame
    data class Reject(val identifier: String) : CableFrame
    /** El servidor corta: `reconnect` = si vale la pena volver a intentar (false = token inválido). */
    data class Disconnect(val reason: String?, val reconnect: Boolean) : CableFrame
    /** Lo que emite un canal: `payload` es el JSON de `message`. */
    data class Message(val identifier: String, val payload: JsonObject) : CableFrame

    companion object {
        fun parse(text: String): CableFrame? {
            val json = runCatching { apiJson.parseToJsonElement(text).jsonObject }.getOrNull() ?: return null
            val identifier = json.string("identifier").orEmpty()
            return when (json.string("type")) {
                "welcome" -> Welcome
                "ping" -> Ping
                "confirm_subscription" -> Confirm(identifier)
                "reject_subscription" -> Reject(identifier)
                "disconnect" -> Disconnect(json.string("reason"), (json["reconnect"] as? JsonPrimitive)?.booleanOrNull ?: true)
                else -> (json["message"] as? JsonObject)?.let { Message(identifier, it) }
            }
        }
    }
}

/** Los comandos que manda el cliente (llaves en orden alfabético, como iOS). */
object CableCommand {
    /** `{"channel":"UserChannel"}` (uno por usuario). */
    const val USER_CHANNEL = """{"channel":"UserChannel"}"""

    fun subscribe(identifier: String = USER_CHANNEL): String =
        JsonObject(sortedMapOf("command" to JsonPrimitive("subscribe"), "identifier" to JsonPrimitive(identifier))).toString()

    /** Llama a una acción del canal (`typing`, `viewing`) con sus datos (null = JSON null). */
    fun perform(action: String, data: Map<String, Any?>, identifier: String = USER_CHANNEL): String {
        val inner = sortedMapOf<String, JsonElement>("action" to JsonPrimitive(action))
        data.forEach { (k, v) ->
            inner[k] = when (v) {
                null -> JsonNull
                is Number -> JsonPrimitive(v)
                is Boolean -> JsonPrimitive(v)
                else -> JsonPrimitive(v.toString())
            }
        }
        return JsonObject(
            sortedMapOf(
                "command" to JsonPrimitive("message"),
                "data" to JsonPrimitive(JsonObject(inner).toString()),
                "identifier" to JsonPrimitive(identifier),
            ),
        ).toString()
    }
}

/** Lo que emite `UserChannel`. */
sealed interface CableEvent {
    /** La conversación a la que pertenece el evento. */
    val conversationId: Int?

    data class Message(val message: ChatMessage, val conversation: Conversation?) : CableEvent {
        override val conversationId: Int get() = message.conversationId
    }
    data class Read(override val conversationId: Int, val userId: Int?, val messageId: Int?) : CableEvent
    data class ConversationChanged(val conversation: Conversation) : CableEvent {
        override val conversationId: Int get() = conversation.id
    }
    data class Removed(override val conversationId: Int) : CableEvent
    data class Typing(override val conversationId: Int, val user: CheckinUser) : CableEvent
    data class Unknown(val type: String) : CableEvent {
        override val conversationId: Int? get() = null
    }

    companion object {
        /** Evento propio del cliente: el socket se reconectó (las pantallas se ponen al día). */
        val RECONNECTED = Unknown("reconnected")

        fun decode(payload: JsonObject): CableEvent? {
            val type = payload.string("type") ?: return null
            val conversationId = payload["conversation_id"].int()
            return when (type) {
                "message" -> {
                    val message = payload["message"]?.let { decodeOrNull(LenientMessage, it) } ?: return null
                    Message(message, payload["conversation"]?.let { decodeOrNull(LenientConversation, it) })
                }
                "read" -> conversationId?.let { Read(it, payload["user_id"].int(), payload["message_id"].int()) }
                "conversation" -> payload["conversation"]?.let { decodeOrNull(LenientConversation, it) }?.let(::ConversationChanged)
                "conversation_removed" -> conversationId?.let(::Removed)
                "typing" -> {
                    val user = payload["user"]?.let { decodeOrNull(LenientUser, it) } ?: return null
                    conversationId?.let { Typing(it, user) }
                }
                else -> Unknown(type)
            }
        }

        private fun <T> decodeOrNull(serializer: kotlinx.serialization.KSerializer<T?>, element: JsonElement): T? =
            runCatching { apiJson.decodeFromJsonElement(serializer, element) }.getOrNull()
    }
}

object LenientConversation : Lenient<Conversation>(Conversation.serializer())

private fun JsonObject.string(key: String): String? = (this[key] as? JsonPrimitive)?.takeUnless { it is JsonNull }?.contentOrNull

private fun JsonElement?.int(): Int? = (this as? JsonPrimitive)?.takeUnless { it is JsonNull }?.let { it.intOrNull ?: it.contentOrNull?.toIntOrNull() }

/** Espera entre reintentos de conexión: 1, 2, 4, 8, 16, 30, 30… segundos (± `jitter`). */
data class Backoff(val base: Double = 1.0, val cap: Double = 30.0) {
    fun delay(attempt: Int, jitter: Double = 0.0): Double {
        val raw = base * 2.0.pow(attempt.coerceIn(0, 10))
        return min(cap, raw) * (1 + jitter)
    }
}

/** URL del socket: `wss://<host del API>/cable?token=…` (http → ws en local). */
object CableUrl {
    fun make(base: String, token: String): String? {
        val url = base.toHttpUrlOrNull() ?: return null
        val http = url.newBuilder().encodedPath("/cable").query(null).addQueryParameter("token", token).build().toString()
        return if (url.isHttps) "wss" + http.removePrefix("https") else "ws" + http.removePrefix("http")
    }
}

// MARK: Cliente

/**
 * Conexión a Action Cable con el WebSocket de OkHttp: se suscribe a `UserChannel`, cuenta los ping del servidor
 * (si pasan 15 s sin ping, reconecta), reintenta con espera creciente y se corta en segundo plano.
 * Todo el estado vive en `scope` (hilo principal); los callbacks de OkHttp se pasan ahí con su generación.
 */
class CableClient(private val http: OkHttpClient, private val scope: CoroutineScope) {
    enum class State { Idle, Connecting, Connected, Waiting }

    var state: State = State.Idle
        private set(value) {
            if (field != value) {
                field = value
                onState?.invoke(value)
            }
        }
    var onEvent: ((CableEvent) -> Unit)? = null
    var onState: ((State) -> Unit)? = null

    private var socket: WebSocket? = null
    private var url: String? = null
    private var attempt = 0
    private var retry: Job? = null
    private var watchdog: Job? = null
    private var lastPing = 0L
    private var generation = 0
    private val backoff = Backoff()

    /** Conecta (o reconecta) con este URL. Si ya estaba conectado al mismo, no hace nada. */
    fun connect(url: String) {
        if (this.url == url && (state == State.Connected || state == State.Connecting)) return
        this.url = url
        attempt = 0
        open()
    }

    /** Corta y no reintenta (segundo plano, cerrar sesión). */
    fun disconnect() {
        generation += 1
        retry?.cancel(); retry = null
        watchdog?.cancel(); watchdog = null
        socket?.close(1001, null)
        socket = null
        url = null
        state = State.Idle
    }

    /** Manda una acción al canal (`typing`, `viewing`). Sin conexión se pierde (son "best effort"). */
    fun perform(action: String, data: Map<String, Any?>) {
        if (state != State.Connected) return
        socket?.send(CableCommand.perform(action, data))
    }

    private fun open() {
        val target = url ?: return
        generation += 1
        val gen = generation
        retry?.cancel(); retry = null
        socket?.cancel()
        state = State.Connecting
        val request = runCatching {
            Request.Builder().url(target).header("Sec-WebSocket-Protocol", "actioncable-v1-json, actioncable-unsupported").build()
        }.getOrNull() ?: run { state = State.Idle; return }
        lastPing = System.currentTimeMillis()
        socket = http.newWebSocket(request, object : WebSocketListener() {
            override fun onMessage(webSocket: WebSocket, text: String) {
                val frame = CableFrame.parse(text) ?: return
                scope.launch { if (gen == generation) handle(frame, webSocket) }
            }

            override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) {
                scope.launch { if (gen == generation) scheduleReconnect() }
            }

            override fun onClosed(webSocket: WebSocket, code: Int, reason: String) {
                scope.launch { if (gen == generation) scheduleReconnect() }
            }
        })
        startWatchdog(gen)
    }

    private fun handle(frame: CableFrame, ws: WebSocket) {
        when (frame) {
            CableFrame.Welcome -> {
                lastPing = System.currentTimeMillis()
                ws.send(CableCommand.subscribe())
            }
            CableFrame.Ping -> lastPing = System.currentTimeMillis()
            is CableFrame.Confirm -> {
                attempt = 0
                state = State.Connected
            }
            // Sin canal no sirve la conexión: se reintenta más tarde.
            is CableFrame.Reject -> scheduleReconnect()
            is CableFrame.Disconnect -> if (frame.reconnect) scheduleReconnect() else disconnect()
            is CableFrame.Message -> CableEvent.decode(frame.payload)?.let { onEvent?.invoke(it) }
        }
    }

    private fun startWatchdog(gen: Int) {
        watchdog?.cancel()
        watchdog = scope.launch {
            while (true) {
                delay(5_000)
                if (gen != generation) return@launch
                // El servidor manda ping cada 3 s: 15 s sin nada = conexión muerta.
                if (System.currentTimeMillis() - lastPing > 15_000) {
                    scheduleReconnect()
                    return@launch
                }
            }
        }
    }

    private fun scheduleReconnect() {
        if (url == null || retry != null) return
        generation += 1
        watchdog?.cancel(); watchdog = null
        socket?.cancel()
        socket = null
        state = State.Waiting
        val wait = backoff.delay(attempt, jitter = Math.random() * 0.2)
        attempt += 1
        retry = scope.launch {
            delay((wait * 1000).toLong())
            retry = null
            open()
        }
    }
}
