package com.spotmybrew.app.ui.screens

import android.Manifest
import android.content.Intent
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import com.spotmybrew.app.BuildConfig
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Push
import com.spotmybrew.app.data.UserSettings
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.ConfirmDialog
import com.spotmybrew.app.ui.components.LanguageOptions
import com.spotmybrew.app.ui.components.LinkRow
import com.spotmybrew.app.ui.components.RoundIconButton
import com.spotmybrew.app.ui.components.SectionLabel
import com.spotmybrew.app.ui.components.SettingsCard
import com.spotmybrew.app.ui.components.SettingsDivider
import com.spotmybrew.app.ui.components.SwitchRow
import kotlinx.coroutines.launch

/**
 * Configuración (Perfil → engrane): Idioma · Notificaciones (un switch por tipo) · Privacidad → Comentarios ·
 * Huella o rostro · Cuenta (cerrar sesión, legales, eliminar cuenta). Editar perfil se queda para foto y @usuario.
 */
@Composable
fun SettingsScreen(session: Session, nav: Nav) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var error by remember { mutableStateOf<String?>(null) }
    var deleting by remember { mutableStateOf(false) }
    // Se vuelve a leer al regresar de los ajustes de Android (permiso de notificaciones).
    var resumed by remember { mutableIntStateOf(0) }
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    LaunchedEffect(lifecycle) { lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) { resumed++ } }

    LaunchedEffect(Unit) { runCatching { session.loadSettings() }.onFailure { error = it.message } }

    fun update(next: UserSettings, comments: Boolean? = null, push: Map<String, Boolean>? = null) {
        scope.launch { runCatching { session.updateSettings(next, comments, push) }.onFailure { error = it.message } }
    }

    val askPermission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        scope.launch { session.pushPromptDone() }
    }

    ScreenList(spacing = 20.dp) {
        item {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                RoundIconButton(AppIcons.Back, stringResource(R.string.common_back)) { nav.back() }
                Box(Modifier.weight(1f).padding(start = 14.dp)) { ScreenTitle(stringResource(R.string.settings_title), size = 30) }
            }
        }
        error?.let { item { ErrorText(it) } }

        item {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                SectionLabel(stringResource(R.string.settings_language))
                LanguageOptions(session.languageCode) { code -> scope.launch { session.setLanguage(code) } }
            }
        }

        item {
            val settings = session.settings
            val push = session.push
            val needsPermission = remember(resumed) { push?.available == true && !push.permissionGranted }
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                SectionLabel(stringResource(R.string.settings_notifications))
                if (push != null && needsPermission) {
                    SettingsCard {
                        LinkRow(stringResource(R.string.settings_push_allow), stringResource(R.string.settings_push_allow_hint), color = Brand.Accent) {
                            if (Build.VERSION.SDK_INT >= 33 && !push.requested) {
                                push.requested = true
                                askPermission.launch(Manifest.permission.POST_NOTIFICATIONS)
                            } else {
                                // Ya se negó una vez: Android solo deja cambiarlo en sus ajustes.
                                context.startActivity(
                                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                                )
                            }
                        }
                    }
                }
                SettingsCard {
                    Push.prefs.forEachIndexed { i, pref ->
                        if (i > 0) SettingsDivider()
                        val on = settings?.let { Push.isOn(it.push, pref.key) } ?: true
                        SwitchRow(stringResource(pref.label), checked = on, enabled = settings != null) { want ->
                            val current = session.settings ?: return@SwitchRow
                            update(current.copy(push = Push.with(current.push, pref.key, want)), push = mapOf(pref.key to want))
                        }
                    }
                }
                if (push?.available != true) Text(stringResource(R.string.settings_push_unavailable), fontSize = 13.sp, color = Brand.Muted)
                // Contrato v9: solo en el teléfono (geofences); se guarda en `push.nearby`.
                SettingsCard { NearbyToggleRow(session) }
            }
        }

        item {
            val settings = session.settings
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                SectionLabel(stringResource(R.string.settings_privacy_section))
                // Contrato v10: cuenta privada y cuentas bloqueadas (viven en /v1/me, no en settings).
                PrivateAccountSection(session, nav)
                Text(stringResource(R.string.settings_comments_label), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted, modifier = Modifier.padding(start = 4.dp, top = 6.dp))
                SettingsCard {
                    SwitchRow(
                        stringResource(R.string.settings_comments_enable),
                        stringResource(R.string.settings_comments_hint),
                        checked = settings?.commentsEnabled ?: session.commentsEnabled,
                        enabled = settings != null,
                    ) { want ->
                        val current = session.settings ?: return@SwitchRow
                        update(current.copy(commentsEnabled = want), comments = want)
                    }
                }
            }
        }

        // Solo si el teléfono tiene huella o rostro (o ya estaba activo).
        if (session.biometricEnabled || com.spotmybrew.app.ui.Biometric.available(context)) item {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                SectionLabel(stringResource(R.string.settings_security))
                BiometricToggle(session, background = Brand.Card)
            }
        }

        item {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                SectionLabel(stringResource(R.string.settings_account))
                SettingsCard {
                    LinkRow(stringResource(R.string.profile_logout), color = Brand.Error) { scope.launch { session.logout() } }
                }
            }
        }
        item { AboutLinks(background = Brand.Card) }
        item { DangerZone { deleting = true } }
        item {
            Column(Modifier.fillMaxWidth().padding(top = 8.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                com.spotmybrew.app.ui.components.BrandLogo(36.dp, decorative = true)
                Text(
                    stringResource(R.string.settings_version, BuildConfig.VERSION_NAME, BuildConfig.VERSION_CODE),
                    fontSize = 12.sp, color = Brand.Faint, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth(),
                )
            }
        }
    }

    if (deleting) DeleteAccountDialog(session, onDismiss = { deleting = false })
}

