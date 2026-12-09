package com.spotmybrew.app.ui.screens

import com.spotmybrew.app.R
import androidx.compose.ui.res.stringResource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.items
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.hapticfeedback.HapticFeedback
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.draw.clip
import androidx.compose.foundation.clickable
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Page
import com.spotmybrew.app.data.People
import com.spotmybrew.app.data.User
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.ConfirmDialog
import com.spotmybrew.app.ui.components.MenuAction
import com.spotmybrew.app.ui.components.OverflowMenu
import com.spotmybrew.app.ui.components.PersonRow
import com.spotmybrew.app.ui.components.PillToggle
import com.spotmybrew.app.ui.components.RoundIconButton
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * Lista de personas con cambios optimistas: seguir, dejar de seguir (con confirmación),
 * quitar seguidor y bloquear (con confirmación). Si el API falla, se deshace.
 */
class PeopleState(private val session: Session, private val scope: CoroutineScope, private val haptics: HapticFeedback) {
    val users = mutableStateListOf<User>()
    var error by mutableStateOf<String?>(null)
    var confirmUnfollow by mutableStateOf<User?>(null)
    var confirmBlock by mutableStateOf<User?>(null)

    private fun replace(username: String, f: (User) -> User) {
        val i = users.indexOfFirst { it.username == username }
        if (i >= 0) users[i] = f(users[i])
    }

    /** Seguir es directo; dejar de seguir pide confirmación. */
    fun tapFollow(u: User) {
        if (u.following == true) confirmUnfollow = u else setFollowing(u, true)
    }

    fun setFollowing(u: User, follow: Boolean) {
        val name = u.username ?: return
        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
        replace(name) { People.withFollowing(it, follow) }
        scope.launch {
            runCatching { session.setFollowing(name, follow) }
                .onSuccess { fresh -> replace(name) { it.copy(following = fresh.following ?: follow) } }
                .onFailure { e -> replace(name) { People.withFollowing(it, !follow) }; error = e.message }
        }
    }

    private fun removeOptimistic(u: User, call: suspend () -> Unit) {
        val i = users.indexOfFirst { it.username == u.username }
        if (i < 0) return
        val removed = users.removeAt(i)
        scope.launch {
            runCatching { session.client.call { call() } }
                .onFailure { e -> users.add(i.coerceAtMost(users.size), removed); error = e.message }
        }
    }

    fun removeFollower(u: User) {
        val name = u.username ?: return
        removeOptimistic(u) {
            val res = session.client.api.removeFollower(name)
            if (!res.isSuccessful) throw retrofit2.HttpException(res)
        }
    }

    fun block(u: User) {
        val name = u.username ?: return
        removeOptimistic(u) { session.client.api.block(name) }
    }

    /** Página nueva (o siguiente) sin repetir a nadie. */
    fun take(page: List<User>, more: Boolean) {
        if (!more) users.clear()
        users.addAll(People.dedupe(users, page))
    }
}

@Composable
fun rememberPeopleState(session: Session): PeopleState {
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    return remember { PeopleState(session, scope, haptics) }
}

/** Diálogos de "Dejar de seguir" y "Bloquear". */
@Composable
fun PeopleDialogs(state: PeopleState) {
    state.confirmUnfollow?.let { u ->
        ConfirmDialog(
            title = stringResource(R.string.people_unfollow_title, u.handle),
            text = stringResource(R.string.people_unfollow_text),
            confirm = stringResource(R.string.people_unfollow),
            onConfirm = { state.confirmUnfollow = null; state.setFollowing(u, false) },
            onDismiss = { state.confirmUnfollow = null },
        )
    }
    state.confirmBlock?.let { u ->
        ConfirmDialog(
            title = stringResource(R.string.people_block_title, u.handle),
            text = stringResource(R.string.people_block_text),
            confirm = stringResource(R.string.people_block),
            onConfirm = { state.confirmBlock = null; state.block(u) },
            onDismiss = { state.confirmBlock = null },
        )
    }
}

/** Una fila de la lista con su menú (Quitar seguidor solo en MIS seguidores; Bloquear siempre que no seas tú). */
@Composable
internal fun PeopleRow(state: PeopleState, session: Session, nav: Nav, u: User, canRemoveFollower: Boolean, showFollowsYou: Boolean = true) {
    val me = u.username == session.username
    PersonRow(
        user = u,
        me = me,
        showFollowsYou = showFollowsYou,
        onOpen = { u.username?.let(nav::user) },
        onFollow = { state.tapFollow(u) },
        session = session,
        menu = if (me || u.username == null || u.blocked == true) null else {
            {
                OverflowMenu(
                    stringResource(R.string.people_options_of, u.handle),
                    listOfNotNull(
                        if (canRemoveFollower) MenuAction(stringResource(R.string.people_remove_follower)) { state.removeFollower(u) } else null,
                        MenuAction(stringResource(R.string.people_block), danger = true) { state.confirmBlock = u },
                    ),
                )
            }
        },
    )
}

