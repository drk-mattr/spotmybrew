package com.spotmybrew.app.ui.screens

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.input.KeyboardCapitalization
import com.spotmybrew.app.data.DELETE_CONFIRM_WORD
import com.spotmybrew.app.data.ReportTarget
import com.spotmybrew.app.data.deleteConfirmed
import com.spotmybrew.app.ui.Inter
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.BellButton
import com.spotmybrew.app.ui.components.RoundIconButton
import com.spotmybrew.app.ui.components.CheckinMenu
import com.spotmybrew.app.ui.components.LikeButton
import com.spotmybrew.app.ui.components.ConfirmDialog
import com.spotmybrew.app.ui.components.MenuAction
import com.spotmybrew.app.ui.components.OverflowMenu
import com.spotmybrew.app.ui.components.RatingNumber
import com.spotmybrew.app.ui.components.ReportSheet
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.Session
import com.spotmybrew.app.ui.Biometric
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.User
import com.spotmybrew.app.data.Favorites
import com.spotmybrew.app.data.FavoriteKey
import com.spotmybrew.app.data.FavoriteType
import com.spotmybrew.app.ui.components.BookmarkButton
import com.spotmybrew.app.ui.components.PillToggle
import androidx.compose.runtime.saveable.rememberSaveable
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.Avatar
import com.spotmybrew.app.ui.components.CafeRow
import com.spotmybrew.app.ui.components.CheckinCard
import com.spotmybrew.app.ui.components.PhotoGrid
import com.spotmybrew.app.ui.components.PhotoItem
import com.spotmybrew.app.ui.components.SectionLabel
import kotlinx.coroutines.launch
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import com.spotmybrew.app.data.Me
import com.spotmybrew.app.data.Photos
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject

