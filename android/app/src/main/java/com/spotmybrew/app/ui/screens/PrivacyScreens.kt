package com.spotmybrew.app.ui.screens

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Block
import androidx.compose.material.icons.outlined.PersonAddAlt
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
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
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.BlockedAccount
import com.spotmybrew.app.data.FollowRequest
import com.spotmybrew.app.data.Suggestion
import com.spotmybrew.app.data.SuggestionLogic
import com.spotmybrew.app.data.User
import com.spotmybrew.app.data.rememberCurrentLocation
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.Avatar
import com.spotmybrew.app.ui.components.FollowButton
import com.spotmybrew.app.ui.components.InviteCard
import com.spotmybrew.app.ui.components.PrivateBadge
import com.spotmybrew.app.ui.components.RoundIconButton
import com.spotmybrew.app.ui.components.SuggestionRow
import com.spotmybrew.app.ui.components.loadSuggestions
import kotlinx.coroutines.launch

/** Encabezado de pantalla empujada: regresar, título y subtítulo opcional. */
@Composable
internal fun PushedHeader(nav: Nav, title: String, subtitle: String? = null) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        RoundIconButton(AppIcons.Back, stringResource(R.string.profile_back)) { nav.back() }
        Column(Modifier.weight(1f)) {
            ScreenTitle(title, size = 26)
            subtitle?.let { Text(it, fontSize = 13.sp, color = Brand.Muted, maxLines = 1) }
        }
    }
}

/** Estado vacío chico: ícono en círculo y una línea. */
@Composable
internal fun EmptyNote(icon: ImageVector, text: String) {
    Column(Modifier.fillMaxWidth().padding(top = 40.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Box(Modifier.size(52.dp).clip(CircleShape).background(Brand.Card), contentAlignment = Alignment.Center) {
            Icon(icon, null, tint = Brand.Accent, modifier = Modifier.size(22.dp))
        }
        Text(text, fontSize = 15.sp, color = Brand.Muted, textAlign = TextAlign.Center)
    }
}

@Composable
private fun Loading() {
    Box(Modifier.fillMaxWidth().padding(24.dp), contentAlignment = Alignment.Center) {
        CircularProgressIndicator(color = Brand.Accent, strokeWidth = 3.dp, modifier = Modifier.size(28.dp))
    }
}

// MARK: Sugerencias (contrato v8 §2)

/** "Encuentra gente para seguir": la lista completa de sugerencias, y al final invitar. */
@Composable
fun SuggestionsScreen(session: Session, nav: Nav) {
    var items by remember { mutableStateOf<List<Suggestion>>(emptyList()) }
    var loaded by remember { mutableStateOf(false) }
    val location = rememberCurrentLocation(prompt = false)
    LaunchedEffect(location == com.spotmybrew.app.data.LocationState.Loading) {
        if (location == com.spotmybrew.app.data.LocationState.Loading) return@LaunchedEffect
        items = loadSuggestions(session, location, limit = 50).orEmpty()
        loaded = true
    }
    val shown = SuggestionLogic.visible(items, session.dismissedSuggestions.keys, session.username)
    ScreenList(spacing = 4.dp) {
        item { Box(Modifier.padding(bottom = 12.dp)) { PushedHeader(nav, stringResource(R.string.suggest_people_title), stringResource(R.string.suggest_title)) } }
        if (!loaded) item { Loading() }
        if (loaded && shown.isEmpty()) {
            item { Text(stringResource(R.string.suggest_empty), fontSize = 15.sp, color = Brand.Muted, modifier = Modifier.padding(bottom = 12.dp)) }
            item {
                val shape = RoundedCornerShape(24.dp)
                Box(
                    Modifier.fillMaxWidth().height(48.dp).clip(shape).border(1.5.dp, Brand.Line, shape).clickable { nav.people() }.semantics { role = Role.Button },
                    contentAlignment = Alignment.Center,
                ) { Text(stringResource(R.string.profile_search_people), fontSize = 15.sp, fontWeight = FontWeight.Bold) }
            }
        }
        items(shown, key = { it.user.id }) { s -> SuggestionRow(session, s, onUser = nav::user) }
        item { Box(Modifier.padding(top = 16.dp)) { InviteCard(session) } }
    }
}

// MARK: Solicitudes (contrato v10)

/** "Solicitudes": quién pidió seguir tu cuenta privada, con Aceptar / Rechazar en cada fila. */
@Composable
fun FollowRequestsScreen(session: Session, nav: Nav) {
    val items = remember { mutableStateListOf<FollowRequest>() }
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    val context = LocalContext.current

    suspend fun load(more: Boolean = false) {
        if (more && nextBefore == null) return
        runCatching { session.client.call { session.client.api.followRequests(if (more) nextBefore else null) } }
            .onSuccess { page ->
                if (!more) items.clear()
                items.addAll(page.items.filter { r -> items.none { it.id == r.id } })
                nextBefore = page.nextBefore
                if (!more && page.nextBefore == null) session.pendingFollowRequests = items.size
                error = null
            }
            .onFailure { if (!more) error = context.getString(R.string.privacy_requests_load_failed) }
        loaded = true
    }

    LaunchedEffect(Unit) { load() }

    ScreenList(spacing = 0.dp) {
        item { Box(Modifier.padding(bottom = 16.dp)) { PushedHeader(nav, stringResource(R.string.privacy_requests_title)) } }
        error?.let { item { ErrorText(it) } }
        if (!loaded && error == null) item { Loading() }
        if (loaded && items.isEmpty() && error == null) item { EmptyNote(Icons.Outlined.PersonAddAlt, stringResource(R.string.privacy_requests_empty)) }
        items(items, key = { it.id }) { r ->
            RequestRow(session, r.user, r.id, onOpen = { r.user.username?.let(nav::user) })
            if (r == items.last()) LaunchedEffect(r.id) { load(more = true) }
        }
    }
}

/** Cómo quedó una solicitud contestada en esta sesión. */
private enum class Answer { Accepted, Declined }

/** Respuestas por id de solicitud (sobreviven a que la fila salga y vuelva a entrar en pantalla). */
private val answers = mutableStateMapOf<Int, Answer>()

/** Fila de solicitud: avatar, nombre (abre su perfil) y Aceptar / Rechazar. */
@Composable
private fun RequestRow(session: Session, user: User, requestId: Int, onOpen: () -> Unit) {
    Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Row(
            Modifier.weight(1f).clip(RoundedCornerShape(16.dp)).clickable(onClickLabel = stringResource(R.string.people_view_profile), onClick = onOpen)
                .semantics(mergeDescendants = true) {},
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Avatar(user.displayName ?: user.username, user.avatarUrl, size = 44.dp)
            NameColumn(user, Modifier.weight(1f))
        }
        FollowRequestActions(session, requestId, user)
    }
}

