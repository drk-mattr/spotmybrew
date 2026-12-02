package com.spotmybrew.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.User
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.Avatar
import com.spotmybrew.app.ui.components.CafeRow
import com.spotmybrew.app.ui.components.PhotoGrid
import com.spotmybrew.app.ui.components.PhotoItem
import com.spotmybrew.app.ui.components.SectionLabel
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject

/** 8 · Perfil (propio si `username` es null). */
@Composable
fun ProfileScreen(session: Session, nav: Nav, username: String?) {
    val scope = rememberCoroutineScope()
    val resolved = username ?: session.username
    val isMe = resolved == session.username
    var user by remember { mutableStateOf<User?>(null) }
    var history by remember { mutableStateOf<List<Checkin>>(emptyList()) }
    var error by remember { mutableStateOf<String?>(null) }
    var editing by remember { mutableStateOf(false) }

    LaunchedEffect(resolved) {
        val name = resolved ?: return@LaunchedEffect
        runCatching {
            session.client.call {
                user = session.client.api.user(name)
                history = session.client.api.userCheckins(name).items
            }
        }.onFailure { error = it.message }
    }

    ScreenList(spacing = 20.dp) {
        error?.let { item { ErrorText(it) } }
        val u = user ?: return@ScreenList
        item {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                Avatar(u.displayName ?: u.username, u.avatarUrl, size = 76.dp, own = true)
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(u.displayName ?: u.username.orEmpty(), style = Brand.display(30, tracking = -0.03, lineHeight = 1.0))
                    Text(u.handle, fontSize = 15.sp, color = Brand.Muted)
                }
                if (isMe) {
                    SmallPill("Editar") { editing = true }
                } else {
                    val following = u.following == true
                    SmallPill(if (following) "Siguiendo" else "Seguir", accent = !following) {
                        scope.launch {
                            val name = u.username ?: return@launch
                            runCatching { if (following) session.client.api.unfollow(name) else session.client.api.follow(name) }
                                .onSuccess { user = it }
                        }
                    }
                }
            }
        }
        item { StatsCard(u) }
        item {
            PhotoGrid(
                if (isMe) "Tus fotos" else "Fotos",
                history.filter { it.photoUrl != null }.map { c ->
                    PhotoItem(url = c.photoUrl!!, description = "foto en ${c.cafe.name}", caption = "${c.cafe.name} · ★ ${Format.rating(c.rating)}")
                },
                max = 9,
            )
        }
        item { SectionLabel(if (isMe) "Tu historial" else "Historial") }
        if (history.isEmpty()) item { MutedText(if (isMe) "Aún no calificas ningún lugar." else "Aún no tiene check-ins.") }
        item {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                history.forEach { c ->
                    CafeRow(
                        name = c.cafe.name,
                        subtitle = listOfNotNull(Format.day(c.createdAt), c.drink).joinToString(" · "),
                        rating = c.rating,
                        kind = c.cafe.kind,
                        ratingSize = 20,
                    ) { nav.cafe(c.cafe.id) }
                }
            }
        }
    }

    if (editing) {
        EditProfileSheet(
            session = session,
            current = user?.username.orEmpty(),
            onSaved = { me ->
                session.signedIn(me)
                user = user?.copy(username = me.username, displayName = me.displayName)
                editing = false
            },
            onDismiss = { editing = false },
        )
    }
}

/** Tarjeta de stats: lugares descubiertos en grande + check-ins, siguiendo y seguidores. */
@Composable
private fun StatsCard(u: User) {
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp)).background(Brand.Card).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("${u.cafesCount}", style = Brand.display(72, tracking = -0.05, lineHeight = 0.85, color = Brand.Accent))
            Text(
                if (u.cafesCount == 1) "lugar\ndescubierto" else "lugares\ndescubiertos",
                style = Brand.display(20, tracking = 0.0, lineHeight = 1.1),
            )
        }
        HorizontalDivider(color = Brand.Line, thickness = 1.dp)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf(u.checkinsCount to "Check-ins", u.followingCount to "Siguiendo", u.followersCount to "Seguidores").forEach { (n, label) ->
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text("$n", style = Brand.display(24, tracking = 0.0, lineHeight = 1.1))
                    Text(label, fontSize = 12.sp, color = Brand.Muted)
                }
            }
        }
    }
}

/** Píldora de 40 dp ("Editar", "Seguir"). */
@Composable
private fun SmallPill(text: String, accent: Boolean = false, onClick: () -> Unit) {
    Box(
        Modifier
            .height(40.dp)
            .clip(RoundedCornerShape(20.dp))
            .background(if (accent) Brand.Accent else Brand.Card)
            .clickable(onClick = onClick)
            .padding(horizontal = 16.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(text, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = if (accent) Brand.OnAccent else Brand.Ink)
    }
}

/** Hoja "Editar": cambiar @usuario (PATCH /v1/me) y cerrar sesión. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun EditProfileSheet(session: Session, current: String, onSaved: (com.spotmybrew.app.data.Me) -> Unit, onDismiss: () -> Unit) {
    val scope = rememberCoroutineScope()
    var username by remember { mutableStateOf(current) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Brand.Card,
        contentColor = Brand.Ink,
    ) {
        Column(
            Modifier.padding(horizontal = 20.dp).padding(bottom = 24.dp).navigationBarsPadding().imePadding(),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Text("Editar perfil", style = Brand.display(28, tracking = -0.03, lineHeight = 1.0))
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("Tu @usuario", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted)
                UsernameField(username) { username = it }
                Text("De 3 a 20 letras, números o guion bajo.", color = Brand.Muted, fontSize = 13.sp)
            }
            ErrorText(error)
            PrimaryButton(if (busy) "Guardando…" else "Guardar", enabled = !busy && username.length >= 3 && username != current) {
                scope.launch {
                    busy = true
                    error = null
                    runCatching { session.client.call { session.client.api.updateMe(buildJsonObject { put("username", JsonPrimitive(username)) }) } }
                        .onSuccess(onSaved)
                        .onFailure { error = it.message }
                    busy = false
                }
            }
            TextButton(onClick = { scope.launch { session.logout() } }, modifier = Modifier.align(Alignment.CenterHorizontally)) {
                Text("Cerrar sesión", color = Brand.Error, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
            }
        }
    }
}
