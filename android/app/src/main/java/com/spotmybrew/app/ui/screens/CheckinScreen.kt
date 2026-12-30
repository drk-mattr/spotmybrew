package com.spotmybrew.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.CheckinDetail
import com.spotmybrew.app.data.CheckinLoad
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.CheckinActions
import com.spotmybrew.app.ui.components.CheckinCard
import com.spotmybrew.app.ui.components.CheckinMenu
import com.spotmybrew.app.ui.components.CommentDialogs
import com.spotmybrew.app.ui.components.CommentInput
import com.spotmybrew.app.ui.components.LocalComments
import com.spotmybrew.app.ui.components.RepostBanner
import com.spotmybrew.app.ui.components.RoundIconButton
import com.spotmybrew.app.ui.components.SectionLabel
import com.spotmybrew.app.ui.components.commentItems
import com.spotmybrew.app.ui.components.rememberCommentThread
import kotlinx.coroutines.launch

/**
 * Una calificación sola (push o aviso de like, repost, amigo o comentario): la tarjeta del feed arriba y
 * los comentarios abajo con la caja para escribir. `scrollToComments`: baja directo a los comentarios.
 * Si ya no está (404) dice "Esta calificación ya no está disponible" y, si sabemos el lugar, ofrece abrirlo.
 */
@Composable
fun CheckinScreen(session: Session, nav: Nav, checkinId: Int, scrollToComments: Boolean, cafeId: Int?) {
    var state by remember(checkinId) { mutableStateOf<CheckinLoad>(CheckinLoad.Loading) }
    var attempt by remember { mutableIntStateOf(0) }
    // También al editarla: se vuelve a pedir sin quitar lo que se ve (y si falla la red, se queda).
    LaunchedEffect(checkinId, attempt, session.publishes) {
        val shown = state as? CheckinLoad.Ready
        if (shown == null) state = CheckinLoad.Loading
        val next = session.client.loadCheckin(checkinId)
        state = if (shown != null && next is CheckinLoad.Failed) shown else next
    }

    Box(Modifier.fillMaxSize().background(Brand.Bg)) {
        when (val s = state) {
            is CheckinLoad.Ready -> Loaded(session, nav, s.checkin, scrollToComments)
            else -> Column(
                Modifier
                    .fillMaxSize()
                    .padding(PaddingValues(start = 20.dp, end = 20.dp, top = WindowInsets.statusBars.asPaddingValues().calculateTopPadding() + 12.dp)),
                verticalArrangement = Arrangement.spacedBy(20.dp),
            ) {
                Header(nav)
                when (s) {
                    CheckinLoad.Loading -> Box(Modifier.fillMaxWidth().padding(top = 40.dp), contentAlignment = Alignment.Center) {
                        CircularProgressIndicator(color = Brand.Accent, strokeWidth = 3.dp, modifier = Modifier.size(32.dp))
                    }
                    CheckinLoad.Gone -> {
                        Text(stringResource(R.string.checkin_gone), fontSize = 17.sp, color = Brand.Muted)
                        cafeId?.let { id -> PrimaryButton(stringResource(R.string.checkin_view_place)) { nav.cafe(id) } }
                    }
                    is CheckinLoad.Failed -> {
                        ErrorText(s.message)
                        PrimaryButton(stringResource(R.string.common_retry)) { attempt++ }
                    }
                    is CheckinLoad.Ready -> Unit
                }
            }
        }
    }
}

@Composable
private fun Header(nav: Nav) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        RoundIconButton(AppIcons.Back, stringResource(R.string.common_back)) { nav.back() }
        ScreenTitle(stringResource(R.string.checkin_title), size = 30)
    }
}

@Composable
private fun Loaded(session: Session, nav: Nav, checkin: Checkin, scrollToComments: Boolean) {
    val scope = rememberCoroutineScope()
    val thread = rememberCommentThread(session, checkin.id, session.commentCount(checkin))
    val list = rememberLazyListState()
    val enabled = checkin.commentsEnabled
    // Solo la primera vez (no al volver de otra pantalla).
    var scrolled by rememberSaveable(checkin.id) { mutableStateOf(false) }
    LaunchedEffect(thread.loaded) {
        if (scrollToComments && thread.loaded && !scrolled) {
            scrolled = true
            list.animateScrollToItem(CheckinDetail.COMMENTS_INDEX)
        }
    }
    val status = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()

    Column(Modifier.fillMaxSize()) {
        // El botón de comentar de la tarjeta baja a los comentarios (aquí no abre la hoja).
        CompositionLocalProvider(LocalComments provides { scope.launch { list.animateScrollToItem(CheckinDetail.COMMENTS_INDEX) } }) {
            LazyColumn(
                Modifier.weight(1f).fillMaxWidth(),
                state = list,
                contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = status + 12.dp, bottom = 20.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                item(key = "header") { Header(nav) }
                item(key = "card") {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        checkin.repostedBy?.let { RepostBanner(it, nav::user) }
                        CheckinCard(checkin, onUser = nav::user, onCafe = nav::cafe, likes = { CheckinActions(session, checkin, nav::likes) }) {
                            CheckinMenu(session, checkin) { nav.back() }
                        }
                    }
                }
                item(key = "comments") { SectionLabel(stringResource(R.string.comments_title), Modifier.padding(top = 8.dp)) }
                commentItems(session, thread, enabled, nav::user)
            }
        }
        Column(
            Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .imePadding()
                .padding(start = 20.dp, end = 20.dp, top = 8.dp, bottom = 12.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            ErrorText(thread.error)
            CommentInput(session, thread, enabled) { list.animateScrollToItem(list.layoutInfo.totalItemsCount - 1) }
        }
    }
    CommentDialogs(session, thread)
}
