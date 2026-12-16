package com.spotmybrew.app.data

import com.spotmybrew.app.R
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.KSerializer
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.Transient
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.descriptors.nullable
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.JsonDecoder
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonArray
import java.time.Instant
import java.time.LocalDate
import java.time.OffsetDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Locale

// MARK: Modelos del chat (contrato v7 §2). Todo se lee con tolerancia: un campo raro no tumba la lista.

/** Bandeja de una conversación: la normal o "Desconocidos". Un valor desconocido cuenta como `inbox`. */
@Serializable
enum class ChatFolder(val api: String) {
    @SerialName("inbox") Inbox("inbox"),
    @SerialName("strangers") Strangers("strangers"),
}

/** Lee `T` y, si viene null o con una forma que no entendemos, regresa null en vez de fallar. */
@OptIn(ExperimentalSerializationApi::class)
open class Lenient<T : Any>(private val inner: KSerializer<T>) : KSerializer<T?> {
    override val descriptor: SerialDescriptor = inner.descriptor.nullable

    override fun deserialize(decoder: Decoder): T? {
        val json = decoder as? JsonDecoder ?: return runCatching { decoder.decodeSerializableValue(inner) }.getOrNull()
        val element = json.decodeJsonElement()
        if (element is JsonNull) return null
        return runCatching { json.json.decodeFromJsonElement(inner, element) }.getOrNull()
    }

    override fun serialize(encoder: Encoder, value: T?) {
        if (value == null) encoder.encodeNull() else encoder.encodeSerializableValue(inner, value)
    }
}

/** Cursor opaco que puede venir como texto o número (vacío = no hay más). */
@OptIn(ExperimentalSerializationApi::class)
object FlexibleCursor : KSerializer<String?> {
    override val descriptor: SerialDescriptor = JsonElement.serializer().descriptor.nullable

    override fun deserialize(decoder: Decoder): String? {
        val element = (decoder as? JsonDecoder)?.decodeJsonElement() ?: return null
        return (element as? JsonPrimitive)?.takeUnless { it is JsonNull }?.contentOrNull?.takeIf { it.isNotEmpty() }
    }

    override fun serialize(encoder: Encoder, value: String?) {
        if (value == null) encoder.encodeNull() else encoder.encodeString(value)
    }
}

object LenientCheckin : Lenient<Checkin>(Checkin.serializer())
object LenientUser : Lenient<CheckinUser>(CheckinUser.serializer())
object LenientStory : Lenient<StoryRef>(StoryRef.serializer())
object LenientSystem : Lenient<ChatSystemInfo>(ChatSystemInfo.serializer())
object LenientMessage : Lenient<ChatMessage>(ChatMessage.serializer())

/** Un miembro de la conversación (usuario corto + `role`). */
@Serializable
data class ChatMember(
    val id: Int,
    val username: String? = null,
    val displayName: String? = null,
    val avatarUrl: String? = null,
    /** "admin" | "member" (en grupos). */
    val role: String? = null,
) {
    val isAdmin: Boolean get() = role == "admin"
}

/** Lo que queda de una story dentro de un mensaje (`story_reply`); null si ya expiró. */
@Serializable
data class StoryRef(
    val id: Int,
    val userId: Int? = null,
    val mediaType: String? = null,
    val mediaUrl: String? = null,
    val posterUrl: String? = null,
    val expiresAt: String? = null,
) {
    /** Lo que se ve en miniatura: el póster del video o la foto. */
    val thumbnailUrl: String? get() = if (mediaType == "video") posterUrl else mediaUrl ?: posterUrl
}

/** Mensajes de sistema ("@ana agregó a @beto"): el texto ya viene traducido en `body`. */
@Serializable
data class ChatSystemInfo(val event: String? = null, @Serializable(with = LenientUser::class) val target: CheckinUser? = null)

