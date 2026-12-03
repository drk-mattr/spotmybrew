package com.spotmybrew.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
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
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.Avatar
import com.spotmybrew.app.ui.components.FollowPill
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
    // Seguir de vuelta: cambio optimista por @usuario.
    val following = remember { mutableStateMapOf<String, Boolean>() }
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    suspend fun markRead(ids: List<Int>?) {
        if (ids != null && ids.isEmpty()) return
        val body = buildJsonObject { if (ids != null) put("ids", JsonArray(ids.map { JsonPrimitive(it) })) }
        runCatching { session.client.api.markRead(body) }.onSuccess { session.unread = it.unreadCount }
    }

    suspend fun load(more: Boolean = false) {
        if (more && nextBefore == null) return
        runCatching { session.client.call { session.client.api.notifications(if (more) nextBefore else null) } }
            .onSuccess { page ->
                if (!more) items.clear()
                val shown = Notifications.visible(page.items)
                items.addAll(shown)
                nextBefore = page.nextBefore
                session.unread = page.unreadCount
                error = null
                markRead(Notifications.unreadIds(shown))
            }
            .onFailure { error = it.message }
        loaded = true
    }

    LaunchedEffect(Unit) { load() }

    ScreenList(spacing = 6.dp) {
        item {
            Row(Modifier.fillMaxWidth().padding(bottom = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                RoundIconButton(AppIcons.Back, "Regresar") { nav.back() }
                Box(Modifier.weight(1f).padding(start = 14.dp)) { ScreenTitle("Avisos", size = 30) }
                if (items.isNotEmpty()) {
                    Text(
                        "Marcar todo como leído",
                        fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Brand.Accent,
                        modifier = Modifier.clip(RoundedCornerShape(10.dp)).clickable {
                            scope.launch { markRead(null) }
                        }.padding(horizontal = 6.dp, vertical = 8.dp),
                    )
                }
            }
        }
        error?.let { item { ErrorText(it) } }
        if (loaded && items.isEmpty() && error == null) {
            item { MutedText("Aquí verás cuando alguien te siga o le dé like a tus calificaciones.") }
        }
        items(items, key = { it.id }) { n ->
            if (n.kind == Notifications.CLAIM) {
                ClaimNotificationRow(n) { n.subject?.id?.let(nav::cafe) }
                if (n == items.last()) LaunchedEffect(n.id) { load(more = true) }
                return@items
            }
            val username = n.actor?.username ?: return@items
            NotificationRow(
                n = n,
                following = following[username] ?: (n.actor.following == true),
                onActor = { nav.user(username) },
                onOpen = { if (n.kind == Notifications.LIKE) n.subject?.cafe?.id?.let(nav::cafe) else nav.user(username) },
                onFollow = {
                    val now = following[username] ?: (n.actor.following == true)
                    following[username] = !now
                    scope.launch {
                        runCatching { session.setFollowing(username, !now) }
                            .onSuccess { following[username] = it.following == true }
                            .onFailure { following[username] = now; error = it.message }
                    }
                },
            )
            if (n == items.last()) LaunchedEffect(n.id) { load(more = true) }
        }
    }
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
        Column(
            Modifier.weight(1f).clearAndSetSemantics {
                contentDescription = Notifications.text(n) + ", " + Notifications.ago(n.createdAt) + if (!n.read) ", sin leer" else ""
            },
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

@Composable
private fun NotificationRow(n: AppNotification, following: Boolean, onActor: () -> Unit, onOpen: () -> Unit, onFollow: () -> Unit) {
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
        Box(Modifier.clip(CircleShape).clickable(onClickLabel = "Ver perfil de ${actor.handle}", onClick = onActor)) {
            Avatar(actor.displayName ?: actor.username, actor.avatarUrl, size = 40.dp)
        }
        Column(
            Modifier.weight(1f).clearAndSetSemantics {
                contentDescription = Notifications.text(n) + ", " + Notifications.ago(n.createdAt) + if (!n.read) ", sin leer" else ""
            },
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
            Notifications.FOLLOW -> Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(3.dp)) {
                FollowPill(following, label = if (following) "Siguiendo" else "Seguir también", onClick = onFollow)
                if (!following) Text("para ser amigos", fontSize = 11.sp, color = Brand.Muted)
            }
            Notifications.LIKE -> {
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
