package com.spotmybrew.app.ui.screens

import com.spotmybrew.app.data.text
import com.spotmybrew.app.data.resolve
import com.spotmybrew.app.R
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import android.app.Activity
import android.content.Intent
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.layout.ContentScale
import coil.compose.AsyncImage
import kotlin.math.roundToInt
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.PublicLinks
import com.spotmybrew.app.data.ShortLinks
import com.spotmybrew.app.data.Area
import com.spotmybrew.app.data.Drink
import com.spotmybrew.app.data.DrinkSuggestion
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.Photos
import com.spotmybrew.app.ui.components.FilterSession
import com.spotmybrew.app.ui.components.PhotoFilterEditor
import com.spotmybrew.app.data.normalizeDrink
import com.spotmybrew.app.data.LatLng
import com.spotmybrew.app.data.LocationState
import com.spotmybrew.app.data.Place
import com.spotmybrew.app.data.RateTarget
import com.spotmybrew.app.data.rememberCurrentLocation
import com.spotmybrew.app.data.toTarget
import com.spotmybrew.app.ui.Bricolage
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Inter
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.CafeRow
import com.spotmybrew.app.ui.components.GooglePlaceRow
import com.spotmybrew.app.ui.components.SectionLabel
import com.spotmybrew.app.data.PlaceGroups
import com.spotmybrew.app.data.PlaceSearch
import android.widget.Toast
import com.spotmybrew.app.ui.components.NewBadge
import com.spotmybrew.app.ui.components.StarPicker
import com.spotmybrew.app.ui.components.StepHeader
import com.spotmybrew.app.ui.components.dashedBorder
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.util.Locale
import kotlin.math.abs
import kotlin.math.cos
import com.spotmybrew.app.ui.components.MentionSuggestionsBar

/** 3 · ¿Dónde estás? (paso 1 de 2) */
@Composable
fun WhereScreen(session: Session, nav: Nav) {
    val location = rememberCurrentLocation()
    val position = (location as? LocationState.Ready)?.position
    var places by remember { mutableStateOf<List<Place>?>(null) }
    var query by remember { mutableStateOf("") }
    var error by remember { mutableStateOf<String?>(null) }
    val searching = query.trim().length >= PlaceSearch.MIN_QUERY
    var adding by remember { mutableStateOf<String?>(null) }
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    // Buscando: nuestros arriba y los de Google Maps en su sección (cerca de ti se queda igual).
    val groups = if (searching) PlaceSearch.split(places.orEmpty()) else PlaceGroups(places.orEmpty(), emptyList())

    /** Resultado de Google: lo agrega y pasa directo a calificarlo. */
    fun addFromGoogle(place: Place) {
        val placeId = place.placeId ?: return
        if (adding != null) return
        adding = placeId
        scope.launch {
            runCatching { session.client.addFromGoogle(placeId) }
                .onSuccess { cafe ->
                    Toast.makeText(context, PlaceSearch.addedMessage(cafe.name).resolve(context.resources), Toast.LENGTH_SHORT).show()
                    nav.rate(cafe.toTarget())
                }
                .onFailure { Toast.makeText(context, it.message, Toast.LENGTH_LONG).show() }
            adding = null
        }
    }

    val locationNeeded = stringResource(R.string.place_location_needed)
    LaunchedEffect(location) {
        if (location is LocationState.Denied) {
            error = locationNeeded
            places = places ?: emptyList()
        }
    }
    LaunchedEffect(query, position) {
        delay(PlaceSearch.DEBOUNCE_MS)
        val q = query.trim()
        runCatching {
            session.client.call {
                when {
                    q.length >= PlaceSearch.MIN_QUERY -> session.client.api.search(q, position?.lat, position?.lng).items
                    position != null -> session.client.api.nearby(position.lat, position.lng).items
                    else -> null
                }
            }
        }.onSuccess { result -> if (result != null) places = result }.onFailure { error = it.message }
    }

    ScreenList(top = 12.dp, bottom = 32.dp + WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding(), spacing = 10.dp) {
        item {
            Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
                StepHeader(stringResource(R.string.rate_step_1), AppIcons.Close, stringResource(R.string.common_close)) { nav.back() }
                ScreenTitle(stringResource(R.string.rate_where_title))
                SearchPill(query) { query = it }
            }
        }
        if (!searching) {
            item { MiniMap(position, places.orEmpty(), Modifier.padding(top = 8.dp, bottom = 8.dp)) }
        }
        error?.let { item { ErrorText(it) } }
        if (places == null && error == null) item { MutedText(stringResource(R.string.place_searching_nearby)) }
        itemsIndexed(groups.ours, key = { _, p -> p.key }) { index, place ->
            if (index == 0 && !searching) {
                NearestCard(place) { nav.rate(place.toTarget()) }
            } else {
                val rated = place.checkinsCount > 0
                CafeRow(
                    name = place.name,
                    subtitle = listOf(Format.distance(place.distanceM), if (rated) Format.ratings(place.checkinsCount) else stringResource(R.string.place_be_first))
                        .filter { it.isNotEmpty() }.joinToString(" · "),
                    rating = place.ratingAvg.takeIf { rated },
                    kind = place.kind,
                    trailing = if (rated) null else ({ NewBadge() }),
                ) { nav.rate(place.toTarget()) }
            }
        }
        if (groups.google.isNotEmpty()) {
            item { SectionLabel(stringResource(R.string.place_in_google_maps), Modifier.padding(top = 10.dp)) }
            items(groups.google, key = { "g${it.placeId}" }) { p ->
                GooglePlaceRow(p, busy = adding == p.placeId, enabled = adding == null) { addFromGoogle(p) }
            }
        }
        item { AddCafeButton { nav.addPlace() } }
    }
}

