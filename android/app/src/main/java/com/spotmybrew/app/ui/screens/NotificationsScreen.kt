package com.spotmybrew.app.ui.screens

import com.spotmybrew.app.R
import androidx.compose.ui.res.stringResource
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.AppNotification
import com.spotmybrew.app.data.Notifications
import com.spotmybrew.app.data.Push
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.Avatar
import com.spotmybrew.app.ui.components.FollowButton
import com.spotmybrew.app.ui.components.KindTile
import com.spotmybrew.app.ui.components.RoundIconButton
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject

/** Avisos: alguien te siguió o le dio like a tu calificación. Al abrir se marcan como leídos los que se ven. */
@Composable
fun NotificationsScreen(session: Session, nav: Nav) {
    val scope = rememberCoroutineScope()
    val items = remember { mutableStateListOf<AppNotification>() }
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    // El aviso más nuevo que ya cargamos: "Borrar todos" llega hasta ahí.
    var newest by remember { mutableStateOf<Int?>(null) }
    var confirmingDeleteAll by remember { mutableStateOf(false) }
    val context = androidx.compose.ui.platform.LocalContext.current

    suspend fun markRead(ids: List<Int>?) {
        if (ids != null && ids.isEmpty()) return
        val body = buildJsonObject { if (ids != null) put("ids", JsonArray(ids.map { JsonPrimitive(it) })) }
        runCatching { session.client.api.markRead(body) }.onSuccess { session.unread = it.unreadCount }
    }

    suspend fun load(more: Boolean = false) {
        // Contrato v10: cuántas solicitudes hay ("Solicitudes (N)"), de /v1/me. Con un API viejo no pasa nada.
        if (!more) runCatching { session.client.api.me() }.getOrNull()?.pendingFollowRequests?.let { session.pendingFollowRequests = it }
        if (more && nextBefore == null) return
        runCatching { session.client.call { session.client.api.notifications(if (more) nextBefore else null) } }
            .onSuccess { page ->
                if (!more) items.clear()
                val shown = Notifications.visible(page.items)
                items.addAll(shown)
                nextBefore = page.nextBefore
                if (!more) newest = page.items.maxOfOrNull { it.id }
                session.unread = page.unreadCount
                error = null
                markRead(Notifications.unreadIds(shown))
            }
            .onFailure { error = it.message }
        loaded = true
    }

    fun notice(message: Int) = android.widget.Toast.makeText(context, context.getString(message), android.widget.Toast.LENGTH_SHORT).show()

    /** Contrato v12: lo quita de una vez; si el API falla, regresa a su lugar. */
    fun delete(n: AppNotification) {
        val index = items.indexOfFirst { it.id == n.id }
        if (index < 0) return
        items.removeAt(index)
        scope.launch {
            runCatching { session.client.call { session.client.api.deleteNotification(n.id) } }
                .onSuccess {
                    session.unread = it.unreadCount
                    if (items.isEmpty()) load(more = true)
                }
                .onFailure {
                    if (items.none { i -> i.id == n.id }) items.add(index.coerceAtMost(items.size), n)
                    notice(R.string.notif_delete_failed)
                }
        }
    }

    fun deleteAll() {
        val upTo = newest ?: return
        scope.launch {
            runCatching { session.client.call { session.client.api.deleteNotifications(upTo) } }
                .onSuccess { session.unread = it.unreadCount; items.clear(); nextBefore = null; load() }
                .onFailure { notice(R.string.notif_delete_all_failed) }
        }
    }

    LaunchedEffect(Unit) { load() }

    ScreenList(spacing = 6.dp) {
        item {
            Row(Modifier.fillMaxWidth().padding(bottom = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                RoundIconButton(AppIcons.Back, stringResource(R.string.icon_back)) { nav.back() }
                Box(Modifier.weight(1f).padding(start = 14.dp)) { ScreenTitle(stringResource(R.string.notif_title), size = 30) }
                if (items.isNotEmpty()) {
                    Text(
                        stringResource(R.string.notif_mark_all_read),
                        fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Brand.Accent,
                        modifier = Modifier.clip(RoundedCornerShape(10.dp)).clickable {
                            scope.launch { markRead(null) }
                        }.padding(horizontal = 6.dp, vertical = 8.dp),
                    )
                }
            }
        }
        // Contrato v10: "Solicitudes (N)" arriba de la lista.
        if (com.spotmybrew.app.data.PrivacyRules.showRequestsEntry(session.pendingFollowRequests)) item(key = "requests") {
            Box(Modifier.padding(bottom = 8.dp)) { FollowRequestsEntry(session.pendingFollowRequests) { nav.followRequests() } }
        }
        if (items.isNotEmpty()) item(key = "delete-all") {
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.CenterEnd) {
                Text(
                    stringResource(R.string.notif_delete_all),
                    fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted,
                    modifier = Modifier.clip(RoundedCornerShape(10.dp)).clickable { confirmingDeleteAll = true }.padding(horizontal = 6.dp, vertical = 8.dp),
                )
            }
        }
        error?.let { item { ErrorText(it) } }
        if (loaded && items.isEmpty() && error == null) {
            item { MutedText(stringResource(R.string.notif_empty)) }
        }
        items(items, key = { it.id }) { n ->
            if (n.kind == Notifications.CLAIM) {
                Deletable(onDelete = { delete(n) }) { ClaimNotificationRow(n) { n.subject?.id?.let(nav::cafe) } }
                if (n == items.last()) LaunchedEffect(n.id) { load(more = true) }
                return@items
            }
            val username = n.actor?.username ?: return@items
            Deletable(onDelete = { delete(n) }) {
                NotificationRow(
                    session = session,
                    n = n,
                    onActor = { nav.user(username) },
                    onOpen = { Push.target(n)?.let(nav::open) ?: nav.user(username) },
                )
            }
            if (n == items.last()) LaunchedEffect(n.id) { load(more = true) }
        }
    }

    if (confirmingDeleteAll) {
        com.spotmybrew.app.ui.components.ConfirmDialog(
            title = stringResource(R.string.notif_delete_all_title),
            text = stringResource(R.string.notif_delete_all_text),
            confirm = stringResource(R.string.notif_delete_all),
            onConfirm = { confirmingDeleteAll = false; deleteAll() },
            onDismiss = { confirmingDeleteAll = false },
        )
    }
}

