package com.spotmybrew.app.ui.components

import android.widget.MediaController
import android.widget.VideoView
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.outlined.Lock
import androidx.compose.material.icons.outlined.NotificationsOff
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import com.spotmybrew.app.data.Mention
import androidx.compose.ui.text.TextStyle
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import coil.compose.AsyncImage
import com.spotmybrew.app.R
import com.spotmybrew.app.data.ChatFolder
import com.spotmybrew.app.data.ChatLogic
import com.spotmybrew.app.data.ChatMessage
import com.spotmybrew.app.data.ChatPerson
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.Conversation
import com.spotmybrew.app.data.UnreadFolders
import com.spotmybrew.app.data.text
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.color
import kotlinx.coroutines.delay
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import com.spotmybrew.app.ui.Inter

/** Íconos de trazo del chat (mismo estilo que [AppIcons]). */
object ChatIcons {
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

    /** Avión de papel (Mensajes y "Enviar a…"). */
    val PaperPlane = icon("paperplane", 2f, "M21 3 10.5 13.5", "M21 3l-6.5 18-4-7.5L3 9.5z")
    /** Lápiz sobre cuadro (nuevo mensaje). */
    val Compose = icon("compose", 2f, "M12 4H6a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-6", "M18.5 2.5a2.1 2.1 0 0 1 3 3L12 15l-4 1 1-4z")
    val Share = icon("share", 2f, "M12 3v12", "m7 8 5-5 5 5", "M5 14v5a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-5")
    val ArrowUp = icon("arrowup", 2.6f, "M12 19V5", "m6 11 6-6 6 6")
}

/** Avión de papel con el número de conversaciones sin leer. Abre Mensajes. */
@Composable
fun MessagesButton(unread: Int, onClick: () -> Unit) {
    val badge = ChatLogic.badge(unread)
    Box {
        RoundIconButton(
            ChatIcons.PaperPlane,
            if (badge == null) stringResource(R.string.chat_title) else stringResource(R.string.chat_unread_a11y, unread),
            onClick = onClick,
        )
        if (badge != null) CountBadge(badge, Modifier.align(Alignment.TopEnd).offset(x = 4.dp, y = (-2).dp))
    }
}

