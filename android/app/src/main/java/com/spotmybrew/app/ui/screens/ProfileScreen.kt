package com.spotmybrew.app.ui.screens

import com.spotmybrew.app.R
import androidx.compose.material.icons.outlined.History
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material.icons.outlined.ViewAgenda
import androidx.compose.material.icons.outlined.GridOn
import androidx.compose.material.icons.outlined.BookmarkBorder
import androidx.compose.material.icons.filled.Lock
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.foundation.layout.widthIn
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.animation.core.animateFloat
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
import com.spotmybrew.app.ui.components.SocialIcons
import com.spotmybrew.app.ui.components.CheckinActions
import com.spotmybrew.app.ui.components.BellButton
import com.spotmybrew.app.ui.components.RoundIconButton
import com.spotmybrew.app.ui.components.CheckinMenu
import com.spotmybrew.app.ui.components.ConfirmDialog
import com.spotmybrew.app.ui.components.MenuAction
import com.spotmybrew.app.ui.components.OverflowMenu
import com.spotmybrew.app.ui.components.RatingNumber
import com.spotmybrew.app.ui.components.ReportSheet
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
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
import com.spotmybrew.app.ui.components.rememberInviteShare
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

/** Pestañas del perfil: Posts (check-ins y reposts) · Fotos · Favoritos (solo el tuyo: son privados). */
enum class ProfileTab(val label: Int) { Posts(R.string.profile_tab_posts), Photos(R.string.profile_tab_photos), Favorites(R.string.profile_tab_favorites) }

/**
 * 8 · Perfil (propio si `username` es null). Una columna como en iOS y la web: foto, nombre, @usuario, números
 * (Calificaciones · Lugares · Seguidores · Siguiendo) y acciones; Destacadas; y las pestañas Posts · Fotos · Favoritos.
 * Contrato v10: cuenta privada que no sigues → encabezado normal y el candado en lugar de las pestañas.
 */
@OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)
@Composable
fun ProfileScreen(session: Session, nav: Nav, username: String?) {
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    val resolved = username ?: session.username
    val isMe = resolved == session.username
    var user by remember { mutableStateOf<User?>(null) }
    var history by remember { mutableStateOf<List<Checkin>>(emptyList()) }
    var historyNext by remember { mutableStateOf<com.spotmybrew.app.data.Feed.Next?>(null) }
    var error by remember { mutableStateOf<String?>(null) }
    var editing by remember { mutableStateOf(false) }
    var reporting by remember { mutableStateOf(false) }
    var confirmBlock by remember { mutableStateOf(false) }
    var confirmBan by remember { mutableStateOf(false) }
    var favorites by remember { mutableStateOf<Favorites?>(null) }
    var favoriteDrinks by rememberSaveable { mutableStateOf(false) }
    var tab by rememberSaveable { mutableStateOf(ProfileTab.Posts) }
    var openingChat by remember { mutableStateOf(false) }
    // v10: el API contestó 403 `private_account` a sus posts aunque el perfil no dijera `locked`.
    var lockedByServer by remember { mutableStateOf(false) }
    val listState = androidx.compose.foundation.lazy.rememberLazyListState()

    fun clearHistory() {
        history = emptyList()
        historyNext = null
    }

    suspend fun load(name: String) {
        runCatching {
            val loaded = session.client.call { session.client.api.user(name) }
            user = loaded
            // v10: si no puedes ver sus posts (bloqueo o cuenta privada) ni se piden.
            if (loaded.blocked == true || (!isMe && loaded.locked == true)) {
                clearHistory()
                lockedByServer = false
                return@runCatching
            }
            val page = session.client.call { session.client.api.userCheckins(name) }
            lockedByServer = false
            history = page.items
            historyNext = com.spotmybrew.app.data.Feed.next(page)
            // Favoritos: privados, solo en mi perfil.
            if (isMe) favorites = runCatching { session.client.api.favorites() }.getOrNull()
        }.onSuccess { error = null }.onFailure { e ->
            if ((e as? com.spotmybrew.app.data.ApiException)?.isPrivateAccount == true) {
                lockedByServer = true
                clearHistory()
                error = null
            } else error = e.message
        }
    }

    /** Siguiente página de calificaciones (al llegar a la última tarjeta o foto). */
    suspend fun loadMore(name: String) {
        val next = historyNext ?: return
        if (user?.blocked == true || lockedByServer) return
        historyNext = null
        runCatching {
            session.client.call {
                session.client.api.userCheckins(
                    name,
                    before = (next as? com.spotmybrew.app.data.Feed.Next.Before)?.id,
                    cursor = (next as? com.spotmybrew.app.data.Feed.Next.Cursor)?.value,
                )
            }
        }
            .onSuccess { page ->
                history = com.spotmybrew.app.data.Feed.append(history, page.items)
                historyNext = com.spotmybrew.app.data.Feed.next(page)
            }
            .onFailure { e ->
                if ((e as? com.spotmybrew.app.data.ApiException)?.isPrivateAccount == true) { lockedByServer = true; clearHistory() }
                else historyNext = next
            }
    }

    /** Bloquea o desbloquea y vuelve a cargar el perfil (el API deja de seguirse en ambos sentidos). */
    fun setBlocked(name: String, block: Boolean) {
        scope.launch {
            runCatching { session.client.call { if (block) session.client.api.block(name) else session.client.api.unblock(name) } }
                .onSuccess {
                    user = it
                    if (block) { clearHistory(); session.follows[name] = com.spotmybrew.app.data.FollowStatus.None }
                    session.publishes++
                    Toast.makeText(context, context.getString(if (block) R.string.privacy_blocked_toast else R.string.privacy_unblocked, name), Toast.LENGTH_SHORT).show()
                    load(name)
                }
                .onFailure { error = it.message }
        }
    }

    /** "Mensaje": abre la conversación directa (si ya existe, el API regresa esa). */
    fun message(u: User) {
        if (openingChat) return
        openingChat = true
        scope.launch {
            runCatching { session.client.call { session.client.api.createConversation(com.spotmybrew.app.data.ChatBodies.createConversation(listOf(u.id), null)) } }
                .onSuccess { nav.chat(it.id) }
                .onFailure { Toast.makeText(context, it.message, Toast.LENGTH_LONG).show() }
            openingChat = false
        }
    }

    LaunchedEffect(resolved, session.publishes) {
        val name = resolved ?: return@LaunchedEffect
        load(name)
    }
    // v10: tocar otra vez "Perfil" en su raíz sube y recarga (los perfiles empujados se quitan con el primer toque).
    ScrollTopOnReselect(session, if (username == null) "perfil" else null, listState) { resolved?.let { load(it) } }

    val u = user
    val locked = u != null && com.spotmybrew.app.data.PrivacyRules.isLocked(u, isMe, lockedByServer)
    val tabs = if (isMe) ProfileTab.entries else listOf(ProfileTab.Posts, ProfileTab.Photos)

    ScreenList(spacing = 20.dp, state = listState, underStatusBar = false, top = 0.dp) {
        item(key = "top") { Box(Modifier.padding(top = 20.dp)) { ProfileTopBar(session, nav, pushed = username != null) } }
        if (u == null) {
            item(key = "skeleton") { if (error != null) ErrorText(error) else ProfileSkeleton() }
            return@ScreenList
        }
        error?.let { item { ErrorText(it) } }
        item(key = "header") {
            ProfileHeader(
                session = session, user = u, isMe = isMe, locked = locked, openingChat = openingChat,
                onEdit = { editing = true },
                onFollows = { followers -> u.username?.let { nav.follows(it, followers) } },
                onMessage = { message(u) },
                onFindPeople = { nav.suggestions() },
                onUnblock = { u.username?.let { setBlocked(it, block = false) } },
                menu = {
                    if (!isMe && u.username != null) {
                        val reportLabel = stringResource(R.string.profile_report_user, u.handle)
                        val unblockLabel = stringResource(R.string.profile_unblock)
                        val blockLabel = stringResource(R.string.profile_block)
                        val banLabel = stringResource(R.string.profile_ban_admin)
                        OverflowMenu(
                            stringResource(R.string.profile_more_options),
                            listOf(
                                if (u.blocked == true) MenuAction(unblockLabel) { setBlocked(u.username, block = false) }
                                else MenuAction(blockLabel, danger = true) { confirmBlock = true },
                                MenuAction(reportLabel) { reporting = true },
                            ) + if (session.admin) listOf(MenuAction(banLabel, danger = true) { confirmBan = true }) else emptyList(),
                            size = 40.dp,
                            background = Brand.Card,
                        )
                    }
                },
            )
        }
        when {
            u.blocked == true -> item(key = "blocked") { BlockedNotice(u) }
            locked -> item(key = "locked") { LockedNotice() }
            else -> {
                // Contrato v8 §1: Destacadas (tu perfil: "+ Nueva"), abajo del encabezado.
                u.username?.let { name -> item(key = "highlights-$name") { com.spotmybrew.app.ui.stories.HighlightsRow(session, name, isMe) } }
                if (isMe && session.admin) item(key = "admin") { AdminEntry { nav.admin() } }
                stickyHeader(key = "tabs") { ProfileTabs(tabs, tab) { tab = it } }
                when (tab) {
                    ProfileTab.Posts -> {
                        if (history.isEmpty()) item(key = "posts-empty") {
                            ProfileEmpty(AppIcons.Explore, stringResource(if (isMe) R.string.profile_posts_empty_mine else R.string.profile_posts_empty_other), rate = isMe) { nav.tab("calificar") }
                        }
                        // Cada repost con "↻ @x reposteó" (o "Reposteaste") arriba de la tarjeta, fuera de ella.
                        items(history, key = { "checkin-${it.rowKey}" }) { c ->
                            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                c.repostedBy?.let { by -> com.spotmybrew.app.ui.components.RepostLine(by, mine = by.username != null && by.username == session.username) { nav.user(it) } }
                                CheckinCard(c, onUser = { name -> if (name != u.username) nav.user(name) }, onCafe = nav::cafe, likes = { CheckinActions(session, c, nav::likes) }, repostInside = false) {
                                    CheckinMenu(session, c) { history = history - c }
                                }
                            }
                            if (c == history.last()) LaunchedEffect(c.rowKey) { u.username?.let { loadMore(it) } }
                        }
                    }
                    ProfileTab.Photos -> {
                        // Fotos de SUS check-ins (no las de reposts): 3 cuadradas por fila, 2 dp entre ellas.
                        val shots = history.filter { it.repostedBy == null && it.photoUrl != null }
                        if (shots.isEmpty()) {
                            item(key = "photos-empty") {
                                ProfileEmpty(AppIcons.Camera, stringResource(if (isMe) R.string.profile_photos_empty_mine else R.string.profile_photos_empty_other), rate = isMe) { nav.tab("calificar") }
                                LaunchedEffect(historyNext) { u.username?.let { loadMore(it) } }
                            }
                        }
                        if (shots.isNotEmpty()) item(key = "photos") {
                            // Una sola celda: entre filas también van 2 dp (no el espacio de la lista).
                            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                shots.chunked(3).forEach { row -> PhotoRow(row) { c -> nav.checkin(c.id, cafeId = c.cafe.id) } }
                            }
                            LaunchedEffect(shots.size, historyNext) { u.username?.let { loadMore(it) } }
                        }
                    }
                    ProfileTab.Favorites -> item(key = "favorites") {
                        FavoritesSection(session, nav, favorites, favoriteDrinks) { favoriteDrinks = it }
                    }
                }
            }
        }
    }

    if (editing) {
        EditProfileSheet(
            session = session,
            current = user?.username.orEmpty(),
            onAvatar = { me ->
                session.signedIn(me)
                user = user?.copy(avatarUrl = me.avatarUrl, avatarFullUrl = null)
            },
            onSaved = { me ->
                session.signedIn(me)
                user = user?.copy(username = me.username, displayName = me.displayName, avatarUrl = me.avatarUrl)
                editing = false
            },
            onDismiss = { editing = false },
        )
    }

    if (reporting && u != null) {
        ReportSheet(session, ReportTarget.UserTarget(u.id), stringResource(R.string.profile_report_user, u.handle)) { reporting = false }
    }
    if (confirmBlock && u?.username != null) {
        ConfirmDialog(
            title = stringResource(R.string.profile_block_title, u.handle),
            text = stringResource(R.string.privacy_block_message, u.handle),
            confirm = stringResource(R.string.profile_block),
            onConfirm = { confirmBlock = false; setBlocked(u.username, block = true) },
            onDismiss = { confirmBlock = false },
        )
    }
    if (confirmBan && u?.username != null) {
        ConfirmDialog(
            title = stringResource(R.string.profile_ban_title, u.handle),
            text = stringResource(R.string.profile_ban_text),
            confirm = stringResource(R.string.profile_ban),
            onConfirm = {
                confirmBan = false
                scope.launch {
                    runCatching { session.client.call { session.client.api.adminBan(u.username) } }
                        .onSuccess { Toast.makeText(context, context.getString(R.string.profile_banned_toast, u.handle), Toast.LENGTH_LONG).show() }
                        .onFailure { error = it.message }
                }
            },
            onDismiss = { confirmBan = false },
        )
    }
}

