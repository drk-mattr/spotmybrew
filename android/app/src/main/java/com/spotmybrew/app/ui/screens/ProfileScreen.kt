package com.spotmybrew.app.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.User
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.components.Avatar
import com.spotmybrew.app.ui.components.CafeRow
import com.spotmybrew.app.ui.components.SectionLabel
import com.spotmybrew.app.ui.components.card
import kotlinx.coroutines.launch

/** 8 · Perfil (propio si `username` es null). */
@Composable
fun ProfileScreen(session: Session, nav: Nav, username: String?) {
    val scope = rememberCoroutineScope()
    val resolved = username ?: session.username
    val isMe = resolved == session.username
    var user by remember { mutableStateOf<User?>(null) }
    var history by remember { mutableStateOf<List<Checkin>>(emptyList()) }
    var error by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(resolved) {
        val name = resolved ?: return@LaunchedEffect
        runCatching {
            session.client.call {
                user = session.client.api.user(name)
                history = session.client.api.userCheckins(name).items
            }
        }.onFailure { error = it.message }
    }

    ScreenList {
        item { ErrorText(error) }
        val u = user ?: return@ScreenList
        item {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                Avatar(u.displayName ?: u.username, u.avatarUrl, size = 72.dp)
                Column(Modifier.weight(1f)) {
                    Text(u.displayName ?: u.username.orEmpty(), style = Brand.display(26))
                    Text(u.handle, color = Brand.Muted)
                }
                if (isMe) {
                    OutlinedButton(onClick = { scope.launch { session.logout() } }, shape = RoundedCornerShape(12.dp)) { Text("Salir") }
                } else {
                    val following = u.following == true
                    Button(
                        onClick = {
                            scope.launch {
                                val name = u.username ?: return@launch
                                runCatching { if (following) session.client.api.unfollow(name) else session.client.api.follow(name) }
                                    .onSuccess { user = it }
                            }
                        },
                        shape = RoundedCornerShape(12.dp),
                        colors = if (following) ButtonDefaults.outlinedButtonColors() else ButtonDefaults.buttonColors(containerColor = Brand.Accent),
                    ) { Text(if (following) "Siguiendo" else "Seguir") }
                }
            }
        }
        item {
            Row(Modifier.card()) {
                listOf(u.checkinsCount to "Check-ins", u.cafesCount to "Cafeterías", u.followingCount to "Siguiendo", u.followersCount to "Seguidores")
                    .forEach { (n, label) ->
                        Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                            Text("$n", style = Brand.display(22))
                            Text(label, color = Brand.Muted, fontSize = 12.sp, textAlign = TextAlign.Center)
                        }
                    }
            }
        }
        item { SectionLabel("Historial") }
        if (history.isEmpty()) item { MutedText(if (isMe) "Aún no calificas ninguna cafetería." else "Aún no tiene check-ins.") }
        items(history, key = { it.id }) { c ->
            CafeRow(
                name = c.cafe.name,
                subtitle = listOfNotNull(Format.timeAgo(c.createdAt), c.drink).joinToString(" · "),
                rating = c.rating,
            ) { nav.cafe(c.cafe.id) }
        }
    }
}
