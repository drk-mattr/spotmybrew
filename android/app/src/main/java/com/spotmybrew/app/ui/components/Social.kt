package com.spotmybrew.app.ui.components

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.COMMENT_MAX
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.CheckinUser
import com.spotmybrew.app.data.Comment
import com.spotmybrew.app.data.CommentTarget
import com.spotmybrew.app.data.Comments
import com.spotmybrew.app.data.Feed
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Inter
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

/** Íconos de trazo del contrato v6 (mismo estilo que [AppIcons]). */
object SocialIcons {
    private fun icon(name: String, stroke: Float, vararg paths: String) =
        ImageVector.Builder(name, 24.dp, 24.dp, 24f, 24f).apply {
            paths.forEach {
                addPath(
                    pathData = addPathNodes(it),
                    stroke = SolidColor(Color.Black),
                    strokeLineWidth = stroke,
                    strokeLineCap = StrokeCap.Round,
                    strokeLineJoin = StrokeJoin.Round,
                )
            }
        }.build()

    val Comment = icon("comment", 2f, "M4.5 5.5h15a1 1 0 0 1 1 1v9a1 1 0 0 1-1 1H10l-4.5 3.5v-3.5h-1a1 1 0 0 1-1-1v-9a1 1 0 0 1 1-1z")
    val Repost = icon("repost", 2f, "M4 11V9a3 3 0 0 1 3-3h12", "m16 3 3 3-3 3", "M20 13v2a3 3 0 0 1-3 3H5", "m8 21-3-3 3-3")
    val Gear = icon(
        "gear", 2f,
        "M12 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6z",
        "M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z",
    )
    val Send = icon("send", 2.2f, "M12 19V5", "m6 11 6-6 6 6")
    val Globe = icon("globe", 2f, "M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18z", "M3 12h18", "M12 3c2.5 2.6 3.8 5.6 3.8 9s-1.3 6.4-3.8 9c-2.5-2.6-3.8-5.6-3.8-9S9.5 5.6 12 3z")
}

/** Abrir la hoja de comentarios (la pinta MainNav): check-in, si acepta comentarios (null = no sabemos) y el conteo. */
data class CommentsTarget(val checkinId: Int, val enabled: Boolean?, val count: Int)

val LocalComments = staticCompositionLocalOf<(CommentsTarget) -> Unit> { {} }

