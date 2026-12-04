package com.spotmybrew.app.ui.screens

import com.spotmybrew.app.R
import androidx.compose.ui.res.stringResource
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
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
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.Session
import com.spotmybrew.app.ui.Biometric
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.AppIcons

/** Bloqueo: la marca, "Entrar con huella o rostro" (se abre solo una vez) y "Usar mi correo". */
@Composable
fun LockScreen(session: Session) {
    val context = LocalContext.current
    var error by remember { mutableStateOf<String?>(null) }

    fun unlock() {
        val activity = Biometric.activity(context) ?: return
        error = null
        Biometric.unlock(activity, session) { error = it }
    }
    LaunchedEffect(Unit) { unlock() }

    Box(Modifier.fillMaxSize().background(Brand.Bg)) {
        Column(
            Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing).padding(horizontal = 28.dp, vertical = 24.dp),
            verticalArrangement = Arrangement.spacedBy(20.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Box(Modifier.size(12.dp).background(Brand.Accent, CircleShape))
                Text("SpotMyBrew", style = Brand.display(20, tracking = -0.02, lineHeight = 1.0))
            }
            Spacer(Modifier.weight(1f))
            Box(Modifier.size(88.dp).background(Brand.Tint, CircleShape), contentAlignment = Alignment.Center) {
                Icon(AppIcons.Cup, null, tint = Brand.Accent, modifier = Modifier.size(44.dp))
            }
            Text(stringResource(R.string.lock_title), style = Brand.display(44, tracking = -0.035))
            Text(
                stringResource(R.string.lock_text),
                fontSize = 16.sp, lineHeight = 1.5.em, color = Brand.Muted,
            )
            Spacer(Modifier.weight(1f))
            ErrorText(error)
            PrimaryButton(stringResource(R.string.bio_label)) { unlock() }
            TextButton(onClick = { session.useEmailInstead() }, modifier = Modifier.fillMaxWidth()) {
                Text(stringResource(R.string.lock_use_email), fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Brand.Ink)
            }
        }
    }
}