/** Buscador en píldora de 52 dp. */
@Composable
private fun SearchPill(value: String, onChange: (String) -> Unit) {
    PillField(value, stringResource(R.string.rate_search_placeholder), leading = true, onChange = onChange)
}

@Composable
internal fun PillField(value: String, placeholder: String, leading: Boolean = false, autoFocus: Boolean = false, onChange: (String) -> Unit) {
    val focus = remember { FocusRequester() }
    if (autoFocus) LaunchedEffect(Unit) { runCatching { focus.requestFocus() } }
    BasicTextField(
        value = value,
        onValueChange = onChange,
        singleLine = true,
        textStyle = TextStyle(fontFamily = Inter, fontSize = 16.sp, color = Brand.Ink),
        cursorBrush = SolidColor(Brand.Accent),
        modifier = Modifier.fillMaxWidth().focusRequester(focus).semantics { contentDescription = placeholder },
        decorationBox = { inner ->
            Row(
                Modifier
                    .fillMaxWidth()
                    .height(52.dp)
                    .background(Brand.Card, RoundedCornerShape(26.dp))
                    .border(1.dp, Brand.Line, RoundedCornerShape(26.dp))
                    .padding(horizontal = 18.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                if (leading) Icon(AppIcons.Search, null, tint = Brand.Muted, modifier = Modifier.size(20.dp))
                Box(Modifier.weight(1f)) {
                    if (value.isEmpty()) Text(placeholder, fontSize = 16.sp, color = Brand.Muted)
                    inner()
                }
            }
        },
    )
}

/**
 * Mini mapa ilustrado de 120 dp: calles decorativas, tu ubicación al centro
 * y las cafeterías proyectadas por lat/lng (la más cercana en amarillo).
 */
@Composable
private fun MiniMap(user: LatLng?, places: List<Place>, modifier: Modifier = Modifier) {
    val shown = places.take(8)
    val description = stringResource(R.string.rate_minimap)
    Canvas(
        modifier
            .fillMaxWidth()
            .height(120.dp)
            .clip(RoundedCornerShape(24.dp))
            .background(Brand.Map)
            .semantics { contentDescription = description },
    ) {
        val sx = size.width / 350f
        val sy = size.height / 120f
        val street = 10.dp.toPx()
        listOf(40f, 92f).forEach { y -> drawLine(Brand.MapStreet, Offset(0f, y * sy), Offset(size.width, y * sy), street) }
        listOf(70f, 190f, 290f).forEach { x -> drawLine(Brand.MapStreet, Offset(x * sx, 0f), Offset(x * sx, size.height), street) }
        drawLine(Brand.MapStreet, Offset(0f, size.height), Offset(140f * sx, 0f), street)

        val center = user ?: shown.takeIf { it.isNotEmpty() }?.let { ps -> LatLng(ps.map { it.lat }.average(), ps.map { it.lng }.average()) }
        val origin = Offset(size.width / 2, size.height / 2)
        if (center != null && shown.isNotEmpty()) {
            val metersPerLng = 111_320.0 * cos(Math.toRadians(center.lat))
            val points = shown.map { p -> ((p.lng - center.lng) * metersPerLng) to ((p.lat - center.lat) * 111_320.0) }
            val maxX = points.maxOf { abs(it.first) }.coerceAtLeast(1.0)
            val maxY = points.maxOf { abs(it.second) }.coerceAtLeast(1.0)
            val pad = 14.dp.toPx()
            val scale = minOf((size.width / 2 - pad) / maxX, (size.height / 2 - pad) / maxY)
            points.asReversed().forEachIndexed { i, (dx, dy) ->
                val nearest = i == points.lastIndex
                val at = Offset(origin.x + (dx * scale).toFloat(), origin.y - (dy * scale).toFloat())
                drawCircle(if (nearest) Brand.Star else Brand.Ink, 6.dp.toPx(), at)
            }
        }
        if (user != null) {
            drawCircle(Brand.Accent.copy(alpha = 0.18f), 22.dp.toPx(), origin)
            drawCircle(Brand.Accent, 8.dp.toPx(), origin)
            drawCircle(Brand.Bg, 8.dp.toPx(), origin, style = Stroke(3.dp.toPx()))
        }
    }
}

/** La más cercana: tarjeta naranja con flecha en círculo oscuro. */
@Composable
private fun NearestCard(place: Place, onClick: () -> Unit) {
    val label = listOfNotNull(stringResource(R.string.rate_nearest), Format.distance(place.distanceM).takeIf { it.isNotEmpty() }?.uppercase(Locale.ROOT))
        .joinToString(" · ")
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(24.dp))
            .background(Brand.Accent)
            .clickable(onClick = onClick)
            .padding(18.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(label, fontSize = 11.sp, fontWeight = FontWeight.ExtraBold, letterSpacing = 0.08.em, color = Brand.OnAccent)
            Text(
                place.name, style = Brand.display(24, tracking = -0.02, lineHeight = 1.05, color = Brand.OnAccent),
                maxLines = 2, overflow = TextOverflow.Ellipsis,
            )
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                Icon(AppIcons.kind(place.kind), null, tint = Brand.OnAccent, modifier = Modifier.size(14.dp))
                Text(place.kind.label, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = Brand.OnAccent)
            }
            Text(
                if (place.checkinsCount > 0) "★ ${Format.rating(place.ratingAvg)} · ${Format.ratings(place.checkinsCount)}" else stringResource(R.string.place_be_first),
                fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.OnAccent,
            )
        }
        Box(Modifier.size(44.dp).background(Brand.Bg, CircleShape), contentAlignment = Alignment.Center) {
            Icon(AppIcons.Arrow, null, tint = Brand.Accent, modifier = Modifier.size(20.dp))
        }
    }
}

