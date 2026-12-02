package com.spotmybrew.app.data

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.core.content.ContextCompat
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority
import kotlinx.coroutines.tasks.await
import kotlinx.coroutines.withTimeoutOrNull

data class LatLng(val lat: Double, val lng: Double)

sealed interface LocationState {
    data object Loading : LocationState
    data object Denied : LocationState
    data class Ready(val position: LatLng) : LocationState
}

fun hasLocationPermission(context: Context) =
    ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

/** Ubicación actual. `precise` pide GPS (para dar de alta un lugar hay que estar ahí). */
@SuppressLint("MissingPermission")
suspend fun currentPosition(context: Context, precise: Boolean = false): LatLng? {
    val client = LocationServices.getFusedLocationProviderClient(context)
    val priority = if (precise) Priority.PRIORITY_HIGH_ACCURACY else Priority.PRIORITY_BALANCED_POWER_ACCURACY
    // getCurrentLocation puede no regresar nunca si no hay fix (emulador, interiores): máx. 8 s.
    val location = withTimeoutOrNull(8_000) { client.getCurrentLocation(priority, null).await() }
        ?: client.lastLocation.await()
    return location?.let { LatLng(it.latitude, it.longitude) }
}

/**
 * Regresa la ubicación actual como estado de Compose.
 * Con `prompt = false` no pide permiso: si no lo hay, queda en Denied (para distancias opcionales).
 */
@Composable
fun rememberCurrentLocation(prompt: Boolean = true): LocationState {
    val context = LocalContext.current
    var state by remember { mutableStateOf<LocationState>(LocationState.Loading) }
    var granted by remember { mutableStateOf(hasLocationPermission(context)) }

    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { result ->
        granted = result.values.any { it }
        if (!granted) state = LocationState.Denied
    }

    LaunchedEffect(granted) {
        if (!granted && !prompt) {
            state = LocationState.Denied
        } else if (!granted) {
            launcher.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION))
        } else {
            state = runCatching { currentPosition(context) }.getOrNull()?.let { LocationState.Ready(it) } ?: LocationState.Denied
        }
    }
    return state
}
