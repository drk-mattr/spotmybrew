package com.spotmybrew.app.ui.screens

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import androidx.core.app.ActivityCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.Geo
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.LatLng
import com.spotmybrew.app.data.currentPosition
import com.spotmybrew.app.data.hasLocationPermission
import com.spotmybrew.app.data.toTarget
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.SecondaryButton
import com.spotmybrew.app.ui.color
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.PinMap
import com.spotmybrew.app.ui.components.StepHeader
import kotlinx.coroutines.launch
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

private sealed interface Locating {
    data object Working : Locating
    data object Failed : Locating
    data class Ready(val me: LatLng) : Locating
}

private fun Context.activity(): Activity? = when (this) {
    is Activity -> this
    is ContextWrapper -> baseContext.activity()
    else -> null
}

/**
 * "¿No está? Agrégalo": solo con permiso de ubicación. El lugar se guarda donde dejes el pin
 * (máx. 150 m de ti) y mandamos tu posición para que el API confirme que estás ahí.
 */
@Composable
fun AddPlaceScreen(session: Session, nav: Nav) {
    val context = LocalContext.current
    var granted by remember { mutableStateOf(hasLocationPermission(context)) }
    // Después de un "no" sin opción de volver a preguntar, solo queda Ajustes.
    var blocked by rememberSaveable { mutableStateOf(false) }

    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { result ->
        granted = result.values.any { it }
        if (!granted) {
            val activity = context.activity()
            blocked = activity != null && !ActivityCompat.shouldShowRequestPermissionRationale(activity, Manifest.permission.ACCESS_FINE_LOCATION)
        }
    }

    // Al volver de Ajustes revisamos otra vez.
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    DisposableEffect(lifecycle) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME) granted = hasLocationPermission(context)
        }
        lifecycle.addObserver(observer)
        onDispose { lifecycle.removeObserver(observer) }
    }

    val status = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    Column(
        Modifier
            .fillMaxSize()
            .windowInsetsPadding(WindowInsets.navigationBars)
            .imePadding()
            .verticalScroll(rememberScrollState())
            .padding(start = 20.dp, end = 20.dp, top = status + 12.dp, bottom = 32.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        StepHeader("Agregar lugar", AppIcons.Close, "Cancelar") { nav.back() }
        if (!granted) {
            LocationNeeded(
                blocked = blocked,
                onRequest = { launcher.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)) },
                onSettings = {
                    context.startActivity(
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                },
                onCancel = { nav.back() },
            )
        } else {
            AddPlaceForm(session, nav)
        }
    }
}

/** Explicación que bloquea el alta mientras no haya permiso de ubicación. */
@Composable
private fun LocationNeeded(blocked: Boolean, onRequest: () -> Unit, onSettings: () -> Unit, onCancel: () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(20.dp)) {
        Box(Modifier.size(72.dp).clip(CircleShape).background(Brand.Tint), contentAlignment = Alignment.Center) {
            Icon(AppIcons.Pin, null, tint = Brand.Accent, modifier = Modifier.size(34.dp))
        }
        ScreenTitle("Necesitamos tu ubicación", size = 34)
        Text(
            "Para dar de alta un lugar necesitamos tu ubicación — así sabemos que estás ahí.",
            fontSize = 17.sp, lineHeight = 1.45.em, color = Brand.InkSoft,
        )
        if (blocked) {
            Text(
                "Le dijiste que no a la ubicación. Actívala en Ajustes › Permisos › Ubicación y regresa.",
                fontSize = 14.sp, lineHeight = 1.5.em, color = Brand.Muted,
            )
            PrimaryButton("Abrir ajustes", onClick = onSettings)
        } else {
            PrimaryButton("Permitir ubicación", onClick = onRequest)
        }
        SecondaryButton("Cancelar", bordered = false, onClick = onCancel)
    }
}

