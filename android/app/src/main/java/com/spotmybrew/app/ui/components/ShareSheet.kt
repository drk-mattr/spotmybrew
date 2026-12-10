package com.spotmybrew.app.ui.components

import android.content.Intent
import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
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
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.ChatBodies
import com.spotmybrew.app.data.ChatFolder
import com.spotmybrew.app.data.ChatPerson
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.Conversation
import com.spotmybrew.app.data.PublicLinks
import com.spotmybrew.app.data.ShortLinks
import com.spotmybrew.app.data.ShareDestination
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Inter
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.screens.PillField
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** Abrir "Enviar a…" (la hoja la pinta MainNav). */
val LocalShare = staticCompositionLocalOf<(Checkin) -> Unit> { {} }

/** Avión de papel en la tarjeta: abre "Enviar a…". */
@Composable
fun SendToChatButton(checkin: Checkin) {
    val share = LocalShare.current
    val label = stringResource(R.string.share_send_to)
    Box(
        Modifier
            .heightIn(min = 40.dp)
            .clip(RoundedCornerShape(20.dp))
            .clickable { share(checkin) }
            .semantics { contentDescription = label; role = Role.Button }
            .padding(horizontal = 9.dp, vertical = 9.dp),
        contentAlignment = Alignment.Center,
    ) {
        Icon(ChatIcons.PaperPlane, null, tint = Brand.Muted, modifier = Modifier.size(21.dp))
    }
}