/** Un mensaje. Los `kind` que no conocemos se pintan como texto. */
@Serializable
data class ChatMessage(
    val id: Int,
    val conversationId: Int = 0,
    @SerialName("kind") val rawKind: String = KIND_TEXT,
    val body: String? = null,
    val photoUrl: String? = null,
    val videoUrl: String? = null,
    val posterUrl: String? = null,
    val durationMs: Int? = null,
    /** La calificación compartida: null si se borró, hay bloqueo o llegó con una forma que no entendemos. */
    @Serializable(with = LenientCheckin::class) val checkin: Checkin? = null,
    /** v10: compartieron un post que no puedes ver (cuenta privada): "Post no disponible". */
    val checkinUnavailable: Boolean = false,
    @Serializable(with = LenientStory::class) val story: StoryRef? = null,
    /** Null si borró su cuenta. */
    @Serializable(with = LenientUser::class) val user: CheckinUser? = null,
    @Serializable(with = LenientSystem::class) val system: ChatSystemInfo? = null,
    val createdAt: String = "",
    val deleted: Boolean = false,
    /** Solo en el cliente: se está mandando (id negativo hasta que contesta el API). */
    @Transient val sending: Boolean = false,
    /** Solo en el cliente: falló al mandarse. */
    @Transient val failed: Boolean = false,
    /** Solo en el cliente: la foto (o el póster del video) mientras sube. */
    @Transient val localImage: ByteArray? = null,
    /** Contrato v11: @menciones del texto. */
    val mentions: List<Mention> = emptyList(),
) {
    val kind: String get() = rawKind
    val isSystem: Boolean get() = rawKind == KIND_SYSTEM

    fun isMine(me: Int?): Boolean = me != null && user?.id == me

    /** Cuándo: si la fecha no se entiende, ahora. */
    val instant: Instant get() = ChatDates.parse(createdAt) ?: Instant.now()

    companion object {
        const val KIND_TEXT = "text"
        const val KIND_PHOTO = "photo"
        const val KIND_VIDEO = "video"
        const val KIND_CHECKIN = "checkin"
        const val KIND_STORY_REPLY = "story_reply"
        const val KIND_SYSTEM = "system"
    }
}

/** Una conversación vista por mí (`GET /v1/conversations`). */
@Serializable
data class Conversation(
    val id: Int,
    /** "direct" | "group". */
    val kind: String = "direct",
    /** Grupo: su nombre (puede venir vacío). Direct: el nombre del otro. */
    val title: String? = null,
    val avatarUrl: String? = null,
    @Serializable(with = LenientUser::class) val otherUser: CheckinUser? = null,
    /** Hasta 5 miembros además de ti (en la lista) o todos, tú incluido (en el detalle). */
    val members: List<ChatMember> = emptyList(),
    val membersCount: Int? = null,
    @Serializable(with = LenientMessage::class) val lastMessage: ChatMessage? = null,
    val unreadCount: Int = 0,
    val folder: ChatFolder = ChatFolder.Inbox,
    val muted: Boolean = false,
    /** Mi rol: "admin" | "member". */
    val role: String? = null,
    /** Direct: hasta qué mensaje leyó el otro ("Visto"). */
    val seenMessageId: Int? = null,
    val createdAt: String? = null,
    val lastMessageAt: String? = null,
) {
    val isGroup: Boolean get() = kind == "group"
    val isAdmin: Boolean get() = role == "admin"

    /** El @usuario del otro (direct). */
    val otherUsername: String? get() = if (isGroup) null else otherUser?.username

    /** Orden de la bandeja: el último mensaje, o la creación. */
    val sortInstant: Instant
        get() = ChatDates.parse(lastMessageAt) ?: lastMessage?.let { ChatDates.parse(it.createdAt) } ?: ChatDates.parse(createdAt) ?: Instant.EPOCH

    /** Miembros que se ven en la info: en el detalle te incluyen. */
    fun membersCountOr(fallback: Int = members.size): Int = membersCount ?: fallback
}

@Serializable
data class ConversationsPage(val items: List<Conversation> = emptyList(), @Serializable(with = FlexibleCursor::class) val nextCursor: String? = null)

/** Nuevos primero (como los manda el API). */
@Serializable
data class MessagesPage(val items: List<ChatMessage> = emptyList(), val nextBefore: Int? = null)