/** Píldora naranja con un número (badges). */
@Composable
fun CountBadge(text: String, modifier: Modifier = Modifier, inverted: Boolean = false, bordered: Boolean = true) {
    Box(
        modifier
            .height(20.dp)
            .widthIn(min = 20.dp)
            .clip(RoundedCornerShape(10.dp))
            .background(if (inverted) Brand.OnAccent else Brand.Accent)
            .then(if (bordered) Modifier.border(2.dp, Brand.Bg, RoundedCornerShape(10.dp)) else Modifier)
            .padding(horizontal = 5.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(text, fontSize = 11.sp, fontWeight = FontWeight.ExtraBold, color = if (inverted) Brand.Accent else Brand.OnAccent, lineHeight = 11.sp)
    }
}

/** El avatar del grupo (o dos caras encimadas si no tiene foto) o el de la otra persona. */
@Composable
fun ConversationAvatar(conversation: Conversation, me: Int?, size: Dp = 52.dp) {
    if (conversation.isGroup && conversation.avatarUrl == null) {
        // En el detalle los miembros te incluyen: las caras son de los demás.
        val faces = conversation.members.filter { it.id != me }.take(2)
        Box(Modifier.size(size)) {
            val first = faces.firstOrNull()
            if (first == null) {
                Box(Modifier.size(size).clip(CircleShape).background(Brand.AvatarBg), contentAlignment = Alignment.Center) {
                    Icon(Icons.Filled.Groups, null, tint = Brand.AvatarInk, modifier = Modifier.size(size * 0.45f))
                }
            } else {
                Avatar(first.displayName ?: first.username, first.avatarUrl, size = size * 0.66f)
            }
            if (faces.size > 1) {
                Box(Modifier.offset(x = size * 0.34f, y = size * 0.34f).clip(CircleShape).border(2.5.dp, Brand.Bg, CircleShape)) {
                    Avatar(faces[1].displayName ?: faces[1].username, faces[1].avatarUrl, size = size * 0.66f)
                }
            }
        }
    } else {
        val name = if (conversation.isGroup) ChatLogic.title(conversation).text() else conversation.otherUser?.let { it.displayName ?: it.username }
        Avatar(name, conversation.avatarUrl, size = size)
    }
}

/** Pestañas Mensajes · Desconocidos con el número de conversaciones sin leer de cada una. */
@Composable
fun FolderTabs(selected: ChatFolder, counts: UnreadFolders, onSelect: (ChatFolder) -> Unit) {
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(Brand.Card).padding(4.dp),
        horizontalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        ChatFolder.entries.forEach { folder ->
            val on = folder == selected
            val title = stringResource(if (folder == ChatFolder.Inbox) R.string.chat_folder_inbox else R.string.chat_folder_strangers)
            val count = counts[folder]
            val a11y = if (count > 0) stringResource(R.string.chat_folder_unread_a11y, title, count) else title
            Row(
                Modifier
                    .weight(1f)
                    .height(40.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .background(if (on) Brand.Accent else Color.Transparent)
                    .clickable { onSelect(folder) }
                    .semantics(mergeDescendants = true) { role = Role.Tab; this.selected = on; contentDescription = a11y },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally),
            ) {
                Text(title, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = if (on) Brand.OnAccent else Brand.Muted)
                ChatLogic.badge(count)?.let { CountBadge(it, inverted = on, bordered = false) }
            }
        }
    }
}

/** Fila de la bandeja: avatar, nombre, último mensaje (o "escribiendo…"), hora y no leídos. */
@Composable
fun ConversationRow(conversation: Conversation, me: Int?, typing: Boolean, onClick: () -> Unit) {
    val unread = conversation.unreadCount > 0
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(18.dp))
            .clickable(onClick = onClick)
            .padding(vertical = 10.dp, horizontal = 2.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        ConversationAvatar(conversation, me)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(
                    ChatLogic.title(conversation).text(), fontSize = 16.sp,
                    fontWeight = if (unread) FontWeight.ExtraBold else FontWeight.Bold,
                    maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f, fill = false),
                )
                if (conversation.muted) {
                    val muted = stringResource(R.string.chat_muted)
                    Icon(Icons.Outlined.NotificationsOff, muted, tint = Brand.Faint, modifier = Modifier.size(13.dp))
                }
            }
            Text(
                if (typing) stringResource(R.string.chat_typing) else ChatLogic.preview(conversation.lastMessage, me, conversation.isGroup).text(),
                fontSize = 14.sp,
                fontWeight = if (unread) FontWeight.SemiBold else FontWeight.Normal,
                color = when {
                    typing -> Brand.Accent
                    unread -> Brand.Ink
                    else -> Brand.Muted
                },
                maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
        Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(
                Format.timeAgo(conversation.lastMessageAt ?: conversation.lastMessage?.createdAt ?: conversation.createdAt.orEmpty()),
                fontSize = 12.sp, fontWeight = if (unread) FontWeight.Bold else FontWeight.Normal,
                color = if (unread) Brand.Accent else Brand.Faint, maxLines = 1,
            )
            if (unread) CountBadge(ChatLogic.badge(conversation.unreadCount) ?: "", bordered = false)
        }
    }
}

/** Círculo de selección (vacío o naranja con palomita). */
@Composable
fun SelectCircle(on: Boolean) {
    Box(
        Modifier
            .size(26.dp)
            .clip(CircleShape)
            .background(if (on) Brand.Accent else Color.Transparent)
            .border(2.dp, if (on) Brand.Accent else Brand.Line, CircleShape),
        contentAlignment = Alignment.Center,
    ) {
        if (on) Icon(Icons.Filled.Check, null, tint = Brand.OnAccent, modifier = Modifier.size(16.dp))
    }
}