/** Hoja "Enviar a…": recientes + buscar personas, varios a la vez, mensaje opcional, y "Compartir fuera". */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ShareSheet(session: Session, checkin: Checkin, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    var recents by remember { mutableStateOf<List<Conversation>>(emptyList()) }
    var loaded by remember { mutableStateOf(false) }
    var query by remember { mutableStateOf("") }
    var results by remember { mutableStateOf<List<ChatPerson>>(emptyList()) }
    var selected by remember { mutableStateOf<List<ShareDestination>>(emptyList()) }
    var note by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(Unit) {
        runCatching { session.client.api.conversations(ChatFolder.Inbox.api) }.onSuccess { recents = it.items.take(12) }
        loaded = true
    }
    LaunchedEffect(query) {
        val q = query.trim()
        if (q.isEmpty()) { results = emptyList(); return@LaunchedEffect }
        delay(250)
        runCatching { session.client.api.searchUsers(q, 20).items }.onSuccess { results = it.map(ChatPerson::of) }
    }

    fun isSelected(d: ShareDestination) = selected.any { it.key == d.key }
    fun toggle(d: ShareDestination) {
        selected = if (isSelected(d)) selected.filter { it.key != d.key } else if (selected.size < ChatBodies.SHARE_MAX) selected + d else selected
        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
    }

    fun send() {
        busy = true
        error = null
        scope.launch {
            val (users, conversations) = ShareDestination.request(selected)
            runCatching { session.client.call { session.client.api.shareCheckin(checkin.id, ChatBodies.share(users, conversations, note)) } }
                .onSuccess {
                    val n = selected.size
                    onDismiss()
                    Toast.makeText(context, if (n == 1) context.getString(R.string.share_sent) else context.getString(R.string.share_sent_to, n), Toast.LENGTH_SHORT).show()
                }
                .onFailure { error = it.message ?: context.getString(R.string.share_failed) }
            busy = false
        }
    }

    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = Brand.Bg) {
        Column(Modifier.fillMaxWidth().imePadding()) {
            Column(Modifier.padding(horizontal = 20.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(stringResource(R.string.share_send_to), style = Brand.display(28, tracking = -0.03, lineHeight = 1.0))
                Text("${checkin.cafe.name} · ★ ${Format.rating(checkin.rating)}", fontSize = 14.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
            Box(Modifier.padding(start = 20.dp, end = 20.dp, top = 16.dp)) {
                PillField(query, stringResource(R.string.chat_search_people), leading = true) { query = it }
            }
            LazyColumn(Modifier.weight(1f, fill = false).padding(horizontal = 20.dp), contentPadding = androidx.compose.foundation.layout.PaddingValues(top = 12.dp, bottom = 16.dp)) {
                item { ShareOutsideRow(session, checkin) }
                if (query.isNotBlank()) {
                    val people = results.filter { it.id != session.userId && it.username != null }
                    if (people.isNotEmpty()) item { SectionLabel(stringResource(R.string.chat_people), Modifier.padding(vertical = 6.dp)) }
                    items(people, key = { "p${it.id}" }) { p ->
                        val d = ShareDestination.Person(p)
                        PersonPickRow(p, isSelected(d)) { toggle(d) }
                    }
                } else {
                    if (recents.isNotEmpty()) item { SectionLabel(stringResource(R.string.chat_recent), Modifier.padding(vertical = 6.dp)) }
                    if (loaded && recents.isEmpty()) item { Text(stringResource(R.string.share_search_hint), fontSize = 14.sp, color = Brand.Muted, modifier = Modifier.padding(top = 8.dp)) }
                    items(recents, key = { "c${it.id}" }) { c ->
                        val d = ShareDestination.Chat(c)
                        ConversationPickRow(c, session.userId, isSelected(d)) { toggle(d) }
                    }
                }
            }
            if (selected.isNotEmpty()) {
                Column(Modifier.padding(start = 20.dp, end = 20.dp, top = 12.dp, bottom = 16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    val hint = stringResource(R.string.share_note_hint)
                    BasicTextField(
                        value = note,
                        onValueChange = { note = it.take(ChatBodies.BODY_MAX) },
                        maxLines = 3,
                        textStyle = TextStyle(fontFamily = Inter, fontSize = 16.sp, color = Brand.Ink),
                        cursorBrush = SolidColor(Brand.Accent),
                        modifier = Modifier.fillMaxWidth().semantics { contentDescription = hint },
                        decorationBox = { inner ->
                            Box(Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(Brand.Card).padding(horizontal = 16.dp, vertical = 12.dp)) {
                                if (note.isEmpty()) Text(hint, fontSize = 16.sp, color = Brand.Muted)
                                inner()
                            }
                        },
                    )
                    error?.let { Text(it, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Error) }
                    PrimaryButton(
                        if (busy) "…" else if (selected.size == 1) stringResource(R.string.chat_send) else stringResource(R.string.share_send_to_count, selected.size),
                        enabled = !busy, height = 54.dp,
                    ) { send() }
                }
            }
        }
    }
}

/** "Compartir fuera": la hoja del sistema con el link público de la calificación. */
@Composable
private fun ShareOutsideRow(session: Session, checkin: Checkin) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val title = stringResource(R.string.share_outside)
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(18.dp))
            .clickable {
                // Link corto (cuenta los clics); si el API tarda, el link largo.
                scope.launch {
                    val url = ShortLinks.shorten(session.client.api, PublicLinks.checkin(checkin))
                    val send = Intent(Intent.ACTION_SEND).apply {
                        type = "text/plain"
                        putExtra(Intent.EXTRA_SUBJECT, checkin.cafe.name)
                        putExtra(Intent.EXTRA_TEXT, url)
                    }
                    context.startActivity(Intent.createChooser(send, title))
                }
            }
            .padding(vertical = 6.dp, horizontal = 2.dp)
            .padding(bottom = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(Modifier.size(44.dp).clip(CircleShape).background(Brand.Card), contentAlignment = Alignment.Center) {
            Icon(ChatIcons.Share, null, tint = Brand.Ink, modifier = Modifier.size(20.dp))
        }
        Column(Modifier.weight(1f)) {
            Text(title, fontSize = 15.sp, fontWeight = FontWeight.Bold)
            Text(stringResource(R.string.share_outside_hint), fontSize = 13.sp, color = Brand.Muted)
        }
    }
}
