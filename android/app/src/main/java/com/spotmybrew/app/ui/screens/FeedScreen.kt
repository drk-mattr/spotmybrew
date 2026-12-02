package com.spotmybrew.app.ui.screens

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.Avatar
import com.spotmybrew.app.ui.components.BellButton
import com.spotmybrew.app.ui.components.RoundIconButton
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.width
import com.spotmybrew.app.ui.components.CheckinCard
import com.spotmybrew.app.ui.components.CheckinMenu
import com.spotmybrew.app.ui.components.LikeButton
import com.spotmybrew.app.ui.components.PillToggle

/** 2 · Inicio (feed Amigos / Tijuana). */
@Composable
fun FeedScreen(session: Session, nav: Nav) {
    var friends by rememberSaveable { mutableStateOf<Boolean?>(null) }
    val checkins = remember { mutableStateListOf<Checkin>() }
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    suspend fun load(more: Boolean = false) {
        val scopeFriends = friends ?: return
        if (more && nextBefore == null) return
        runCatching { session.client.call { session.client.api.feed(if (scopeFriends) "friends" else "city", if (more) nextBefore else null) } }
            .onSuccess { page ->
                if (!more) checkins.clear()
                checkins.addAll(page.items)
                nextBefore = page.nextBefore
                error = null
            }
            .onFailure { error = it.message }
        loaded = true
    }

    LaunchedEffect(Unit) {
        if (friends == null) {
            // Si todavía no sigues a nadie, el feed abre en Tijuana.
            friends = runCatching { session.client.api.me().followingCount > 0 }.getOrDefault(false)
        }
    }
    LaunchedEffect(friends) { load() }

    ScreenList(spacing = 16.dp) {
        item {
            Column(verticalArrangement = Arrangement.spacedBy(18.dp)) {
                // Saludo con los botones a la derecha y el título debajo, a todo lo ancho.
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        Text(session.greetingName?.let { "Hola, $it" }.orEmpty(), fontSize = 14.sp, color = Brand.Muted, modifier = Modifier.weight(1f))
                        RoundIconButton(AppIcons.Search, "Buscar lugar o bebida") { nav.search() }
                        Spacer(Modifier.width(10.dp))
                        BellButton(session.unread) { nav.notifications() }
                        Spacer(Modifier.width(10.dp))
                        Box(
                            Modifier
                                .clip(CircleShape)
                                .clickable { nav.tab("perfil") }
                                .semantics { contentDescription = "Tu perfil"; role = Role.Button },
                        ) {
                            Avatar(session.greetingName, null, size = 44.dp, own = true)
                        }
                    }
                    Text("¿Qué tomamos hoy?", style = Brand.display(34, tracking = -0.03, lineHeight = 1.0))
                }
                PillToggle(listOf("Amigos", "Tijuana"), if (friends == false) 1 else 0) { friends = it == 0 }
            }
        }
        error?.let { item { ErrorText(it) } }
        if (loaded && checkins.isEmpty() && error == null) {
            item { MutedText(if (friends == true) "Aún no hay check-ins de la gente que sigues." else "Nadie ha calificado todavía. ¡Sé el primero!") }
            item { PrimaryButton("Calificar un lugar") { nav.tab("calificar") } }
        }
        items(checkins, key = { it.id }) { checkin ->
            CheckinCard(checkin, onUser = nav::user, onCafe = nav::cafe, likes = { LikeButton(session, checkin, nav::likes) }) {
                CheckinMenu(session, checkin)
            }
            if (checkin == checkins.last()) LaunchedEffect(checkin.id) { load(more = true) }
        }
    }
}