/** Persona elegible (con su círculo de selección). */
@Composable
fun PersonPickRow(person: ChatPerson, selected: Boolean, onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(18.dp))
            .clickable(onClick = onClick)
            .semantics(mergeDescendants = true) { this.selected = selected }
            .padding(vertical = 6.dp, horizontal = 2.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Avatar(person.displayName ?: person.username, person.avatarUrl, size = 44.dp)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(person.handle ?: stringResource(R.string.common_someone), fontSize = 15.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
            person.displayName?.takeIf { it.isNotBlank() }?.let {
                Text(it, fontSize = 13.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
        SelectCircle(selected)
    }
}

/** Fila de conversación elegible (hoja "Enviar a…"). */
@Composable
fun ConversationPickRow(conversation: Conversation, me: Int?, selected: Boolean, onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(18.dp))
            .clickable(onClick = onClick)
            .semantics(mergeDescendants = true) { this.selected = selected }
            .padding(vertical = 6.dp, horizontal = 2.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        ConversationAvatar(conversation, me, size = 44.dp)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(ChatLogic.title(conversation).text(), fontSize = 15.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
            val sub = if (conversation.isGroup) {
                val n = conversation.membersCount ?: (conversation.members.size + 1)
                pluralStringResource(R.plurals.chat_members_count, n, n)
            } else conversation.otherUsername?.let { "@$it" }.orEmpty()
            Text(sub, fontSize = 13.sp, color = Brand.Muted, maxLines = 1)
        }
        SelectCircle(selected)
    }
}

/** Elegidas arriba en chips (tocar = quitar). */
@Composable
fun SelectedChips(people: List<ChatPerson>, onRemove: (ChatPerson) -> Unit) {
    if (people.isEmpty()) return
    LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        items(people, key = { it.id }) { p ->
            val label = stringResource(R.string.chat_remove_person, p.handle.orEmpty())
            Row(
                Modifier
                    .height(32.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(Brand.Accent)
                    .clickable { onRemove(p) }
                    .semantics(mergeDescendants = true) { contentDescription = label; role = Role.Button }
                    .padding(horizontal = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Text(p.handle.orEmpty(), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Brand.OnAccent)
                Icon(Icons.Filled.Close, null, tint = Brand.OnAccent, modifier = Modifier.size(12.dp))
            }
        }
    }
}

// MARK: Burbujas

/** Acciones de un mensaje (mantener presionado). */
data class MessageActions(
    val onOpenPhoto: (String) -> Unit = {},
    val onOpenVideo: (String) -> Unit = {},
    val onOpenCheckin: (Checkin) -> Unit = {},
    val onCopy: (String) -> Unit = {},
    val onDelete: () -> Unit = {},
    val onReport: () -> Unit = {},
    val onRetry: () -> Unit = {},
)

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun MessageRow(message: ChatMessage, mine: Boolean, group: Boolean, firstInRun: Boolean, lastInRun: Boolean, actions: MessageActions) {
    if (message.isSystem) {
        Text(
            message.body.orEmpty(), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted,
            textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp),
        )
        return
    }
    var menu by remember { mutableStateOf(false) }
    val canCopy = !message.deleted && !message.body.isNullOrEmpty()
    val canDelete = mine && !message.deleted && message.id > 0
    val canReport = !mine && !message.deleted && message.id > 0
    Row(
        Modifier.fillMaxWidth().padding(top = if (firstInRun) 8.dp else 2.dp).alpha(if (message.sending) 0.7f else 1f),
        verticalAlignment = Alignment.Bottom,
        horizontalArrangement = Arrangement.spacedBy(8.dp, if (mine) Alignment.End else Alignment.Start),
    ) {
        if (mine) Spacer(Modifier.width(40.dp))
        if (group && !mine) {
            Box(Modifier.size(28.dp)) {
                if (lastInRun) Avatar(message.user?.displayName ?: message.user?.username, message.user?.avatarUrl, size = 28.dp)
            }
        }
        Column(
            Modifier.weight(1f, fill = false),
            horizontalAlignment = if (mine) Alignment.End else Alignment.Start,
            verticalArrangement = Arrangement.spacedBy(3.dp),
        ) {
            if (group && !mine && firstInRun) {
                Text(ChatLogic.senderName(message.user).text(), fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Brand.Muted, modifier = Modifier.padding(start = 6.dp))
            }
            Box(
                Modifier.combinedClickable(
                    onClick = {},
                    onLongClick = { if (canCopy || canDelete || canReport) menu = true },
                ),
            ) {
                MessageContent(message, mine, actions)
                DropdownMenu(
                    expanded = menu, onDismissRequest = { menu = false }, containerColor = Brand.Card,
                    shape = RoundedCornerShape(16.dp), modifier = Modifier.border(1.dp, Brand.Line, RoundedCornerShape(16.dp)),
                ) {
                    if (canCopy) MenuRow(stringResource(R.string.chat_copy)) { menu = false; actions.onCopy(message.body.orEmpty()) }
                    if (canDelete) MenuRow(stringResource(R.string.chat_delete), danger = true) { menu = false; actions.onDelete() }
                    if (canReport) MenuRow(stringResource(R.string.chat_report)) { menu = false; actions.onReport() }
                }
            }
            if (lastInRun || message.failed) {
                when {
                    message.sending -> Text(stringResource(R.string.chat_sending), fontSize = 11.sp, color = Brand.Faint, modifier = Modifier.padding(horizontal = 6.dp))
                    message.failed -> Text(
                        stringResource(R.string.chat_not_sent_retry), fontSize = 11.sp, color = Brand.Error,
                        modifier = Modifier.clip(RoundedCornerShape(8.dp)).clickable(onClick = actions.onRetry).padding(horizontal = 6.dp, vertical = 2.dp),
                    )
                    else -> Text(time(message), fontSize = 11.sp, color = Brand.Faint, modifier = Modifier.padding(horizontal = 6.dp))
                }
            }
        }
        if (!mine) Spacer(Modifier.width(40.dp))
    }
}

@Composable
private fun MenuRow(label: String, danger: Boolean = false, onClick: () -> Unit) {
    DropdownMenuItem(
        text = { Text(label, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = if (danger) Brand.Error else Brand.Ink) },
        onClick = onClick,
    )
}

private fun time(message: ChatMessage): String =
    DateTimeFormatter.ofLocalizedTime(FormatStyle.SHORT).withLocale(com.spotmybrew.app.data.AppLocale.current)
        .format(message.instant.atZone(ZoneId.systemDefault()))

@Composable
private fun Bubble(mine: Boolean, content: @Composable () -> Unit) {
    Box(
        Modifier
            .clip(RoundedCornerShape(20.dp))
            .background(if (mine) Brand.Accent else Brand.Card)
            .padding(horizontal = 14.dp, vertical = 9.dp),
    ) { content() }
}

@Composable
private fun BubbleText(text: String, mine: Boolean, mentions: List<Mention> = emptyList()) {
    Bubble(mine) {
        MentionText(text, mentions, TextStyle(fontFamily = Inter, fontSize = 16.sp, color = if (mine) Brand.OnAccent else Brand.Ink), onAccent = mine)
    }
}

@Composable
private fun Caption(message: ChatMessage, mine: Boolean) {
    message.body?.trim()?.takeIf { it.isNotEmpty() }?.let { BubbleText(it, mine, message.mentions) }
}

@Composable
private fun MessageContent(message: ChatMessage, mine: Boolean, actions: MessageActions) {
    if (message.deleted) {
        Bubble(mine) {
            Text(
                stringResource(if (message.user == null) R.string.chat_deleted_user_message else R.string.chat_message_deleted),
                fontSize = 16.sp, fontStyle = FontStyle.Italic, color = if (mine) Brand.OnAccent.copy(alpha = 0.7f) else Brand.Muted,
            )
        }
        return
    }
    when (message.kind) {
        ChatMessage.KIND_PHOTO -> Media(message, mine, video = false, actions)
        ChatMessage.KIND_VIDEO -> Media(message, mine, video = true, actions)
        ChatMessage.KIND_CHECKIN -> Column(horizontalAlignment = if (mine) Alignment.End else Alignment.Start, verticalArrangement = Arrangement.spacedBy(4.dp)) {
            val checkin = message.checkin
            if (checkin != null) {
                val hint = stringResource(R.string.chat_open_rating)
                Box(Modifier.clip(RoundedCornerShape(20.dp)).clickable(onClickLabel = hint) { actions.onOpenCheckin(checkin) }) { SharedCheckinCard(checkin) }
            } else {
                Bubble(mine) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        val tint = if (mine) Brand.OnAccent else Brand.Muted
                        Icon(if (message.checkinUnavailable) Icons.Outlined.Lock else AppIcons.Cup, null, tint = tint, modifier = Modifier.size(16.dp))
                        Text(
                            stringResource(if (message.checkinUnavailable) R.string.chat_post_unavailable else R.string.chat_checkin_gone),
                            fontSize = 14.sp, color = tint,
                        )
                    }
                }
            }
            Caption(message, mine)
        }
        ChatMessage.KIND_STORY_REPLY -> Column(horizontalAlignment = if (mine) Alignment.End else Alignment.Start, verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                message.story?.thumbnailUrl?.let {
                    AsyncImage(it, null, contentScale = ContentScale.Crop, modifier = Modifier.size(44.dp, 70.dp).clip(RoundedCornerShape(10.dp)).background(Brand.Tint))
                }
                Text(stringResource(if (mine) R.string.chat_you_replied_story else R.string.chat_replied_story), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted)
            }
            Caption(message, mine)
        }
        else -> BubbleText(message.body.orEmpty(), mine, message.mentions)
    }
}

