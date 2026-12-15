package com.spotmybrew.app.ui.screens

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.net.Uri
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Inbox
import androidx.compose.material.icons.outlined.PersonAdd
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.repeatOnLifecycle
import com.spotmybrew.app.DebugHooks
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.AppLocale
import com.spotmybrew.app.data.CableEvent
import com.spotmybrew.app.data.ChatBodies
import com.spotmybrew.app.data.ChatFolder
import com.spotmybrew.app.data.ChatLogic
import com.spotmybrew.app.data.ChatMember
import com.spotmybrew.app.data.ChatMessage
import com.spotmybrew.app.data.ChatPerson
import com.spotmybrew.app.data.CheckinUser
import com.spotmybrew.app.data.Conversation
import com.spotmybrew.app.data.Photos
import com.spotmybrew.app.data.ReportTarget
import com.spotmybrew.app.data.text
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Inter
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.SecondaryButton
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.Avatar
import com.spotmybrew.app.ui.components.ChatIcons
import com.spotmybrew.app.ui.components.ConfirmDialog
import com.spotmybrew.app.ui.components.ConversationAvatar
import com.spotmybrew.app.ui.components.ConversationRow
import com.spotmybrew.app.ui.components.FilterSession
import com.spotmybrew.app.ui.components.FolderTabs
import com.spotmybrew.app.ui.components.FullScreenVideo
import com.spotmybrew.app.data.VideoPrep
import com.spotmybrew.app.data.VideoLimits
import androidx.compose.material.icons.outlined.Videocam
import com.spotmybrew.app.ui.components.LinkRow
import com.spotmybrew.app.ui.components.LocalPhotoViewer
import com.spotmybrew.app.ui.components.MenuAction
import com.spotmybrew.app.ui.components.MessageActions
import com.spotmybrew.app.ui.components.MessageRow
import com.spotmybrew.app.ui.components.OverflowMenu
import com.spotmybrew.app.ui.components.PersonPickRow
import com.spotmybrew.app.ui.components.PhotoFilterEditor
import com.spotmybrew.app.ui.components.PhotoItem
import com.spotmybrew.app.ui.components.ReportSheet
import com.spotmybrew.app.ui.components.RoundIconButton
import com.spotmybrew.app.ui.components.SectionLabel
import com.spotmybrew.app.ui.components.SelectedChips
import com.spotmybrew.app.ui.components.SettingsDivider
import com.spotmybrew.app.ui.components.SwitchRow
import com.spotmybrew.app.ui.components.TagPill
import com.spotmybrew.app.ui.components.TypingBubble
import com.spotmybrew.app.ui.components.membersLabel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import retrofit2.HttpException
import java.time.LocalDate
import java.time.ZoneId
import com.spotmybrew.app.ui.components.MentionSuggestionsBar

private fun toast(context: Context, text: String?) {
    if (!text.isNullOrBlank()) Toast.makeText(context, text, Toast.LENGTH_SHORT).show()
}

