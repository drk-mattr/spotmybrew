package com.spotmybrew.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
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
import com.spotmybrew.app.ui.components.NewBadge
import com.spotmybrew.app.ui.components.PillToggle
import com.spotmybrew.app.ui.components.RankRow

private fun Cafe.subtitle() = listOf(Format.ratings(checkinsCount), Format.distance(distanceM)).filter { it.isNotEmpty() }.joinToString(" · ")

/** 7 · Explorar: "Lo mejor de TJ" */
@Composable
fun ExploreScreen(session: Session, nav: Nav) {
    var showTop by rememberSaveable { mutableStateOf(true) }
    // Para las distancias del ranking usamos la ubicación solo si ya hay permiso.
    val location = rememberCurrentLocation(prompt = false)
    val position = (location as? LocationState.Ready)?.position
    var top by remember { mutableStateOf<List<Cafe>?>(null) }
    var error by remember { mutableStateOf<String?>(null) }

    // Carga de inmediato; cuando llega la ubicación, recarga con distancias.
    LaunchedEffect(position) {
        runCatching { session.client.call { session.client.api.top(position?.lat, position?.lng).items } }
            .onSuccess { top = it; error = null }.onFailure { error = it.message }
    }

    ScreenList(spacing = 10.dp) {
        item {
            Column(Modifier.padding(bottom = 6.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                ScreenTitle("Lo mejor de TJ")
                PillToggle(listOf("Top Tijuana", "Cerca de ti"), if (showTop) 0 else 1) { showTop = it == 0 }
            }
        }
        if (showTop) {
            error?.let { item { ErrorText(it) } }
            if (top?.isEmpty() == true) item { MutedText("Todavía no hay cafeterías calificadas.") }
            itemsIndexed(top.orEmpty(), key = { _, c -> c.id }) { i, cafe ->
                val rank = cafe.rank ?: (i + 1)
                if (i == 0) TopCafeCard(cafe, rank) { nav.cafe(cafe.id) }
                else RankRow(rank, cafe.name, cafe.subtitle(), cafe.ratingAvg) { nav.cafe(cafe.id) }
            }
            if (top?.isNotEmpty() == true) item {
                Text(
                    "El ranking pesa cuántas calificaciones tiene cada lugar: una sola de 5 no le gana a muchas de 4.6.",
                    color = Brand.Muted, fontSize = 12.sp, lineHeight = 1.5.em,
                    modifier = Modifier.padding(start = 4.dp, end = 4.dp, top = 4.dp),
                )
            }
        } else {
            item { NearbyList(session, nav) }
        }
    }
}

/** El #1: tarjeta de 200 dp con foto, número naranja gigante y franja oscura abajo. */
@Composable
private fun TopCafeCard(cafe: Cafe, rank: Int, onClick: () -> Unit) {
    Box(
        Modifier
            .fillMaxWidth()
            .height(200.dp)
            .clip(RoundedCornerShape(28.dp))
            .background(Brand.Tint)
            .clickable(onClick = onClick),
    ) {
        cafe.photoUrl?.let {
            AsyncImage(model = it, contentDescription = cafe.name, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
        }
        Text(
            "$rank",
            style = Brand.display(96, tracking = -0.06, lineHeight = 1.0, color = Brand.Accent),
            modifier = Modifier.padding(start = 18.dp, top = 6.dp),
        )
        Row(
            Modifier
                .align(Alignment.BottomCenter)
                .fillMaxWidth()
                .background(Brand.Bg)
                .padding(horizontal = 18.dp, vertical = 16.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(cafe.name, style = Brand.display(22, tracking = 0.0, lineHeight = 1.1), maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(cafe.subtitle(), fontSize = 13.sp, color = Brand.Muted)
            }
            Text(Format.rating(cafe.ratingAvg), style = Brand.display(28, tracking = 0.0, lineHeight = 1.0, color = Brand.Star))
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

    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        ErrorText(error)
        if (places == null && error == null) MutedText("Buscando cafeterías cerca…")
        places.orEmpty().forEach { p ->
            val rated = p.checkinsCount > 0
            CafeRow(
                name = p.name,
                subtitle = listOf(Format.distance(p.distanceM), if (rated) Format.ratings(p.checkinsCount) else "Sé el primero")
                    .filter { it.isNotEmpty() }.joinToString(" · "),
                rating = p.ratingAvg.takeIf { rated },
                ratingSize = 20,
                trailing = if (rated) null else ({ NewBadge() }),
            ) { p.id?.let(nav::cafe) ?: nav.rate(p.toTarget()) }
        }
    }
}