/** 8 · Perfil (propio si `username` es null). */
@Composable
fun ProfileScreen(session: Session, nav: Nav, username: String?) {
    val scope = rememberCoroutineScope()
    val resolved = username ?: session.username
    val isMe = resolved == session.username
    var user by remember { mutableStateOf<User?>(null) }
    var history by remember { mutableStateOf<List<Checkin>>(emptyList()) }
    var historyNext by remember { mutableStateOf<Int?>(null) }
    var error by remember { mutableStateOf<String?>(null) }
    var editing by remember { mutableStateOf(false) }
    var reporting by remember { mutableStateOf(false) }
    var confirmBlock by remember { mutableStateOf(false) }
    var confirmBan by remember { mutableStateOf(false) }
    var favorites by remember { mutableStateOf<Favorites?>(null) }
    var favoriteDrinks by rememberSaveable { mutableStateOf(false) }

    suspend fun load(name: String) {
        runCatching {
            session.client.call {
                user = session.client.api.user(name)
                val page = session.client.api.userCheckins(name)
                history = page.items
                historyNext = page.nextBefore
                // Favoritos: privados, solo en mi perfil.
                if (isMe) favorites = runCatching { session.client.api.favorites() }.getOrNull()
            }
        }.onSuccess { error = null }.onFailure { error = it.message }
    }

    /** Siguiente página de calificaciones (al llegar a la última tarjeta). */
    suspend fun loadMore(name: String) {
        val before = historyNext ?: return
        runCatching { session.client.call { session.client.api.userCheckins(name, before) } }
            .onSuccess { page ->
                history = history + page.items.filter { new -> history.none { it.id == new.id } }
                historyNext = page.nextBefore
            }
            .onFailure { error = it.message }
    }

    /** Bloquea o desbloquea y vuelve a cargar el perfil (el API deja de seguirse en ambos sentidos). */
    fun setBlocked(name: String, block: Boolean) {
        scope.launch {
            runCatching { session.client.call { if (block) session.client.api.block(name) else session.client.api.unblock(name) } }
                .onSuccess { user = it; load(name) }
                .onFailure { error = it.message }
        }
    }

    LaunchedEffect(resolved) {
        val name = resolved ?: return@LaunchedEffect
        load(name)
    }

    ScreenList(spacing = 20.dp) {
        error?.let { item { ErrorText(it) } }
        if (isMe) item {
            // Arriba a la derecha: buscar personas y la campana de avisos.
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp, Alignment.End)) {
                RoundIconButton(AppIcons.People, "Buscar personas") { nav.people() }
                BellButton(session.unread) { nav.notifications() }
            }
        }
        val u = user ?: return@ScreenList
        item {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                // Tu foto: tocarla abre "Editar perfil", donde se cambia (Tomar foto / Elegir foto / Quitar foto).
                Box(Modifier.clickable(onClickLabel = "Cambiar foto de perfil") { editing = true }) {
                    Avatar(u.displayName ?: u.username, u.avatarUrl, size = 76.dp, own = true)
                    Box(
                        Modifier.align(Alignment.BottomEnd).size(28.dp).clip(CircleShape)
                            .background(Brand.Card).border(2.dp, Brand.Bg, CircleShape),
                        contentAlignment = Alignment.Center,
                    ) { Icon(AppIcons.Camera, null, tint = Brand.Accent, modifier = Modifier.size(14.dp)) }
                }
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(u.displayName ?: u.username.orEmpty(), style = Brand.display(30, tracking = -0.03, lineHeight = 1.0))
                    Text(u.handle, fontSize = 15.sp, color = Brand.Muted)
                }
                if (isMe) {
                    SmallPill("Editar") { editing = true }
                } else if (u.blocked == true) {
                    SmallPill("Desbloquear") { u.username?.let { setBlocked(it, block = false) } }
                } else {
                    val following = u.following == true
                    SmallPill(if (following) "Siguiendo" else "Seguir", accent = !following) {
                        scope.launch {
                            val name = u.username ?: return@launch
                            runCatching { session.client.call { if (following) session.client.api.unfollow(name) else session.client.api.follow(name) } }
                                .onSuccess { user = it }
                                .onFailure { error = it.message }
                        }
                    }
                }
                if (!isMe && u.username != null) {
                    OverflowMenu(
                        "Más opciones",
                        listOf(
                            MenuAction("Reportar") { reporting = true },
                            if (u.blocked == true) MenuAction("Desbloquear") { setBlocked(u.username, block = false) }
                            else MenuAction("Bloquear", danger = true) { confirmBlock = true },
                        ) + if (session.admin) listOf(MenuAction("Banear (admin)", danger = true) { confirmBan = true }) else emptyList(),
                        size = 40.dp,
                        background = Brand.Card,
                    )
                }
            }
        }
        item {
            StatsCard(u) { followers -> u.username?.let { name -> if (u.blocked != true) nav.follows(name, followers) } }
        }
        if (isMe && session.admin) item { AdminEntry { nav.admin() } }
        // Si lo bloqueaste no mostramos sus fotos ni su historial.
        val shown = if (u.blocked == true) emptyList() else history
        item {
            PhotoGrid(
                if (isMe) "Tus fotos" else "Fotos",
                shown.filter { it.photoUrl != null }.map { c ->
                    PhotoItem(url = c.photoUrl!!, description = "foto en ${c.cafe.name}", caption = "${c.cafe.name} · ★ ${Format.rating(c.rating)}", checkin = c)
                },
                max = 9,
            )
        }
        if (isMe) item {
            FavoritesSection(session, nav, favorites, favoriteDrinks) { favoriteDrinks = it }
        }
        item { SectionLabel(if (isMe) "Tus calificaciones" else "Calificaciones") }
        if (u.blocked == true) item { MutedText("Bloqueaste a ${u.handle}. No verás sus check-ins ni avisos.") }
        else if (shown.isEmpty()) item { MutedText(if (isMe) "Aún no calificas ningún lugar." else "Aún no tiene check-ins.") }
        // Sus calificaciones con las mismas tarjetas del feed (foto, bebida, nota, likes y ⋯).
        items(shown, key = { "checkin-${it.id}" }) { c ->
            CheckinCard(c, onUser = { name -> if (name != u.username) nav.user(name) }, onCafe = nav::cafe, likes = { LikeButton(session, c, nav::likes) }) {
                CheckinMenu(session, c) { history = history - c }
            }
            if (c == shown.last()) LaunchedEffect(c.id) { u.username?.let { loadMore(it) } }
        }
    }

    if (editing) {
        EditProfileSheet(
            session = session,
            current = user?.username.orEmpty(),
            onAvatar = { me ->
                session.signedIn(me)
                user = user?.copy(avatarUrl = me.avatarUrl)
            },
            onSaved = { me ->
                session.signedIn(me)
                user = user?.copy(username = me.username, displayName = me.displayName, avatarUrl = me.avatarUrl)
                editing = false
            },
            onDismiss = { editing = false },
        )
    }

    val u = user
    if (reporting && u != null) {
        ReportSheet(session, ReportTarget.UserTarget(u.id), "Reportar a ${u.handle}") { reporting = false }
    }
    if (confirmBlock && u?.username != null) {
        ConfirmDialog(
            title = "¿Bloquear a ${u.handle}?",
            text = "Ya no verás sus check-ins ni sus avisos, y dejarán de seguirse entre ustedes. " +
                "No podrá seguirte mientras esté bloqueado. No le avisamos y puedes desbloquearlo cuando quieras.",
            confirm = "Bloquear",
            onConfirm = { confirmBlock = false; setBlocked(u.username, block = true) },
            onDismiss = { confirmBlock = false },
        )
    }
    if (confirmBan && u?.username != null) {
        val context = LocalContext.current
        ConfirmDialog(
            title = "¿Banear a ${u.handle}?",
            text = "No podrá entrar y su contenido desaparece de feeds, búsquedas y lugares. Puedes quitar el baneo desde Admin.",
            confirm = "Banear",
            onConfirm = {
                confirmBan = false
                scope.launch {
                    runCatching { session.client.call { session.client.api.adminBan(u.username) } }
                        .onSuccess { Toast.makeText(context, "${u.handle} fue baneado.", Toast.LENGTH_LONG).show() }
                        .onFailure { error = it.message }
                }
            },
            onDismiss = { confirmBan = false },
        )
    }
}