/** Encabezado de las pantallas del chat: regresar + título (+ acción). */
@Composable
private fun ChatHeader(title: String, onBack: () -> Unit, action: (@Composable () -> Unit)? = null) {
    Row(Modifier.fillMaxWidth().padding(bottom = 6.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        RoundIconButton(AppIcons.Back, stringResource(R.string.chat_back), onClick = onBack)
        Text(title, style = Brand.display(30, tracking = -0.03, lineHeight = 1.0), maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
        action?.invoke()
    }
}

// MARK: Bandeja

/** Mensajes: pestañas Mensajes · Desconocidos (con badge cada una), lista en tiempo real y "Nuevo mensaje". */
@Composable
fun InboxScreen(session: Session, nav: Nav, startFolder: ChatFolder = ChatFolder.Inbox) {
    var folder by remember { mutableStateOf(startFolder) }
    val lists = remember { mutableStateMapOf<ChatFolder, List<Conversation>>() }
    val cursors = remember { mutableStateMapOf<ChatFolder, String?>() }
    val loaded = remember { mutableStateMapOf<ChatFolder, Boolean>() }
    var error by remember { mutableStateOf<String?>(null) }
    var loadingMore by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()

    suspend fun load(f: ChatFolder, more: Boolean = false) {
        if (more) {
            val cursor = cursors[f] ?: return
            if (loadingMore) return
            loadingMore = true
            runCatching { session.client.api.conversations(f.api, cursor) }.onSuccess { page ->
                val seen = lists[f].orEmpty().map { it.id }.toSet()
                lists[f] = lists[f].orEmpty() + page.items.filter { it.id !in seen }
                cursors[f] = page.nextCursor
            }
            loadingMore = false
            return
        }
        runCatching { session.client.call { session.client.api.conversations(f.api) } }
            .onSuccess { lists[f] = it.items; cursors[f] = it.nextCursor; error = null }
            .onFailure { if (lists[f].isNullOrEmpty()) error = it.message }
        loaded[f] = true
    }

    LaunchedEffect(folder) { if (loaded[folder] != true) load(folder) }
    LaunchedEffect(Unit) { session.chat.refreshUnread() }
    // Al volver de un chat (o reconectar) la lista se pone al día; los eventos del canal la actualizan en vivo.
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    LaunchedEffect(lifecycle) {
        lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) { if (loaded[folder] == true) load(folder) }
    }
    DisposableEffect(Unit) {
        val id = session.chat.listen { event ->
            if (event == CableEvent.RECONNECTED) {
                scope.launch { load(folder) }
            } else {
                ChatFolder.entries.filter { loaded[it] == true }.forEach { f ->
                    lists[f] = ChatLogic.apply(event, lists[f].orEmpty(), f, session.userId, session.chat.openConversation)
                }
            }
        }
        onDispose { session.chat.unlisten(id) }
    }

    val items = lists[folder].orEmpty()
    ScreenList(top = 12.dp, spacing = 4.dp) {
        item {
            ChatHeader(stringResource(R.string.chat_title), onBack = nav::back) {
                RoundIconButton(ChatIcons.Compose, stringResource(R.string.chat_new)) { nav.newConversation() }
            }
        }
        item { Box(Modifier.padding(top = 10.dp, bottom = 10.dp)) { FolderTabs(folder, session.chat.unread) { folder = it } } }
        if (folder == ChatFolder.Strangers) item { Text(stringResource(R.string.chat_strangers_hint), fontSize = 13.sp, color = Brand.Muted, modifier = Modifier.padding(bottom = 8.dp)) }
        error?.takeIf { items.isEmpty() }?.let { item { ErrorText(it) } }
        if (loaded[folder] != true && error == null) {
            item { Box(Modifier.fillMaxWidth().padding(top = 40.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = Brand.Accent, strokeWidth = 3.dp, modifier = Modifier.size(32.dp)) } }
        } else if (items.isEmpty() && error == null) {
            item { InboxEmpty(folder) { nav.newConversation() } }
        }
        items(items, key = { it.id }) { c ->
            ConversationRow(c, session.userId, typing = session.chat.typingUsers(c.id).isNotEmpty()) { nav.chat(c.id) }
            if (c.id == items.last().id) LaunchedEffect(c.id) { load(folder, more = true) }
        }
        if (loadingMore) item { Box(Modifier.fillMaxWidth().padding(12.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = Brand.Accent, strokeWidth = 2.dp, modifier = Modifier.size(22.dp)) } }
    }
}

@Composable
private fun InboxEmpty(folder: ChatFolder, onNew: () -> Unit) {
    val inbox = folder == ChatFolder.Inbox
    Column(Modifier.fillMaxWidth().padding(top = 48.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Icon(if (inbox) ChatIcons.PaperPlane else Icons.Outlined.Inbox, null, tint = Brand.Faint, modifier = Modifier.size(34.dp))
        Text(stringResource(if (inbox) R.string.chat_empty_inbox else R.string.chat_empty_strangers), fontSize = 17.sp, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
        Text(stringResource(if (inbox) R.string.chat_empty_inbox_hint else R.string.chat_empty_strangers_hint), fontSize = 14.sp, color = Brand.Muted, textAlign = TextAlign.Center)
        if (inbox) PrimaryButton(stringResource(R.string.chat_new), height = 48.dp, fontSize = 16, modifier = Modifier.width(240.dp).padding(top = 4.dp), onClick = onNew)
    }
}

// MARK: Elegir personas

/** Buscar personas con multi-selección: arriba las elegidas, luego recientes o resultados. */
@Composable
fun PeoplePicker(
    session: Session,
    selected: List<ChatPerson>,
    onChange: (List<ChatPerson>) -> Unit,
    recents: List<ChatPerson> = emptyList(),
    excluded: Set<Int> = emptySet(),
    limit: Int = ChatBodies.GROUP_MAX - 1,
) {
    var query by remember { mutableStateOf("") }
    var results by remember { mutableStateOf<List<ChatPerson>>(emptyList()) }
    LaunchedEffect(query) {
        val q = query.trim()
        if (q.isEmpty()) { results = emptyList(); return@LaunchedEffect }
        delay(250)
        runCatching { session.client.api.searchUsers(q, 20).items }.onSuccess { results = it.map(ChatPerson::of) }
    }
    fun toggle(p: ChatPerson) {
        onChange(if (selected.any { it.id == p.id }) selected.filter { it.id != p.id } else if (selected.size < limit) selected + p else selected)
    }
    val searching = query.isNotBlank()
    val seen = mutableSetOf<Int>()
    val shown = (if (searching) results else recents).filter { it.id != session.userId && it.id !in excluded && it.username != null && seen.add(it.id) }
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        PillField(query, stringResource(R.string.chat_search_people), leading = true) { query = it }
        SelectedChips(selected) { toggle(it) }
        if (shown.isNotEmpty()) SectionLabel(stringResource(if (searching) R.string.chat_people else R.string.chat_recent))
        Column {
            shown.forEach { p -> PersonPickRow(p, selected.any { it.id == p.id }) { toggle(p) } }
        }
        if (searching && shown.isEmpty()) MutedText(stringResource(R.string.chat_no_one_found, query.trim()))
    }
}

// MARK: Nuevo mensaje

/** Una persona = chat directo; varias = grupo (con nombre opcional). */
@Composable
fun NewConversationScreen(session: Session, nav: Nav) {
    var selected by remember { mutableStateOf<List<ChatPerson>>(emptyList()) }
    var title by remember { mutableStateOf("") }
    var recents by remember { mutableStateOf<List<ChatPerson>>(emptyList()) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()
    LaunchedEffect(Unit) {
        runCatching { session.client.api.conversations(ChatFolder.Inbox.api) }.onSuccess { recents = ChatPerson.recents(it.items, session.userId) }
    }
    Box(Modifier.fillMaxSize()) {
        ScreenList(top = 12.dp, spacing = 16.dp, bottom = 200.dp) {
            item { ChatHeader(stringResource(R.string.chat_new), onBack = nav::back) }
            if (selected.size > 1) item {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    SectionLabel(stringResource(R.string.chat_group_name_optional))
                    PillField(title, stringResource(R.string.chat_group_name_hint)) { title = it.take(ChatBodies.TITLE_MAX) }
                }
            }
            item { PeoplePicker(session, selected, { selected = it; error = null }, recents) }
            error?.let { item { ErrorText(it) } }
        }
        if (selected.isNotEmpty()) {
            PrimaryButton(
                when {
                    busy -> "…"
                    selected.size == 1 -> stringResource(R.string.chat_with, selected[0].handle.orEmpty())
                    else -> stringResource(R.string.chat_create_group, selected.size + 1)
                },
                enabled = !busy,
                modifier = Modifier.align(Alignment.BottomCenter).navigationBarsPadding().imePadding().padding(start = 20.dp, end = 20.dp, bottom = 24.dp),
            ) {
                busy = true
                scope.launch {
                    runCatching {
                        session.client.call {
                            session.client.api.createConversation(ChatBodies.createConversation(selected.map { it.id }, title.takeIf { selected.size > 1 }))
                        }
                    }
                        .onSuccess { nav.replaceWithChat(it.id) }
                        .onFailure { error = it.message }
                    busy = false
                }
            }
        }
    }
}

// MARK: Chat

/**
 * Una conversación: burbujas por día, "Visto" (direct), "escribiendo…", texto, foto (con filtros), video corto
 * y calificaciones compartidas. Tiempo real por el canal; sin socket se consulta cada 5 s.
 */
@Composable
fun ChatScreen(session: Session, nav: Nav, conversationId: Int) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val chat = session.chat
    var conversation by remember { mutableStateOf<Conversation?>(null) }
    var messages by remember { mutableStateOf<List<ChatMessage>>(emptyList()) }
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }
    var loadingOlder by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var gone by remember { mutableStateOf(false) }
    var draft by remember { mutableStateOf("") }
    var nextTempId by remember { mutableIntStateOf(-1) }
    var lastReadSent by remember { mutableIntStateOf(0) }
    var deleting by remember { mutableStateOf<ChatMessage?>(null) }
    var reporting by remember { mutableStateOf<ChatMessage?>(null) }
    var video by remember { mutableStateOf<String?>(null) }
    var editing by remember { mutableStateOf<FilterSession?>(null) }
    var attachMenu by remember { mutableStateOf(false) }
    var resumed by remember { mutableStateOf(true) }
    val openPhoto = LocalPhotoViewer.current
    val me = session.userId
    val myUser = me?.let { CheckinUser(it, session.username, session.displayName, session.avatarUrl) }

    fun takeTempId(): Int = nextTempId.also { nextTempId -= 1 }

    suspend fun markRead() {
        val last = messages.lastOrNull { it.id > 0 }?.id ?: return
        if (last <= lastReadSent) return
        lastReadSent = last
        runCatching { session.client.api.markConversationRead(conversationId, ChatBodies.read(last)) }.onSuccess { chat.apply(it) }
    }

    suspend fun load() {
        try {
            val (c, page) = withContext(Dispatchers.Main) {
                val c = async { session.client.api.conversation(conversationId) }
                val p = async { session.client.api.messages(conversationId) }
                c.await() to p.await()
            }
            conversation = c
            messages = ChatLogic.merge(messages.filter { it.id < 0 }, page.items)
            nextBefore = page.nextBefore
            error = null
            loaded = true
            markRead()
        } catch (e: HttpException) {
            if (e.code() == 404 || e.code() == 403) gone = true else error = runCatching { session.client.call<Unit> { throw e } }.exceptionOrNull()?.message
            loaded = true
        } catch (e: kotlinx.coroutines.CancellationException) {
            throw e
        } catch (e: Exception) {
            error = context.getString(R.string.error_offline)
            loaded = true
        }
    }

    suspend fun loadOlder() {
        val before = nextBefore ?: return
        if (loadingOlder) return
        loadingOlder = true
        runCatching { session.client.api.messages(conversationId, before) }.onSuccess {
            messages = ChatLogic.merge(messages, it.items)
            nextBefore = it.nextBefore
        }
        loadingOlder = false
    }

    /** Lo más nuevo (al volver a la app, al reconectar o por polling). */
    suspend fun refreshLatest() {
        if (!loaded || gone) return
        runCatching { session.client.api.messages(conversationId) }.onSuccess { messages = ChatLogic.merge(messages, it.items) }
        runCatching { session.client.api.conversation(conversationId) }.onSuccess { conversation = it }
        markRead()
    }

    LaunchedEffect(conversationId) { load() }
    // Abierta en pantalla: no cuenta como no leída ni manda push. Al volver a la app, se pone al día.
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    LaunchedEffect(lifecycle) {
        lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            resumed = true
            chat.setOpen(conversationId)
            refreshLatest()
            try { kotlinx.coroutines.awaitCancellation() } finally { resumed = false }
        }
    }
    DisposableEffect(conversationId) {
        val id = chat.listen { event ->
            when {
                event == CableEvent.RECONNECTED -> scope.launch { refreshLatest() }
                event is CableEvent.Message && event.message.conversationId == conversationId -> {
                    messages = ChatLogic.merge(messages, listOf(event.message))
                    event.conversation?.let { conversation = ChatLogic.mergeConversation(conversation, it) }
                    scope.launch { markRead() }
                }
                event is CableEvent.Read && event.conversationId == conversationId -> {
                    val c = conversation
                    if (event.userId != me && c != null && !c.isGroup) conversation = c.copy(seenMessageId = maxOf(c.seenMessageId ?: 0, event.messageId ?: 0))
                }
                event is CableEvent.ConversationChanged && event.conversation.id == conversationId -> {
                    conversation = ChatLogic.mergeConversation(conversation, event.conversation)
                    scope.launch { refreshLatest() }
                }
                event is CableEvent.Removed && event.conversationId == conversationId -> gone = true
            }
        }
        onDispose {
            chat.unlisten(id)
            if (chat.openConversation == conversationId) chat.setOpen(null)
        }
    }
    // Respaldo sin WebSocket: cada 5 s mientras la app está al frente.
    LaunchedEffect(chat.live, resumed, loaded) {
        if (chat.live || !resumed || !loaded || DebugHooks.mock) return@LaunchedEffect
        while (true) {
            delay(5_000)
            refreshLatest()
        }
    }

    fun fail(id: Int, message: String?) {
        messages = messages.map { if (it.id == id) it.copy(sending = false, failed = true) else it }
        toast(context, message ?: context.getString(R.string.chat_send_failed))
    }

    suspend fun post(outgoing: ChatBodies.Outgoing, local: ChatMessage) {
        messages = ChatLogic.merge(messages, listOf(local))
        runCatching { session.client.call { session.client.api.sendMessage(conversationId, ChatBodies.send(outgoing)) } }
            .onSuccess { sent ->
                messages = ChatLogic.merge(messages.filter { it.id != local.id }, listOf(sent))
                conversation?.takeIf { it.folder == ChatFolder.Strangers }?.let { conversation = ChatLogic.afterSending(it) }
                markRead()
            }
            .onFailure { fail(local.id, it.message) }
    }

    fun now() = java.time.Instant.now().toString()

    fun sendText() {
        val text = draft.trim()
        if (text.isEmpty()) return
        draft = ""
        scope.launch { post(ChatBodies.Outgoing.Text(text), ChatMessage(takeTempId(), conversationId, ChatMessage.KIND_TEXT, text, user = myUser, createdAt = now(), sending = true)) }
    }

    fun sendPhoto(jpeg: ByteArray) {
        val local = ChatMessage(takeTempId(), conversationId, ChatMessage.KIND_PHOTO, user = myUser, createdAt = now(), sending = true, localImage = jpeg)
        messages = ChatLogic.merge(messages, listOf(local))
        scope.launch {
            runCatching { session.client.uploadPhoto(jpeg) }
                .onSuccess { post(ChatBodies.Outgoing.Photo(it), local) }
                .onFailure { fail(local.id, it.message) }
        }
    }

    /** Video corto (galería o cámara): se recorta a 60 s y se comprime a 720p con su póster, como en iOS. */
    fun sendVideo(uri: Uri) = scope.launch {
        val local = ChatMessage(takeTempId(), conversationId, ChatMessage.KIND_VIDEO, user = myUser, createdAt = now(), sending = true,
            localImage = withContext(Dispatchers.IO) { VideoPrep.poster(context, uri) })
        messages = ChatLogic.merge(messages, listOf(local))
        val prepared = try {
            VideoPrep.prepare(context, uri, VideoLimits.CHAT_MAX_MS)
        } catch (e: VideoPrep.PrepError) {
            messages = messages.filter { it.id != local.id }
            toast(context, context.getString(e.messageRes))
            return@launch
        }
        val sized = local.copy(durationMs = prepared.durationMs, localImage = prepared.poster ?: local.localImage)
        messages = messages.map { if (it.id == local.id) sized else it }
        runCatching {
            val bytes = withContext(Dispatchers.IO) { prepared.file.readBytes() }
            val videoId = session.client.uploadFile(bytes, "video.mp4", "video/mp4")
            val posterId = prepared.poster?.let { runCatching { session.client.uploadPhoto(it) }.getOrNull() }
            videoId to posterId
        }
            .onSuccess { (v, p) -> post(ChatBodies.Outgoing.Video(v, p, prepared.durationMs), sized) }
            .onFailure { fail(local.id, it.message) }
        prepared.file.delete()
    }

    fun openImage(uri: Uri) = scope.launch {
        Photos.decode(context, uri)?.let { editing = FilterSession(it) } ?: toast(context, context.getString(R.string.rate_photo_unreadable))
    }

    val picker = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        val type = context.contentResolver.getType(uri).orEmpty()
        if (type.startsWith("video/")) sendVideo(uri) else openImage(uri)
    }
    var cameraUri by remember { mutableStateOf<Uri?>(null) }
    val camera = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { ok -> cameraUri?.takeIf { ok }?.let { openImage(it) } }
    var videoUri by remember { mutableStateOf<Uri?>(null) }
    val recorder = rememberLauncherForActivityResult(CaptureShortVideo(VideoLimits.CHAT_MAX_MS)) { ok -> videoUri?.takeIf { ok }?.let { sendVideo(it) } }
    val cameraGate = com.spotmybrew.app.ui.components.rememberCameraGate()

    val c = conversation
    val typingText = ChatLogic.typingLabel(chat.typingUsers(conversationId), c?.isGroup == true)?.text()
    val listState = rememberLazyListState()
    LaunchedEffect(messages.lastOrNull()?.id, typingText != null) { if (!loadingOlder && messages.isNotEmpty()) listState.animateScrollToItem(0) }

    val status = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    Column(Modifier.fillMaxSize().background(Brand.Bg).navigationBarsPadding().imePadding()) {
        // Encabezado: tocar el nombre abre la info.
        Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = status + 8.dp, bottom = 8.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            RoundIconButton(AppIcons.Back, stringResource(R.string.chat_back)) { nav.back() }
            Row(
                Modifier.weight(1f).clip(RoundedCornerShape(16.dp)).clickable(enabled = c != null, onClickLabel = stringResource(R.string.chat_open_info)) { nav.chatInfo(conversationId) },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                if (c != null) ConversationAvatar(c, me, size = 40.dp)
                Column(Modifier.weight(1f)) {
                    Text(c?.let { ChatLogic.title(it).text() } ?: " ", fontSize = 17.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    val subtitle = typingText ?: when {
                        c == null -> ""
                        c.isGroup -> membersLabel(c.membersCount ?: c.members.size)
                        c.muted -> stringResource(R.string.chat_muted)
                        else -> c.otherUsername?.let { "@$it" }.orEmpty()
                    }
                    Text(subtitle, fontSize = 12.sp, fontWeight = if (typingText != null) FontWeight.SemiBold else FontWeight.Normal, color = if (typingText != null) Brand.Accent else Brand.Muted, maxLines = 1)
                }
            }
        }
        HorizontalDivider(color = Brand.Line)
        if (c?.folder == ChatFolder.Strangers) StrangerBanner(session, nav, c) { conversation = ChatLogic.mergeConversation(conversation, it) }

        // Mensajes: lista invertida (lo nuevo abajo, pegado al teclado).
        val zone = ZoneId.systemDefault()
        val today = LocalDate.now(zone)
        val rows = buildList<@Composable () -> Unit> {
            if (typingText != null) add { Box(Modifier.padding(top = 6.dp)) { TypingBubble(typingText) } }
            if (c != null && ChatLogic.seen(c, messages, me)) add {
                Text(stringResource(R.string.chat_seen), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Brand.Faint, textAlign = TextAlign.End, modifier = Modifier.fillMaxWidth().padding(top = 2.dp))
            }
        }
        LazyColumn(
            state = listState, reverseLayout = true, modifier = Modifier.weight(1f).fillMaxWidth(),
            contentPadding = PaddingValues(horizontal = 14.dp, vertical = 8.dp),
        ) {
            items(rows.size) { rows[it]() }
            val sections = ChatLogic.days(messages, zone)
            sections.asReversed().forEach { section ->
                val list = section.messages
                for (i in list.indices.reversed()) {
                    val m = list[i]
                    item(key = "m${m.id}") {
                        MessageRow(
                            m, mine = m.isMine(me), group = c?.isGroup == true,
                            firstInRun = !ChatLogic.sameRun(list.getOrNull(i - 1), m),
                            lastInRun = !ChatLogic.sameRun(m, list.getOrNull(i + 1)),
                            actions = MessageActions(
                                onOpenPhoto = { url -> openPhoto(listOf(PhotoItem(url, context.getString(R.string.chat_photo), "")), 0) },
                                onOpenVideo = { video = it },
                                onOpenCheckin = { nav.checkin(it.id, cafeId = it.cafe.id) },
                                onCopy = { text ->
                                    context.getSystemService(ClipboardManager::class.java)?.setPrimaryClip(ClipData.newPlainText("", text))
                                    toast(context, context.getString(R.string.chat_copied))
                                },
                                onDelete = { deleting = m },
                                onReport = { reporting = m },
                                onRetry = {
                                    val body = m.body
                                    if (m.failed && m.kind == ChatMessage.KIND_TEXT && body != null) {
                                        messages = messages.filter { it.id != m.id }
                                        scope.launch { post(ChatBodies.Outgoing.Text(body), ChatMessage(takeTempId(), conversationId, ChatMessage.KIND_TEXT, body, user = myUser, createdAt = now(), sending = true)) }
                                    }
                                },
                            ),
                        )
                    }
                }
                item(key = "d${section.day}") {
                    Box(Modifier.fillMaxWidth().padding(vertical = 12.dp), contentAlignment = Alignment.Center) {
                        Text(
                            ChatLogic.dayLabel(section.day, today, AppLocale.current).text(), fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Brand.Faint,
                            modifier = Modifier.clip(RoundedCornerShape(12.dp)).background(Brand.Card).padding(horizontal = 10.dp, vertical = 4.dp),
                        )
                    }
                }
            }
            if (nextBefore != null) item(key = "older") {
                LaunchedEffect(nextBefore) { loadOlder() }
                Box(Modifier.fillMaxWidth().padding(12.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = Brand.Accent, strokeWidth = 2.dp, modifier = Modifier.size(22.dp)) }
            }
            item(key = "state") {
                when {
                    !loaded && error == null -> Box(Modifier.fillMaxWidth().padding(top = 60.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = Brand.Accent, strokeWidth = 3.dp, modifier = Modifier.size(32.dp)) }
                    error != null && messages.isEmpty() -> Column(Modifier.fillMaxWidth().padding(top = 40.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        ErrorText(error)
                        SecondaryButton(stringResource(R.string.common_retry), height = 44.dp, modifier = Modifier.width(200.dp)) { scope.launch { load() } }
                    }
                    gone -> MutedCentered(stringResource(R.string.chat_gone))
                    loaded && messages.isEmpty() -> MutedCentered(stringResource(R.string.chat_say_hi))
                }
            }
        }

        // Contrato v11: sugerencias al escribir "@…".
        MentionSuggestionsBar(session, draft, onPick = { draft = it.take(ChatBodies.BODY_MAX) }, modifier = Modifier.padding(horizontal = 12.dp))
        // Caja de texto: adjuntar · mensaje · enviar.
        Row(Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 8.dp), verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Box {
                RoundIconButton(AppIcons.PlusThin, stringResource(R.string.chat_attach)) { if (c != null && !gone) attachMenu = true }
                DropdownMenu(expanded = attachMenu, onDismissRequest = { attachMenu = false }, containerColor = Brand.Card, shape = RoundedCornerShape(16.dp)) {
                    DropdownMenuItem(
                        text = { Text(stringResource(R.string.chat_camera), fontSize = 15.sp, fontWeight = FontWeight.SemiBold) },
                        leadingIcon = { Icon(AppIcons.Camera, null, tint = Brand.Ink, modifier = Modifier.size(20.dp)) },
                        onClick = {
                            attachMenu = false
                            cameraGate({
                                val uri = Photos.cameraUri(context).also { cameraUri = it }
                                runCatching { camera.launch(uri) }.onFailure { toast(context, context.getString(R.string.rate_no_camera)) }
                            }, { toast(context, context.getString(R.string.rate_no_camera)) })
                        },
                    )
                    DropdownMenuItem(
                        text = { Text(stringResource(R.string.chat_record_video), fontSize = 15.sp, fontWeight = FontWeight.SemiBold) },
                        leadingIcon = { Icon(Icons.Outlined.Videocam, null, tint = Brand.Ink, modifier = Modifier.size(20.dp)) },
                        onClick = {
                            attachMenu = false
                            cameraGate({
                                val uri = VideoPrep.cameraUri(context).also { videoUri = it }
                                runCatching { recorder.launch(uri) }.onFailure { toast(context, context.getString(R.string.rate_no_camera)) }
                            }, { toast(context, context.getString(R.string.rate_no_camera)) })
                        },
                    )
                    DropdownMenuItem(
                        text = { Text(stringResource(R.string.chat_photo_or_video), fontSize = 15.sp, fontWeight = FontWeight.SemiBold) },
                        leadingIcon = { Icon(AppIcons.Image, null, tint = Brand.Ink, modifier = Modifier.size(20.dp)) },
                        onClick = {
                            attachMenu = false
                            picker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageAndVideo))
                        },
                    )
                }
            }
            val placeholder = stringResource(R.string.chat_placeholder)
            BasicTextField(
                value = draft,
                onValueChange = {
                    draft = it.take(ChatBodies.BODY_MAX)
                    if (it.isNotEmpty()) chat.sendTyping(conversationId)
                },
                enabled = !gone,
                maxLines = 5,
                textStyle = TextStyle(fontFamily = Inter, fontSize = 16.sp, color = Brand.Ink),
                cursorBrush = SolidColor(Brand.Accent),
                modifier = Modifier.weight(1f).semantics { contentDescription = placeholder },
                decorationBox = { inner ->
                    Box(Modifier.heightIn(min = 44.dp).clip(RoundedCornerShape(22.dp)).background(Brand.Card).padding(horizontal = 16.dp, vertical = 11.dp)) {
                        if (draft.isEmpty()) Text(placeholder, fontSize = 16.sp, color = Brand.Muted)
                        inner()
                    }
                },
            )
            val canSend = c != null && !gone && draft.isNotBlank()
            val sendLabel = stringResource(R.string.chat_send)
            Box(
                Modifier.size(44.dp).clip(CircleShape).background(if (canSend) Brand.Accent else Brand.StarOff)
                    .clickable(enabled = canSend) { sendText() }
                    .semantics { contentDescription = sendLabel },
                contentAlignment = Alignment.Center,
            ) { Icon(ChatIcons.ArrowUp, null, tint = Brand.OnAccent, modifier = Modifier.size(20.dp)) }
        }
    }

    deleting?.let { m ->
        ConfirmDialog(
            title = stringResource(R.string.chat_delete_title),
            text = stringResource(R.string.chat_delete_text),
            confirm = stringResource(R.string.chat_delete_confirm),
            onConfirm = {
                deleting = null
                val before = messages
                messages = messages.map { if (it.id == m.id) it.copy(deleted = true, body = null, photoUrl = null, videoUrl = null, checkin = null) else it }
                scope.launch {
                    runCatching { session.client.expectOk { deleteMessage(m.id) } }
                        .onFailure { messages = before; toast(context, it.message ?: context.getString(R.string.chat_delete_failed)) }
                }
            },
            onDismiss = { deleting = null },
        )
    }
    reporting?.let { m ->
        val who = m.user?.username?.let { "@$it" } ?: stringResource(R.string.common_someone)
        ReportSheet(session, ReportTarget.MessageTarget(m.id), stringResource(R.string.chat_report_message, who)) { reporting = null }
    }
    video?.let { FullScreenVideo(it) { video = null } }
    editing?.let { open ->
        PhotoFilterEditor(open, onCancel = { editing = null }) { jpeg, _ ->
            editing = null
            sendPhoto(jpeg)
        }
    }
}