/** `GET /v1/conversations/unread_count`: conversaciones con algo sin leer en cada bandeja. */
@Serializable
data class UnreadFolders(val inbox: Int = 0, val strangers: Int = 0) {
    operator fun get(folder: ChatFolder): Int = if (folder == ChatFolder.Inbox) inbox else strangers
}

/** `POST /v1/conversations/:id/read`. */
@Serializable
data class ReadResult(val conversationId: Int = 0, val messageId: Int? = null, val unread: UnreadFolders? = null)

/** `POST /v1/checkins/:id/share`. */
@Serializable
data class ShareResult(val conversationIds: List<Int> = emptyList())

// MARK: Cuerpos de las peticiones (funciones puras para probarlas).

object ChatBodies {
    const val BODY_MAX = 2000
    const val TITLE_MAX = 60
    const val GROUP_MAX = 50
    const val SHARE_MAX = 20

    /** Video del chat: ≤ 60 s y ≤ 50 MB (el server confía en `duration_ms`). */
    const val VIDEO_MAX_MS = 60_000
    const val VIDEO_MAX_BYTES = 50L * 1024 * 1024

    private fun clean(text: String?): String? = text?.trim()?.takeIf { it.isNotEmpty() }?.take(BODY_MAX)

    /** Una persona = direct (find-or-create); varias = grupo nuevo con nombre opcional. */
    fun createConversation(userIds: List<Int>, title: String?): JsonObject {
        val ids = userIds.distinct()
        return buildJsonObject {
            putJsonArray("user_ids") { ids.forEach { add(JsonPrimitive(it)) } }
            val t = title?.trim().orEmpty()
            if (ids.size > 1 && t.isNotEmpty()) put("title", t.take(TITLE_MAX))
        }
    }

    sealed interface Change {
        data class Title(val title: String) : Change
        /** signed_id de la foto nueva; null la quita. */
        data class Avatar(val signedId: String?) : Change
        data class Muted(val on: Boolean) : Change
        data object MoveToInbox : Change
    }

    fun update(change: Change): JsonObject = buildJsonObject {
        when (change) {
            is Change.Title -> put("title", change.title.trim().take(TITLE_MAX))
            is Change.Avatar -> if (change.signedId == null) put("avatar", JsonNull) else put("avatar", change.signedId)
            is Change.Muted -> put("muted", change.on)
            Change.MoveToInbox -> put("folder", ChatFolder.Inbox.api)
        }
    }

    fun members(userIds: List<Int>): JsonObject = buildJsonObject { putJsonArray("user_ids") { userIds.distinct().forEach { add(JsonPrimitive(it)) } } }

    /** Lo que se manda en un mensaje. */
    sealed interface Outgoing {
        data class Text(val body: String) : Outgoing
        data class Photo(val signedId: String, val caption: String? = null) : Outgoing
        data class Video(val signedId: String, val poster: String?, val durationMs: Int, val caption: String? = null) : Outgoing
        data class Checkin(val id: Int, val note: String? = null) : Outgoing
    }

    fun send(message: Outgoing): JsonObject = buildJsonObject {
        when (message) {
            is Outgoing.Text -> put("body", clean(message.body).orEmpty())
            is Outgoing.Photo -> {
                put("photo", message.signedId)
                clean(message.caption)?.let { put("body", it) }
            }
            is Outgoing.Video -> {
                put("video", message.signedId)
                message.poster?.let { put("poster", it) }
                put("duration_ms", message.durationMs.coerceIn(1, VIDEO_MAX_MS))
                clean(message.caption)?.let { put("body", it) }
            }
            is Outgoing.Checkin -> {
                put("checkin_id", message.id)
                clean(message.note)?.let { put("body", it) }
            }
        }
    }

    fun read(messageId: Int?): JsonObject = buildJsonObject { messageId?.let { put("message_id", it) } }

    fun share(userIds: List<Int>, conversationIds: List<Int>, note: String?): JsonObject = buildJsonObject {
        putJsonArray("user_ids") { userIds.forEach { add(JsonPrimitive(it)) } }
        putJsonArray("conversation_ids") { conversationIds.forEach { add(JsonPrimitive(it)) } }
        clean(note)?.let { put("body", it) }
    }

    /** `DELETE …/members/:username` acepta el @ o sin él. */
    fun memberPath(username: String): String = username.removePrefix("@")
}

