package com.spotmybrew.app.ui.screens

import com.spotmybrew.app.R
import androidx.compose.ui.res.stringResource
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
import com.spotmybrew.app.data.Area
import com.spotmybrew.app.data.LocationState
import com.spotmybrew.app.data.rememberCurrentLocation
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

/** 2 · Inicio (feed Amigos / Cerca). */
@Composable
fun FeedScreen(session: Session, nav: Nav) {
    var friends by rememberSaveable { mutableStateOf<Boolean?>(null) }
    val checkins = remember { mutableStateListOf<Checkin>() }
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    // "Cerca" usa tu ubicación si ya diste permiso (aquí no lo pedimos); sin ella, la ciudad por defecto.
    val location = rememberCurrentLocation(prompt = false)
    val position = (location as? LocationState.Ready)?.position

    suspend fun load(more: Boolean = false) {
        val scopeFriends = friends ?: return
        if (more && nextBefore == null) return
        val scope = Area.feedScope(scopeFriends, position)
        val near = position.takeIf { scope == "nearby" }
        runCatching { session.client.call { session.client.api.feed(scope, if (more) nextBefore else null, near?.lat, near?.lng) } }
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
            // Si todavía no sigues a nadie, el feed abre en Cerca.
            friends = runCatching { session.client.api.me().followingCount > 0 }.getOrDefault(false)
        }
    }
    LaunchedEffect(friends, position, location == LocationState.Loading) {
        // Cerca espera a saber si hay ubicación para no cargar dos veces.
        if (friends == false && location == LocationState.Loading) return@LaunchedEffect
        load()
    }

    ScreenList(spacing = 16.dp) {
        item {
            Column(verticalArrangement = Arrangement.spacedBy(18.dp)) {
                // Saludo con los botones a la derecha y el título debajo, a todo lo ancho.
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        Text(session.greetingName?.let { stringResource(R.string.feed_greeting, it) }.orEmpty(), fontSize = 14.sp, color = Brand.Muted, modifier = Modifier.weight(1f))
                        RoundIconButton(AppIcons.Search, stringResource(R.string.feed_search)) { nav.search() }
                        Spacer(Modifier.width(10.dp))
                        BellButton(session.unread) { nav.notifications() }
                        Spacer(Modifier.width(10.dp))
                        val profileLabel = stringResource(R.string.feed_your_profile)
                        Box(
                            Modifier
                                .clip(CircleShape)
                                .clickable { nav.tab("perfil") }
                                .semantics { contentDescription = profileLabel; role = Role.Button },
                        ) {
                            Avatar(session.greetingName, session.avatarUrl, size = 44.dp, own = true)
                        }
                    }
                    Text(stringResource(R.string.feed_title), style = Brand.display(34, tracking = -0.03, lineHeight = 1.0))
                }
                PillToggle(listOf(stringResource(R.string.feed_tab_friends), stringResource(R.string.feed_tab_nearby)), if (friends == false) 1 else 0) { friends = it == 0 }
            }
        }
        error?.let { item { ErrorText(it) } }
        if (loaded && checkins.isEmpty() && error == null) {
            item { MutedText(stringResource(if (friends == true) R.string.feed_empty_friends else R.string.feed_empty_nearby)) }
            item { PrimaryButton(stringResource(R.string.feed_rate_place)) { nav.tab("calificar") } }
        }
        items(checkins, key = { it.id }) { checkin ->
            CheckinCard(checkin, onUser = nav::user, onCafe = nav::cafe, likes = { LikeButton(session, checkin, nav::likes) }) {
                CheckinMenu(session, checkin) { checkins.remove(checkin) }
            }
            if (checkin == checkins.last()) LaunchedEffect(checkin.id) { load(more = true) }
        }
    }
}
