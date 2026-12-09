package com.spotmybrew.app.ui.screens

import com.spotmybrew.app.data.text
import com.spotmybrew.app.R
import androidx.compose.ui.res.stringResource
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
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Icon
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.Area
import com.spotmybrew.app.ui.color
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.KindBadge
import com.spotmybrew.app.ui.components.RoundIconButton
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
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

@Composable
private fun Cafe.subtitle() = listOf(Format.ratings(checkinsCount), Format.distance(distanceM)).filter { it.isNotEmpty() }.joinToString(" · ")

/** Filtro de tipo: null = Todo. */
private val KIND_FILTERS: List<Kind?> = listOf(null, Kind.Coffee, Kind.Beer)

/** Junta los rankings de café y cerveza por score (el ranking del API siempre es por tipo). */
internal fun mergeTops(coffee: List<Cafe>, beer: List<Cafe>): List<Cafe> =
    (coffee + beer).sortedWith(compareByDescending<Cafe> { it.score ?: it.ratingAvg ?: 0.0 }.thenByDescending { it.checkinsCount })

/** 7 · Explorar: "Lo mejor de {zona}" alrededor de ti (Tijuana si no hay ubicación). */
@Composable
fun ExploreScreen(session: Session, nav: Nav) {
    var showTop by rememberSaveable { mutableStateOf(true) }
    var kindIndex by rememberSaveable { mutableIntStateOf(0) }
    val kind = KIND_FILTERS[kindIndex]
    // El ranking es de la zona donde estás: pedimos la ubicación; sin ella, Tijuana.
    val location = rememberCurrentLocation()
    val position = (location as? LocationState.Ready)?.position
    var top by remember { mutableStateOf<List<Cafe>?>(null) }
    var areaName by remember { mutableStateOf<String?>(null) }
    var error by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(position, kind, location == LocationState.Loading) {
        if (location == LocationState.Loading) return@LaunchedEffect
        val lat = position?.lat
        val lng = position?.lng
        val radius = position?.let { Area.TOP_RADIUS_KM }
        runCatching {
            session.client.call {
                val api = session.client.api
                if (kind != null) {
                    api.top(kind.api, lat, lng, radius).let { it.items to it.areaName }
                } else coroutineScope {
                    val coffee = async { api.top(Kind.Coffee.api, lat, lng, radius) }
                    val beer = async { api.top(Kind.Beer.api, lat, lng, radius) }
                    val c = coffee.await()
                    val b = beer.await()
                    mergeTops(c.items, b.items) to Area.commonArea(c.areaName, b.areaName)
                }
            }
        }.onSuccess { (items, area) -> top = items; areaName = area; error = null }.onFailure { error = it.message }
    }

    // Contrato v10: tocar otra vez "Explorar" en su raíz sube hasta arriba.
    val listState = androidx.compose.foundation.lazy.rememberLazyListState()
    ScrollTopOnReselect(session, "explorar", listState)
    ScreenList(spacing = 10.dp, state = listState) {
        item {
            Column(Modifier.padding(bottom = 6.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) { ScreenTitle(Area.bestTitle(areaName).text(), size = 36) }
                    RoundIconButton(AppIcons.People, stringResource(R.string.explore_search_people)) { nav.people() }
                    Spacer(Modifier.width(10.dp))
                    RoundIconButton(AppIcons.Search, stringResource(R.string.search_placeholder)) { nav.search() }
                }
                if (location == LocationState.Denied) MutedText(Area.ASK_LOCATION.text())
                PillToggle(listOf(stringResource(R.string.explore_ranking), stringResource(R.string.explore_near_you)), if (showTop) 0 else 1) { showTop = it == 0 }
                KindChips(kind) { kindIndex = KIND_FILTERS.indexOf(it) }
            }
        }
        if (showTop) {
            error?.let { item { ErrorText(it) } }
            if (top?.isEmpty() == true) item { MutedText(stringResource(R.string.explore_no_rated)) }
            // En "Todo" el número es la posición en la lista mezclada y cada fila dice su tipo.
            val mixed = kind == null
            itemsIndexed(top.orEmpty(), key = { _, c -> c.id }) { i, cafe ->
                val rank = if (mixed) i + 1 else cafe.rank ?: (i + 1)
                if (i == 0) TopCafeCard(cafe, rank, showKind = mixed) { nav.cafe(cafe.id) }
                else RankRow(rank, cafe.name, cafe.subtitle(), cafe.ratingAvg, kind = cafe.kind.takeIf { mixed }) { nav.cafe(cafe.id) }
            }
            if (top?.isNotEmpty() == true) item {
                Text(
                    stringResource(R.string.explore_ranking_note),
                    color = Brand.Muted, fontSize = 12.sp, lineHeight = 1.5.em,
                    modifier = Modifier.padding(start = 4.dp, end = 4.dp, top = 4.dp),
                )
            }
        } else {
            item(key = "nearby-$kindIndex") { NearbyList(session, nav, kind) }
        }
    }
}