@Composable
private fun MutedCentered(text: String) {
    Text(text, fontSize = 15.sp, color = Brand.Muted, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth().padding(top = 60.dp))
}

/** "No sigues a esta persona…": Aceptar (pasa a Mensajes) o Bloquear. */
@Composable
private fun StrangerBanner(session: Session, nav: Nav, c: Conversation, onUpdated: (Conversation) -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    Column(Modifier.fillMaxWidth().background(Brand.Card).padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(
            if (c.isGroup) stringResource(R.string.chat_stranger_banner_group) else stringResource(R.string.chat_stranger_banner, ChatLogic.title(c).text()),
            fontSize = 13.sp, color = Brand.InkSoft,
        )
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            PrimaryButton(stringResource(R.string.chat_accept), height = 38.dp, fontSize = 14, modifier = Modifier.weight(1f)) {
                scope.launch {
                    runCatching { session.client.call { session.client.api.updateConversation(c.id, ChatBodies.update(ChatBodies.Change.MoveToInbox)) } }
                        .onSuccess { onUpdated(it); session.chat.refreshUnread() }
                        .onFailure { toast(context, context.getString(R.string.chat_move_failed)) }
                }
            }
            c.otherUsername?.let { name ->
                SecondaryButton(stringResource(R.string.chat_block), height = 38.dp, modifier = Modifier.weight(1f)) {
                    scope.launch {
                        runCatching { session.client.call { session.client.api.block(name) } }
                            .onSuccess { toast(context, context.getString(R.string.chat_blocked, name)); nav.back() }
                            .onFailure { toast(context, it.message) }
                    }
                }
            }
        }
    }
}