/** Arriba: en tu pestaña Perfil, buscar personas · avisos · Archivo · Configuración; en un perfil empujado, regresar. */
@Composable
private fun ProfileTopBar(session: Session, nav: Nav, pushed: Boolean) {
    if (pushed) {
        Row(Modifier.fillMaxWidth()) { RoundIconButton(AppIcons.Back, stringResource(R.string.profile_back)) { nav.back() } }
        return
    }
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp, Alignment.End)) {
        RoundIconButton(AppIcons.People, stringResource(R.string.profile_search_people)) { nav.people() }
        BellButton(session.unread) { nav.notifications() }
        // Contrato v7 §3: tus stories pasadas (privado).
        RoundIconButton(androidx.compose.material.icons.Icons.Outlined.History, stringResource(R.string.story_archive_title)) { nav.storyArchive() }
        RoundIconButton(SocialIcons.Gear, stringResource(R.string.settings_title)) { nav.settings() }
    }
}

/** Encabezado centrado: foto (con cámara solo en el tuyo), nombre, @ (candado si es privada), números y acciones. */
@OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)
@Composable
private fun ProfileHeader(
    session: Session,
    user: User,
    isMe: Boolean,
    locked: Boolean,
    openingChat: Boolean,
    onEdit: () -> Unit,
    onFollows: (followers: Boolean) -> Unit,
    onMessage: () -> Unit,
    onFindPeople: () -> Unit,
    onUnblock: () -> Unit,
    menu: @Composable () -> Unit,
) {
    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp)) {
        if (isMe) {
            // Tu foto: tocarla abre "Editar perfil", donde se cambia (Tomar foto / Elegir foto / Quitar foto). Dejarla
            // presionada la abre en grande.
            val url = user.avatarUrl ?: session.avatarUrl
            val open = openAvatar(user, url)
            Box(
                Modifier.combinedClickable(
                    interactionSource = remember { androidx.compose.foundation.interaction.MutableInteractionSource() },
                    indication = null,
                    onClickLabel = stringResource(R.string.profile_change_photo),
                    onLongClickLabel = if (open != null) stringResource(R.string.photo_view, user.handle) else null,
                    onLongClick = open,
                    onClick = onEdit,
                ),
            ) {
                Avatar(user.displayName ?: user.username, url, size = 92.dp, own = true)
                Box(
                    Modifier.align(Alignment.BottomEnd).size(28.dp).clip(CircleShape).background(Brand.Accent).border(2.5.dp, Brand.Bg, CircleShape),
                    contentAlignment = Alignment.Center,
                ) { Icon(AppIcons.Camera, null, tint = Brand.OnAccent, modifier = Modifier.size(14.dp)) }
            }
        } else {
            BigAvatar(user, user.avatarUrl)
        }
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(
                user.displayName?.takeIf { it.isNotBlank() } ?: user.username.orEmpty(),
                style = Brand.display(28, tracking = -0.03, lineHeight = 1.0),
                textAlign = androidx.compose.ui.text.style.TextAlign.Center, maxLines = 2,
                modifier = Modifier.semantics { heading() },
            )
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                if (user.privateAccount) com.spotmybrew.app.ui.components.PrivateBadge()
                Text(user.handle, fontSize = 15.sp, color = Brand.Muted, maxLines = 1)
                if (!isMe && user.followsYou == true && user.blocked != true) com.spotmybrew.app.ui.components.FollowsYouTag()
            }
        }
        if (user.blocked != true) ProfileStats(user, canOpen = !locked, onFollows = onFollows)
        Row(Modifier.widthIn(max = 420.dp).fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            when {
                isMe -> {
                    OutlinePill(stringResource(R.string.profile_edit_profile), Modifier.weight(1f), onClick = onEdit)
                    val invite = com.spotmybrew.app.data.Invite.url(session.inviteUrl, session.username)
                    if (invite != null) {
                        val share = rememberInviteShare(session)
                        OutlinePill(stringResource(R.string.profile_invite), Modifier.weight(1f)) { share() }
                    }
                }
                user.blocked == true -> {
                    OutlinePill(stringResource(R.string.profile_unblock), Modifier.weight(1f), onClick = onUnblock)
                    menu()
                }
                else -> {
                    com.spotmybrew.app.ui.components.FollowButton(session, user, Modifier.weight(1f), fill = true)
                    OutlinePill(stringResource(if (openingChat) R.string.profile_opening else R.string.profile_message), Modifier.weight(1f), enabled = !openingChat, onClick = onMessage)
                    menu()
                }
            }
        }
        // v8: "Siguiendo" en 0 → la lista de sugerencias.
        if (isMe && user.followingCount == 0) {
            Row(
                Modifier.clip(RoundedCornerShape(12.dp)).clickable(onClick = onFindPeople).padding(horizontal = 8.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Icon(AppIcons.People, null, tint = Brand.Accent, modifier = Modifier.size(16.dp))
                Text(stringResource(R.string.profile_find_people), fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Brand.Accent)
            }
        }
    }
}