/** Deslizar a la izquierda borra el aviso; con lector de pantalla, la acción "Borrar aviso". */
@OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)
@Composable
private fun Deletable(onDelete: () -> Unit, content: @Composable () -> Unit) {
    val current by androidx.compose.runtime.rememberUpdatedState(onDelete)
    val state = androidx.compose.material3.rememberSwipeToDismissBoxState(
        confirmValueChange = { value ->
            // Regresa false: la fila la quita la lista, y si el API falla vuelve a salir en su lugar.
            if (value == androidx.compose.material3.SwipeToDismissBoxValue.EndToStart) current()
            false
        },
    )
    val label = stringResource(R.string.notif_delete)
    androidx.compose.material3.SwipeToDismissBox(
        state = state,
        enableDismissFromStartToEnd = false,
        backgroundContent = {
            if (state.dismissDirection == androidx.compose.material3.SwipeToDismissBoxValue.EndToStart) {
                Box(Modifier.fillMaxSize().clip(RoundedCornerShape(20.dp)).background(Brand.Error).padding(end = 20.dp), contentAlignment = Alignment.CenterEnd) {
                    Text(stringResource(R.string.common_delete), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Brand.Bg)
                }
            }
        },
        modifier = Modifier.semantics {
            customActions = listOf(androidx.compose.ui.semantics.CustomAccessibilityAction(label) { current(); true })
        },
    ) { content() }
}