/** Grabar video con la cámara del sistema con límite de duración (como iOS: ≤ 60 s en el chat). */
class CaptureShortVideo(private val maxMs: Int) : ActivityResultContracts.CaptureVideo() {
    override fun createIntent(context: Context, input: Uri): android.content.Intent = super.createIntent(context, input)
        .putExtra(android.provider.MediaStore.EXTRA_DURATION_LIMIT, maxMs / 1000)
        .putExtra(android.provider.MediaStore.EXTRA_VIDEO_QUALITY, 1)
}

// MARK: Info del chat

/**
 * Grupo: foto, nombre, miembros (admins agregan, quitan, renombran y cambian la foto), silenciar y salir.
 * Direct: perfil, silenciar, bloquear, reportar y quitar de tu lista.
 */
@Composable
fun ChatInfoScreen(session: Session, nav: Nav, conversationId: Int) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var conversation by remember { mutableStateOf<Conversation?>(null) }
    var error by remember { mutableStateOf<String?>(null) }
    var busy by remember { mutableStateOf(false) }
    var renaming by remember { mutableStateOf(false) }
    var newTitle by remember { mutableStateOf("") }
    var adding by remember { mutableStateOf(false) }
    var confirmLeave by remember { mutableStateOf(false) }
    var confirmBlock by remember { mutableStateOf(false) }
    var reportingUser by remember { mutableStateOf(false) }
    var removing by remember { mutableStateOf<ChatMember?>(null) }
    var avatarEditing by remember { mutableStateOf<FilterSession?>(null) }
    val me = session.userId

    suspend fun load() {
        runCatching { session.client.call { session.client.api.conversation(conversationId) } }
            .onSuccess { conversation = it; error = null }
            .onFailure { error = it.message }
    }
    LaunchedEffect(conversationId) { load() }

    fun update(change: ChatBodies.Change, failure: Int = R.string.chat_save_failed) = scope.launch {
        busy = true
        runCatching { session.client.call { session.client.api.updateConversation(conversationId, ChatBodies.update(change)) } }
            .onSuccess { conversation = it; if (change == ChatBodies.Change.MoveToInbox) session.chat.refreshUnread() }
            .onFailure { toast(context, it.message ?: context.getString(failure)) }
        busy = false
    }

    val avatarPicker = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri != null) scope.launch {
            // La foto del grupo es cuadrada: se recorta antes de abrir el editor.
            Photos.decode(context, uri)?.let { Photos.squareThumb(it, minOf(Photos.AVATAR_SIDE, minOf(it.width, it.height))) }
                ?.let { avatarEditing = FilterSession(it) }
        }
    }

    val c = conversation
    ScreenList(top = 12.dp, spacing = 18.dp) {
        item { ChatHeader(stringResource(if (c?.isGroup == true) R.string.chat_info_group else R.string.chat_info_direct), onBack = nav::back) }
        if (c == null) {
            item { if (error != null) ErrorText(error) else Box(Modifier.fillMaxWidth().padding(top = 60.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = Brand.Accent, strokeWidth = 3.dp, modifier = Modifier.size(32.dp)) } }
            return@ScreenList
        }
        item {
            Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Box {
                    ConversationAvatar(c, me, size = 96.dp)
                    if (c.isGroup && c.isAdmin) {
                        val label = stringResource(R.string.chat_change_group_photo)
                        Box(
                            Modifier.align(Alignment.BottomEnd).size(34.dp).clip(CircleShape).background(Brand.Accent)
                                .clickable { avatarPicker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }
                                .semantics { contentDescription = label },
                            contentAlignment = Alignment.Center,
                        ) { Icon(AppIcons.Camera, null, tint = Brand.OnAccent, modifier = Modifier.size(16.dp)) }
                    }
                }
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text(ChatLogic.title(c).text(), style = Brand.display(24, tracking = -0.02, lineHeight = 1.05), textAlign = TextAlign.Center)
                    if (c.isGroup && c.isAdmin) {
                        val label = stringResource(R.string.chat_rename)
                        Box(Modifier.size(32.dp).clip(CircleShape).clickable { newTitle = c.title.orEmpty(); renaming = true }.semantics { contentDescription = label }, contentAlignment = Alignment.Center) {
                            Icon(AppIcons.Pencil, null, tint = Brand.Muted, modifier = Modifier.size(16.dp))
                        }
                    }
                }
                Text(if (c.isGroup) membersLabel(c.membersCount ?: c.members.size) else c.otherUsername?.let { "@$it" }.orEmpty(), fontSize = 14.sp, color = Brand.Muted)
                if (busy) CircularProgressIndicator(color = Brand.Accent, strokeWidth = 2.dp, modifier = Modifier.size(20.dp))
            }
        }
        item {
            Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(Brand.Card)) {
                c.otherUsername?.let { name ->
                    LinkRow(stringResource(R.string.chat_view_profile)) { nav.user(name) }
                    SettingsDivider()
                }
                SwitchRow(stringResource(R.string.chat_mute), checked = c.muted) { update(ChatBodies.Change.Muted(it)) }
                if (c.folder == ChatFolder.Strangers) {
                    SettingsDivider()
                    LinkRow(stringResource(R.string.chat_move_to_inbox)) { update(ChatBodies.Change.MoveToInbox, R.string.chat_move_failed) }
                }
            }
        }
        if (c.isGroup) {
            item {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    SectionLabel(stringResource(R.string.chat_members), Modifier.weight(1f))
                    if (c.isAdmin) {
                        Row(
                            Modifier.clip(RoundedCornerShape(12.dp)).clickable { adding = true }.padding(6.dp),
                            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            Icon(Icons.Outlined.PersonAdd, null, tint = Brand.Accent, modifier = Modifier.size(18.dp))
                            Text(stringResource(R.string.chat_add), fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Brand.Accent)
                        }
                    }
                }
            }
            items(c.members, key = { it.id }) { m ->
                Row(Modifier.fillMaxWidth().padding(vertical = 2.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Avatar(m.displayName ?: m.username, m.avatarUrl, size = 40.dp, own = m.id == me)
                    Column(Modifier.weight(1f)) {
                        val handle = m.username?.let { "@$it" } ?: stringResource(R.string.common_someone)
                        Text(if (m.id == me) stringResource(R.string.chat_you_suffix, handle) else handle, fontSize = 15.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        m.displayName?.takeIf { it.isNotBlank() }?.let { Text(it, fontSize = 13.sp, color = Brand.Muted, maxLines = 1) }
                    }
                    if (m.isAdmin) TagPill(stringResource(R.string.chat_admin), color = Brand.Star)
                    if (c.isAdmin && m.id != me) {
                        OverflowMenu(
                            stringResource(R.string.chat_member_options, m.username?.let { "@$it" }.orEmpty()),
                            buildList {
                                m.username?.let { name -> add(MenuAction(context.getString(R.string.chat_view_profile)) { nav.user(name) }) }
                                add(MenuAction(context.getString(R.string.chat_remove_from_group), danger = true) { removing = m })
                            },
                        )
                    }
                }
            }
        }
        item {
            Column(Modifier.fillMaxWidth().padding(top = 8.dp).clip(RoundedCornerShape(20.dp)).background(Brand.Card)) {
                c.otherUsername?.let { name ->
                    LinkRow(stringResource(R.string.chat_report_user, name), color = Brand.Error) { reportingUser = true }
                    SettingsDivider()
                    LinkRow(stringResource(R.string.chat_block_user, name), color = Brand.Error) { confirmBlock = true }
                    SettingsDivider()
                }
                LinkRow(stringResource(if (c.isGroup) R.string.chat_leave_group else R.string.chat_remove_from_list), color = Brand.Error) { confirmLeave = true }
            }
        }
    }

    if (c == null) return
    if (renaming) {
        ConfirmDialog(
            title = stringResource(R.string.chat_group_name),
            text = "",
            confirm = stringResource(R.string.common_save),
            danger = false,
            confirmEnabled = newTitle.isNotBlank(),
            onConfirm = { renaming = false; update(ChatBodies.Change.Title(newTitle)) },
            onDismiss = { renaming = false },
        ) { PillField(newTitle, stringResource(R.string.chat_name), autoFocus = true) { newTitle = it.take(ChatBodies.TITLE_MAX) } }
    }
    if (confirmLeave) {
        ConfirmDialog(
            title = stringResource(if (c.isGroup) R.string.chat_leave_title else R.string.chat_leave_direct_title),
            text = stringResource(if (c.isGroup) R.string.chat_leave_group_text else R.string.chat_leave_direct_text),
            confirm = stringResource(if (c.isGroup) R.string.chat_leave_group else R.string.chat_remove_from_list),
            onConfirm = {
                confirmLeave = false
                val mine = session.username ?: return@ConfirmDialog
                scope.launch {
                    runCatching { session.client.expectOk { removeMember(conversationId, ChatBodies.memberPath(mine)) } }
                        .onSuccess { session.chat.refreshUnread(); nav.popChat(conversationId) }
                        .onFailure { toast(context, it.message ?: context.getString(R.string.chat_leave_failed)) }
                }
            },
            onDismiss = { confirmLeave = false },
        )
    }
    if (confirmBlock) {
        val name = c.otherUsername.orEmpty()
        ConfirmDialog(
            title = stringResource(R.string.chat_block_title, "@$name"),
            text = stringResource(R.string.chat_block_text),
            confirm = stringResource(R.string.chat_block),
            onConfirm = {
                confirmBlock = false
                scope.launch {
                    runCatching { session.client.call { session.client.api.block(name) } }
                        .onSuccess { toast(context, context.getString(R.string.chat_blocked, name)); nav.popChat(conversationId) }
                        .onFailure { toast(context, it.message) }
                }
            },
            onDismiss = { confirmBlock = false },
        )
    }
    removing?.let { m ->
        val handle = m.username?.let { "@$it" }.orEmpty()
        ConfirmDialog(
            title = stringResource(R.string.chat_remove_title, handle),
            text = "",
            confirm = stringResource(R.string.chat_remove),
            onConfirm = {
                removing = null
                val name = m.username ?: return@ConfirmDialog
                scope.launch {
                    runCatching { session.client.expectOk { removeMember(conversationId, name) } }
                        .onSuccess { load() }
                        .onFailure { toast(context, it.message ?: context.getString(R.string.chat_remove_failed)) }
                }
            },
            onDismiss = { removing = null },
        )
    }
    if (reportingUser) {
        c.otherUser?.let { u -> ReportSheet(session, ReportTarget.UserTarget(u.id), stringResource(R.string.chat_report_user, u.username.orEmpty())) { reportingUser = false } }
    }
    if (adding) AddMembersSheet(session, c, onDismiss = { adding = false }) { conversation = it; adding = false }
    avatarEditing?.let { open ->
        PhotoFilterEditor(open, onCancel = { avatarEditing = null }) { jpeg, _ ->
            avatarEditing = null
            scope.launch {
                busy = true
                runCatching {
                    val id = session.client.uploadPhoto(jpeg)
                    session.client.call { session.client.api.updateConversation(conversationId, ChatBodies.update(ChatBodies.Change.Avatar(id))) }
                }
                    .onSuccess { conversation = it }
                    .onFailure { toast(context, it.message ?: context.getString(R.string.chat_photo_failed)) }
                busy = false
            }
        }
    }
}