/** Banner arriba de la tarjeta cuando llega por un repost: "↻ @ana reposteó". */
@Composable
fun RepostBanner(by: CheckinUser, onUser: (String) -> Unit) {
    val name = by.username ?: return
    Row(
        Modifier
            .clip(RoundedCornerShape(12.dp))
            .clickable(onClickLabel = stringResource(R.string.repost_open_profile)) { onUser(name) }
            .padding(end = 6.dp, top = 2.dp, bottom = 2.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(SocialIcons.Repost, null, tint = Brand.Muted, modifier = Modifier.size(15.dp))
        Text(
            stringResource(R.string.repost_banner, name),
            fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted,
            maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
    }
}

/** Solo en "Posts" del perfil: "↻ Reposteaste" / "↻ @ana reposteó" arriba de la tarjeta, fuera de ella. */
@Composable
fun RepostLine(by: CheckinUser, mine: Boolean, onUser: (String) -> Unit) {
    val name = by.username ?: return
    Row(
        Modifier
            .padding(horizontal = 6.dp)
            .clip(RoundedCornerShape(12.dp))
            .clickable(onClickLabel = stringResource(R.string.repost_open_profile)) { onUser(name) }
            .padding(end = 6.dp, top = 2.dp, bottom = 2.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(SocialIcons.Repost, null, tint = Brand.Repost, modifier = Modifier.size(14.dp))
        Text(
            if (mine) stringResource(R.string.repost_you) else stringResource(R.string.repost_banner, name),
            fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted,
            maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
    }
}

/** Fila de acciones de la tarjeta: like · comentar (con número) · repost (no en lo tuyo). */
@Composable
fun CheckinActions(session: Session, checkin: Checkin, onLikes: (Int) -> Unit) {
    val openComments = LocalComments.current
    Row(verticalAlignment = Alignment.CenterVertically) {
        LikeButton(session, checkin, onLikes)
        val count = session.commentCount(checkin)
        if (Feed.showsComments(checkin, count)) {
            CommentButton(count) { openComments(CommentsTarget(checkin.id, checkin.commentsEnabled, count)) }
        }
        if (Feed.canRepost(checkin, session.userId)) RepostButton(session, checkin)
        // Contrato v7: mandarla por chat (solo con sesión).
        if (session.signedIn) SendToChatButton(checkin)
    }
}

@Composable
private fun CommentButton(count: Int, onClick: () -> Unit) {
    val label = pluralStringResource(R.plurals.comments_count, count, count)
    Row(
        Modifier
            .heightIn(min = 40.dp)
            .clip(RoundedCornerShape(20.dp))
            .clickable(onClick = onClick)
            .semantics(mergeDescendants = true) { role = Role.Button; contentDescription = label }
            .padding(horizontal = 9.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        Icon(SocialIcons.Comment, null, tint = Brand.Muted, modifier = Modifier.size(21.dp))
        if (count > 0) Text("$count", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Brand.Muted)
    }
}

@Composable
private fun RepostButton(session: Session, checkin: Checkin) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    val state = session.repostState(checkin)
    val color = if (state.reposted) Brand.Accent else Brand.Muted
    val name = stringResource(R.string.repost_action)
    val on = stringResource(R.string.repost_state_on)
    val off = stringResource(R.string.repost_state_off)
    val done = stringResource(R.string.repost_done)
    Row(
        Modifier
            .heightIn(min = 40.dp)
            .clip(RoundedCornerShape(20.dp))
            .clickable {
                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                scope.launch {
                    val wasOff = !session.repostState(checkin).reposted
                    runCatching { session.toggleRepost(checkin) }
                        .onSuccess { if (wasOff) Toast.makeText(context, done, Toast.LENGTH_SHORT).show() }
                        .onFailure { Toast.makeText(context, it.message, Toast.LENGTH_SHORT).show() }
                }
            }
            .semantics(mergeDescendants = true) {
                role = Role.Switch
                contentDescription = name
                stateDescription = if (state.reposted) on else off
            }
            .padding(horizontal = 9.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        Icon(SocialIcons.Repost, null, tint = color, modifier = Modifier.size(21.dp))
        if (state.count > 0) Text("${state.count}", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = color)
    }
}

/**
 * Hoja de comentarios: los más recientes (30) en orden de conversación, "Ver anteriores" arriba,
 * caja para escribir si el autor los acepta y, si no, "Los comentarios están desactivados".
 */
/**
 * Comentarios de un check-in (los usan la hoja y la pantalla de la calificación): los más recientes (30)
 * en orden de conversación, "Ver anteriores", publicar y borrar. `count` es el conteo que se conocía al abrir.
 */
class CommentThread(private val session: Session, val checkinId: Int, private val count: Int, private val scope: CoroutineScope) {
    var comments by mutableStateOf<List<Comment>>(emptyList())
        private set
    var nextBefore by mutableStateOf<Int?>(null)
        private set
    var loaded by mutableStateOf(false)
        private set
    var loadingOlder by mutableStateOf(false)
        private set
    var error by mutableStateOf<String?>(null)
    var text by mutableStateOf("")
    var sending by mutableStateOf(false)
        private set
    var reporting by mutableStateOf<Comment?>(null)
    var deleting by mutableStateOf<Comment?>(null)

    /** Contrato v12: el comentario tuyo que se corrige en la caja; lo que ibas a escribir se guarda y regresa al terminar. */
    var editing by mutableStateOf<Comment?>(null)
        private set
    private var draft = ""

    fun startEditing(c: Comment) {
        if (editing == null) draft = text
        editing = c
        text = c.body
        error = null
    }

    fun cancelEditing() {
        editing = null
        text = draft
        draft = ""
    }

    private fun save(c: Comment) {
        if (text.trim() == c.body) return cancelEditing()
        scope.launch {
            sending = true
            error = null
            runCatching { session.editComment(c.id, text) }
                .onSuccess {
                    comments = Comments.replace(comments, it)
                    cancelEditing()
                }
                .onFailure { error = it.message }
            sending = false
        }
    }

    suspend fun load() {
        runCatching { session.client.call { session.client.api.comments(checkinId, null) } }
            .onSuccess { page ->
                comments = page.items
                nextBefore = page.nextBefore
                error = null
            }
            .onFailure { error = it.message }
        loaded = true
    }

    fun loadOlder() {
        val before = nextBefore ?: return
        if (loadingOlder) return
        scope.launch {
            loadingOlder = true
            runCatching { session.client.call { session.client.api.comments(checkinId, before) } }
                .onSuccess { page ->
                    comments = Comments.prependOlder(comments, page.items)
                    nextBefore = page.nextBefore
                }
                .onFailure { error = it.message }
            loadingOlder = false
        }
    }

    /** Publica lo escrito; `onSent` corre ya con el comentario en la lista (p. ej. para bajar al final). */
    fun send(onSent: suspend () -> Unit = {}) {
        if (!Comments.canSend(text) || sending) return
        editing?.let { return save(it) }
        scope.launch {
            sending = true
            error = null
            runCatching { session.addComment(checkinId, text, count) }
                .onSuccess {
                    comments = Comments.appendNew(comments, it)
                    text = ""
                    onSent()
                }
                .onFailure { error = it.message }
            sending = false
        }
    }

    fun delete(c: Comment, onDeleted: () -> Unit) {
        scope.launch {
            runCatching { session.deleteComment(checkinId, c.id, count) }
                .onSuccess {
                    comments = comments.filterNot { it.id == c.id }
                    if (editing?.id == c.id) cancelEditing()
                    onDeleted()
                }
                .onFailure { error = it.message }
        }
    }
}

@Composable
fun rememberCommentThread(session: Session, checkinId: Int, count: Int): CommentThread {
    val scope = rememberCoroutineScope()
    val thread = remember(checkinId) { CommentThread(session, checkinId, count, scope) }
    LaunchedEffect(thread) { thread.load() }
    return thread
}

/**
 * Hoja de comentarios: los más recientes (30) en orden de conversación, "Ver anteriores" arriba,
 * caja para escribir si el autor los acepta y, si no, "Los comentarios están desactivados".
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CommentsSheet(session: Session, target: CommentsTarget, onUser: (String) -> Unit, onDismiss: () -> Unit) {
    val thread = rememberCommentThread(session, target.checkinId, target.count)
    val list = rememberLazyListState()
    val maxHeight = (LocalConfiguration.current.screenHeightDp * 0.55f).dp

    // Al cargar, baja al más nuevo.
    LaunchedEffect(thread.loaded) {
        if (thread.loaded && thread.comments.isNotEmpty()) list.scrollToItem(thread.comments.size)
    }

    // Una @mención cierra la hoja y abre el perfil o el lugar.
    val openMention = LocalMentionOpen.current
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Brand.Card,
        contentColor = Brand.Ink,
    ) {
        CompositionLocalProvider(LocalMentionOpen provides { m -> onDismiss(); openMention(m) }) {
        Column(
            Modifier.padding(horizontal = 20.dp).padding(bottom = 16.dp).navigationBarsPadding().imePadding(),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Text(stringResource(R.string.comments_title), style = Brand.display(28, tracking = -0.03, lineHeight = 1.0))
            LazyColumn(
                Modifier.fillMaxWidth().heightIn(max = maxHeight),
                state = list,
                verticalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                commentItems(session, thread, target.enabled, onUser)
            }
            thread.error?.let { Text(it, color = Brand.Error, fontSize = 14.sp) }
            CommentInput(session, thread, target.enabled) { list.animateScrollToItem(thread.comments.size) }
        }
        }
    }
    CommentDialogs(session, thread)
}

/** Filas de la conversación: "Ver anteriores", cargando o vacío, y cada comentario. */
fun LazyListScope.commentItems(session: Session, thread: CommentThread, enabled: Boolean?, onUser: (String) -> Unit) {
    if (thread.nextBefore != null) item(key = "older") {
        Text(
            stringResource(if (thread.loadingOlder) R.string.common_loading else R.string.comments_older),
            fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Brand.Accent,
            modifier = Modifier
                .clip(RoundedCornerShape(12.dp))
                .clickable(enabled = !thread.loadingOlder) { thread.loadOlder() }
                .padding(vertical = 8.dp, horizontal = 4.dp),
        )
    }
    if (!thread.loaded) item(key = "loading") {
        Box(Modifier.fillMaxWidth().padding(vertical = 24.dp), contentAlignment = Alignment.Center) {
            CircularProgressIndicator(color = Brand.Accent, strokeWidth = 3.dp, modifier = Modifier.size(28.dp))
        }
    } else if (thread.comments.isEmpty() && thread.error == null) item(key = "empty") {
        Text(
            stringResource(if (enabled == false) R.string.comments_none_disabled else R.string.comments_empty),
            fontSize = 15.sp, color = Brand.Muted,
        )
    }
    items(thread.comments, key = { "comment-${it.id}" }) { c ->
        CommentRow(
            session, c, onUser,
            onReport = { thread.reporting = c },
            onDelete = { thread.deleting = c },
            onEdit = { thread.startEditing(c) },
        )
    }
}

/** Caja para escribir si el autor acepta comentarios; si no, "Los comentarios están desactivados". */
@Composable
fun CommentInput(session: Session, thread: CommentThread, enabled: Boolean?, onSent: suspend () -> Unit) {
    if (Comments.canWrite(session.signedIn, enabled) || thread.editing != null) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            if (thread.editing != null) Row(verticalAlignment = Alignment.CenterVertically) {
                Text(stringResource(R.string.comments_editing), fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted, modifier = Modifier.weight(1f))
                Text(
                    stringResource(R.string.common_cancel), fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Brand.Accent,
                    modifier = Modifier.clip(RoundedCornerShape(10.dp)).clickable(enabled = !thread.sending) { thread.cancelEditing() }.padding(horizontal = 8.dp, vertical = 8.dp),
                )
            }
            MentionSuggestionsBar(session, thread.text, onPick = { thread.text = it.take(COMMENT_MAX) })
            Composer(thread.text, thread.sending, onChange = { thread.text = it.take(COMMENT_MAX) }, onSend = { thread.send(onSent) }, focusOn = thread.editing?.id)
        }
    } else if (enabled == false) {
        Text(
            stringResource(R.string.comments_disabled),
            fontSize = 14.sp, color = Brand.Faint,
            modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Brand.Bg).padding(14.dp),
        )
    }
}

/** Reportar o borrar un comentario (confirmación). */
@Composable
fun CommentDialogs(session: Session, thread: CommentThread) {
    val context = LocalContext.current
    val deletedMsg = stringResource(R.string.comments_deleted)
    thread.reporting?.let { c ->
        ReportSheet(session, CommentTarget(c.id), stringResource(R.string.comments_report_title)) { thread.reporting = null }
    }
    thread.deleting?.let { c ->
        ConfirmDialog(
            title = stringResource(R.string.comments_delete_title),
            text = stringResource(R.string.comments_delete_text),
            confirm = stringResource(R.string.common_delete),
            dismiss = stringResource(R.string.common_cancel),
            onConfirm = {
                thread.deleting = null
                thread.delete(c) { Toast.makeText(context, deletedMsg, Toast.LENGTH_SHORT).show() }
            },
            onDismiss = { thread.deleting = null },
        )
    }
}

@Composable
private fun CommentRow(session: Session, c: Comment, onUser: (String) -> Unit, onReport: () -> Unit, onDelete: () -> Unit, onEdit: () -> Unit) {
    val username = c.user?.username
    val mine = username != null && username == session.username
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.Top) {
        Box(Modifier.clip(CircleShape).clickable(enabled = username != null) { username?.let(onUser) }) {
            Avatar(c.user?.displayName ?: username, c.user?.avatarUrl, size = 34.dp)
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(
                    username?.let { "@$it" } ?: stringResource(R.string.common_someone),
                    fontSize = 14.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f, fill = false),
                )
                val ago = Format.timeAgo(c.createdAt)
                if (ago.isNotEmpty()) Text("· $ago", fontSize = 12.sp, color = Brand.Muted, maxLines = 1, softWrap = false)
                EditedLabel(c.editedAt, 12)
            }
            TranslatableText(c.body, c.mentions, TextStyle(fontFamily = Inter, fontSize = 15.sp, lineHeight = 1.4.em, color = Brand.InkSoft), author = username)
        }
        val actions = buildList {
            if (session.signedIn && !mine) add(MenuAction(stringResource(R.string.comments_report)) { onReport() })
            if (c.canEdit) add(MenuAction(stringResource(R.string.common_edit)) { onEdit() })
            if (c.canDelete) add(MenuAction(stringResource(R.string.common_delete), danger = true) { onDelete() })
        }
        if (actions.isNotEmpty()) OverflowMenu(stringResource(R.string.comments_options), actions, size = 32.dp)
        else Spacer(Modifier.width(32.dp))
    }
}

