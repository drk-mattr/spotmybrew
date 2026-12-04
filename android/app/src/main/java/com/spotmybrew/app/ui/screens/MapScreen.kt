package com.spotmybrew.app.ui.screens

import com.spotmybrew.app.data.text
import com.spotmybrew.app.R
import androidx.compose.ui.res.stringResource
import android.graphics.PointF
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.layout.ContentScale
import coil.compose.AsyncImage
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.Area
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.LatLng
import com.spotmybrew.app.data.LocationState
import com.spotmybrew.app.data.MapArea
import com.spotmybrew.app.data.rememberCurrentLocation
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.color
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.CafeRow
import com.spotmybrew.app.ui.components.BookmarkButton
import com.spotmybrew.app.data.FavoriteKey
import com.spotmybrew.app.data.FavoriteRules
import com.spotmybrew.app.data.FavoriteType
import com.spotmybrew.app.ui.components.KindTile
import com.spotmybrew.app.ui.components.NewBadge
import com.spotmybrew.app.ui.components.RatingNumber
import org.maplibre.android.MapLibre
import org.maplibre.android.camera.CameraPosition
import org.maplibre.android.camera.CameraUpdateFactory
import org.maplibre.android.maps.MapLibreMap
import org.maplibre.android.maps.MapLibreMapOptions
import org.maplibre.android.maps.MapView
import org.maplibre.android.maps.Style
import org.maplibre.android.style.expressions.Expression
import org.maplibre.android.style.layers.CircleLayer
import org.maplibre.android.style.layers.FillLayer
import org.maplibre.android.style.layers.LineLayer
import org.maplibre.android.style.layers.PropertyFactory
import org.maplibre.android.style.layers.SymbolLayer
import org.maplibre.android.style.sources.GeoJsonSource
import org.maplibre.geojson.Feature
import org.maplibre.geojson.FeatureCollection
import org.maplibre.geojson.Point
import org.maplibre.geojson.Polygon
import org.maplibre.android.geometry.LatLng as MapLatLng

/** Estilo oscuro de CARTO (sin API key). La atribución se pinta abajo a la derecha. */
private const val MAP_STYLE = "https://basemaps.cartocdn.com/gl/dark-matter-gl-style/style.json"
private const val PINS = "smb-pins"
private const val RADIUS = "smb-radius"
private const val ME = "smb-me"

/** Pin de lugar sin calificaciones. */
private val Unrated = Brand.Faint