/** Calificaciones · Lugares · Seguidores · Siguiendo (los dos últimos abren la lista; con candado no). */
@Composable
private fun ProfileStats(u: User, canOpen: Boolean, onFollows: (followers: Boolean) -> Unit) {
    Row(Modifier.widthIn(max = 420.dp).fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        listOf(
            Triple(u.checkinsCount, pluralStringResource(R.plurals.profile_stat_ratings, u.checkinsCount), null),
            Triple(u.cafesCount, pluralStringResource(R.plurals.profile_stat_places, u.cafesCount), null),
            Triple(u.followersCount, stringResource(R.string.profile_stat_followers), true),
            Triple(u.followingCount, stringResource(R.string.profile_stat_following), false),
        ).forEach { (n, label, followers) ->
            val open: (() -> Unit)? = followers?.takeIf { canOpen && u.username != null }?.let { f -> { onFollows(f) } }
            val openLabel = stringResource(R.string.profile_stat_open, label)
            Column(
                Modifier
                    .weight(1f)
                    .clip(RoundedCornerShape(12.dp))
                    .then(if (open != null) Modifier.clickable(onClickLabel = openLabel, onClick = open) else Modifier)
                    .padding(vertical = 4.dp)
                    .semantics(mergeDescendants = true) {},
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(2.dp),
            ) {
                Text("$n", style = Brand.display(22, tracking = 0.0, lineHeight = 1.1))
                Text(label, fontSize = 12.sp, color = Brand.Muted, maxLines = 1, overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis)
            }
        }
    }
}

