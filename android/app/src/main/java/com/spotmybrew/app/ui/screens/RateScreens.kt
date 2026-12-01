package com.spotmybrew.app.ui.screens

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.LocationState
import com.spotmybrew.app.data.Place
import com.spotmybrew.app.data.RateTarget
import com.spotmybrew.app.data.rememberCurrentLocation
import com.spotmybrew.app.data.toTarget
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.SecondaryButton
import com.spotmybrew.app.ui.components.CafeRow
import com.spotmybrew.app.ui.components.SectionLabel
import com.spotmybrew.app.ui.components.StarPicker
import com.spotmybrew.app.ui.components.card
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import java.io.ByteArrayOutputStream

/** 3 · ¿Dónde estás? */
@Composable
fun WhereScreen(session: Session, nav: Nav) {
    val scope = rememberCoroutineScope()
    val location = rememberCurrentLocation()
    val position = (location as? LocationState.Ready)?.position
    var places by remember { mutableStateOf<List<Place>?>(null) }
    var query by remember { mutableStateOf("") }
    var error by remember { mutableStateOf<String?>(null) }
    var adding by remember { mutableStateOf(false) }
    var newName by remember { mutableStateOf("") }

    LaunchedEffect(location) {
        if (location is LocationState.Denied) {
            error = "Activa la ubicación para ver cafeterías cerca."
            places = places ?: emptyList()
        }
    }
    LaunchedEffect(query, position) {
        delay(300)
        val q = query.trim()
        runCatching {
            session.client.call {
                when {
                    q.length >= 2 -> session.client.api.search(q, position?.lat, position?.lng).items
                    position != null -> session.client.api.nearby(position.lat, position.lng).items
                    else -> null
                }
            }
        }.onSuccess { result -> if (result != null) places = result }.onFailure { error = it.message }
    }

    ScreenList {
        item { ScreenTitle("¿Dónde estás?") }
        item {
            OutlinedTextField(
                value = query, onValueChange = { query = it }, singleLine = true,
                placeholder = { Text("Buscar cafetería") }, modifier = Modifier.fillMaxWidth(),
            )
        }
        item { SectionLabel(if (query.trim().length >= 2) "Resultados" else "Cerca de ti") }
        item { ErrorText(error) }
        if (places == null && error == null) item { MutedText("Buscando cafeterías cerca…") }
        itemsIndexed(places.orEmpty(), key = { _, p -> p.key }) { index, place ->
            val rating = if (place.checkinsCount > 0) "★ ${Format.rating(place.ratingAvg)} · ${place.checkinsCount} calificaciones" else "Sin calificaciones aún"
            CafeRow(
                name = place.name,
                subtitle = listOf(Format.distance(place.distanceM), rating).filter { it.isNotEmpty() }.joinToString(" · "),
                rating = null,
                featured = index == 0 && query.isBlank(),
            ) { nav.rate(place.toTarget()) }
        }
        item { SecondaryButton("¿No está? Agrégala") { adding = true } }
    }

    if (adding) {
        AlertDialog(
            onDismissRequest = { adding = false },
            title = { Text("Agregar cafetería") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = newName, onValueChange = { newName = it.take(120) }, label = { Text("Nombre") }, singleLine = true)
                    Text("La guardamos en tu ubicación actual.", color = Brand.Muted, fontSize = 13.sp)
                }
            },
            confirmButton = {
                TextButton(enabled = newName.trim().length >= 2 && position != null, onClick = {
                    val p = position ?: return@TextButton
                    scope.launch {
                        runCatching {
                            session.client.call {
                                session.client.api.addCafe(buildJsonObject {
                                    put("cafe", buildJsonObject { put("name", newName.trim()); put("lat", p.lat); put("lng", p.lng) })
                                })
                            }
                        }.onSuccess { cafe: Cafe ->
                            adding = false
                            newName = ""
                            nav.rate(cafe.toTarget())
                        }.onFailure { error = it.message; adding = false }
                    }
                }) { Text("Agregar y calificar") }
            },
            dismissButton = { TextButton(onClick = { adding = false }) { Text("Cancelar") } },
        )
    }
}

private val DRINKS = listOf("Americano", "Latte", "Cappuccino", "Cold brew", "Otro")