/**
 * Pantalla previa al permiso de notificaciones (una vez, después de entrar). "Activar" pide POST_NOTIFICATIONS
 * (Android 13+); "Ahora no" la cierra y no vuelve a salir (se puede activar en Configuración).
 */
@Composable
fun PushPromptScreen(session: Session) {
    val scope = rememberCoroutineScope()
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        scope.launch { session.pushPromptDone() }
    }
    Box(
        Modifier
            .fillMaxSize()
            .background(Brand.Bg)
            .windowInsetsPadding(WindowInsets.safeDrawing)
            .padding(28.dp),
    ) {
        Column(Modifier.align(Alignment.Center), verticalArrangement = Arrangement.spacedBy(18.dp)) {
            Box(Modifier.size(72.dp).clip(CircleShape).background(Brand.Tint), contentAlignment = Alignment.Center) {
                Icon(AppIcons.Bell, null, tint = Brand.Accent, modifier = Modifier.size(34.dp))
            }
            Text(stringResource(R.string.push_prompt_title), style = Brand.display(40, tracking = -0.035, lineHeight = 1.0))
            Text(stringResource(R.string.push_prompt_text), fontSize = 16.sp, lineHeight = 1.5.em, color = Brand.Muted)
        }
        Column(Modifier.align(Alignment.BottomCenter), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            PrimaryButton(stringResource(R.string.push_prompt_allow)) {
                if (Build.VERSION.SDK_INT >= 33) {
                    session.push?.requested = true
                    ask.launch(Manifest.permission.POST_NOTIFICATIONS)
                }
                else scope.launch { session.pushPromptDone() }
            }
            TextButton(onClick = { scope.launch { session.pushPromptDone() } }, modifier = Modifier.fillMaxWidth()) {
                Text(stringResource(R.string.push_prompt_later), fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Brand.Ink)
            }
        }
    }
}

/** Contrato v10: "Cuenta privada" (PATCH /v1/me), "Solicitudes (N)" y la fila "Cuentas bloqueadas". */
@Composable
private fun PrivateAccountSection(session: Session, nav: Nav) {
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    var saving by remember { mutableStateOf(false) }
    var confirmingPublic by remember { mutableStateOf(false) }

    fun save(on: Boolean) {
        saving = true
        scope.launch {
            runCatching { session.setPrivate(on) }
                .onFailure { android.widget.Toast.makeText(context, it.message ?: context.getString(R.string.privacy_save_failed), android.widget.Toast.LENGTH_LONG).show() }
            saving = false
        }
    }

    SettingsCard {
        SwitchRow(
            stringResource(R.string.privacy_private_account),
            stringResource(R.string.privacy_private_detail),
            checked = session.isPrivate,
            enabled = !saving,
        ) { on ->
            if (com.spotmybrew.app.data.PrivacyRules.confirmMakingPublic(on, session.pendingFollowRequests)) confirmingPublic = true else save(on)
        }
    }
    if (session.isPrivate && com.spotmybrew.app.data.PrivacyRules.showRequestsEntry(session.pendingFollowRequests)) {
        FollowRequestsEntry(session.pendingFollowRequests) { nav.followRequests() }
    }
    SettingsCard {
        LinkRow(stringResource(R.string.privacy_blocked_accounts)) { nav.blockedAccounts() }
    }
    if (confirmingPublic) {
        ConfirmDialog(
            title = stringResource(R.string.privacy_make_public_title),
            text = androidx.compose.ui.res.pluralStringResource(R.plurals.privacy_approve_all, session.pendingFollowRequests, session.pendingFollowRequests),
            confirm = stringResource(R.string.privacy_make_public),
            danger = false,
            onConfirm = { confirmingPublic = false; save(false) },
            onDismiss = { confirmingPublic = false },
        )
    }
}