@Composable
private fun Media(message: ChatMessage, mine: Boolean, video: Boolean, actions: MessageActions) {
    val url = if (video) message.posterUrl else message.photoUrl
    val label = stringResource(if (video) R.string.chat_video else R.string.chat_photo)
    Column(horizontalAlignment = if (mine) Alignment.End else Alignment.Start, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Box(
            Modifier
                .size(220.dp, 280.dp)
                .clip(RoundedCornerShape(20.dp))
                .background(Brand.Tint)
                .clickable(enabled = !message.sending) {
                    val v = message.videoUrl
                    if (video && v != null) actions.onOpenVideo(v) else url?.let(actions.onOpenPhoto)
                }
                .semantics { contentDescription = label; role = Role.Button },
            contentAlignment = Alignment.Center,
        ) {
            val local = message.localImage
            when {
                local != null -> AsyncImage(local, null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
                url != null -> AsyncImage(url, null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
            }
            if (video) {
                Box(Modifier.size(52.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.45f)), contentAlignment = Alignment.Center) {
                    Icon(Icons.Filled.PlayArrow, null, tint = Brand.Ink, modifier = Modifier.size(30.dp))
                }
                ChatLogic.duration(message.durationMs)?.let {
                    Text(
                        it, fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Brand.Ink,
                        modifier = Modifier.align(Alignment.BottomEnd).padding(8.dp).clip(RoundedCornerShape(11.dp))
                            .background(Color.Black.copy(alpha = 0.5f)).padding(horizontal = 8.dp, vertical = 3.dp),
                    )
                }
            }
            if (message.sending) {
                Box(Modifier.clip(CircleShape).background(Color.Black.copy(alpha = 0.4f)).padding(8.dp)) {
                    CircularProgressIndicator(color = Brand.Ink, strokeWidth = 2.dp, modifier = Modifier.size(20.dp))
                }
            }
        }
        Caption(message, mine)
    }
}

/** La calificación compartida dentro del chat: foto, lugar, bebida y estrellas. */
@Composable
fun SharedCheckinCard(checkin: Checkin) {
    Column(
        Modifier
            .width(240.dp)
            .clip(RoundedCornerShape(20.dp))
            .background(Brand.Card)
            .border(1.dp, Brand.Line, RoundedCornerShape(20.dp)),
    ) {
        checkin.photoUrl?.let {
            AsyncImage(it, null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxWidth().height(140.dp).background(Brand.Tint))
        }
        Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Avatar(checkin.user.displayName ?: checkin.user.username, checkin.user.avatarUrl, size = 20.dp)
                Text(checkin.user.username?.let { "@$it" } ?: stringResource(R.string.common_someone), fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Brand.Muted, maxLines = 1)
            }
            Text(checkin.cafe.name, style = Brand.display(17, tracking = -0.02, lineHeight = 1.1), maxLines = 2, overflow = TextOverflow.Ellipsis)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Icon(AppIcons.kind(checkin.cafe.kind), null, tint = checkin.cafe.kind.color, modifier = Modifier.size(14.dp))
                Text(checkin.drink ?: checkin.cafe.kind.label, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
                Text("★ ${Format.rating(checkin.rating)}", fontSize = 14.sp, fontWeight = FontWeight.ExtraBold, color = Brand.Star)
            }
        }
    }
}

