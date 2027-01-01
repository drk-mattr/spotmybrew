package com.spotmybrew.app.ui.screens

import com.spotmybrew.app.R
import androidx.compose.ui.res.stringResource
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.material.icons.filled.Celebration
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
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
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.Session
import com.spotmybrew.app.ui.Biometric
import androidx.compose.ui.platform.LocalContext
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Inter
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.BrandHeader
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject

/**
 * 0 · Primer arranque: elegir idioma antes del correo. Viene preseleccionado el del sistema (si lo soportamos)
 * y tocar uno cambia la app al instante para verla ya en ese idioma.
 */
@Composable
fun LanguageScreen(session: Session) {
    val scope = rememberCoroutineScope()
    val current = session.languageCode
    Box(Modifier.fillMaxSize().background(Brand.Bg)) {
        LatteHero(Modifier.align(Alignment.TopEnd).offset(x = 150.dp, y = (-190).dp))
        Column(
            Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing).verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.SpaceBetween,
        ) {
            BrandHeader(Modifier.padding(start = 28.dp, end = 28.dp, top = 20.dp))
            Column(
                Modifier.padding(start = 28.dp, end = 28.dp, top = 48.dp, bottom = 32.dp),
                verticalArrangement = Arrangement.spacedBy(24.dp),
            ) {
                Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                    Text(stringResource(R.string.lang_kicker), fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, letterSpacing = 0.14.em, color = Brand.Accent)
                    Text(stringResource(R.string.lang_title), style = Brand.display(46, tracking = -0.035))
                    Text(stringResource(R.string.lang_subtitle), fontSize = 16.sp, lineHeight = 1.5.em, color = Brand.Muted)
                }
                com.spotmybrew.app.ui.components.LanguageOptions(current) { code -> scope.launch { session.setLanguage(code) } }
                PrimaryButton(stringResource(R.string.lang_continue)) { session.languageChosen() }
            }
        }
    }
}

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

    val context = LocalContext.current
    fun verify() = run {
        // Contrato v8: si llegaste por un link de invitación, se manda quién te invitó.
        val me = session.client.verify(email.trim(), code, session.inviteRef)
        session.inviteRefs?.clear()
        session.inviteRef = null
        session.afterEmailLogin(me, Biometric.available(context))
    }
    fun send() = run {
        session.client.requestCode(email.trim())
        sent = true
    }

    Box(Modifier.fillMaxSize().background(Brand.Bg)) {
        LatteHero(Modifier.align(Alignment.TopEnd).offset(x = 150.dp, y = (-190).dp))

        // Marca arriba y el contenido anclado abajo; si no cabe (teclado abierto), hace scroll.
        BoxWithConstraints(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing).imePadding()) {
            val viewport = maxHeight
            Column(
                Modifier.fillMaxSize().verticalScroll(rememberScrollState()).heightIn(min = viewport),
                verticalArrangement = Arrangement.SpaceBetween,
            ) {
                BrandHeader(Modifier.padding(start = 28.dp, end = 28.dp, top = 20.dp))

                Column(
                    Modifier.padding(start = 28.dp, end = 28.dp, top = 48.dp, bottom = 32.dp),
                    verticalArrangement = Arrangement.spacedBy(24.dp),
                ) {
                    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                        Text(stringResource(R.string.login_kicker), fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, letterSpacing = 0.14.em, color = Brand.Accent)
                        Text(stringResource(R.string.login_headline), style = Brand.display(52, tracking = -0.035))
                        Text(stringResource(R.string.login_subtitle), fontSize = 16.sp, lineHeight = 1.5.em, color = Brand.Muted)
                    }

                    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        session.inviteRef?.let { InvitedByChip(it) }
                        val emailLabel = stringResource(R.string.login_email_label)
                        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text(emailLabel, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted)
                            BasicTextField(
                                value = email,
                                onValueChange = {
                                    email = it.trim()
                                    if (sent) { sent = false; code = "" }
                                },
                                singleLine = true,
                                textStyle = TextStyle(fontFamily = Inter, fontSize = 17.sp, color = Brand.Ink),
                                cursorBrush = SolidColor(Brand.Accent),
                                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email, imeAction = ImeAction.Send),
                                keyboardActions = KeyboardActions(onSend = { if (email.contains("@")) send() }),
                                modifier = Modifier.fillMaxWidth().semantics { contentDescription = emailLabel },
                                decorationBox = { inner ->
                                    Box(
                                        Modifier
                                            .fillMaxWidth()
                                            .height(56.dp)
                                            .background(Brand.Card, RoundedCornerShape(16.dp))
                                            .border(1.dp, Brand.Line, RoundedCornerShape(16.dp))
                                            .padding(horizontal = 18.dp),
                                        contentAlignment = Alignment.CenterStart,
                                    ) { inner() }
                                },
                            )
                        }
                        if (sent) {
                            CodeBoxes(code) { value ->
                                code = value
                                if (code.length == 6) verify()
                            }
                        }
                    }

                    if (error != null) ErrorText(error) else session.loginNotice?.let { ErrorText(it) }

                    PrimaryButton(
                        text = stringResource(if (busy) R.string.login_wait else R.string.login_enter),
                        enabled = !busy && (if (sent) code.length == 6 else email.contains("@")),
                        trailingIcon = if (busy) null else AppIcons.Arrow,
                    ) { if (sent) verify() else send() }

                    Text(
                        stringResource(R.string.login_no_passwords),
                        fontSize = 13.sp, color = Brand.Muted, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth(),
                    )
                    if (sent) {
                        TextButton(onClick = { code = ""; send() }, modifier = Modifier.align(Alignment.CenterHorizontally)) {
                            Text(stringResource(R.string.login_resend), color = Brand.Accent, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                        }
                    }
                }
            }
        }
    }
}