/** Entrada al panel de admin (solo si `me.admin`). */
@Composable
private fun AdminEntry(onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(Brand.Card)
            .clickable(onClickLabel = "Abrir el panel de admin", onClick = onClick)
            .padding(horizontal = 18.dp, vertical = 16.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text("Admin", fontSize = 16.sp, fontWeight = FontWeight.Bold)
            Text("Reportes, reclamos, usuarios y lugares", fontSize = 13.sp, color = Brand.Muted)
        }
        Icon(AppIcons.Arrow, null, tint = Brand.Accent, modifier = Modifier.size(18.dp))
    }
}

/** Tarjeta de stats: lugares descubiertos en grande + check-ins, siguiendo y seguidores. */
@Composable
private fun StatsCard(u: User, onFollows: (followers: Boolean) -> Unit) {
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp)).background(Brand.Card).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("${u.cafesCount}", style = Brand.display(72, tracking = -0.05, lineHeight = 0.85, color = Brand.Accent))
            Text(
                if (u.cafesCount == 1) "lugar\ndescubierto" else "lugares\ndescubiertos",
                style = Brand.display(20, tracking = 0.0, lineHeight = 1.1),
            )
        }
        HorizontalDivider(color = Brand.Line, thickness = 1.dp)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf(u.checkinsCount to "Check-ins", u.followingCount to "Siguiendo", u.followersCount to "Seguidores").forEach { (n, label) ->
                val open: (() -> Unit)? = when (label) {
                    "Siguiendo" -> { { onFollows(false) } }
                    "Seguidores" -> { { onFollows(true) } }
                    else -> null
                }
                Column(
                    Modifier
                        .weight(1f)
                        .clip(RoundedCornerShape(12.dp))
                        .then(if (open != null) Modifier.clickable(onClickLabel = "Ver $label", onClick = open) else Modifier),
                    verticalArrangement = Arrangement.spacedBy(2.dp),
                ) {
                    Text("$n", style = Brand.display(24, tracking = 0.0, lineHeight = 1.1))
                    Text(label, fontSize = 12.sp, color = Brand.Muted)
                }
            }
        }
    }
}