/** 4 · Estrellas */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun RateScreen(session: Session, nav: Nav, target: RateTarget) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var value by remember { mutableStateOf(0.0) }
    var drink by remember { mutableStateOf<String?>(null) }
    var extras by remember { mutableStateOf(false) }
    var note by remember { mutableStateOf("") }
    var photo by remember { mutableStateOf<ByteArray?>(null) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    val picker = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri != null) photo = compressPhoto(context, uri)
    }

    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(24.dp),
    ) {
        TextButton(onClick = { nav.back() }) { Text("‹ Cambiar cafetería", color = Brand.Accent, fontWeight = FontWeight.SemiBold) }
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(target.name, style = Brand.display(30))
            target.address?.let { Text(it, color = Brand.Muted, fontSize = 13.sp) }
        }

        Column(Modifier.card(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Text("¿Qué tal estuvo?", fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
            StarPicker(value) { value = it }
            Text(if (value > 0) Format.rating(value) else "—", style = Brand.display(28))
            Text("Toca o arrastra. Se vale media estrella.", color = Brand.Muted, fontSize = 13.sp)
        }

        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("¿Qué tomaste? (opcional)", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
            FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                DRINKS.forEach { option ->
                    FilterChip(
                        selected = drink == option,
                        onClick = { drink = if (drink == option) null else option },
                        label = { Text(option, fontSize = 15.sp) },
                        modifier = Modifier.height(44.dp),
                        colors = FilterChipDefaults.filterChipColors(selectedContainerColor = Brand.Accent, selectedLabelColor = Brand.OnAccent),
                    )
                }
            }
        }

        if (extras) {
            OutlinedTextField(
                value = note, onValueChange = { note = it.take(500) }, label = { Text("¿Qué te gustó?") },
                minLines = 3, modifier = Modifier.fillMaxWidth(),
            )
            SecondaryButton(if (photo == null) "Agregar foto" else "Foto lista ✓") {
                picker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
            }
        } else {
            TextButton(onClick = { extras = true }) { Text("+ Agregar nota o foto", color = Brand.Accent, fontWeight = FontWeight.SemiBold) }
        }

        ErrorText(error)

        PrimaryButton(if (busy) "Publicando…" else "Publicar", enabled = value > 0 && !busy) {
            scope.launch {
                busy = true
                error = null
                runCatching { session.client.createCheckin(target, value, drink, if (extras) note else null, photo) }
                    .onSuccess { nav.done(it.checkin.cafe.id, it.cafesCount) }
                    .onFailure { error = it.message }
                busy = false
            }
        }
    }
}

/** Reduce la foto a máx. 1600 px y la comprime a JPEG. */
private fun compressPhoto(context: Context, uri: Uri): ByteArray? = runCatching {
    val bitmap = context.contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it) } ?: return null
    val scale = minOf(1f, 1600f / maxOf(bitmap.width, bitmap.height))
    val scaled = if (scale < 1f) Bitmap.createScaledBitmap(bitmap, (bitmap.width * scale).toInt(), (bitmap.height * scale).toInt(), true) else bitmap
    ByteArrayOutputStream().use { out ->
        scaled.compress(Bitmap.CompressFormat.JPEG, 80, out)
        out.toByteArray()
    }
}.getOrNull()

/** 5 · Listo */
@Composable
fun DoneScreen(session: Session, nav: Nav, cafeId: Int, count: Int) {
    val context = LocalContext.current
    var cafe by remember { mutableStateOf<Cafe?>(null) }
    LaunchedEffect(cafeId) { cafe = runCatching { session.client.api.cafe(cafeId) }.getOrNull() }

    Column(
        Modifier.fillMaxSize().padding(24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        Spacer(Modifier.height(48.dp))
        Box(Modifier.size(96.dp).background(Brand.Accent, CircleShape), contentAlignment = Alignment.Center) {
            Icon(Icons.Filled.Check, null, tint = Brand.OnAccent, modifier = Modifier.size(48.dp))
        }
        Text("¡Listo!", style = Brand.display(34))
        Text("Calificaste tu cafetería número $count", color = Brand.Muted, fontSize = 17.sp)
        cafe?.let { c ->
            Row(Modifier.card(), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(c.name, fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
                    Text("Promedio de ${c.checkinsCount} calificaciones", color = Brand.Muted, fontSize = 13.sp)
                }
                Text("★ ${Format.rating(c.ratingAvg)}", style = Brand.display(24))
            }
        }
        Spacer(Modifier.weight(1f))
        PrimaryButton("Ver cafetería") { nav.cafe(cafeId) }
        cafe?.let { c ->
            SecondaryButton("Compartir") {
                val send = Intent(Intent.ACTION_SEND).apply {
                    type = "text/plain"
                    putExtra(Intent.EXTRA_TEXT, "Califiqué ${c.name} en SpotMyBrew https://spotmybrew.com/cafeterias/${c.id}")
                }
                context.startActivity(Intent.createChooser(send, "Compartir"))
            }
        }
        TextButton(onClick = { nav.home() }) { Text("Volver al inicio", color = Brand.Accent, fontWeight = FontWeight.SemiBold) }
    }
}