@Composable
private fun Composer(text: String, sending: Boolean, onChange: (String) -> Unit, onSend: () -> Unit, focusOn: Int? = null) {
    // Al tocar "Editar": el teclado abierto en la caja.
    val focus = remember { FocusRequester() }
    LaunchedEffect(focusOn) { if (focusOn != null) runCatching { focus.requestFocus() } }
    // Si el texto cambia por fuera (editar, elegir una @mención), el cursor queda al final.
    var field by remember { mutableStateOf(TextFieldValue(text, TextRange(text.length))) }
    if (field.text != text) field = TextFieldValue(text, TextRange(text.length))
    val placeholder = stringResource(R.string.comments_placeholder)
    val canSend = Comments.canSend(text) && !sending
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(24.dp))
            .background(Brand.Bg)
            .border(1.dp, Brand.Line, RoundedCornerShape(24.dp))
            .padding(start = 16.dp, end = 6.dp, top = 6.dp, bottom = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        BasicTextField(
            value = field,
            onValueChange = { field = it; if (it.text != text) onChange(it.text) },
            enabled = !sending,
            maxLines = 4,
            textStyle = TextStyle(fontFamily = Inter, fontSize = 15.sp, color = Brand.Ink),
            cursorBrush = SolidColor(Brand.Accent),
            modifier = Modifier.weight(1f).padding(vertical = 8.dp).focusRequester(focus).semantics { contentDescription = placeholder },
            decorationBox = { inner ->
                Box {
                    if (text.isEmpty()) Text(placeholder, fontSize = 15.sp, color = Brand.Faint)
                    inner()
                }
            },
        )
        val sendLabel = stringResource(R.string.comments_send)
        Box(
            Modifier
                .size(40.dp)
                .clip(CircleShape)
                .background(if (canSend) Brand.Accent else Brand.Card)
                .clickable(enabled = canSend, onClick = onSend)
                .semantics { role = Role.Button; contentDescription = sendLabel },
            contentAlignment = Alignment.Center,
        ) {
            if (sending) CircularProgressIndicator(color = Brand.OnAccent, strokeWidth = 2.dp, modifier = Modifier.size(18.dp))
            else Icon(SocialIcons.Send, null, tint = if (canSend) Brand.OnAccent else Brand.Faint, modifier = Modifier.size(20.dp))
        }
    }
}