/** "¿No está? Agrégalo" con borde punteado. */
@Composable
internal fun AddCafeButton(onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .height(52.dp)
            .clip(RoundedCornerShape(26.dp))
            .dashedBorder(Brand.Dashed, 26.dp)
            .clickable(onClick = onClick),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
    ) {
        Icon(AppIcons.PlusThin, null, tint = Brand.Ink, modifier = Modifier.size(18.dp))
        Text(stringResource(R.string.place_not_here_add), fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
    }
}

/** Bebidas del menú que no están ya en los chips del tipo de lugar (las más pedidas primero). */
internal fun menuChips(kind: Kind, menu: List<Drink>, max: Int = 8): List<String> {
    val taken = kind.drinks.map(::normalizeDrink).toMutableSet()
    return menu.map { it.name.trim() }.filter { it.length >= 2 && taken.add(normalizeDrink(it)) }.take(max)
}

/** Marcador de "escribir otra" en [Kind.drinks]; en pantalla se muestra traducido (R.string.rate_other_drink). */
private const val OTHER = "Otro"

/** 4 · Estrellas (paso 2 de 2) */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun RateScreen(session: Session, nav: Nav, target: RateTarget) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var value by remember { mutableDoubleStateOf(0.0) }
    var drink by remember { mutableStateOf<String?>(null) }
    var customDrink by remember { mutableStateOf("") }
    var suggestions by remember { mutableStateOf<List<DrinkSuggestion>>(emptyList()) }
    var menu by remember { mutableStateOf<List<String>>(emptyList()) }
    var showNote by remember { mutableStateOf(false) }
    var note by remember { mutableStateOf("") }
    var photo by remember { mutableStateOf<ByteArray?>(null) }
    // Contrato v7: el original y el filtro elegido (para volver a abrir el editor) y la sesión abierta.
    var original by remember { mutableStateOf<FilterSession?>(null) }
    var editing by remember { mutableStateOf<FilterSession?>(null) }
    var preparing by remember { mutableStateOf(false) }
    // signed_id de la foto ya subida: si falla el check-in no se vuelve a subir.
    var uploaded by remember { mutableStateOf<String?>(null) }
    var progress by remember { mutableStateOf<Float?>(null) }
    var photoError by remember { mutableStateOf<String?>(null) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    val status = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val scroll = rememberScrollState()
    // Al abrir "Otro" o al llegar sugerencias, que el campo y la lista queden a la vista (arriba del teclado).
    // Foto nueva o error al subirla: bajar para que se vea (están debajo de las bebidas).
    LaunchedEffect(photo, photoError) {
        if (photo != null || photoError != null) {
            delay(120)
            scroll.animateScrollTo(scroll.maxValue)
        }
    }
    LaunchedEffect(drink == OTHER, suggestions.size) {
        if (drink == OTHER) {
            delay(120)
            scroll.animateScrollTo(scroll.maxValue)
        }
    }

    // Menú del lugar (si ya está en nuestra base): chips extra.
    LaunchedEffect(target.cafeId) {
        val id = target.cafeId ?: return@LaunchedEffect
        runCatching { session.client.api.cafeDrinks(id).items }.onSuccess { menu = menuChips(target.kind, it) }
    }
    // Autocompletar con debounce mientras escribes en "Otro".
    LaunchedEffect(customDrink, drink) {
        val q = customDrink.trim()
        if (drink != OTHER || q.length < 2) {
            suggestions = emptyList()
            return@LaunchedEffect
        }
        delay(250)
        runCatching { session.client.api.drinkSuggest(q, target.kind.api).items }
            .onSuccess { found -> suggestions = found.filter { normalizeDrink(it.name) != normalizeDrink(q) }.take(5) }
    }

    // La foto elegida se abre en el editor de filtros; lo que se sube ya lleva el filtro.
    fun usePhoto(uri: Uri) = scope.launch {
        preparing = true
        photoError = null
        val bitmap = Photos.decode(context, uri)
        if (bitmap == null) photoError = context.getString(R.string.rate_photo_unreadable) else editing = FilterSession(bitmap)
        preparing = false
    }
    // Solo en el modo de ejemplo (debug): el editor abierto sobre una foto de ejemplo.
    LaunchedEffect(Unit) { session.debugPhoto?.let { session.debugPhoto = null; editing = FilterSession(it.first, it.second) } }
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri -> if (uri != null) usePhoto(uri) }
    var cameraUri by remember { mutableStateOf<Uri?>(null) }
    val camera = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { ok -> cameraUri?.takeIf { ok }?.let { usePhoto(it) } }
    val cameraGate = com.spotmybrew.app.ui.components.rememberCameraGate()
    fun openCamera() = cameraGate({
        val uri = Photos.cameraUri(context).also { cameraUri = it }
        runCatching { camera.launch(uri) }.onFailure { photoError = context.getString(R.string.rate_no_camera) }
    }, { photoError = context.getString(R.string.rate_no_camera) })
    fun openGallery() = picker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))

    fun publish(withPhoto: Boolean) = scope.launch {
        busy = true
        error = null
        photoError = null
        val jpeg = photo
        var photoId = uploaded
        if (withPhoto && jpeg != null && photoId == null) {
            progress = 0f
            val result = runCatching { session.client.uploadPhoto(jpeg) { progress = it } }
            progress = null
            photoId = result.getOrElse {
                photoError = it.message ?: context.getString(R.string.rate_photo_upload_failed)
                busy = false
                return@launch
            }
            uploaded = photoId
        }
        val chosenDrink = if (drink == OTHER) customDrink.trim().ifBlank { null } else drink
        runCatching { session.client.createCheckin(target, value, chosenDrink, note.takeIf { showNote }, photoId.takeIf { withPhoto }) }
            .onSuccess { nav.done(it.checkin.cafe.id, it.cafesCount, it.checkin.rating) }
            .onFailure { error = it.message }
        busy = false
    }

    Column(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.navigationBars).imePadding()) {
        Column(
            Modifier
                .weight(1f)
                .verticalScroll(scroll)
                .padding(start = 20.dp, end = 20.dp, top = status + 12.dp, bottom = 16.dp),
            verticalArrangement = Arrangement.spacedBy(22.dp),
        ) {
            StepHeader(stringResource(R.string.rate_step_2), AppIcons.Back, stringResource(R.string.rate_change_place)) { nav.back() }
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(stringResource(R.string.rate_you_are_at), fontSize = 14.sp, color = Brand.Muted)
                Text(target.name, style = Brand.display(34, tracking = -0.03, lineHeight = 1.0))
            }

            Column(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(32.dp)).background(Brand.Card).padding(start = 16.dp, end = 16.dp, top = 26.dp, bottom = 22.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                val chosen = value > 0
                // El número aparece hasta que eliges; el espacio se reserva para que nada brinque.
                Row(Modifier.alpha(if (chosen) 1f else 0f), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text(
                        Format.rating(value.takeIf { chosen } ?: 0.0),
                        style = Brand.display(96, tracking = -0.05, lineHeight = 0.9, color = Brand.Star),
                        modifier = Modifier.alignByBaseline(),
                    )
                    Text("/ 5", fontFamily = Bricolage, fontWeight = FontWeight.SemiBold, fontSize = 22.sp, color = Brand.Muted, modifier = Modifier.alignByBaseline())
                }
                Text(
                    if (chosen) Format.ratingWord(value) else stringResource(R.string.rate_how_was_it),
                    style = Brand.display(24, tracking = -0.02, lineHeight = 1.1, color = if (chosen) Brand.Ink else Brand.Muted),
                )
                Box(Modifier.padding(top = 6.dp)) { StarPicker(value) { value = it } }
                Text(stringResource(R.string.rate_star_hint), fontSize = 12.sp, color = Brand.Muted, modifier = Modifier.padding(top = 4.dp))
            }

            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row {
                    Text(stringResource(R.string.rate_what_drink) + " ", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                    Text(stringResource(R.string.rate_optional), fontSize = 14.sp, color = Brand.Muted)
                }
                FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    target.kind.drinks.forEach { option ->
                        DrinkChip(option, on = drink == option) { drink = if (drink == option) null else option }
                    }
                }
                if (menu.isNotEmpty()) {
                    Text(stringResource(R.string.rate_on_menu), fontSize = 12.sp, color = Brand.Muted, modifier = Modifier.padding(top = 4.dp))
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        menu.forEach { option ->
                            DrinkChip(option, on = drink == option) { drink = if (drink == option) null else option }
                        }
                    }
                }
                if (drink == OTHER) {
                    PillField(
                        customDrink,
                        stringResource(if (target.kind == Kind.Beer) R.string.rate_which_beer else R.string.rate_which_coffee),
                        autoFocus = true,
                    ) { customDrink = it.take(60) }
                    if (suggestions.isNotEmpty()) {
                        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(Brand.Card)) {
                            suggestions.forEach { s ->
                                Row(
                                    Modifier
                                        .fillMaxWidth()
                                        .clickable { customDrink = s.name; suggestions = emptyList() }
                                        .padding(horizontal = 18.dp, vertical = 13.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Text(s.name, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    Text(pluralStringResource(R.plurals.place_count, s.placesCount, s.placesCount), fontSize = 12.sp, color = Brand.Muted)
                                }
                            }
                        }
                    }
                }
            }

            val jpeg = photo
            if (jpeg != null) {
                PhotoPreview(
                    jpeg, progress, busy,
                    filterLabel = original?.edit?.let { e ->
                        if (e.isIdentity) stringResource(R.string.filter_tab_filters)
                        else if (e.filter.isOriginal) stringResource(R.string.filter_tab_adjust) else e.filter.name
                    },
                    onFilters = { editing = original },
                    onChange = ::openGallery,
                    onRemove = { photo = null; original = null; uploaded = null; photoError = null },
                )
            } else {
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    ExtraButton(stringResource(if (preparing) R.string.rate_preparing else R.string.rate_take_photo), AppIcons.Camera, active = false, modifier = Modifier.weight(1f)) {
                        if (!preparing) openCamera()
                    }
                    ExtraButton(stringResource(R.string.rate_choose_photo), AppIcons.Image, active = false, modifier = Modifier.weight(1f)) {
                        if (!preparing) openGallery()
                    }
                }
            }
            photoError?.let { message ->
                PhotoErrorBox(
                    message,
                    canRetry = photo != null && !busy,
                    onRetry = { publish(withPhoto = true) },
                    onWithout = { publish(withPhoto = false) },
                )
            }
            ExtraButton(stringResource(if (note.isNotBlank()) R.string.rate_note_added else R.string.rate_add_note), AppIcons.Pencil, active = showNote, modifier = Modifier.fillMaxWidth()) {
                showNote = !showNote
            }

            if (showNote) {
                val noteLabel = stringResource(R.string.rate_note)
                BasicTextField(
                    value = note,
                    onValueChange = { note = it.take(500) },
                    textStyle = TextStyle(fontFamily = Inter, fontSize = 15.sp, color = Brand.Ink),
                    cursorBrush = SolidColor(Brand.Accent),
                    minLines = 3,
                    modifier = Modifier.fillMaxWidth().semantics { contentDescription = noteLabel },
                    decorationBox = { inner ->
                        Box(
                            Modifier
                                .fillMaxWidth()
                                .background(Brand.Card, RoundedCornerShape(20.dp))
                                .border(1.dp, Brand.Line, RoundedCornerShape(20.dp))
                                .padding(16.dp),
                        ) {
                            if (note.isEmpty()) Text(stringResource(R.string.rate_note_hint), fontSize = 15.sp, color = Brand.Muted)
                            inner()
                        }
                    },
                )
                MentionSuggestionsBar(session, note, onPick = { note = it.take(500) })
            }

            ErrorText(error)
        }

        val uploading = progress
        PrimaryButton(
            when {
                uploading != null -> stringResource(R.string.rate_uploading, (uploading * 100).roundToInt())
                busy -> stringResource(R.string.rate_publishing)
                else -> stringResource(R.string.rate_publish)
            },
            enabled = value > 0 && !busy && !preparing,
            modifier = Modifier.padding(start = 20.dp, end = 20.dp, bottom = 32.dp),
        ) { publish(withPhoto = true) }
    }

    editing?.let { open ->
        PhotoFilterEditor(open, onCancel = { editing = null }) { jpeg, edit ->
            editing = null
            original = open.copy(edit = edit)
            photo = jpeg
            uploaded = null
        }
    }
}