/** Píldora de 40 dp ("Editar", "Seguir"). */
@Composable
private fun SmallPill(text: String, accent: Boolean = false, onClick: () -> Unit) {
    Box(
        Modifier
            .height(40.dp)
            .clip(RoundedCornerShape(20.dp))
            .background(if (accent) Brand.Accent else Brand.Card)
            .clickable(onClick = onClick)
            .padding(horizontal = 16.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(text, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = if (accent) Brand.OnAccent else Brand.Ink)
    }
}

/** Hoja "Editar": cambiar @usuario (PATCH /v1/me), cerrar sesión, enlaces legales y eliminar la cuenta. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun EditProfileSheet(
    session: Session,
    current: String,
    onAvatar: (com.spotmybrew.app.data.Me) -> Unit,
    onSaved: (com.spotmybrew.app.data.Me) -> Unit,
    onDismiss: () -> Unit,
) {
    val scope = rememberCoroutineScope()
    var username by remember { mutableStateOf(current) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var deleting by remember { mutableStateOf(false) }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Brand.Card,
        contentColor = Brand.Ink,
    ) {
        Column(
            Modifier
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp)
                .padding(bottom = 24.dp)
                .navigationBarsPadding()
                .imePadding(),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Editar perfil", style = Brand.display(28, tracking = -0.03, lineHeight = 1.0), modifier = Modifier.weight(1f))
                // Regresar sin tener que deslizar la hoja hacia abajo.
                RoundIconButton(AppIcons.Close, "Cerrar", background = Brand.Bg, onClick = onDismiss)
            }
            AvatarEditor(session, onAvatar)
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("Tu @usuario", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted)
                UsernameField(username) { username = it }
                Text("De 3 a 20 letras, números o guion bajo.", color = Brand.Muted, fontSize = 13.sp)
            }
            ErrorText(error)
            PrimaryButton(if (busy) "Guardando…" else "Guardar", enabled = !busy && username.length >= 3 && username != current) {
                scope.launch {
                    busy = true
                    error = null
                    runCatching { session.client.call { session.client.api.updateMe(buildJsonObject { put("username", JsonPrimitive(username)) }) } }
                        .onSuccess(onSaved)
                        .onFailure { error = it.message }
                    busy = false
                }
            }
            BiometricToggle(session)
            TextButton(onClick = { scope.launch { session.logout() } }, modifier = Modifier.align(Alignment.CenterHorizontally)) {
                Text("Cerrar sesión", color = Brand.Error, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
            }
            AboutLinks()
            DangerZone { deleting = true }
        }
    }

    if (deleting) {
        DeleteAccountDialog(session, onDismiss = { deleting = false })
    }
}

/** Páginas legales y de soporte en la web. */
val LegalLinks = listOf(
    "Privacidad" to "https://spotmybrew.com/privacidad",
    "Términos" to "https://spotmybrew.com/terminos",
    "Soporte" to "https://spotmybrew.com/soporte",
)

/** "Acerca de": Privacidad, Términos y Soporte abren la web. */
@Composable
private fun AboutLinks() {
    val uri = LocalUriHandler.current
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        SectionLabel("Acerca de")
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(Brand.Bg)) {
            LegalLinks.forEachIndexed { i, (label, url) ->
                if (i > 0) HorizontalDivider(color = Brand.Line, thickness = 1.dp, modifier = Modifier.padding(horizontal = 16.dp))
                Row(
                    Modifier
                        .fillMaxWidth()
                        .height(52.dp)
                        .clickable(onClickLabel = "Abrir $label en el navegador") { runCatching { uri.openUri(url) } }
                        .padding(horizontal = 16.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(label, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
                    Icon(AppIcons.Arrow, null, tint = Brand.Muted, modifier = Modifier.size(18.dp))
                }
            }
        }
    }
}

/** Zona de peligro: explica qué se borra y abre la confirmación. */
@Composable
private fun DangerZone(onDelete: () -> Unit) {
    val shape = RoundedCornerShape(20.dp)
    Column(
        Modifier.fillMaxWidth().clip(shape).border(1.dp, Brand.Error.copy(alpha = 0.45f), shape).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Text("Eliminar mi cuenta", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = Brand.Error)
        Text(
            "Se borran tu perfil, tus calificaciones, tus fotos, a quién sigues y quién te sigue, y tus avisos. " +
                "Los lugares que diste de alta se quedan, pero sin tu nombre. No se puede deshacer.",
            fontSize = 14.sp, color = Brand.InkSoft, lineHeight = 20.sp,
        )
        Box(
            Modifier
                .height(44.dp)
                .clip(RoundedCornerShape(22.dp))
                .background(Brand.Error.copy(alpha = 0.14f))
                .clickable(onClick = onDelete)
                .semantics { role = Role.Button }
                .padding(horizontal = 18.dp),
            contentAlignment = Alignment.Center,
        ) {
            Text("Eliminar mi cuenta", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Brand.Error)
        }
    }
}

/** Confirmación: hay que escribir ELIMINAR; luego DELETE /v1/me y cierre de sesión local. */
@Composable
private fun DeleteAccountDialog(session: Session, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var typed by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    ConfirmDialog(
        title = "¿Eliminar tu cuenta?",
        text = "Se borra todo para siempre y no se puede deshacer. Escribe $DELETE_CONFIRM_WORD para confirmar.",
        confirm = if (busy) "Eliminando…" else "Eliminar",
        confirmEnabled = !busy && deleteConfirmed(typed),
        onConfirm = {
            scope.launch {
                busy = true
                error = null
                runCatching { session.deleteAccount() }
                    .onSuccess { Toast.makeText(context, "Tu cuenta se eliminó.", Toast.LENGTH_LONG).show() }
                    .onFailure { error = it.message; busy = false }
            }
        },
        onDismiss = { if (!busy) onDismiss() },
    ) {
        BasicTextField(
            value = typed,
            onValueChange = { typed = it.take(20) },
            singleLine = true,
            enabled = !busy,
            textStyle = TextStyle(fontFamily = Inter, fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Brand.Ink),
            cursorBrush = SolidColor(Brand.Error),
            keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Characters, autoCorrectEnabled = false),
            modifier = Modifier.fillMaxWidth().semantics { contentDescription = "Escribe $DELETE_CONFIRM_WORD" },
            decorationBox = { inner ->
                Box(
                    Modifier
                        .fillMaxWidth()
                        .height(52.dp)
                        .background(Brand.Bg, RoundedCornerShape(16.dp))
                        .border(1.dp, if (deleteConfirmed(typed)) Brand.Error else Brand.Line, RoundedCornerShape(16.dp))
                        .padding(horizontal = 16.dp),
                    contentAlignment = Alignment.CenterStart,
                ) {
                    if (typed.isEmpty()) Text(DELETE_CONFIRM_WORD, fontSize = 17.sp, color = Brand.Faint)
                    inner()
                }
            },
        )
        ErrorText(error)
    }
}