@Composable
private fun AddPlaceForm(session: Session, nav: Nav) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var attempt by remember { mutableIntStateOf(0) }
    var locating by remember { mutableStateOf<Locating>(Locating.Working) }
    var spot by remember { mutableStateOf<LatLng?>(null) }
    var name by rememberSaveable { mutableStateOf("") }
    var kind by rememberSaveable { mutableStateOf(Kind.Coffee) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    // Ubicación fresca y precisa: para dar de alta hay que estar en el lugar.
    LaunchedEffect(attempt) {
        locating = Locating.Working
        val me = runCatching { currentPosition(context, precise = true) }.getOrNull()
        locating = if (me != null) Locating.Ready(me) else Locating.Failed
        if (me != null) spot = me
    }

    when (val state = locating) {
        Locating.Working -> {
            ScreenTitle("Agregar lugar")
            MutedText("Buscando tu ubicación…")
        }
        Locating.Failed -> {
            ScreenTitle("Agregar lugar")
            ErrorText("No pudimos obtener tu ubicación. Revisa que el GPS esté prendido.")
            PrimaryButton("Intentar de nuevo") { attempt++ }
        }
        is Locating.Ready -> {
            ScreenTitle("¿No está? Agrégalo", size = 34)
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                FieldLabel("¿Qué es?")
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Kind.entries.forEach { k ->
                        KindOption(k, on = kind == k, modifier = Modifier.weight(1f)) { kind = k }
                    }
                }
            }
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                FieldLabel("Nombre del lugar")
                PillField(name, if (kind == Kind.Beer) "Ej. Bodega 664" else "Ej. Café La Mesa") { name = it.take(120) }
            }
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                FieldLabel("¿Dónde está?")
                PinMap(me = state.me, spot = spot ?: state.me, pinColor = kind.color, onChange = { spot = it })
                Text(
                    "Arrastra el pin a la entrada. Puede quedar hasta a ${Geo.ADD_RADIUS_M.toInt()} m de ti.",
                    fontSize = 13.sp, color = Brand.Muted,
                )
            }
            ErrorText(error)
            PrimaryButton(if (busy) "Agregando…" else "Agregar y calificar", enabled = name.trim().length >= 2 && !busy) {
                val at = spot ?: state.me
                scope.launch {
                    busy = true
                    error = null
                    runCatching {
                        session.client.call {
                            session.client.api.addCafe(buildJsonObject {
                                put("cafe", buildJsonObject {
                                    put("name", name.trim())
                                    put("lat", at.lat)
                                    put("lng", at.lng)
                                    put("kind", kind.api)
                                })
                                put("user_lat", state.me.lat)
                                put("user_lng", state.me.lng)
                            })
                        }
                    }.onSuccess { cafe: Cafe -> nav.rate(cafe.toTarget(), replacing = "agregar") }
                        .onFailure { error = it.message }
                    busy = false
                }
            }
        }
    }
}

@Composable
private fun FieldLabel(text: String) = Text(text, fontSize = 14.sp, fontWeight = FontWeight.SemiBold)

/** Opción Café / Cerveza: tarjeta con el ícono; la elegida se pinta con el color de su tipo. */
@Composable
private fun KindOption(kind: Kind, on: Boolean, modifier: Modifier, onClick: () -> Unit) {
    Row(
        modifier
            .height(56.dp)
            .clip(RoundedCornerShape(20.dp))
            .background(if (on) kind.color else Brand.Card)
            .border(1.dp, if (on) kind.color else Brand.Line, RoundedCornerShape(20.dp))
            .clickable(onClick = onClick)
            .semantics { role = Role.RadioButton; selected = on },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
    ) {
        Icon(AppIcons.kind(kind), null, tint = if (on) Brand.OnAccent else kind.color, modifier = Modifier.size(22.dp))
        Text(kind.label, fontSize = 16.sp, fontWeight = FontWeight.Bold, color = if (on) Brand.OnAccent else Brand.Ink)
    }
}