/** 6 cuadros del código; los llenos con borde naranja. */
@Composable
private fun CodeBoxes(code: String, onChange: (String) -> Unit) {
    // Al aparecer, el foco pasa al código para que lo que escribas no caiga en el email.
    val focus = remember { FocusRequester() }
    LaunchedEffect(Unit) { focus.requestFocus() }
    val codeLabel = stringResource(R.string.login_code_label)
    BasicTextField(
        value = code,
        onValueChange = { onChange(it.filter(Char::isDigit).take(6)) },
        singleLine = true,
        cursorBrush = SolidColor(Color.Transparent),
        textStyle = TextStyle(color = Color.Transparent),
        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword),
        modifier = Modifier.fillMaxWidth().focusRequester(focus).semantics { contentDescription = codeLabel },
        decorationBox = { _ ->
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                repeat(6) { i ->
                    val digit = code.getOrNull(i)
                    val filled = digit != null
                    val shape = RoundedCornerShape(14.dp)
                    Box(
                        Modifier
                            .weight(1f)
                            .height(56.dp)
                            .background(Brand.Card, shape)
                            .border(if (filled) 1.5.dp else 1.dp, if (filled) Brand.Accent else Brand.Line, shape),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(digit?.toString() ?: "", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Brand.Ink)
                    }
                }
            }
        },
    )
}

private val heartOuter = PathParser().parsePathString("M100 146C56 116 58 76 82 73c11-1 18 8 18 15 0-7 7-16 18-15 24 3 26 43-18 73z").toPath()
private val heartInner = PathParser().parsePathString("M100 128c-24-17-23-38-10-40 6 0 10 5 10 9 0-4 4-9 10-9 13 2 14 23-10 40z").toPath()

/** Latte con arte de corazón (placeholder de hero-latte.jpg), 440 dp, saliendo por la esquina. */
@Composable
private fun LatteHero(modifier: Modifier = Modifier, size: Dp = 440.dp) {
    Canvas(modifier.requiredSize(size)) {
        val k = this.size.minDimension / 200f
        scale(k, pivot = Offset.Zero) {
            val c = Offset(100f, 100f)
            drawCircle(Color(0xFF2A211B), 98f, c)
            drawCircle(Color(0xFFE9DCCB), 86f, c)
            drawCircle(Color(0xFF5A2F17), 72f, c)
            drawCircle(Color(0xFF9A5A2B), 66f, c)
            drawPath(heartOuter, Color(0xFFF3E3CC))
            drawPath(heartInner, Color(0xFF9A5A2B))
        }
    }
}

/** Primera vez: elegir @usuario. */
@Composable
fun UsernameScreen(session: Session) {
    val scope = rememberCoroutineScope()
    // Sugerencia: el @usuario automático que el API le puso al crear la cuenta.
    var username by remember { mutableStateOf(session.username ?: "") }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    Column(
        Modifier.fillMaxSize().background(Brand.Bg).windowInsetsPadding(WindowInsets.safeDrawing).imePadding().padding(28.dp).padding(top = 24.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        Text(stringResource(R.string.login_choose_username), style = Brand.display(40, tracking = -0.035))
        Text(stringResource(R.string.login_choose_username_sub), color = Brand.Muted, fontSize = 16.sp)
        UsernameField(username) { username = it }
        Text(stringResource(R.string.login_username_hint), color = Brand.Muted, fontSize = 13.sp)
        ErrorText(error)
        Spacer(Modifier.weight(1f))
        PrimaryButton(stringResource(if (busy) R.string.profile_saving else R.string.login_done), enabled = !busy && username.length >= 3) {
            scope.launch {
                busy = true
                runCatching { session.client.call { session.client.api.updateMe(buildJsonObject { put("username", JsonPrimitive(username)) }) } }
                    .onSuccess { session.signedIn(it) }
                    .onFailure { error = it.message }
                busy = false
            }
        }
    }
}

/** Campo de @usuario con el estilo de los inputs de Night Roast. */
@Composable
fun UsernameField(value: String, onChange: (String) -> Unit) {
    val fieldLabel = stringResource(R.string.login_username_label)
    BasicTextField(
        value = value,
        onValueChange = { v -> onChange(v.lowercase().filter { it in 'a'..'z' || it.isDigit() || it == '_' }.take(20)) },
        singleLine = true,
        textStyle = TextStyle(fontFamily = Inter, fontSize = 17.sp, color = Brand.Ink),
        cursorBrush = SolidColor(Brand.Accent),
        modifier = Modifier.fillMaxWidth().semantics { contentDescription = fieldLabel },
        decorationBox = { inner ->
            Row(
                Modifier
                    .fillMaxWidth()
                    .height(56.dp)
                    .background(Brand.Card, RoundedCornerShape(16.dp))
                    .border(1.dp, Brand.Line, RoundedCornerShape(16.dp))
                    .padding(horizontal = 18.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text("@", fontSize = 17.sp, color = Brand.Muted)
                Box(Modifier.weight(1f)) {
                    if (value.isEmpty()) Text(stringResource(R.string.login_username_placeholder), fontSize = 17.sp, color = Brand.Faint)
                    inner()
                }
            }
        },
    )
}

/** Contrato v8: "Te invitó @x" arriba del correo cuando llegaste por un link de invitación. */
@Composable
private fun InvitedByChip(username: String) {
    Row(
        Modifier
            .height(34.dp)
            .background(Brand.Card, RoundedCornerShape(17.dp))
            .padding(horizontal = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        androidx.compose.material3.Icon(androidx.compose.material.icons.Icons.Filled.Celebration, null, tint = Brand.Star, modifier = Modifier.size(15.dp))
        Text(stringResource(R.string.login_invited_by, username), fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Brand.Ink)
    }
}