/** Agregar personas al grupo (solo admins). */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun AddMembersSheet(session: Session, conversation: Conversation, onDismiss: () -> Unit, onAdded: (Conversation) -> Unit) {
    val scope = rememberCoroutineScope()
    var selected by remember { mutableStateOf<List<ChatPerson>>(emptyList()) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = Brand.Bg) {
        Column(Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 24.dp).imePadding(), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Text(stringResource(R.string.chat_add_to_group), style = Brand.display(28, tracking = -0.03, lineHeight = 1.0))
            Box(Modifier.weight(1f, fill = false)) {
                LazyColumn { item {
                    PeoplePicker(
                        session, selected, { selected = it }, excluded = conversation.members.map { it.id }.toSet(),
                        limit = maxOf(1, ChatBodies.GROUP_MAX - (conversation.membersCount ?: conversation.members.size)),
                    )
                } }
            }
            ErrorText(error)
            if (selected.isNotEmpty()) {
                PrimaryButton(if (busy) "…" else stringResource(R.string.chat_add_count, selected.size), enabled = !busy) {
                    busy = true
                    scope.launch {
                        runCatching { session.client.call { session.client.api.addMembers(conversation.id, ChatBodies.members(selected.map { it.id })) } }
                            .onSuccess(onAdded)
                            .onFailure { error = it.message }
                        busy = false
                    }
                }
            }
            Spacer(Modifier.heightIn(min = 8.dp))
        }
    }
}
