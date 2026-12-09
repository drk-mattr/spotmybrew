package com.spotmybrew.app.ui.screens

import android.Manifest
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.core.app.NotificationManagerCompat
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.nearby.NearbyMonitor
import com.spotmybrew.app.ui.components.ConfirmDialog
import com.spotmybrew.app.ui.components.SwitchRow
import kotlinx.coroutines.launch

/** Por qué no se pudo prender "Lugares cerca de ti". */
private enum class NearbyProblem { Location, Notifications, PlayServices }

/** Paso del permiso en curso. */
private enum class NearbyStep { Idle, BackgroundRationale }

/**
 * Contrato v9: Configuración › Notificaciones › "Lugares cerca de ti". Apagado por defecto. Al prender:
 * ubicación precisa → "Permitir todo el tiempo" (con explicación antes) → notificaciones. Si algo no se da,
 * se queda apagado y se explica con "Abrir ajustes". Se guarda en `push.nearby` para otros dispositivos.
 */
@Composable
fun NearbyToggleRow(session: Session) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var enabled by remember { mutableStateOf(NearbyMonitor.isEnabled(context)) }
    var busy by remember { mutableStateOf(false) }
    var problem by remember { mutableStateOf<NearbyProblem?>(null) }
    var step by remember { mutableStateOf(NearbyStep.Idle) }
    val mock = com.spotmybrew.app.DebugHooks.mock

    // Solo modo de ejemplo (debug): abrir la explicación para las capturas.
    LaunchedEffect(session.debugFlags.size) {
        if ("nearbyDenied" in session.debugFlags) problem = NearbyProblem.Location
        if ("nearbyRationale" in session.debugFlags) step = NearbyStep.BackgroundRationale
    }

    fun finish() {
        scope.launch {
            if (!NearbyMonitor.enable(context)) {
                busy = false
                problem = if (!NearbyMonitor.playServicesAvailable(context)) NearbyProblem.PlayServices else NearbyProblem.Location
                return@launch
            }
            runCatching { NearbyMonitor.saveSetting(context, true) }
                .onSuccess { enabled = true }
                .onFailure {
                    NearbyMonitor.disable(context)
                    enabled = false
                    Toast.makeText(context, it.message ?: context.getString(R.string.privacy_save_failed), Toast.LENGTH_LONG).show()
                }
            busy = false
        }
    }

    val notifications = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        session.push?.requested = true
        if (granted && NotificationManagerCompat.from(context).areNotificationsEnabled()) finish()
        else { busy = false; problem = NearbyProblem.Notifications }
    }

    fun afterBackground() {
        if (!NearbyMonitor.hasBackground(context)) { busy = false; problem = NearbyProblem.Location; return }
        if (!NearbyMonitor.hasNotifications(context)) { notifications.launch(Manifest.permission.POST_NOTIFICATIONS); return }
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) { busy = false; problem = NearbyProblem.Notifications; return }
        finish()
    }

    val background = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { afterBackground() }

    fun afterForeground() {
        if (!NearbyMonitor.hasFine(context)) { busy = false; problem = NearbyProblem.Location; return }
        if (Build.VERSION.SDK_INT >= 29 && !NearbyMonitor.hasBackground(context)) { step = NearbyStep.BackgroundRationale; return }
        afterBackground()
    }

    val foreground = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { afterForeground() }

    fun turnOn() {
        busy = true
        if (mock) {
            // Modo de ejemplo: sin permisos ni geofences.
            NearbyMonitor.mockSetEnabled(context, true)
            enabled = true
            busy = false
            return
        }
        if (!NearbyMonitor.playServicesAvailable(context)) { busy = false; problem = NearbyProblem.PlayServices; return }
        if (!NearbyMonitor.hasFine(context)) {
            foreground.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION))
        } else {
            afterForeground()
        }
    }

    fun turnOff() {
        busy = true
        scope.launch {
            if (mock) NearbyMonitor.mockSetEnabled(context, false) else NearbyMonitor.disable(context)
            enabled = false
            runCatching { NearbyMonitor.saveSetting(context, false) }
                .onFailure { Toast.makeText(context, it.message ?: context.getString(R.string.privacy_save_failed), Toast.LENGTH_LONG).show() }
            busy = false
        }
    }

    SwitchRow(
        stringResource(R.string.nearby_toggle_title),
        stringResource(R.string.nearby_toggle_detail),
        checked = enabled,
        enabled = !busy,
    ) { on -> if (on) turnOn() else turnOff() }

    if (step == NearbyStep.BackgroundRationale) {
        ConfirmDialog(
            title = stringResource(R.string.nearby_bg_rationale_title),
            text = stringResource(R.string.nearby_bg_rationale_text),
            confirm = stringResource(R.string.nearby_continue),
            danger = false,
            dismiss = stringResource(R.string.nearby_not_now),
            onConfirm = {
                step = NearbyStep.Idle
                if (Build.VERSION.SDK_INT >= 29) background.launch(Manifest.permission.ACCESS_BACKGROUND_LOCATION) else afterBackground()
            },
            onDismiss = { step = NearbyStep.Idle; busy = false },
        )
    }

    problem?.let { p ->
        if (p == NearbyProblem.PlayServices) {
            LaunchedEffect(p) {
                Toast.makeText(context, context.getString(R.string.nearby_unavailable), Toast.LENGTH_LONG).show()
                problem = null
            }
            return@let
        }
        ConfirmDialog(
            title = stringResource(if (p == NearbyProblem.Notifications) R.string.nearby_need_notifications_title else R.string.nearby_need_location_title),
            text = stringResource(if (p == NearbyProblem.Notifications) R.string.nearby_need_notifications_text else R.string.nearby_need_location_text),
            confirm = stringResource(R.string.nearby_open_settings),
            danger = false,
            dismiss = stringResource(R.string.nearby_not_now),
            onConfirm = {
                problem = null
                val intent = if (p == NearbyProblem.Notifications) {
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                } else {
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null))
                }
                runCatching { context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
            },
            onDismiss = { problem = null },
        )
    }
}