/** "escribiendo…" con tres puntos. */
@Composable
fun TypingBubble(label: String) {
    var phase by remember { mutableFloatStateOf(0f) }
    LaunchedEffect(Unit) {
        while (true) {
            delay(40)
            phase = (phase + 0.21f) % (2f * Math.PI.toFloat())
        }
    }
    Row(
        Modifier.semantics(mergeDescendants = true) { contentDescription = label },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Row(
            Modifier.height(36.dp).clip(RoundedCornerShape(18.dp)).background(Brand.Card).padding(horizontal = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            repeat(3) { i ->
                val a = 0.35f + 0.65f * maxOf(0f, kotlin.math.sin(phase + i * 0.9f))
                Box(Modifier.size(7.dp).alpha(a).clip(CircleShape).background(Brand.Muted))
            }
        }
        Text(label, fontSize = 12.sp, color = Brand.Muted)
    }
}

/** Video a pantalla completa (reproductor del sistema, sin dependencias). */
@Composable
fun FullScreenVideo(url: String, onClose: () -> Unit) {
    Dialog(onDismissRequest = onClose, properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)) {
        BackHandler(onBack = onClose)
        Box(Modifier.fillMaxSize().background(Color.Black)) {
            val context = LocalContext.current
            AndroidView(
                factory = {
                    VideoView(context).apply {
                        setMediaController(MediaController(context).also { it.setAnchorView(this) })
                        setVideoPath(url)
                        setOnPreparedListener { start() }
                    }
                },
                onRelease = { it.stopPlayback() },
                modifier = Modifier.align(Alignment.Center).fillMaxWidth(),
            )
            Box(Modifier.windowInsetsPadding(WindowInsets.safeDrawing).padding(16.dp)) {
                RoundIconButton(AppIcons.Close, stringResource(R.string.common_close), background = Brand.Bg.copy(alpha = 0.7f), onClick = onClose)
            }
        }
    }
}

/** Para el lector de pantalla: cuántos miembros. */
@Composable
fun membersLabel(count: Int): String = pluralStringResource(R.plurals.chat_members_count, count, count)

/** Mínimo de alto para filas tocables del chat. */
val ChatRowMin: Modifier = Modifier.heightIn(min = 48.dp)
