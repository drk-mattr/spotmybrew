package com.spotmybrew.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.items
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
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.DrinkHit
import com.spotmybrew.app.data.DrinkSuggestion
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.LocationState
import com.spotmybrew.app.data.Place
import com.spotmybrew.app.data.rememberCurrentLocation
import com.spotmybrew.app.data.toTarget
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.CafeRow
import com.spotmybrew.app.ui.components.BookmarkButton
import com.spotmybrew.app.data.FavoriteKey
import com.spotmybrew.app.data.FavoriteType
import com.spotmybrew.app.ui.components.KindTile
import com.spotmybrew.app.ui.components.NewBadge
import com.spotmybrew.app.ui.components.RatingNumber
import com.spotmybrew.app.ui.components.RoundIconButton
import com.spotmybrew.app.ui.components.SectionLabel
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay

private class SearchResult(val query: String, val drinks: List<DrinkHit>, val places: List<Place>, val error: String?)

/** Buscar lugar o bebida: "¿Dónde hay Honey Cinnamon Latte?" (GET /v1/drinks/search) y lugares por nombre. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SearchScreen(session: Session, nav: Nav) {
    var query by rememberSaveable { mutableStateOf("") }
    var kind by rememberSaveable { mutableStateOf<Kind?>(null) }
    // Distancias solo si ya hay permiso de ubicación (aquí no lo pedimos).
    val location = rememberCurrentLocation(prompt = false)
    val position = (location as? LocationState.Ready)?.position
    var result by remember { mutableStateOf<SearchResult?>(null) }
    var popular by remember { mutableStateOf<List<DrinkSuggestion>>(emptyList()) }
    val q = query.trim()

    LaunchedEffect(kind) {
        runCatching { session.client.api.drinkSuggest(null, kind?.api).items }.onSuccess { popular = it.take(8) }
    }
    LaunchedEffect(q, kind, position) {
        if (q.length < 2) {
            result = null
            return@LaunchedEffect
        }
        delay(350)
        val api = session.client.api
        result = coroutineScope {
            val drinks = async { runCatching { session.client.call { api.drinkSearch(q, kind?.api, position?.lat, position?.lng).items } } }
            val places = async { runCatching { session.client.call { api.search(q, position?.lat, position?.lng, kind?.api).items } } }
            val d = drinks.await()
            val p = places.await()
            SearchResult(
                query = q,
                drinks = d.getOrDefault(emptyList()),
                places = p.getOrDefault(emptyList()),
                error = if (d.isFailure && p.isFailure) d.exceptionOrNull()?.message else null,
            )
        }
    }

    val bottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 32.dp
    ScreenList(modifier = Modifier.fillMaxSize().imePadding(), top = 12.dp, bottom = bottom, spacing = 10.dp) {
        item {
            Column(Modifier.padding(bottom = 6.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    RoundIconButton(AppIcons.Back, "Regresar") { nav.back() }
                    Box(Modifier.weight(1f)) {
                        PillField(query, "Buscar lugar o bebida", leading = true, autoFocus = true) { query = it.take(80) }
                    }
                }
                KindChips(kind) { kind = it }
            }
        }

        val r = result
        when {
            q.length < 2 -> {
                if (popular.isNotEmpty()) {
                    item { SectionLabel("Lo más pedido", Modifier.padding(top = 8.dp)) }
                    item {
                        FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            popular.forEach { s -> SuggestionChip(s.name) { query = s.name } }
                        }
                    }
                } else {
                    item { MutedText("Escribe una bebida (“cold brew”, “hazy IPA”) o el nombre de un lugar.") }
                }
            }
            r == null || r.query != q -> item { MutedText("Buscando…") }
            r.error != null -> item { ErrorText(r.error) }
            r.drinks.isEmpty() && r.places.isEmpty() -> item { MutedText("Nada con “$q” todavía.") }
            else -> {
                if (r.drinks.isNotEmpty()) {
                    item { SectionLabel("Bebidas", Modifier.padding(top = 8.dp)) }
                    items(r.drinks, key = { "d${it.drink.id}" }) { hit -> DrinkHitRow(session, hit) { nav.cafe(hit.cafe.id) } }
                }
                if (r.places.isNotEmpty()) {
                    item { SectionLabel("Lugares", Modifier.padding(top = 12.dp)) }
                    items(r.places, key = { "p${it.key}" }) { p ->
                        val rated = p.checkinsCount > 0
                        CafeRow(
                            name = p.name,
                            subtitle = listOf(p.kind.label, Format.distance(p.distanceM), if (rated) Format.ratings(p.checkinsCount) else "Sé el primero")
                                .filter { it.isNotEmpty() }.joinToString(" · "),
                            rating = p.ratingAvg.takeIf { rated },
                            kind = p.kind,
                            trailing = if (rated) null else ({ NewBadge() }),
                        ) { p.id?.let(nav::cafe) ?: nav.rate(p.toTarget()) }
                    }
                }
            }
        }
    }
}

/** Resultado de bebida: la bebida, su calificación en ese lugar, el lugar, el tipo y la distancia. */
@Composable
private fun DrinkHitRow(session: Session, hit: DrinkHit, onClick: () -> Unit) {
    val cafe = hit.cafe
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(Brand.Card)
            .clickable(onClick = onClick)
            .semantics { role = Role.Button }
            .padding(start = 12.dp, end = 6.dp, top = 12.dp, bottom = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        KindTile(cafe.kind, 48.dp, 26.dp, radius = 14.dp)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(hit.drink.name, fontSize = 16.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(
                listOf("en ${cafe.name}", Format.distance(cafe.distanceM)).filter { it.isNotEmpty() }.joinToString(" · "),
                fontSize = 13.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
        Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(2.dp)) {
            if (hit.drink.ratingAvg != null) {
                RatingNumber(hit.drink.ratingAvg, 20)
                Text(Format.ratings(hit.drink.checkinsCount), fontSize = 11.sp, color = Brand.Muted)
            } else {
                Text("Sin calificar", fontSize = 12.sp, color = Brand.Muted)
            }
        }
        BookmarkButton(session, FavoriteKey(FavoriteType.Drink, hit.drink.id), hit.drink.favorited, what = "${hit.drink.name} en ${cafe.name}")
    }
}

@Composable
private fun SuggestionChip(text: String, onClick: () -> Unit) {
    Box(
        Modifier
            .height(40.dp)
            .clip(RoundedCornerShape(20.dp))
            .background(Brand.Card)
            .border(1.dp, Brand.Line, RoundedCornerShape(20.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(text, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
    }
}