@Composable
private fun NameColumn(user: User, modifier: Modifier = Modifier) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
            Text(user.displayName?.takeIf { it.isNotBlank() } ?: user.handle, fontSize = 15.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f, fill = false))
            if (user.privateAccount) PrivateBadge()
        }
        Text(user.handle, fontSize = 13.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

/** "Aceptar" (naranja) · "Rechazar" (contorno). Ya contestada: "Seguir también" si la aceptaste, o "Rechazada". */
@Composable
fun FollowRequestActions(session: Session, requestId: Int?, user: User) {
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    var busy by remember { mutableStateOf(false) }
    val answer = requestId?.let { answers[it] }

    fun reply(approve: Boolean) {
        val id = requestId ?: return
        if (busy) return
        busy = true
        scope.launch {
            runCatching { session.answerFollowRequest(id, approve) }
                .onSuccess { answers[id] = if (approve) Answer.Accepted else Answer.Declined }
                .onFailure {
                    Toast.makeText(context, context.getString(if (approve) R.string.privacy_accept_failed else R.string.privacy_decline_failed, user.handle), Toast.LENGTH_LONG).show()
                }
            busy = false
        }
    }

    when (answer) {
        Answer.Accepted -> FollowButton(session, user, followBack = true, compact = true)
        Answer.Declined -> Text(stringResource(R.string.privacy_declined), fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted)
        null -> Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            val shape = RoundedCornerShape(17.dp)
            Box(
                Modifier.height(34.dp).clip(shape).background(Brand.Accent).clickable(enabled = !busy && requestId != null) { reply(true) }
                    .semantics { role = Role.Button }.padding(horizontal = 12.dp),
                contentAlignment = Alignment.Center,
            ) { Text(stringResource(R.string.privacy_accept), fontSize = 13.sp, fontWeight = FontWeight.Bold, color = Brand.OnAccent) }
            Box(
                Modifier.height(34.dp).clip(shape).border(1.5.dp, Brand.Line, shape).clickable(enabled = !busy && requestId != null) { reply(false) }
                    .semantics { role = Role.Button }.padding(horizontal = 12.dp),
                contentAlignment = Alignment.Center,
            ) { Text(stringResource(R.string.privacy_decline), fontSize = 13.sp, fontWeight = FontWeight.Bold, color = Brand.Ink) }
        }
    }
}