/** "Ya eres dueño de {lugar}" / "No pudimos confirmar que {lugar} es tuyo": sin actor, con el ícono del lugar. */
@Composable
private fun ClaimNotificationRow(n: AppNotification, onOpen: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(if (n.read) Brand.Bg else Brand.Card)
            .clickable(onClick = onOpen)
            .padding(horizontal = 12.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        KindTile(n.subject?.kind ?: com.spotmybrew.app.data.Kind.Coffee, 40.dp, 20.dp, radius = 20.dp)
        val description = rowDescription(n)
        Column(
            Modifier.weight(1f).clearAndSetSemantics { contentDescription = description },
            verticalArrangement = Arrangement.spacedBy(3.dp),
        ) {
            Text(Notifications.message(n), fontSize = 15.sp, lineHeight = 1.35.em, fontWeight = FontWeight.SemiBold)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                if (!n.read) Box(Modifier.size(8.dp).clip(CircleShape).background(Brand.Accent))
                Text(Notifications.ago(n.createdAt), fontSize = 13.sp, color = Brand.Muted)
            }
        }
    }
}

/** Lector de pantalla: "@ana te empezó a seguir, hace 5 min, sin leer". */
@Composable
private fun rowDescription(n: AppNotification): String = stringResource(
    if (n.read) R.string.notif_row_description else R.string.notif_row_description_unread,
    Notifications.text(n), Notifications.ago(n.createdAt),
)

@Composable
private fun NotificationRow(session: Session, n: AppNotification, onActor: () -> Unit, onOpen: () -> Unit) {
    val actor = n.actor ?: return
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(if (n.read) Brand.Bg else Brand.Card)
            .clickable(onClick = onOpen)
            .padding(horizontal = 12.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(Modifier.clip(CircleShape).clickable(onClickLabel = stringResource(R.string.people_view_profile_of, actor.handle), onClick = onActor)) {
            Avatar(actor.displayName ?: actor.username, actor.avatarUrl, size = 40.dp)
        }
        val description = rowDescription(n)
        Column(
            Modifier.weight(1f).clearAndSetSemantics { contentDescription = description },
            verticalArrangement = Arrangement.spacedBy(3.dp),
        ) {
            Text(
                buildAnnotatedString {
                    withStyle(SpanStyle(fontWeight = FontWeight.Bold)) { append(actor.handle) }
                    append(Notifications.message(n))
                },
                fontSize = 15.sp, lineHeight = 1.35.em,
            )
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                if (!n.read) Box(Modifier.size(8.dp).clip(CircleShape).background(Brand.Accent))
                Text(Notifications.ago(n.createdAt), fontSize = 13.sp, color = Brand.Muted)
            }
        }
        when (n.kind) {
            Notifications.FOLLOW, Notifications.INVITE_JOINED -> Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(3.dp)) {
                FollowButton(session, actor, followBack = true, compact = true)
                if (session.followStatus(actor) == com.spotmybrew.app.data.FollowStatus.None) Text(stringResource(R.string.notif_to_be_friends), fontSize = 11.sp, color = Brand.Muted)
            }
            // Contrato v10: Aceptar / Rechazar mientras la solicitud siga pendiente; ya resuelta, "Seguir también".
            Notifications.FOLLOW_REQUEST -> {
                val requestId = Notifications.pendingRequestId(n)
                if (requestId == null) FollowButton(session, actor, followBack = true, compact = true)
                else FollowRequestActions(session, requestId, actor)
            }
            Notifications.LIKE, Notifications.COMMENT, Notifications.REPOST, Notifications.FRIEND_POST, Notifications.MENTION -> {
                val subject = n.subject
                if (subject?.photoUrl != null) {
                    AsyncImage(
                        model = subject.photoUrl, contentDescription = null, contentScale = ContentScale.Crop,
                        modifier = Modifier.size(48.dp).clip(RoundedCornerShape(12.dp)).background(Brand.Tint),
                    )
                } else if (subject?.cafe != null) {
                    KindTile(subject.cafe.kind, 48.dp, 24.dp, radius = 12.dp)
                }
            }
        }
    }
}
