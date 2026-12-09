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
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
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
import com.spotmybrew.app.data.Feed
import com.spotmybrew.app.data.LocationState
import com.spotmybrew.app.data.rememberCurrentLocation
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.Avatar
import com.spotmybrew.app.ui.components.BellButton
import com.spotmybrew.app.ui.components.MessagesButton
import com.spotmybrew.app.ui.components.RoundIconButton
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.width
import com.spotmybrew.app.ui.components.CheckinCard
import com.spotmybrew.app.ui.components.CheckinMenu
import com.spotmybrew.app.ui.components.CheckinActions
import com.spotmybrew.app.ui.components.SectionLabel
import androidx.compose.foundation.layout.padding

/** 2 · Inicio: un solo feed "Para ti" (contrato v6) con cursor; los reposts llevan "↻ @ana reposteó". */
@Composable
fun FeedScreen(session: Session, nav: Nav) {
    var checkins by remember { mutableStateOf<List<Checkin>>(emptyList()) }
    var next by remember { mutableStateOf<Feed.Next?>(null) }
    var areaName by remember { mutableStateOf<String?>(null) }
    var loaded by remember { mutableStateOf(false) }
    var loadingMore by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    // Lo cercano usa tu ubicación si ya diste permiso (aquí no lo pedimos); sin ella, el API usa la ciudad por defecto.
    val location = rememberCurrentLocation(prompt = false)
    val position = (location as? LocationState.Ready)?.position
    // Contrato v8 §2: "Sugerencias para ti" (null = el API todavía no las tiene).
    var suggestions by remember { mutableStateOf<List<com.spotmybrew.app.data.Suggestion>>(emptyList()) }
    val listState = androidx.compose.foundation.lazy.rememberLazyListState()

    suspend fun load(more: Boolean = false) {
        val after = next
        if (more && (after == null || loadingMore)) return
        loadingMore = more
        runCatching {
            session.client.call {
                session.client.api.feed(
                    scope = Feed.SCOPE,
                    before = (after as? Feed.Next.Before)?.id?.takeIf { more },
                    lat = position?.lat,
                    lng = position?.lng,
                    cursor = (after as? Feed.Next.Cursor)?.value?.takeIf { more },
                )
            }
        }
            .onSuccess { page ->
                checkins = if (more) Feed.append(checkins, page.items) else Feed.append(emptyList(), page.items)
                next = Feed.next(page)
                areaName = page.areaName ?: areaName
                error = null
            }
            .onFailure { error = it.message }
        loadingMore = false
        loaded = true
    }

    LaunchedEffect(position, location == LocationState.Loading, session.publishes) {
        // Espera a saber si hay ubicación para no cargar dos veces.
        if (location == LocationState.Loading) return@LaunchedEffect
        load()
        suggestions = com.spotmybrew.app.ui.components.loadSuggestions(session, location).orEmpty()
    }
    // Contrato v10: tocar otra vez "Inicio" en su raíz sube hasta arriba y recarga.
    ScrollTopOnReselect(session, "inicio", listState) {
        load()
        suggestions = com.spotmybrew.app.ui.components.loadSuggestions(session, location).orEmpty()
    }
    val carouselAt = com.spotmybrew.app.data.SuggestionLogic.carouselIndex(session.followingCount, checkins.size)
    val carousel: @Composable () -> Unit = {
        com.spotmybrew.app.ui.components.SuggestionsCarousel(session, suggestions, onUser = nav::user, onSeeAll = nav::suggestions)
    }

    ScreenList(spacing = 16.dp, state = listState) {
        item {
            // Saludo con los botones a la derecha y el título debajo, a todo lo ancho.
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text(session.greetingName?.let { stringResource(R.string.feed_greeting, it) }.orEmpty(), fontSize = 14.sp, color = Brand.Muted, modifier = Modifier.weight(1f))
                    RoundIconButton(AppIcons.Search, stringResource(R.string.feed_search)) { nav.search() }
                    Spacer(Modifier.width(10.dp))
                    MessagesButton(session.chat.unread.inbox) { nav.inbox() }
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
                // Contrato v7 §3: stories (tú primero, con "+"). Solo con sesión.
                com.spotmybrew.app.ui.stories.StoryRail(session, Modifier.padding(top = 6.dp))
                SectionLabel(
                    areaName?.let { stringResource(R.string.feed_for_you_in, it) } ?: stringResource(R.string.feed_for_you),
                    Modifier.padding(top = 4.dp),
                )
            }
        }
        error?.let { item { ErrorText(it) } }
        if (loaded && checkins.isEmpty() && error == null) {
            item { MutedText(stringResource(R.string.feed_empty_for_you)) }
            item { PrimaryButton(stringResource(R.string.feed_rate_place)) { nav.tab("calificar") } }
            // Contrato v8 §3: invitar también desde el feed vacío.
            item { com.spotmybrew.app.ui.components.InviteButton(session) }
        }
        if (carouselAt == 0 && loaded) item(key = "suggestions") { carousel() }
        itemsIndexed(checkins, key = { _, it -> it.rowKey }) { index, checkin ->
            Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
                // Después de la 3.ª tarjeta (contrato v8 §2).
                if (index == carouselAt && index > 0) carousel()
                CheckinCard(checkin, onUser = nav::user, onCafe = nav::cafe, likes = { CheckinActions(session, checkin, nav::likes) }) {
                    CheckinMenu(session, checkin) { checkins = checkins.filterNot { it.id == checkin.id } }
                }
            }
            if (checkin == checkins.last()) LaunchedEffect(checkin.rowKey) { load(more = true) }
        }
        if (carouselAt > 0 && carouselAt == checkins.size) item(key = "suggestions-end") { carousel() }
    }
}