// MARK: Fechas del API

/** El API manda ISO 8601 con y sin milisegundos, con `Z` o con desplazamiento. */
object ChatDates {
    fun parse(iso: String?): Instant? {
        if (iso.isNullOrBlank()) return null
        return runCatching { Instant.parse(iso) }.getOrNull() ?: runCatching { OffsetDateTime.parse(iso).toInstant() }.getOrNull()
    }
}

// MARK: Lógica pura (probada en ChatTest)

object ChatLogic {
    /** Lo que se ve como nombre: el del grupo, o el de la otra persona. */
    fun title(c: Conversation): UiText {
        c.title?.trim()?.takeIf { it.isNotEmpty() }?.let { return UiText.Raw(it) }
        if (c.isGroup) {
            val names = c.members.take(3).mapNotNull { it.username ?: it.displayName }
            return if (names.isEmpty()) UiText.res(R.string.chat_group) else UiText.Raw(names.joinToString(", "))
        }
        return c.otherUser?.username?.let { UiText.Raw("@$it") } ?: UiText.res(R.string.chat_deleted_user)
    }

    /** Texto corto del último mensaje en la bandeja: "Tú: hola", "📷 Foto", "Mensaje eliminado"… */
    fun preview(message: ChatMessage?, me: Int?, group: Boolean = false): UiText {
        message ?: return UiText.Raw("")
        if (message.deleted) return UiText.res(R.string.chat_message_deleted)
        val text: UiText = when (message.kind) {
            ChatMessage.KIND_PHOTO -> UiText.res(R.string.chat_preview_photo)
            ChatMessage.KIND_VIDEO -> UiText.res(R.string.chat_preview_video)
            ChatMessage.KIND_CHECKIN -> UiText.res(R.string.chat_preview_checkin)
            ChatMessage.KIND_STORY_REPLY -> message.body?.trim()?.takeIf { it.isNotEmpty() }?.let { UiText.Raw(it) }
                ?: UiText.res(R.string.chat_preview_story_reply)
            ChatMessage.KIND_SYSTEM -> return UiText.Raw(message.body.orEmpty())
            else -> UiText.Raw(message.body?.trim().orEmpty())
        }
        if (message.isMine(me)) return UiText.res(R.string.chat_preview_you, text)
        val name = message.user?.username
        if (group && name != null) return UiText.res(R.string.chat_preview_sender, name, text)
        return text
    }

    /**
     * Une lo que ya había con lo nuevo: sin repetidos (gana lo nuevo), del más viejo al más nuevo.
     * Los que se están mandando (id negativo) van al final, en el orden en que se mandaron.
     */
    fun merge(existing: List<ChatMessage>, incoming: List<ChatMessage>): List<ChatMessage> {
        val byId = LinkedHashMap<Int, ChatMessage>()
        existing.forEach { byId[it.id] = it }
        incoming.forEach { byId[it.id] = it }
        return byId.values.sortedWith { a, b ->
            when {
                (a.id < 0) != (b.id < 0) -> if (a.id < 0) 1 else -1
                a.id < 0 -> b.id.compareTo(a.id)
                else -> a.id.compareTo(b.id)
            }
        }
    }

    /** Un día del chat con sus mensajes (separadores "Hoy", "Ayer", "lunes", "3 dic"). */
    data class DaySection(val day: LocalDate, val messages: List<ChatMessage>)

    fun days(messages: List<ChatMessage>, zone: ZoneId = ZoneId.systemDefault()): List<DaySection> {
        val sections = mutableListOf<DaySection>()
        messages.forEach { m ->
            val day = m.instant.atZone(zone).toLocalDate()
            val last = sections.lastOrNull()
            if (last != null && last.day == day) sections[sections.size - 1] = last.copy(messages = last.messages + m)
            else sections += DaySection(day, listOf(m))
        }
        return sections
    }