/** "Solicitudes (N)" arriba de los avisos y en Configuración. */
@Composable
fun FollowRequestsEntry(count: Int, onClick: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(Brand.Card).clickable(onClick = onClick)
            .semantics(mergeDescendants = true) { role = Role.Button }.padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(Modifier.size(40.dp).clip(CircleShape).background(Brand.Accent), contentAlignment = Alignment.Center) {
            Icon(Icons.Outlined.PersonAddAlt, null, tint = Brand.OnAccent, modifier = Modifier.size(20.dp))
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(stringResource(R.string.privacy_requests_entry, count), fontSize = 16.sp, fontWeight = FontWeight.Bold)
            Text(stringResource(R.string.privacy_requests_entry_hint), fontSize = 13.sp, color = Brand.Muted)
        }
        Icon(AppIcons.Arrow, null, tint = Brand.Faint, modifier = Modifier.size(16.dp))
    }
}

// MARK: Cuentas bloqueadas (contrato v10)

/** Configuración › Privacidad › Cuentas bloqueadas: la lista con "Desbloquear". */
@Composable
fun BlockedAccountsScreen(session: Session, nav: Nav) {
    val items = remember { mutableStateListOf<BlockedAccount>() }
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    val busy = remember { mutableStateMapOf<Int, Boolean>() }
    val scope = rememberCoroutineScope()
    val context = LocalContext.current

    suspend fun load(more: Boolean = false) {
        if (more && nextBefore == null) return
        runCatching { session.client.call { session.client.api.blocks(if (more) nextBefore else null) } }
            .onSuccess { page ->
                if (!more) items.clear()
                items.addAll(page.items.filter { b -> items.none { it.user.id == b.user.id } })
                nextBefore = page.nextBefore
                error = null
            }
            .onFailure { if (!more) error = context.getString(R.string.privacy_blocked_load_failed) }
        loaded = true
    }

    fun unblock(user: User) {
        val name = user.username ?: return
        busy[user.id] = true
        scope.launch {
            runCatching { session.client.call { session.client.api.unblock(name) } }
                .onSuccess {
                    items.removeAll { it.user.id == user.id }
                    // El feed y los lugares vuelven a traer lo suyo.
                    session.publishes++
                    Toast.makeText(context, context.getString(R.string.privacy_unblocked, name), Toast.LENGTH_SHORT).show()
                }
                .onFailure { Toast.makeText(context, context.getString(R.string.privacy_unblock_failed, name), Toast.LENGTH_LONG).show() }
            busy.remove(user.id)
        }
    }

    LaunchedEffect(Unit) { load() }

    ScreenList(spacing = 0.dp) {
        item {
            Column(Modifier.padding(bottom = 16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                PushedHeader(nav, stringResource(R.string.privacy_blocked_accounts))
                Text(stringResource(R.string.privacy_blocked_explain), fontSize = 14.sp, color = Brand.Muted, lineHeight = 20.sp)
            }
        }
        error?.let { item { ErrorText(it) } }
        if (!loaded && error == null) item { Loading() }
        if (loaded && items.isEmpty() && error == null) item { EmptyNote(Icons.Outlined.Block, stringResource(R.string.privacy_blocked_empty)) }
        items(items, key = { it.user.id }) { b ->
            val user = b.user
            Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Avatar(user.displayName ?: user.username, user.avatarUrl, size = 44.dp)
                NameColumn(user, Modifier.weight(1f).semantics(mergeDescendants = true) {})
                val shape = RoundedCornerShape(17.dp)
                val label = stringResource(R.string.privacy_unblock_of, user.handle)
                Box(
                    Modifier.height(34.dp).clip(shape).border(1.5.dp, Brand.Line, shape).clickable(enabled = busy[user.id] != true) { unblock(user) }
                        .semantics { role = Role.Button; contentDescription = label }.padding(horizontal = 12.dp),
                    contentAlignment = Alignment.Center,
                ) { Text(stringResource(R.string.profile_unblock), fontSize = 13.sp, fontWeight = FontWeight.Bold) }
            }
            if (b == items.last()) LaunchedEffect(user.id) { load(more = true) }
        }
    }
}
