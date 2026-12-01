package com.spotmybrew.app.ui.screens

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.LocationState
import com.spotmybrew.app.data.Place
import com.spotmybrew.app.data.rememberCurrentLocation
import com.spotmybrew.app.data.toTarget
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.components.CafeRow

/** 7 · Explorar */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ExploreScreen(session: Session, nav: Nav) {
    var showTop by rememberSaveable { mutableStateOf(true) }
    var top by remember { mutableStateOf<List<Cafe>?>(null) }
    var error by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(Unit) {
        runCatching { session.client.call { session.client.api.top().items } }
            .onSuccess { top = it }.onFailure { error = it.message }
    }

    ScreenList {
        item { ScreenTitle("Explorar") }
        item {
            SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                listOf(true to "Top Tijuana", false to "Cerca de ti").forEachIndexed { i, (value, label) ->
                    SegmentedButton(selected = showTop == value, onClick = { showTop = value }, shape = SegmentedButtonDefaults.itemShape(i, 2)) { Text(label) }
                }
            }
        }
        item { ErrorText(error) }
        if (showTop) {
            if (top?.isEmpty() == true) item { MutedText("Todavía no hay cafeterías calificadas.") }
            itemsIndexed(top.orEmpty(), key = { _, c -> c.id }) { i, cafe ->
                CafeRow(cafe.name, "${cafe.checkinsCount} calificaciones", cafe.ratingAvg, rank = i + 1) { nav.cafe(cafe.id) }
            }
            if (top?.isNotEmpty() == true) item {
                Text(
                    "El ranking pondera el número de calificaciones: una cafetería con una sola de 5 no le gana a una con muchas de 4.6.",
                    color = Brand.Muted, fontSize = 12.sp,
                )
            }
        } else {
            item { NearbyList(session, nav) }
        }
    }
}

@Composable
private fun NearbyList(session: Session, nav: Nav) {
    val location = rememberCurrentLocation()
    var places by remember { mutableStateOf<List<Place>?>(null) }
    var error by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(location) {
        when (location) {
            is LocationState.Ready -> runCatching { session.client.call { session.client.api.nearby(location.position.lat, location.position.lng).items } }
                .onSuccess { places = it }.onFailure { error = it.message }
            LocationState.Denied -> error = "Activa la ubicación para ver cafeterías cerca."
            LocationState.Loading -> Unit
        }
    }

    androidx.compose.foundation.layout.Column(verticalArrangement = androidx.compose.foundation.layout.Arrangement.spacedBy(androidx.compose.ui.unit.Dp(8f))) {
        ErrorText(error)
        if (places == null && error == null) MutedText("Buscando cafeterías cerca…")
        places.orEmpty().forEach { p ->
            val subtitle = listOf(
                Format.distance(p.distanceM),
                if (p.checkinsCount > 0) "${p.checkinsCount} calificaciones" else "Sé el primero en calificarla",
            ).filter { it.isNotEmpty() }.joinToString(" · ")
            CafeRow(p.name, subtitle, p.ratingAvg) { p.id?.let(nav::cafe) ?: nav.rate(p.toTarget()) }
        }
    }
}
