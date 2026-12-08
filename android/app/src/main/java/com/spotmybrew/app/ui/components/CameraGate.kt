package com.spotmybrew.app.ui.components

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.core.content.ContextCompat

/**
 * La cámara de stories (CameraX) declara CAMERA en el manifiesto; con eso Android exige el permiso también para
 * abrir la cámara del sistema (TakePicture/CaptureVideo lanzan SecurityException sin él). Esta puerta lo pide
 * antes y luego corre la acción (o `onDenied`).
 */
@Composable
fun rememberCameraGate(): (onGranted: () -> Unit, onDenied: () -> Unit) -> Unit {
    val context = LocalContext.current
    var pending by remember { mutableStateOf<Pair<() -> Unit, () -> Unit>?>(null) }
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        pending?.let { (ok, no) -> if (granted) ok() else no() }
        pending = null
    }
    return remember(launcher) {
        { onGranted, onDenied ->
            if (ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) onGranted()
            else {
                pending = onGranted to onDenied
                launcher.launch(Manifest.permission.CAMERA)
            }
        }
    }
}