    /** "Hoy", "Ayer", "miércoles", "3 dic", "3 dic 2025". */
    fun dayLabel(day: LocalDate, today: LocalDate, locale: Locale): UiText {
        val days = ChronoUnit.DAYS.between(day, today)
        return when {
            days <= 0 -> UiText.res(R.string.fmt_today)
            days == 1L -> UiText.res(R.string.fmt_yesterday_title)
            days < 7 -> UiText.Raw(DateTimeFormatter.ofPattern("EEEE", locale).format(day))
            else -> {
                val en = locale.language == "en"
                val pattern = when {
                    day.year == today.year -> if (en) "MMM d" else "d MMM"
                    en -> "MMM d, yyyy"
                    else -> "d MMM yyyy"
                }
                UiText.Raw(DateTimeFormatter.ofPattern(pattern, locale).format(day))
            }
        }
    }

    /** Mismo remitente y menos de 5 min entre uno y otro: van juntos (sin repetir nombre ni hora). */
    fun sameRun(a: ChatMessage?, b: ChatMessage?): Boolean {
        if (a == null || b == null || a.isSystem || b.isSystem || a.user?.id != b.user?.id) return false
        return java.time.Duration.between(a.instant, b.instant).seconds < 300
    }

    /** "Visto" en un direct: el último mensaje (no de sistema) es mío y el otro ya lo leyó. */
    fun seen(conversation: Conversation, messages: List<ChatMessage>, me: Int?): Boolean {
        if (conversation.isGroup) return false
        val seen = conversation.seenMessageId ?: return false
        val last = messages.lastOrNull { !it.isSystem && it.id > 0 } ?: return false
        return last.isMine(me) && seen >= last.id
    }

    /** Mete (o mueve) una conversación en la bandeja `folder`, ordenada por su último mensaje; si ya no es de ahí, sale. */
    fun upsert(conversation: Conversation, list: List<Conversation>, folder: ChatFolder): List<Conversation> {
        val next = list.filter { it.id != conversation.id }.toMutableList()
        if (conversation.folder != folder) return next
        val index = next.indexOfFirst { it.sortInstant < conversation.sortInstant }.takeIf { it >= 0 } ?: next.size
        next.add(index, conversation)
        return next
    }

    /**
     * Aplica un evento del canal a la bandeja que se está viendo. `open` = la conversación abierta en pantalla
     * (sus mensajes nuevos no cuentan como no leídos).
     */
    fun apply(event: CableEvent, list: List<Conversation>, folder: ChatFolder, me: Int?, open: Int? = null): List<Conversation> = when (event) {
        is CableEvent.Message -> {
            val message = event.message
            val conversation = event.conversation
            if (conversation != null) {
                val c = if (conversation.id == open || message.isMine(me)) conversation.copy(unreadCount = 0) else conversation
                upsert(c, list, folder)
            } else {
                val current = list.firstOrNull { it.id == message.conversationId }
                if (current == null) list
                else {
                    val bump = !message.isMine(me) && message.conversationId != open
                    upsert(
                        current.copy(lastMessage = message, lastMessageAt = message.createdAt, unreadCount = current.unreadCount + if (bump) 1 else 0),
                        list, folder,
                    )
                }
            }
        }
        is CableEvent.ConversationChanged -> upsert(event.conversation, list, folder)
        is CableEvent.Removed -> list.filter { it.id != event.conversationId }
        is CableEvent.Read -> list.map { c ->
            when {
                c.id != event.conversationId -> c
                event.userId == me -> c.copy(unreadCount = 0)
                !c.isGroup -> c.copy(seenMessageId = maxOf(c.seenMessageId ?: 0, event.messageId ?: 0))
                else -> c
            }
        }
        is CableEvent.Typing, is CableEvent.Unknown -> list
    }

    /** Tras mandar mi primer mensaje en una de Desconocidos, la conversación pasa a la bandeja normal. */
    fun afterSending(conversation: Conversation): Conversation = conversation.copy(folder = ChatFolder.Inbox)

    /** La conversación del evento trae hasta 5 miembros sin mí: se conservan los que ya teníamos. */
    fun mergeConversation(current: Conversation?, incoming: Conversation): Conversation =
        if (current != null && incoming.members.size < current.members.size) incoming.copy(members = current.members) else incoming