/** Mapa: lugares alrededor de ti dentro de un radio, con lista por distancia (sin ubicación, centro de Tijuana). */
@Composable
fun MapScreen(session: Session, nav: Nav) {
    val location = rememberCurrentLocation()
    val me = (location as? LocationState.Ready)?.position
    var radius by rememberSaveable { mutableIntStateOf(MapArea.DEFAULT_RADIUS_M) }
    var kindIndex by rememberSaveable { mutableIntStateOf(0) }
    val kind = listOf(null, Kind.Coffee, Kind.Beer)[kindIndex]
    // Centro de la búsqueda (null hasta saber si hay ubicación) y centro de la cámara.
    var center by remember { mutableStateOf<LatLng?>(null) }
    var camera by remember { mutableStateOf<LatLng?>(null) }
    var items by remember { mutableStateOf<List<Cafe>?>(null) }
    var error by remember { mutableStateOf<String?>(null) }
    var selectedId by remember { mutableStateOf<Int?>(null) }
    var expanded by rememberSaveable { mutableStateOf(false) }
    var map by remember { mutableStateOf<MapLibreMap?>(null) }
    var style by remember { mutableStateOf<Style?>(null) }
    val config = LocalConfiguration.current
    val density = LocalDensity.current
    val status = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val navBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    // La cámara centra el círculo en el hueco entre los chips de arriba y la hoja de abajo.
    val padTop = status + 130.dp
    val padBottom = navBottom + 180.dp
    val visibleDp = minOf(config.screenWidthDp.toFloat(), config.screenHeightDp - (padTop + padBottom).value)

    LaunchedEffect(location) {
        if (center == null && location != LocationState.Loading) center = me ?: MapArea.TIJUANA
    }
    LaunchedEffect(center, radius, kind) {
        val c = center ?: return@LaunchedEffect
        runCatching { session.client.call { session.client.api.map(c.lat, c.lng, MapArea.clampRadius(radius), kind?.api).items } }
            .onSuccess { items = it; error = null }
            .onFailure { error = it.message }
    }
    var onlyFavorites by rememberSaveable { mutableStateOf(false) }
    val inRadius = remember(items, center, radius, kind) {
        val c = center ?: return@remember emptyList()
        MapArea.visible(items.orEmpty(), c, radius, kind)
    }
    val shown = if (onlyFavorites) FavoriteRules.onlySaved(inRadius, session.favorites) else inRadius
    val selected = shown.firstOrNull { it.id == selectedId }

    // Encuadra el círculo al cambiar centro o radio.
    LaunchedEffect(map, center, radius) {
        val m = map ?: return@LaunchedEffect
        val c = center ?: return@LaunchedEffect
        m.animateCamera(
            CameraUpdateFactory.newCameraPosition(
                CameraPosition.Builder()
                    .target(MapLatLng(c.lat, c.lng))
                    .zoom(MapArea.zoomFor(radius, c.lat, visibleDp))
                    .padding(0.0, with(density) { padTop.toPx() }.toDouble(), 0.0, with(density) { padBottom.toPx() }.toDouble())
                    .build(),
            ),
            450,
        )
    }
    // Capas: círculo del radio, tu ubicación y los pines.
    LaunchedEffect(style, center, radius, shown, selectedId, me) {
        val s = style ?: return@LaunchedEffect
        val c = center ?: return@LaunchedEffect
        val ring = MapArea.circle(c, radius).map { Point.fromLngLat(it.lng, it.lat) }
        (s.getSource(RADIUS) as? GeoJsonSource)?.setGeoJson(Feature.fromGeometry(Polygon.fromLngLats(listOf(ring))))
        (s.getSource(ME) as? GeoJsonSource)?.setGeoJson(
            FeatureCollection.fromFeatures(listOfNotNull(me?.let { Feature.fromGeometry(Point.fromLngLat(it.lng, it.lat)) })),
        )
        (s.getSource(PINS) as? GeoJsonSource)?.setGeoJson(
            FeatureCollection.fromFeatures(
                shown.map { cafe ->
                    Feature.fromGeometry(Point.fromLngLat(cafe.lng, cafe.lat)).apply {
                        addNumberProperty("id", cafe.id)
                        addStringProperty("tone", if (cafe.ratingAvg == null) "unrated" else cafe.kind.api)
                        addStringProperty("label", cafe.ratingAvg?.let { Format.rating(it) } ?: "")
                        addBooleanProperty("selected", cafe.id == selectedId)
                    }
                },
            ),
        )
    }

    val moved = center != null && camera != null && MapArea.movedEnough(center!!, camera!!, radius)
    Box(Modifier.fillMaxSize().background(Brand.Map)) {
        MapLibreView(
            onReady = { m, s -> map = m; style = s },
            onCameraIdle = { camera = it },
            onPinTap = { id -> selectedId = id; if (id != null) expanded = false },
        )

        // Arriba: tipo, radio y "Buscar en esta zona".
        Column(
            Modifier.fillMaxWidth().padding(top = status + 12.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Row(
                Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                KindChips(kind) { kindIndex = listOf(null, Kind.Coffee, Kind.Beer).indexOf(it) }
                FavoritesChip(onlyFavorites) { onlyFavorites = !onlyFavorites; selectedId = null }
            }
            Row(
                Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                MapArea.RADII_M.forEach { r ->
                    RadiusChip(MapArea.label(r), on = r == radius) { radius = r; selectedId = null }
                }
            }
            if (location == LocationState.Denied) {
                Text(
                    Area.ASK_LOCATION.text(),
                    fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Ink,
                    modifier = Modifier
                        .padding(horizontal = 16.dp)
                        .clip(RoundedCornerShape(14.dp))
                        .background(Brand.Card.copy(alpha = 0.92f))
                        .border(1.dp, Brand.Line, RoundedCornerShape(14.dp))
                        .padding(horizontal = 14.dp, vertical = 8.dp),
                )
            }
            AnimatedVisibility(moved, enter = fadeIn(), exit = fadeOut()) {
                Row(
                    Modifier
                        .height(44.dp)
                        .clip(RoundedCornerShape(22.dp))
                        .background(Brand.Ink)
                        .clickable { center = camera; selectedId = null }
                        .semantics { role = Role.Button }
                        .padding(horizontal = 18.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Icon(AppIcons.Search, null, tint = Brand.OnAccent, modifier = Modifier.size(18.dp))
                    Text(stringResource(R.string.map_search_this_area), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Brand.OnAccent)
                }
            }
        }

        // Abajo: tarjeta del lugar tocado o la hoja con la lista.
        Column(
            Modifier.align(Alignment.BottomCenter).fillMaxWidth().padding(start = 12.dp, end = 12.dp, bottom = navBottom + 108.dp),
            horizontalAlignment = Alignment.End,
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(
                    "© CARTO © OpenStreetMap",
                    fontSize = 10.sp, color = Brand.Muted,
                    modifier = Modifier.clip(RoundedCornerShape(6.dp)).background(Brand.Bg.copy(alpha = 0.75f)).padding(horizontal = 6.dp, vertical = 2.dp),
                )
                if (me != null) {
                    val centerLabel = stringResource(R.string.map_center_on_me)
                    Box(
                        Modifier
                            .size(44.dp)
                            .clip(CircleShape)
                            .background(Brand.Card)
                            .border(1.dp, Brand.Line, CircleShape)
                            .clickable { center = me; selectedId = null }
                            .semantics { contentDescription = centerLabel; role = Role.Button },
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(AppIcons.Locate, null, tint = Brand.Accent, modifier = Modifier.size(20.dp))
                    }
                }
            }
            if (selected != null) {
                SelectedPlaceCard(session, selected, onClose = { selectedId = null }) { nav.cafe(selected.id) }
            } else {
                PlacesSheet(
                    title = when {
                        error != null -> error!!
                        items == null -> stringResource(R.string.map_searching)
                        onlyFavorites -> MapArea.favoritesLabel(shown.size, radius).text()
                        else -> MapArea.countLabel(shown.size, radius).text()
                    },
                    places = shown,
                    expanded = expanded,
                    onToggle = { expanded = !expanded },
                ) { cafe -> nav.cafe(cafe.id) }
            }
        }
    }
}

/** MapView de MapLibre con su ciclo de vida, el estilo de CARTO y las capas propias. */
@Composable
private fun MapLibreView(onReady: (MapLibreMap, Style) -> Unit, onCameraIdle: (LatLng) -> Unit, onPinTap: (Int?) -> Unit) {
    val context = LocalContext.current
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val ready by rememberUpdatedState(onReady)
    val idle by rememberUpdatedState(onCameraIdle)
    val tap by rememberUpdatedState(onPinTap)
    val mapView = remember {
        MapLibre.getInstance(context)
        val options = MapLibreMapOptions.createFromAttributes(context)
            .foregroundLoadColor(Brand.Map.toArgb())
            .attributionEnabled(false)
            .logoEnabled(false)
            .compassEnabled(false)
            .rotateGesturesEnabled(false)
            .tiltGesturesEnabled(false)
            .camera(CameraPosition.Builder().target(MapLatLng(MapArea.TIJUANA.lat, MapArea.TIJUANA.lng)).zoom(12.0).build())
        MapView(context, options).apply {
            onCreate(null)
            getMapAsync { m ->
                m.setStyle(Style.Builder().fromUri(MAP_STYLE)) { s ->
                    addLayers(s)
                    m.addOnCameraIdleListener { m.cameraPosition.target?.let { idle(LatLng(it.latitude, it.longitude)) } }
                    m.addOnMapClickListener { point ->
                        val screen: PointF = m.projection.toScreenLocation(point)
                        val hit = m.queryRenderedFeatures(screen, "$PINS-dot", "$PINS-label").firstOrNull()
                        tap(hit?.getNumberProperty("id")?.toInt())
                        true
                    }
                    ready(m, s)
                }
            }
        }
    }
    DisposableEffect(lifecycle) {
        val observer = LifecycleEventObserver { _, event ->
            when (event) {
                Lifecycle.Event.ON_START -> mapView.onStart()
                Lifecycle.Event.ON_RESUME -> mapView.onResume()
                Lifecycle.Event.ON_PAUSE -> mapView.onPause()
                Lifecycle.Event.ON_STOP -> mapView.onStop()
                else -> Unit
            }
        }
        lifecycle.addObserver(observer)
        onDispose {
            lifecycle.removeObserver(observer)
            mapView.onPause()
            mapView.onStop()
            mapView.onDestroy()
        }
    }
    val mapLabel = stringResource(R.string.map_places)
    AndroidView({ mapView }, Modifier.fillMaxSize().semantics { contentDescription = mapLabel })
}

private fun addLayers(s: Style) {
    val accent = Brand.Accent.toArgb()
    s.addSource(GeoJsonSource(RADIUS))
    s.addSource(GeoJsonSource(ME))
    s.addSource(GeoJsonSource(PINS))
    s.addLayer(FillLayer("$RADIUS-fill", RADIUS).withProperties(PropertyFactory.fillColor(accent), PropertyFactory.fillOpacity(0.07f)))
    s.addLayer(
        LineLayer("$RADIUS-line", RADIUS).withProperties(
            PropertyFactory.lineColor(accent), PropertyFactory.lineOpacity(0.7f), PropertyFactory.lineWidth(1.5f),
            PropertyFactory.lineDasharray(arrayOf(3f, 2f)),
        ),
    )
    val selected = Expression.get("selected")
    s.addLayer(
        CircleLayer("$PINS-dot", PINS).withProperties(
            PropertyFactory.circleRadius(Expression.switchCase(selected, Expression.literal(12f), Expression.literal(8f))),
            PropertyFactory.circleColor(
                Expression.match(
                    Expression.get("tone"), Expression.color(Unrated.toArgb()),
                    Expression.stop("coffee", Expression.color(Kind.Coffee.color.toArgb())),
                    Expression.stop("beer", Expression.color(Kind.Beer.color.toArgb())),
                ),
            ),
            PropertyFactory.circleStrokeColor(Expression.switchCase(selected, Expression.color(Brand.Ink.toArgb()), Expression.color(Brand.Bg.toArgb()))),
            PropertyFactory.circleStrokeWidth(2.5f),
        ),
    )
    s.addLayer(
        SymbolLayer("$PINS-label", PINS).withProperties(
            PropertyFactory.textField(Expression.get("label")),
            PropertyFactory.textFont(arrayOf("Montserrat SemiBold", "Open Sans Bold")),
            PropertyFactory.textSize(12f),
            PropertyFactory.textColor(Brand.Star.toArgb()),
            PropertyFactory.textHaloColor(Brand.Bg.toArgb()),
            PropertyFactory.textHaloWidth(1.6f),
            PropertyFactory.textAnchor("left"),
            PropertyFactory.textOffset(arrayOf(0.95f, 0f)),
            PropertyFactory.textAllowOverlap(false),
        ),
    )
    // Tú, encima de los pines.
    s.addLayer(
        CircleLayer("$ME-halo", ME).withProperties(
            PropertyFactory.circleRadius(16f), PropertyFactory.circleColor(accent), PropertyFactory.circleOpacity(0.18f),
        ),
    )
    s.addLayer(
        CircleLayer("$ME-dot", ME).withProperties(
            PropertyFactory.circleRadius(7f), PropertyFactory.circleColor(Brand.Ink.toArgb()),
            PropertyFactory.circleStrokeColor(accent), PropertyFactory.circleStrokeWidth(3f),
        ),
    )
}

/** Chip "Mis favoritos": deja solo los lugares guardados. */
@Composable
private fun FavoritesChip(on: Boolean, onClick: () -> Unit) {
    Row(
        Modifier
            .height(38.dp)
            .clip(RoundedCornerShape(19.dp))
            .background(if (on) Brand.Star else Brand.Card)
            .border(1.dp, if (on) Brand.Star else Brand.Line, RoundedCornerShape(19.dp))
            .clickable(onClick = onClick)
            .semantics { role = Role.Switch; selected = on }
            .padding(horizontal = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(if (on) AppIcons.BookmarkFilled else AppIcons.Bookmark, null, tint = if (on) Brand.OnAccent else Brand.Star, modifier = Modifier.size(16.dp))
        Text(stringResource(R.string.map_my_favorites), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = if (on) Brand.OnAccent else Brand.Ink, maxLines = 1)
    }
}

@Composable
private fun RadiusChip(label: String, on: Boolean, onClick: () -> Unit) {
    val description = stringResource(R.string.map_radius_of, label)
    Box(
        Modifier
            .height(36.dp)
            .clip(RoundedCornerShape(18.dp))
            .background(if (on) Brand.Accent else Brand.Card)
            .border(1.dp, if (on) Brand.Accent else Brand.Line, RoundedCornerShape(18.dp))
            .clickable(onClick = onClick)
            .semantics { role = Role.Tab; selected = on; contentDescription = description }
            .padding(horizontal = 14.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(label, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = if (on) Brand.OnAccent else Brand.Ink)
    }
}

/** Hoja de abajo: "N lugares en X km" y, abierta, la lista por distancia. */
@Composable
private fun PlacesSheet(title: String, places: List<Cafe>, expanded: Boolean, onToggle: () -> Unit, onPlace: (Cafe) -> Unit) {
    Column(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(24.dp))
            .background(if (expanded) Brand.Bg else Brand.Card)
            .border(1.dp, Brand.Line, RoundedCornerShape(24.dp)),
    ) {
        Row(
            Modifier
                .fillMaxWidth()
                .clickable(enabled = places.isNotEmpty(), onClickLabel = stringResource(if (expanded) R.string.map_hide_list else R.string.map_show_list), onClick = onToggle)
                .padding(horizontal = 18.dp, vertical = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(title, fontSize = 16.sp, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
            if (places.isNotEmpty()) {
                Icon(AppIcons.Back, null, tint = Brand.Muted, modifier = Modifier.size(18.dp).rotate(if (expanded) 270f else 90f))
            }
        }
        if (expanded) {
            LazyColumn(
                Modifier.heightIn(max = 340.dp).padding(horizontal = 8.dp).padding(bottom = 8.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                items(places, key = { it.id }) { p ->
                    val rated = p.ratingAvg != null
                    CafeRow(
                        name = p.name,
                        subtitle = listOf(Format.distance(p.distanceM), if (rated) Format.ratings(p.checkinsCount) else stringResource(R.string.place_unrated))
                            .filter { it.isNotEmpty() }.joinToString(" · "),
                        rating = p.ratingAvg,
                        kind = p.kind,
                        trailing = if (rated) null else ({ NewBadge() }),
                    ) { onPlace(p) }
                }
            }
        }
    }
}

/** Tarjeta del pin tocado: tipo, nombre, distancia y calificación; tocarla abre el lugar. */
@Composable
private fun SelectedPlaceCard(session: Session, cafe: Cafe, onClose: () -> Unit, onOpen: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(24.dp))
            .background(Brand.Card)
            .border(1.dp, Brand.Line, RoundedCornerShape(24.dp))
            .clickable(onClickLabel = stringResource(R.string.place_open, cafe.name), onClick = onOpen)
            .padding(12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        if (cafe.photoUrl != null) {
            AsyncImage(
                model = cafe.photoUrl, contentDescription = null, contentScale = ContentScale.Crop,
                modifier = Modifier.size(56.dp).clip(RoundedCornerShape(16.dp)).background(Brand.Tint),
            )
        } else {
            KindTile(cafe.kind, 56.dp, 30.dp, radius = 16.dp)
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(cafe.name, fontSize = 17.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(
                listOf(cafe.kind.label, Format.distance(cafe.distanceM), if (cafe.ratingAvg != null) Format.ratings(cafe.checkinsCount) else stringResource(R.string.place_be_first))
                    .filter { it.isNotEmpty() }.joinToString(" · "),
                fontSize = 13.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
        if (cafe.ratingAvg != null) RatingNumber(cafe.ratingAvg, 24) else NewBadge()
        BookmarkButton(session, FavoriteKey(FavoriteType.Cafe, cafe.id), cafe.favorited, size = 36.dp, iconSize = 20.dp, what = cafe.name)
        val closeLabel = stringResource(R.string.common_close)
        Box(
            Modifier.size(32.dp).clip(CircleShape).clickable(onClick = onClose).semantics { contentDescription = closeLabel; role = Role.Button },
            contentAlignment = Alignment.Center,
        ) {
            Icon(AppIcons.Close, null, tint = Brand.Muted, modifier = Modifier.size(16.dp))
        }
    }
}
