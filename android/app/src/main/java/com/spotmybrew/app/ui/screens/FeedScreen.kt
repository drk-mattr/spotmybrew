package com.spotmybrew.app.ui.screens

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.CheckinCard

/** 2 · Inicio (feed Amigos / Tijuana). */
@OptIn(ExperimentalMaterial3Api::class)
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

    ScreenList {
        item { ScreenTitle("Inicio") }
        item {
            SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                listOf(true to "Amigos", false to "Tijuana").forEachIndexed { i, (value, label) ->
                    SegmentedButton(
                        selected = friends == value,
                        onClick = { friends = value },
                        shape = SegmentedButtonDefaults.itemShape(i, 2),
                    ) { Text(label) }
                }
            }
        }
        item { ErrorText(error) }
        if (loaded && checkins.isEmpty() && error == null) {
            item { MutedText(if (friends == true) "Aún no hay check-ins de la gente que sigues." else "Nadie ha calificado todavía. ¡Sé el primero!") }
            item { PrimaryButton("Calificar una cafetería") { nav.tab("calificar") } }
        }
        items(checkins, key = { it.id }) { checkin ->
            CheckinCard(checkin, onUser = nav::user, onCafe = nav::cafe)
            if (checkin == checkins.last()) LaunchedEffect(checkin.id) { load(more = true) }
        }
    }
}