/** "FAVORITOS" (solo en mi perfil): pestañas Lugares · Bebidas con el marcador para quitarlos. */
@Composable
private fun FavoritesSection(session: Session, nav: Nav, favorites: Favorites?, drinks: Boolean, onTab: (Boolean) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        SectionLabel("Favoritos")
        PillToggle(listOf("Lugares", "Bebidas"), if (drinks) 1 else 0) { onTab(it == 1) }
        if (favorites == null) return@Column MutedText("Cargando…")
        if (!drinks) {
            // Lo que quitas aquí se queda (con el marcador vacío) hasta recargar, para poder volver a guardarlo.
            val cafes = favorites.cafes
            if (cafes.isEmpty()) MutedText("Guarda lugares con el marcador para tenerlos a la mano.")
            cafes.forEach { c ->
                CafeRow(
                    name = c.name,
                    subtitle = listOf(c.kind.label, Format.distance(c.distanceM), if (c.checkinsCount > 0) Format.ratings(c.checkinsCount) else "Sin calificar")
                        .filter { it.isNotEmpty() }.joinToString(" · "),
                    rating = c.ratingAvg,
                    kind = c.kind,
                    trailing = {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            RatingNumber(c.ratingAvg, 20)
                            BookmarkButton(session, FavoriteKey(FavoriteType.Cafe, c.id), c.favorited ?: true, size = 36.dp, iconSize = 20.dp, what = c.name)
                        }
                    },
                ) { nav.cafe(c.id) }
            }
        } else {
            val saved = favorites.drinks
            if (saved.isEmpty()) MutedText("Guarda tus bebidas desde el menú de cada lugar.")
            saved.forEach { f ->
                CafeRow(
                    name = f.drink.name,
                    subtitle = "en ${f.cafe.name}",
                    rating = f.drink.ratingAvg,
                    kind = f.cafe.kind,
                    trailing = {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            RatingNumber(f.drink.ratingAvg, 20)
                            BookmarkButton(session, FavoriteKey(FavoriteType.Drink, f.drink.id), f.drink.favorited ?: true, size = 36.dp, iconSize = 20.dp, what = f.drink.name)
                        }
                    },
                ) { nav.cafe(f.cafe.id) }
            }
        }
    }
}

