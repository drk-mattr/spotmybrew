package com.spotmybrew.app.ui.screens

import com.spotmybrew.app.R
import androidx.compose.ui.res.stringResource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.items
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.spotmybrew.app.Session
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.RoundIconButton

/** "Les gustó": quién le dio like a una calificación. */
@Composable
fun LikesScreen(session: Session, nav: Nav, checkinId: Int) {
    val state = rememberPeopleState(session)
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }

    suspend fun load(more: Boolean) {
        if (more && nextBefore == null) return
        runCatching { session.client.call { session.client.api.likes(checkinId, if (more) nextBefore else null) } }
            .onSuccess { state.take(it.items, more); nextBefore = it.nextBefore; state.error = null }
            .onFailure { state.error = it.message }
        loaded = true
    }
    LaunchedEffect(checkinId) { load(more = false) }

    ScreenList(modifier = Modifier.fillMaxWidth(), top = 12.dp, spacing = 4.dp) {
        item {
            Row(Modifier.padding(bottom = 10.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                RoundIconButton(AppIcons.Back, stringResource(R.string.common_back)) { nav.back() }
                ScreenTitle(stringResource(R.string.likes_title), size = 30)
            }
        }
        state.error?.let { item { ErrorText(it) } }
        if (loaded && state.users.isEmpty() && state.error == null) item { MutedText(stringResource(R.string.likes_empty)) }
        items(state.users, key = { it.id }) { u ->
            PeopleRow(state, session, nav, u, canRemoveFollower = false)
            if (u == state.users.last()) LaunchedEffect(u.id) { load(more = true) }
        }
    }
    PeopleDialogs(state)
}