/** Píldora con contorno de 40 dp ("Editar perfil", "Invitar", "Mensaje"). */
@Composable
private fun OutlinePill(text: String, modifier: Modifier = Modifier, enabled: Boolean = true, onClick: () -> Unit) {
    val shape = RoundedCornerShape(20.dp)
    Box(
        modifier
            .height(40.dp)
            .clip(shape)
            .border(1.5.dp, Brand.Line, shape)
            .clickable(enabled = enabled, onClick = onClick)
            .semantics { role = Role.Button }
            .padding(horizontal = 16.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(text, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = if (enabled) Brand.Ink else Brand.Muted, maxLines = 1)
    }
}

/** Pestañas fijas arriba al hacer scroll, a todo lo ancho con la línea naranja abajo de la activa. */
@Composable
private fun ProfileTabs(tabs: List<ProfileTab>, selected: ProfileTab, onSelect: (ProfileTab) -> Unit) {
    Column(Modifier.bleed().background(Brand.Bg)) {
        Row(Modifier.fillMaxWidth()) {
            tabs.forEach { t ->
                val on = t == selected
                Column(
                    Modifier
                        .weight(1f)
                        .height(46.dp)
                        .clickable { onSelect(t) }
                        .semantics { role = Role.Tab; this.selected = on },
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Bottom,
                ) {
                    Row(Modifier.weight(1f), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                        Icon(
                            when (t) {
                                ProfileTab.Posts -> androidx.compose.material.icons.Icons.Outlined.ViewAgenda
                                ProfileTab.Photos -> androidx.compose.material.icons.Icons.Outlined.GridOn
                                ProfileTab.Favorites -> androidx.compose.material.icons.Icons.Outlined.BookmarkBorder
                            },
                            null, tint = if (on) Brand.Ink else Brand.Muted, modifier = Modifier.size(16.dp),
                        )
                        Text(stringResource(t.label), fontSize = 14.sp, fontWeight = FontWeight.Bold, color = if (on) Brand.Ink else Brand.Muted)
                    }
                    Box(Modifier.fillMaxWidth().height(2.dp).background(if (on) Brand.Accent else Brand.Bg.copy(alpha = 0f)))
                }
            }
        }
        HorizontalDivider(color = Brand.Line, thickness = 1.dp)
    }
}

/** Abre la foto de perfil a pantalla completa; null si no tiene. */
@Composable
private fun openAvatar(user: User, url: String?): (() -> Unit)? {
    val openViewer = com.spotmybrew.app.ui.components.LocalPhotoViewer.current
    val label = stringResource(R.string.profile_photo_of, user.handle)
    return url?.let { { openViewer(listOf(PhotoItem(user.avatarFullUrl ?: it, label, user.handle)), 0) } }
}

/** La foto de otra persona: tocarla la abre a pantalla completa (si tiene). */
@Composable
private fun BigAvatar(user: User, url: String?) {
    val open = openAvatar(user, url)
    val tap = if (open != null) Modifier.clickable(
        interactionSource = remember { androidx.compose.foundation.interaction.MutableInteractionSource() },
        indication = null,
        onClickLabel = stringResource(R.string.photo_view, user.handle),
        onClick = open,
    ) else Modifier
    Box(tap) { Avatar(user.displayName ?: user.username, url, size = 92.dp, own = true) }
}

/** Una fila de 3 fotos cuadradas (2 dp entre ellas) a todo lo ancho; tocar abre la calificación. */
@Composable
private fun PhotoRow(row: List<Checkin>, onOpen: (Checkin) -> Unit) {
    Row(Modifier.bleed().padding(bottom = 0.dp), horizontalArrangement = Arrangement.spacedBy(2.dp)) {
        for (i in 0 until 3) {
            val c = row.getOrNull(i)
            Box(Modifier.weight(1f).aspectRatio(1f).background(if (c != null) Brand.Tint else Brand.Bg)) {
                if (c != null) {
                    val label = stringResource(R.string.profile_photo_open, listOfNotNull(c.cafe.name, "★ ${Format.rating(c.rating)}", c.drink).joinToString(" · "))
                    coil.compose.AsyncImage(
                        model = c.photoUrl, contentDescription = label, contentScale = androidx.compose.ui.layout.ContentScale.Crop,
                        modifier = Modifier.fillMaxSize().clickable(onClickLabel = label) { onOpen(c) },
                    )
                }
            }
        }
    }
}

/** Estado vacío con ícono en círculo, texto y (en el tuyo) "Calificar un lugar". */
@Composable
private fun ProfileEmpty(icon: androidx.compose.ui.graphics.vector.ImageVector, text: String, rate: Boolean, onRate: () -> Unit) {
    val shape = RoundedCornerShape(24.dp)
    Column(
        Modifier
            .fillMaxWidth()
            .padding(top = 12.dp)
            .dashedBorder(shape)
            .padding(horizontal = 20.dp, vertical = 32.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(Modifier.size(52.dp).clip(CircleShape).background(Brand.Card), contentAlignment = Alignment.Center) {
            Icon(icon, null, tint = Brand.Accent, modifier = Modifier.size(22.dp))
        }
        Text(text, fontSize = 15.sp, color = Brand.Muted, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
        if (rate) Box(Modifier.widthIn(max = 220.dp)) { PrimaryButton(stringResource(R.string.profile_rate_place), onClick = onRate) }
    }
}

private fun Modifier.dashedBorder(shape: androidx.compose.ui.graphics.Shape): Modifier = drawBehind {
    val outline = shape.createOutline(size, layoutDirection, this)
    drawOutline(
        outline, color = Brand.Line,
        style = androidx.compose.ui.graphics.drawscope.Stroke(width = 1.dp.toPx(), pathEffect = androidx.compose.ui.graphics.PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(), 4.dp.toPx()))),
    )
}

/** v10: "Esta cuenta es privada · Síguela para ver sus posts" en lugar de las pestañas. */
@Composable
private fun LockedNotice() {
    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
        HorizontalDivider(color = Brand.Line, thickness = 1.dp, modifier = Modifier.bleed())
        Column(
            Modifier.fillMaxWidth().padding(vertical = 32.dp, horizontal = 20.dp).semantics(mergeDescendants = true) {},
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Box(Modifier.size(52.dp).clip(CircleShape).background(Brand.Card).border(1.dp, Brand.Line, CircleShape), contentAlignment = Alignment.Center) {
                Icon(androidx.compose.material.icons.Icons.Filled.Lock, null, tint = Brand.Accent, modifier = Modifier.size(20.dp))
            }
            Text(stringResource(R.string.privacy_locked_title), fontSize = 17.sp, fontWeight = FontWeight.Bold, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
            Text(stringResource(R.string.privacy_locked_detail), fontSize = 14.sp, color = Brand.Muted, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
        }
    }
}

/** Lo bloqueaste: no ves su contenido. */
@Composable
private fun BlockedNotice(u: User) {
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(24.dp)).background(Brand.Card).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Text(stringResource(R.string.profile_blocked_title, u.handle), fontSize = 17.sp, fontWeight = FontWeight.Bold)
        Text(stringResource(R.string.profile_blocked_detail), fontSize = 14.sp, color = Brand.Muted, lineHeight = 20.sp)
    }
}