@Composable
private fun DrinkChip(text: String, on: Boolean, onClick: () -> Unit) {
    Box(
        Modifier
            .height(44.dp)
            .clip(RoundedCornerShape(22.dp))
            .background(if (on) Brand.Accent else Brand.Card)
            .border(1.dp, if (on) Brand.Accent else Brand.Line, RoundedCornerShape(22.dp))
            .clickable(onClick = onClick)
            .semantics { selected = on }
            .padding(horizontal = 16.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(if (text == OTHER) stringResource(R.string.rate_other_drink) else text, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = if (on) Brand.OnAccent else Brand.Ink, maxLines = 1)
    }
}

@Composable
private fun ExtraButton(text: String, icon: androidx.compose.ui.graphics.vector.ImageVector, active: Boolean, modifier: Modifier, onClick: () -> Unit) {
    Row(
        modifier
            .height(56.dp)
            .clip(RoundedCornerShape(20.dp))
            .background(Brand.Card)
            .border(1.dp, if (active) Brand.Accent else Brand.Line, RoundedCornerShape(20.dp))
            .clickable(onClick = onClick),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
    ) {
        Icon(icon, null, tint = Brand.Ink, modifier = Modifier.size(20.dp))
        Text(text, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
    }
}

/** Vista previa de la foto con barra de progreso mientras sube y "Cambiar" / "Quitar". */
@Composable
private fun PhotoPreview(
    jpeg: ByteArray,
    progress: Float?,
    busy: Boolean,
    filterLabel: String?,
    onFilters: () -> Unit,
    onChange: () -> Unit,
    onRemove: () -> Unit,
) {
    Box(Modifier.fillMaxWidth().height(210.dp).clip(RoundedCornerShape(24.dp)).background(Brand.Tint)) {
        AsyncImage(model = jpeg, contentDescription = stringResource(R.string.rate_your_photo), contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
        if (!busy) {
            Row(Modifier.align(Alignment.TopEnd).padding(12.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OverlayPill(stringResource(R.string.rate_change), onChange)
                OverlayPill(stringResource(R.string.rate_remove), onRemove)
            }
            // Volver a abrir el editor con el filtro que ya tenía.
            if (filterLabel != null && progress == null) {
                Box(Modifier.align(Alignment.BottomStart).padding(12.dp)) { OverlayPill(filterLabel, onFilters) }
            }
        }
        if (progress != null) {
            Box(
                Modifier
                    .align(Alignment.BottomCenter)
                    .padding(14.dp)
                    .fillMaxWidth()
                    .height(8.dp)
                    .clip(RoundedCornerShape(4.dp))
                    .background(Brand.Bg.copy(alpha = 0.7f))
                    .semantics { progressBarRangeInfo = ProgressBarRangeInfo(progress, 0f..1f) },
            ) {
                Box(Modifier.fillMaxWidth(progress.coerceIn(0.04f, 1f)).height(8.dp).background(Brand.Accent))
            }
        }
    }
}

@Composable
private fun OverlayPill(text: String, onClick: () -> Unit) {
    Text(
        text, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Brand.Ink,
        modifier = Modifier
            .clip(RoundedCornerShape(18.dp))
            .background(Brand.Bg.copy(alpha = 0.8f))
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 8.dp),
    )
}

/** Error al subir la foto: reintentar o publicar sin ella. */
@Composable
private fun PhotoErrorBox(message: String, canRetry: Boolean, onRetry: () -> Unit, onWithout: () -> Unit) {
    Column(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(Brand.Card)
            .border(1.dp, Brand.Error.copy(alpha = 0.5f), RoundedCornerShape(20.dp))
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Text(message, fontSize = 14.sp, color = Brand.Error)
        if (canRetry) {
            Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                Text(stringResource(R.string.common_retry), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Brand.Accent, modifier = Modifier.clickable(onClick = onRetry).padding(vertical = 4.dp))
                Text(stringResource(R.string.rate_publish_without_photo), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Brand.Ink, modifier = Modifier.clickable(onClick = onWithout).padding(vertical = 4.dp))
            }
        }
    }
}

/** 5 · Listo: pantalla naranja completa con el sello de lugares. */
@Composable
fun DoneScreen(session: Session, nav: Nav, cafeId: Int, count: Int, myRating: Double) {
    val shareScope = rememberCoroutineScope()
    val context = LocalContext.current
    var cafe by remember { mutableStateOf<Cafe?>(null) }
    LaunchedEffect(cafeId) { cafe = runCatching { session.client.api.cafe(cafeId) }.getOrNull() }

    // Íconos oscuros en la barra de estado mientras el fondo es naranja.
    val view = LocalView.current
    DisposableEffect(view) {
        val window = (view.context as? Activity)?.window
        val controller = window?.let { WindowCompat.getInsetsController(it, view) }
        controller?.isAppearanceLightStatusBars = true
        onDispose { controller?.isAppearanceLightStatusBars = false }
    }

    val status = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    Box(Modifier.fillMaxSize().background(Brand.Accent)) {
        Box(
            Modifier
                .align(Alignment.TopEnd)
                .offset(x = 60.dp, y = 270.dp)
                .requiredSize(260.dp)
                .rotate(-12f)
                .dashedBorder(Brand.OnAccent, 130.dp, width = 3.dp),
            contentAlignment = Alignment.Center,
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text("#$count", style = Brand.display(96, tracking = -0.05, lineHeight = 0.9, color = Brand.OnAccent))
                Text(pluralStringResource(R.plurals.rate_done_places_stamp, count), fontSize = 13.sp, fontWeight = FontWeight.ExtraBold, letterSpacing = 0.12.em, color = Brand.OnAccent)
            }
        }

        Column(
            Modifier
                .fillMaxSize()
                .windowInsetsPadding(WindowInsets.navigationBars)
                .padding(start = 24.dp, end = 24.dp, top = status + 24.dp, bottom = 32.dp),
            verticalArrangement = Arrangement.spacedBy(24.dp),
        ) {
            Text(stringResource(R.string.rate_done_published), fontSize = 13.sp, fontWeight = FontWeight.ExtraBold, letterSpacing = 0.1.em, color = Brand.OnAccent)
            Text(stringResource(R.string.rate_done_title), style = Brand.display(88, tracking = -0.05, lineHeight = 0.85, color = Brand.OnAccent))
            Text(
                Area.doneLine(count).text(),
                fontSize = 20.sp, lineHeight = 1.35.em, fontWeight = FontWeight.SemiBold, color = Brand.OnAccent,
                modifier = Modifier.widthIn(max = 200.dp),
            )
            Spacer(Modifier.weight(1f))

            cafe?.let { c ->
                Row(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp)).background(Brand.Bg).padding(20.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(14.dp),
                ) {
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(c.name, style = Brand.display(22, tracking = 0.0, lineHeight = 1.05), maxLines = 2, overflow = TextOverflow.Ellipsis)
                        val mine = if (myRating > 0) stringResource(R.string.rate_done_yours, Format.rating(myRating)) else ""
                        Text(stringResource(R.string.rate_done_average, mine, Format.ratings(c.checkinsCount)), fontSize = 13.sp, color = Brand.Muted)
                    }
                    Text(Format.rating(c.ratingAvg), style = Brand.display(34, tracking = 0.0, lineHeight = 1.0, color = Brand.Star))
                }
            }

            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Box(
                    Modifier.weight(1f).height(58.dp).clip(RoundedCornerShape(29.dp)).background(Brand.Bg).clickable { nav.cafeAfterRating(cafeId) },
                    contentAlignment = Alignment.Center,
                ) { Text(stringResource(R.string.rate_view_place), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = Brand.Ink) }
                Box(
                    Modifier
                        .weight(1f)
                        .height(58.dp)
                        .clip(RoundedCornerShape(29.dp))
                        .border(2.dp, Brand.OnAccent, RoundedCornerShape(29.dp))
                        .clickable {
                            val name = cafe?.name ?: context.getString(R.string.rate_share_a_place)
                            // Link corto (cuenta los clics); si el API tarda, el link largo.
                            shareScope.launch {
                                val url = ShortLinks.shorten(session.client.api, PublicLinks.place(cafe?.slug ?: cafeId.toString()))
                                val send = Intent(Intent.ACTION_SEND).apply {
                                    type = "text/plain"
                                    putExtra(Intent.EXTRA_TEXT, context.getString(R.string.rate_share_text, name, url))
                                }
                                context.startActivity(Intent.createChooser(send, context.getString(R.string.rate_share)))
                            }
                        },
                    contentAlignment = Alignment.Center,
                ) { Text(stringResource(R.string.rate_share), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = Brand.OnAccent) }
            }

            Text(
                stringResource(R.string.rate_back_home),
                fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Brand.OnAccent,
                modifier = Modifier
                    .align(Alignment.CenterHorizontally)
                    .clip(RoundedCornerShape(8.dp))
                    .clickable { nav.home() }
                    .padding(10.dp)
                    .drawBehind {
                        val y = size.height + 4.dp.toPx()
                        drawLine(Brand.OnAccent, Offset(0f, y), Offset(size.width, y), 1.5.dp.toPx())
                    },
            )
        }
    }
}