/** Chips "Todo · Café · Cerveza": el activo se pinta con el color de su tipo. */
@Composable
fun KindChips(selected: Kind?, onSelect: (Kind?) -> Unit) {
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        KIND_FILTERS.forEach { k ->
            val on = k == selected
            val color = k?.color ?: Brand.Ink
            Row(
                Modifier
                    .height(38.dp)
                    .clip(RoundedCornerShape(19.dp))
                    .background(if (on) color else Brand.Card)
                    .border(1.dp, if (on) color else Brand.Line, RoundedCornerShape(19.dp))
                    .clickable { onSelect(k) }
                    .semantics { role = Role.Tab; this.selected = on }
                    .padding(horizontal = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                if (k != null) Icon(AppIcons.kind(k), null, tint = if (on) Brand.OnAccent else k.color, modifier = Modifier.size(16.dp))
                Text(k?.label ?: stringResource(R.string.explore_all), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = if (on) Brand.OnAccent else Brand.Ink)
            }
        }
    }
}

/** El #1: tarjeta de 200 dp con foto, número naranja gigante y franja oscura abajo. */
@Composable
private fun TopCafeCard(cafe: Cafe, rank: Int, showKind: Boolean, onClick: () -> Unit) {
    Box(
        Modifier
            .fillMaxWidth()
            .height(200.dp)
            .clip(RoundedCornerShape(28.dp))
            .background(Brand.Tint)
            .clickable(onClick = onClick),
    ) {
        if (cafe.photoUrl != null) {
            AsyncImage(model = cafe.photoUrl, contentDescription = cafe.name, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
        } else {
            Icon(
                AppIcons.kind(cafe.kind), null, tint = cafe.kind.color.copy(alpha = 0.55f),
                modifier = Modifier.align(Alignment.TopEnd).padding(top = 22.dp, end = 26.dp).size(76.dp),
            )
        }
        if (showKind) KindBadge(cafe.kind, Modifier.align(Alignment.TopEnd).padding(14.dp))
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
private fun NearbyList(session: Session, nav: Nav, kind: Kind?) {
    val location = rememberCurrentLocation()
    var places by remember { mutableStateOf<List<Place>?>(null) }
    var error by remember { mutableStateOf<String?>(null) }

    val locationNeeded = stringResource(R.string.place_location_needed)
    LaunchedEffect(location) {
        when (location) {
            is LocationState.Ready -> runCatching { session.client.call { session.client.api.nearby(location.position.lat, location.position.lng, kind?.api).items } }
                .onSuccess { places = it }.onFailure { error = it.message }
            LocationState.Denied -> error = locationNeeded
            LocationState.Loading -> Unit
        }
    }

    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        ErrorText(error)
        if (places == null && error == null) MutedText(stringResource(R.string.place_searching_nearby))
        if (places?.isEmpty() == true) MutedText(stringResource(R.string.explore_none_nearby))
        places.orEmpty().forEach { p ->
            val rated = p.checkinsCount > 0
            CafeRow(
                name = p.name,
                subtitle = listOf(Format.distance(p.distanceM), if (rated) Format.ratings(p.checkinsCount) else stringResource(R.string.place_be_first))
                    .filter { it.isNotEmpty() }.joinToString(" · "),
                rating = p.ratingAvg.takeIf { rated },
                kind = p.kind,
                ratingSize = 20,
                trailing = if (rated) null else ({ NewBadge() }),
            ) { p.id?.let(nav::cafe) ?: nav.rate(p.toTarget()) }
        }
    }
}