/** Mientras carga: los mismos bloques (foto, nombre, números, acciones y una tarjeta) en el tono de las tarjetas. */
@Composable
internal fun ProfileSkeleton() {
    val transition = androidx.compose.animation.core.rememberInfiniteTransition(label = "skeleton")
    val alpha by transition.animateFloat(
        1f, 0.55f,
        androidx.compose.animation.core.infiniteRepeatable(androidx.compose.animation.core.tween(900), androidx.compose.animation.core.RepeatMode.Reverse),
        label = "dim",
    )
    val loading = stringResource(R.string.profile_loading)
    Column(
        Modifier.fillMaxWidth().graphicsLayer { this.alpha = alpha }.clearAndSetSemantics { contentDescription = loading },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Box(Modifier.size(92.dp).clip(CircleShape).background(Brand.Card))
        Box(Modifier.size(170.dp, 24.dp).clip(RoundedCornerShape(8.dp)).background(Brand.Card))
        Box(Modifier.size(100.dp, 14.dp).clip(RoundedCornerShape(6.dp)).background(Brand.Card))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            repeat(4) {
                Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Box(Modifier.size(30.dp, 20.dp).clip(RoundedCornerShape(6.dp)).background(Brand.Card))
                    Box(Modifier.size(60.dp, 10.dp).clip(RoundedCornerShape(5.dp)).background(Brand.Card))
                }
            }
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Box(Modifier.weight(1f).height(40.dp).clip(RoundedCornerShape(20.dp)).background(Brand.Card))
            Box(Modifier.weight(1f).height(40.dp).clip(RoundedCornerShape(20.dp)).background(Brand.Card))
        }
        Box(Modifier.padding(top = 20.dp).fillMaxWidth().height(260.dp).clip(RoundedCornerShape(28.dp)).background(Brand.Card))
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
            .clickable(onClickLabel = stringResource(R.string.profile_admin_open), onClick = onClick)
            .padding(horizontal = 18.dp, vertical = 16.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(stringResource(R.string.profile_admin), fontSize = 16.sp, fontWeight = FontWeight.Bold)
            Text(stringResource(R.string.profile_admin_subtitle), fontSize = 13.sp, color = Brand.Muted)
        }
        Icon(AppIcons.Arrow, null, tint = Brand.Accent, modifier = Modifier.size(18.dp))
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
                Text(stringResource(R.string.profile_edit_title), style = Brand.display(28, tracking = -0.03, lineHeight = 1.0), modifier = Modifier.weight(1f))
                // Regresar sin tener que deslizar la hoja hacia abajo.
                RoundIconButton(AppIcons.Close, stringResource(R.string.common_close), background = Brand.Bg, onClick = onDismiss)
            }
            AvatarEditor(session, onAvatar)
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(stringResource(R.string.login_username_label), fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted)
                UsernameField(username) { username = it }
                Text(stringResource(R.string.login_username_hint), color = Brand.Muted, fontSize = 13.sp)
            }
            ErrorText(error)
            PrimaryButton(if (busy) stringResource(R.string.profile_saving) else stringResource(R.string.common_save), enabled = !busy && username.length >= 3 && username != current) {
                scope.launch {
                    busy = true
                    error = null
                    runCatching { session.client.call { session.client.api.updateMe(buildJsonObject { put("username", JsonPrimitive(username)) }) } }
                        .onSuccess(onSaved)
                        .onFailure { error = it.message }
                    busy = false
                }
            }
            // Huella, cerrar sesión, legales y eliminar cuenta viven en Configuración (engrane del perfil).
        }
    }
}