    /** "escribiendo…" / "@ana está escribiendo…" / "2 personas están escribiendo…". */
    fun typingLabel(users: List<CheckinUser>, group: Boolean): UiText? {
        if (users.isEmpty()) return null
        if (!group) return UiText.res(R.string.chat_typing)
        if (users.size == 1) {
            val name: Any = users[0].username?.let { "@$it" } ?: UiText.res(R.string.common_someone)
            return UiText.res(R.string.chat_typing_one, name)
        }
        return UiText.plural(R.plurals.chat_typing_many, users.size)
    }

    /** Nombre del remitente en grupos. */
    fun senderName(user: CheckinUser?): UiText = user?.username?.let { UiText.Raw("@$it") } ?: UiText.res(R.string.chat_deleted_user)

    /** Duración corta de un video: "0:07", "1:00". */
    fun duration(ms: Int?): String? {
        if (ms == null || ms <= 0) return null
        val s = Math.round(ms / 1000.0).toInt()
        return String.format(Locale.US, "%d:%02d", s / 60, s % 60)
    }

    /** "9+" arriba de 9; null en 0 (badges). */
    fun badge(count: Int): String? = when {
        count <= 0 -> null
        count > 9 -> "9+"
        else -> "$count"
    }
}

/** Personas a las que se puede escribir (de búsquedas, miembros o el otro de un direct). */
data class ChatPerson(val id: Int, val username: String?, val displayName: String? = null, val avatarUrl: String? = null) {
    val handle: String? get() = username?.let { "@$it" }

    companion object {
        fun of(u: User) = ChatPerson(u.id, u.username, u.displayName, u.avatarUrl)
        fun of(u: CheckinUser) = ChatPerson(u.id, u.username, u.displayName, u.avatarUrl)
        fun of(m: ChatMember) = ChatPerson(m.id, m.username, m.displayName, m.avatarUrl)

        /** Recientes para "Nuevo mensaje": los de la bandeja, sin repetir, sin mí ni sin @usuario. */
        fun recents(conversations: List<Conversation>, me: Int?): List<ChatPerson> {
            val seen = mutableSetOf<Int>()
            return conversations.flatMap { c -> if (c.isGroup) c.members.map(::of) else listOfNotNull(c.otherUser?.let(::of)) }
                .filter { it.id != me && it.username != null && seen.add(it.id) }
        }
    }
}

/** A quién se manda un post: una persona (direct) o una conversación (grupo o direct que ya existe). */
sealed interface ShareDestination {
    val key: String

    data class Person(val person: ChatPerson) : ShareDestination {
        override val key: String get() = "u${person.id}"
    }

    data class Chat(val conversation: Conversation) : ShareDestination {
        override val key: String get() = if (conversation.isGroup) "c${conversation.id}" else "u${conversation.otherUser?.id ?: -conversation.id}"
    }

    companion object {
        /** Ids que van en POST /v1/checkins/:id/share: personas (también el otro de un direct) y grupos. */
        fun request(selected: List<ShareDestination>): Pair<List<Int>, List<Int>> {
            val users = mutableListOf<Int>()
            val conversations = mutableListOf<Int>()
            selected.forEach { d ->
                when (d) {
                    is Person -> users += d.person.id
                    is Chat -> {
                        val other = d.conversation.otherUser?.id
                        if (!d.conversation.isGroup && other != null) users += other else conversations += d.conversation.id
                    }
                }
            }
            return users.distinct() to conversations.distinct()
        }
    }
}

/** Links públicos de la web ("Compartir fuera"). */
object PublicLinks {
    const val BASE = "https://spotmybrew.com"

    /**
     * La calificación dentro de la página del lugar (la web la resalta con `?checkin=`). Sin ids de la base: el
     * lugar va por su slug y la calificación por su publicId (con respuestas viejas cae al id y la web redirige).
     */
    fun checkin(c: Checkin): String = checkin(c.publicId ?: c.id.toString(), c.cafe.slug ?: c.cafe.id.toString())

    fun checkin(ref: String, cafeRef: String): String = "${place(cafeRef)}?checkin=$ref"

    /** `/cafeterias/<slug>` (o el id si el API aún no manda slug). */
    fun place(ref: String): String = "$BASE/cafeterias/$ref"
}