/** Buscar personas por @usuario o nombre (GET /v1/users/search). */
@Composable
fun PeopleSearchScreen(session: Session, nav: Nav) {
    var query by rememberSaveable { mutableStateOf("") }
    val state = rememberPeopleState(session)
    var searched by remember { mutableStateOf<String?>(null) }
    val q = query.trim()
    // Contrato v8 §2: con la caja vacía, las sugerencias (null = el API todavía no las tiene).
    var suggestions by remember { mutableStateOf<List<com.spotmybrew.app.data.Suggestion>?>(null) }
    val location = com.spotmybrew.app.data.rememberCurrentLocation(prompt = false)
    LaunchedEffect(location == com.spotmybrew.app.data.LocationState.Loading) {
        if (location == com.spotmybrew.app.data.LocationState.Loading) return@LaunchedEffect
        suggestions = com.spotmybrew.app.ui.components.loadSuggestions(session, location)
    }

    LaunchedEffect(q) {
        if (q.isEmpty()) { state.users.clear(); searched = null; return@LaunchedEffect }
        delay(300)
        runCatching { session.client.call { session.client.api.searchUsers(q).items } }
            .onSuccess { state.take(it, more = false); state.error = null; searched = q }
            .onFailure { state.error = it.message }
    }

    ScreenList(modifier = Modifier.fillMaxSize().imePadding(), top = 12.dp, spacing = 4.dp) {
        item {
            Row(Modifier.padding(bottom = 10.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                RoundIconButton(AppIcons.Back, stringResource(R.string.icon_back)) { nav.back() }
                Box(Modifier.weight(1f)) { PillField(query, stringResource(R.string.people_search_hint), leading = true, autoFocus = true) { query = it.take(40) } }
            }
        }
        state.error?.let { item { ErrorText(it) } }
        when {
            q.isEmpty() -> {
                item { MutedText(stringResource(R.string.people_search_help)) }
                val shown = com.spotmybrew.app.data.SuggestionLogic.visible(suggestions.orEmpty(), session.dismissedSuggestions.keys, session.username)
                if (shown.isNotEmpty()) {
                    item {
                        Row(Modifier.fillMaxWidth().padding(top = 14.dp, bottom = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                            com.spotmybrew.app.ui.components.SectionLabel(stringResource(R.string.suggest_title), Modifier.weight(1f))
                            androidx.compose.material3.Text(
                                stringResource(R.string.suggest_see_all), fontSize = 13.sp, fontWeight = androidx.compose.ui.text.font.FontWeight.Bold,
                                color = com.spotmybrew.app.ui.Brand.Accent,
                                modifier = Modifier.clip(androidx.compose.foundation.shape.RoundedCornerShape(10.dp)).clickable { nav.suggestions() }.padding(6.dp),
                            )
                        }
                    }
                    items(shown, key = { "s-${it.user.id}" }) { s -> com.spotmybrew.app.ui.components.SuggestionRow(session, s, onUser = nav::user) }
                }
                item { Box(Modifier.padding(top = 16.dp)) { com.spotmybrew.app.ui.components.InviteCard(session) } }
            }
            searched != q -> item { MutedText(stringResource(R.string.people_searching)) }
            state.users.isEmpty() -> item { MutedText(stringResource(R.string.people_no_match, q)) }
        }
        if (q.isNotEmpty()) items(state.users, key = { it.id }) { u -> PeopleRow(state, session, nav, u, canRemoveFollower = false) }
    }
    PeopleDialogs(state)
}

/** Seguidores / Siguiendo de una persona, con buscador y páginas de 30. */
@Composable
fun FollowsScreen(session: Session, nav: Nav, username: String, startFollowers: Boolean) {
    var followers by rememberSaveable { mutableStateOf(startFollowers) }
    var query by rememberSaveable { mutableStateOf("") }
    val state = rememberPeopleState(session)
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }
    val mine = username == session.username
    val q = query.trim()

    suspend fun load(more: Boolean) {
        if (more && nextBefore == null) return
        val before = if (more) nextBefore else null
        runCatching {
            session.client.call {
                val api = session.client.api
                if (followers) api.followers(username, q.ifEmpty { null }, before) else api.followingList(username, q.ifEmpty { null }, before)
            }
        }.onSuccess { page: Page<User> ->
            state.take(page.items, more)
            nextBefore = page.nextBefore
            state.error = null
        }.onFailure { state.error = it.message }
        loaded = true
    }

    LaunchedEffect(followers, q) {
        if (q.isNotEmpty()) delay(300)
        load(more = false)
    }

    ScreenList(modifier = Modifier.fillMaxSize().imePadding(), top = 12.dp, spacing = 4.dp) {
        item {
            Column(Modifier.padding(bottom = 10.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    RoundIconButton(AppIcons.Back, stringResource(R.string.icon_back)) { nav.back() }
                    ScreenTitle("@$username", size = 26)
                }
                PillToggle(listOf(stringResource(R.string.people_followers), stringResource(R.string.people_following)), if (followers) 0 else 1) { followers = it == 0; nextBefore = null; loaded = false }
                PillField(query, stringResource(if (followers) R.string.people_search_followers else R.string.people_search_following), leading = true) { query = it.take(40) }
            }
        }
        state.error?.let { item { ErrorText(it) } }
        if (loaded && state.users.isEmpty() && state.error == null) {
            item {
                MutedText(
                    when {
                        q.isNotEmpty() -> stringResource(R.string.people_no_match, q)
                        followers -> stringResource(if (mine) R.string.people_no_followers_mine else R.string.people_no_followers)
                        else -> stringResource(if (mine) R.string.people_no_following_mine else R.string.people_no_following)
                    },
                )
            }
            // Contrato v8 §3: tu "Siguiendo" vacío también invita.
            if (mine && !followers && q.isEmpty()) item { Box(Modifier.padding(top = 12.dp)) { com.spotmybrew.app.ui.components.InviteButton(session) } }
        }
        items(state.users, key = { it.id }) { u ->
            // En MIS seguidores todos te siguen: no repetimos "Te sigue".
            PeopleRow(state, session, nav, u, canRemoveFollower = mine && followers, showFollowsYou = !(mine && followers))
            if (u == state.users.last()) LaunchedEffect(u.id, followers) { load(more = true) }
        }
    }
    PeopleDialogs(state)
}