/** Perfil → Editar: "Entrar con huella o rostro" (solo si el teléfono tiene huella o rostro, o si ya estaba activo). */
@Composable
private fun BiometricToggle(session: Session) {
    val context = LocalContext.current
    val available = remember { Biometric.available(context) }
    if (!available && !session.biometricEnabled) return
    var error by remember { mutableStateOf<String?>(null) }
    val on = session.biometricEnabled
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(20.dp))
                .background(Brand.Bg)
                .toggleable(value = on, role = Role.Switch) { want ->
                    error = null
                    if (want) {
                        Biometric.activity(context)?.let { activity -> Biometric.enable(activity, session) { error = it } }
                    } else {
                        session.disableBiometric()
                    }
                }
                .padding(horizontal = 16.dp, vertical = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(Biometric.LABEL, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
                Text("Al abrir la app y después de 5 min fuera.", fontSize = 13.sp, color = Brand.Muted)
            }
            Switch(
                checked = on, onCheckedChange = null,
                colors = SwitchDefaults.colors(
                    checkedThumbColor = Brand.OnAccent, checkedTrackColor = Brand.Accent,
                    uncheckedThumbColor = Brand.Muted, uncheckedTrackColor = Brand.Card, uncheckedBorderColor = Brand.Line,
                ),
            )
        }
        ErrorText(error)
    }
}

/**
 * Foto de perfil en "Editar perfil": tocar el avatar → Tomar foto / Elegir foto / Quitar foto.
 * Se recorta cuadrada, se sube igual que las fotos de check-in y se guarda con PATCH /v1/me.
 */
@Composable
private fun AvatarEditor(session: Session, onChanged: (Me) -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var menu by remember { mutableStateOf(false) }
    var progress by remember { mutableStateOf<Float?>(null) }
    var error by remember { mutableStateOf<String?>(null) }
    val busy = progress != null

    fun use(uri: Uri) = scope.launch {
        error = null
        progress = 0f
        val jpeg = Photos.prepare(context, uri, square = true)
        if (jpeg == null) {
            error = "No pudimos leer esa foto. Prueba con otra."
            progress = null
            return@launch
        }
        runCatching {
            val id = session.client.uploadPhoto(jpeg) { progress = it }
            session.client.setAvatar(id)
        }.onSuccess(onChanged).onFailure { error = it.message ?: "No se pudo subir la foto." }
        progress = null
    }

    fun remove() = scope.launch {
        error = null
        progress = 0f
        runCatching { session.client.setAvatar(null) }.onSuccess(onChanged).onFailure { error = it.message }
        progress = null
    }

    val picker = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri -> if (uri != null) use(uri) }
    var cameraUri by remember { mutableStateOf<Uri?>(null) }
    val camera = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { ok -> cameraUri?.takeIf { ok }?.let { use(it) } }

    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
        Box {
            Box(
                Modifier
                    .clip(CircleShape)
                    .clickable(enabled = !busy, onClickLabel = "Cambiar foto de perfil") { menu = true }
                    .semantics { role = Role.Button },
            ) {
                Avatar(session.greetingName, session.avatarUrl, size = 76.dp, own = true)
                Box(
                    Modifier
                        .align(Alignment.BottomEnd)
                        .size(28.dp)
                        .clip(CircleShape)
                        .background(Brand.Card)
                        .border(2.dp, Brand.Card, CircleShape),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(AppIcons.Camera, null, tint = Brand.Accent, modifier = Modifier.size(16.dp))
                }
            }
            DropdownMenu(
                expanded = menu,
                onDismissRequest = { menu = false },
                containerColor = Brand.Card,
                shape = RoundedCornerShape(16.dp),
                modifier = Modifier.border(1.dp, Brand.Line, RoundedCornerShape(16.dp)),
            ) {
                val item: @Composable (String, Boolean, () -> Unit) -> Unit = { label, danger, action ->
                    DropdownMenuItem(
                        text = { Text(label, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = if (danger) Brand.Error else Brand.Ink) },
                        onClick = { menu = false; action() },
                    )
                }
                item("Tomar foto", false) {
                    val uri = Photos.cameraUri(context).also { cameraUri = it }
                    runCatching { camera.launch(uri) }.onFailure { error = "No encontramos una app de cámara." }
                }
                item("Elegir foto", false) { picker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }
                if (session.avatarUrl != null) item("Quitar foto", true) { remove() }
            }
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text("Foto de perfil", fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
            Text(
                when {
                    progress != null -> "Subiendo… ${((progress ?: 0f) * 100).toInt()}%"
                    session.avatarUrl != null -> "Toca la foto para cambiarla o quitarla."
                    else -> "Toca para tomar o elegir una foto."
                },
                fontSize = 13.sp, color = Brand.Muted,
            )
        }
    }
    ErrorText(error)
}
