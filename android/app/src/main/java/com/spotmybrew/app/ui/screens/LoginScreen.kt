package com.spotmybrew.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.LocalCafe
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.Session
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.PrimaryButton
import kotlinx.coroutines.launch

/** 1 · Entrar: email → código de 6 dígitos. */
@Composable
fun LoginScreen(session: Session) {
    val scope = rememberCoroutineScope()
    var email by remember { mutableStateOf("") }
    var code by remember { mutableStateOf("") }
    var sent by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    fun run(block: suspend () -> Unit) {
        if (busy) return
        scope.launch {
            busy = true
            error = null
            runCatching { block() }.onFailure { error = it.message }
            busy = false
        }
    }

    fun verify() = run { session.signedIn(session.client.verify(email.trim(), code)) }

    Column(
        Modifier.fillMaxSize().background(Brand.Bg).verticalScroll(rememberScrollState()).padding(horizontal = 28.dp, vertical = 72.dp),
        verticalArrangement = Arrangement.spacedBy(24.dp),
    ) {
        Box(Modifier.size(64.dp).background(Brand.Accent, RoundedCornerShape(18.dp)), contentAlignment = Alignment.Center) {
            Icon(Icons.Filled.LocalCafe, null, tint = Brand.OnAccent, modifier = Modifier.size(34.dp))
        }
        Text("SpotMyBrew", style = Brand.display(22).copy(color = Brand.Accent))
        Text("Califica cada café que te tomas", style = Brand.display(34))
        Text(
            if (sent) "Te mandamos un código de 6 dígitos a $email." else "Entra con tu email. Te mandamos un código, sin contraseñas.",
            color = Brand.Muted, fontSize = 16.sp,
        )

        if (!sent) {
            OutlinedTextField(
                value = email, onValueChange = { email = it }, label = { Text("Tu email") }, singleLine = true,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email),
                modifier = Modifier.fillMaxWidth(),
            )
        } else {
            OutlinedTextField(
                value = code,
                onValueChange = { value ->
                    code = value.filter(Char::isDigit).take(6)
                    if (code.length == 6) verify()
                },
                label = { Text("Código de 6 dígitos") }, singleLine = true,
                textStyle = TextStyle(fontSize = 24.sp, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center, letterSpacing = 8.sp),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword),
                modifier = Modifier.fillMaxWidth(),
            )
            TextButton(onClick = { sent = false; code = "" }) { Text("Cambiar email o reenviar código", color = Brand.Accent) }
        }

        ErrorText(error)

        PrimaryButton(
            text = if (busy) "Un momento…" else if (sent) "Entrar" else "Mandarme el código",
            enabled = !busy && (if (sent) code.length == 6 else email.contains("@")),
        ) {
            if (sent) verify() else run {
                session.client.requestCode(email.trim())
                sent = true
            }
        }
    }
}

/** Primera vez: elegir @usuario. */
@Composable
fun UsernameScreen(session: Session) {
    val scope = rememberCoroutineScope()
    var username by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    Column(
        Modifier.fillMaxSize().background(Brand.Bg).padding(28.dp).padding(top = 48.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        Text("Elige tu @usuario", style = Brand.display(34))
        Text("Así te van a encontrar tus amigos.", color = Brand.Muted)
        OutlinedTextField(
            value = username,
            onValueChange = { v -> username = v.lowercase().filter { it in 'a'..'z' || it.isDigit() || it == '_' }.take(20) },
            placeholder = { Text("tu_usuario") }, singleLine = true, modifier = Modifier.fillMaxWidth(),
        )
        Text("De 3 a 20 letras, números o guion bajo.", color = Brand.Muted, fontSize = 13.sp)
        ErrorText(error)
        PrimaryButton(if (busy) "Guardando…" else "Listo", enabled = !busy && username.length >= 3) {
            scope.launch {
                busy = true
                runCatching {
                    session.client.call {
                        session.client.api.updateMe(kotlinx.serialization.json.buildJsonObject { put("username", kotlinx.serialization.json.JsonPrimitive(username)) })
                    }
                }.onSuccess { session.signedIn(it) }.onFailure { error = it.message }
                busy = false
            }
        }
    }
}