/** Páginas legales y de soporte en la web. */
val LegalLinks: List<Pair<Int, String>> = listOf(
    R.string.profile_legal_privacy to "https://spotmybrew.com/privacidad",
    R.string.profile_legal_terms to "https://spotmybrew.com/terminos",
    R.string.profile_legal_support to "https://spotmybrew.com/soporte",
)

/** "Acerca de": Privacidad, Términos y Soporte abren la web. */
@Composable
internal fun AboutLinks(background: androidx.compose.ui.graphics.Color = Brand.Bg, title: Boolean = true) {
    val uri = LocalUriHandler.current
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        if (title) SectionLabel(stringResource(R.string.profile_about))
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(background)) {
            LegalLinks.forEachIndexed { i, (labelRes, url) ->
                val label = stringResource(labelRes)
                if (i > 0) HorizontalDivider(color = Brand.Line, thickness = 1.dp, modifier = Modifier.padding(horizontal = 16.dp))
                Row(
                    Modifier
                        .fillMaxWidth()
                        .height(52.dp)
                        .clickable(onClickLabel = stringResource(R.string.profile_open_in_browser, label)) { runCatching { uri.openUri(url) } }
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
internal fun DangerZone(onDelete: () -> Unit) {
    val shape = RoundedCornerShape(20.dp)
    Column(
        Modifier.fillMaxWidth().clip(shape).border(1.dp, Brand.Error.copy(alpha = 0.45f), shape).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Text(stringResource(R.string.profile_delete_account), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = Brand.Error)
        Text(
            stringResource(R.string.profile_delete_explain),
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
            Text(stringResource(R.string.profile_delete_account), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Brand.Error)
        }
    }
}

/** Confirmación: hay que escribir ELIMINAR; luego DELETE /v1/me y cierre de sesión local. */
@Composable
internal fun DeleteAccountDialog(session: Session, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var typed by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    val typeHint = stringResource(R.string.profile_delete_type, DELETE_CONFIRM_WORD)

    ConfirmDialog(
        title = stringResource(R.string.profile_delete_title),
        text = stringResource(R.string.profile_delete_text, DELETE_CONFIRM_WORD),
        confirm = if (busy) stringResource(R.string.profile_deleting) else stringResource(R.string.common_delete),
        confirmEnabled = !busy && deleteConfirmed(typed),
        onConfirm = {
            scope.launch {
                busy = true
                error = null
                runCatching { session.deleteAccount() }
                    .onSuccess { Toast.makeText(context, context.getString(R.string.profile_deleted_toast), Toast.LENGTH_LONG).show() }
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
            modifier = Modifier.fillMaxWidth().semantics { contentDescription = typeHint },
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
        SectionLabel(stringResource(R.string.profile_favorites))
        PillToggle(listOf(stringResource(R.string.profile_fav_places), stringResource(R.string.profile_fav_drinks)), if (drinks) 1 else 0) { onTab(it == 1) }
        if (favorites == null) return@Column MutedText(stringResource(R.string.profile_loading))
        if (!drinks) {
            // Lo que quitas aquí se queda (con el marcador vacío) hasta recargar, para poder volver a guardarlo.
            val cafes = favorites.cafes
            if (cafes.isEmpty()) MutedText(stringResource(R.string.profile_fav_places_empty))
            cafes.forEach { c ->
                CafeRow(
                    name = c.name,
                    subtitle = listOf(c.kind.label, Format.distance(c.distanceM), if (c.checkinsCount > 0) Format.ratings(c.checkinsCount) else stringResource(R.string.profile_unrated))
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
            if (saved.isEmpty()) MutedText(stringResource(R.string.profile_fav_drinks_empty))
            saved.forEach { f ->
                CafeRow(
                    name = f.drink.name,
                    subtitle = stringResource(R.string.profile_drink_at, f.cafe.name),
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
internal fun BiometricToggle(session: Session, background: androidx.compose.ui.graphics.Color = Brand.Bg) {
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
                .background(background)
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
                Text(stringResource(R.string.bio_label), fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
                Text(stringResource(R.string.bio_toggle_hint), fontSize = 13.sp, color = Brand.Muted)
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
            error = context.getString(R.string.profile_photo_unreadable)
            progress = null
            return@launch
        }
        runCatching {
            val id = session.client.uploadPhoto(jpeg) { progress = it }
            session.client.setAvatar(id)
        }.onSuccess(onChanged).onFailure { error = it.message ?: context.getString(R.string.profile_photo_upload_failed) }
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
    val cameraGate = com.spotmybrew.app.ui.components.rememberCameraGate()

    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
        Box {
            Box(
                Modifier
                    .clip(CircleShape)
                    .clickable(enabled = !busy, onClickLabel = stringResource(R.string.profile_change_photo)) { menu = true }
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
                item(stringResource(R.string.profile_take_photo), false) {
                    cameraGate({
                        val uri = Photos.cameraUri(context).also { cameraUri = it }
                        runCatching { camera.launch(uri) }.onFailure { error = context.getString(R.string.profile_no_camera) }
                    }, { error = context.getString(R.string.profile_no_camera) })
                }
                item(stringResource(R.string.profile_choose_photo), false) { picker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }
                if (session.avatarUrl != null) item(stringResource(R.string.profile_remove_photo), true) { remove() }
            }
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(stringResource(R.string.profile_photo_title), fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
            Text(
                when {
                    progress != null -> stringResource(R.string.profile_uploading, ((progress ?: 0f) * 100).toInt())
                    session.avatarUrl != null -> stringResource(R.string.profile_photo_hint_change)
                    else -> stringResource(R.string.profile_photo_hint_add)
                },
                fontSize = 13.sp, color = Brand.Muted,
            )
        }
    }
    ErrorText(error)
}
