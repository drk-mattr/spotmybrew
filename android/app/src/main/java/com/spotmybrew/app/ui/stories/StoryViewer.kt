package com.spotmybrew.app.ui.stories

import android.content.Context
import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.annotation.OptIn
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.VolumeOff
import androidx.compose.material.icons.automirrored.filled.VolumeUp
import androidx.compose.material.icons.filled.MoreHoriz
import androidx.compose.material.icons.outlined.Visibility
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.ui.AspectRatioFrameLayout
import androidx.media3.ui.PlayerView
import coil.compose.AsyncImage
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Highlight
import com.spotmybrew.app.data.HighlightBodies
import com.spotmybrew.app.data.HighlightChange
import com.spotmybrew.app.data.ReportTarget
import com.spotmybrew.app.data.Story
import com.spotmybrew.app.data.StoryBodies
import com.spotmybrew.app.data.StoryCafe
import com.spotmybrew.app.data.StoryLogic
import com.spotmybrew.app.data.StorySession
import com.spotmybrew.app.data.StoryViewer
import com.spotmybrew.app.data.text
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Inter
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.Avatar
import com.spotmybrew.app.ui.components.ConfirmDialog
import com.spotmybrew.app.ui.components.ReportSheet
import com.spotmybrew.app.ui.components.RoundIconButton
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.abs

internal fun Context.say(text: String) = Toast.makeText(this, text, Toast.LENGTH_SHORT).show()

/**
 * Visor a pantalla completa: barras de progreso, tocar a la izquierda/derecha, mantener = pausa, deslizar abajo = cerrar,
 * deslizar a los lados = otra persona, video con sonido (botón para silenciar), responder (DM), ⋯ reportar/borrar/destacar
 * y "Visto por N" en las tuyas. Desde una destacada no cuenta como vista ni se contesta.
 */
@OptIn(UnstableApi::class)
@Composable
fun StoryViewerScreen(session: Session, nav: Nav, start: StorySession, onClose: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val focus = LocalFocusManager.current
    val density = LocalDensity.current

    var groups by remember(start) { mutableStateOf(start.groups) }
    var pos by remember(start) { mutableStateOf(start.start) }
    var highlight by remember(start) { mutableStateOf(start.highlight) }
    val inHighlight = start.highlight != null
    var progress by remember { mutableDoubleStateOf(0.0) }
    var holding by remember { mutableStateOf(false) }
    var ready by remember { mutableStateOf(false) }
    var videoFailed by remember { mutableStateOf(false) }
    var muted by remember { mutableStateOf(false) }
    var drag by remember { mutableFloatStateOf(0f) }
    var reply by remember { mutableStateOf("") }
    var replyFocused by remember { mutableStateOf(false) }
    var sending by remember { mutableStateOf(false) }
    var menu by remember { mutableStateOf(false) }
    var showViewers by remember { mutableStateOf(session.debugStoryFlag == "viewers") }
    var reporting by remember { mutableStateOf<Story?>(null) }
    var confirmDelete by remember { mutableStateOf<Story?>(null) }
    var highlighting by remember { mutableStateOf<Story?>(null) }
    var editingHighlight by remember { mutableStateOf<Highlight?>(null) }

    val group = groups.getOrNull(pos.group)
    val story = group?.stories?.getOrNull(pos.story)
    val mine = story != null && story.user.id == session.userId
    // En segundo plano no corre el reloj ni suena el video.
    val lifecycle by androidx.lifecycle.compose.LocalLifecycleOwner.current.lifecycle.currentStateFlow.collectAsState()
    val paused = !lifecycle.isAtLeast(androidx.lifecycle.Lifecycle.State.RESUMED) || holding || replyFocused || showViewers || reporting != null || confirmDelete != null || highlighting != null || editingHighlight != null || menu
    // El reloj corre en una corrutina: lee siempre el valor actual.
    val pausedNow by rememberUpdatedState(paused)

    // Solo en el modo de ejemplo: abre "Destacar" (la bandera se limpia al cerrar la hoja).
    LaunchedEffect(Unit) { if (session.debugStoryFlag == "destacar" && mine) highlighting = story }

    val player = remember { ExoPlayer.Builder(context).build().apply { repeatMode = Player.REPEAT_MODE_OFF } }
    DisposableEffect(player) {
        val listener = object : Player.Listener {
            override fun onPlaybackStateChanged(state: Int) { if (state == Player.STATE_READY) ready = true }
            override fun onPlayerError(error: PlaybackException) { videoFailed = true; ready = true }
        }
        player.addListener(listener)
        onDispose { player.removeListener(listener); player.release() }
    }

    fun close() { player.pause(); onClose() }

    fun advance() {
        val next = StoryLogic.next(pos, groups)
        if (next == null) close() else pos = next
    }

    fun goBack() {
        val prev = StoryLogic.previous(pos, groups)
        if (prev == pos) { progress = 0.0; player.seekTo(0) } else pos = prev
    }

    fun skip(forward: Boolean) {
        val next = StoryLogic.skipGroup(pos, groups, forward)
        if (next == null) close() else if (next == pos) { progress = 0.0; player.seekTo(0) } else pos = next
    }

    /** Saca la story del visor y sigue con la que toca (o cierra). */
    fun removeCurrent(s: Story) {
        val g = groups.indexOfFirst { gr -> gr.stories.any { it.id == s.id } }.takeIf { it >= 0 } ?: return
        val at = StoryLogic.Position(g, groups[g].stories.indexOfFirst { it.id == s.id })
        val after = StoryLogic.removing(s.id, groups, at)
        if (after == null) close() else { groups = after.first; if (at == pos) pos = after.second }
    }

    // Cada story nueva: reinicia el reloj, prepara el video y marca como vista.
    LaunchedEffect(story?.id) {
        progress = 0.0
        ready = false
        videoFailed = false
        player.stop()
        player.clearMediaItems()
        val s = story ?: return@LaunchedEffect
        if (s.isVideo && s.mediaUrl != null) {
            player.setMediaItem(MediaItem.fromUri(s.mediaUrl))
            player.volume = if (muted) 0f else 1f
            player.prepare()
            player.playWhenReady = true
        } else if (s.isVideo) {
            videoFailed = true
        }
        if (!mine && !inHighlight && !s.viewed && session.viewedStories[s.id] != true) {
            session.viewedStories[s.id] = true
            groups = StoryLogic.markViewed(s.id, groups, session.userId)
            runCatching { session.client.api.markStoryViewed(s.id) }
        }
    }

    // Reloj: la foto dura 5 s; el video lo que dure (máx. 30 s). Pausa mientras mantienes, escribes o hay una hoja abierta.
    LaunchedEffect(story?.id) {
        val s = story ?: return@LaunchedEffect
        val step = 0.05
        while (true) {
            delay((step * 1000).toLong())
            val video = s.isVideo && !videoFailed
            if (video) {
                if (pausedNow) { if (player.isPlaying) player.pause(); continue }
                if (ready && !player.isPlaying && player.playbackState == Player.STATE_READY) player.play()
                progress = (player.currentPosition / 1000.0 / StoryLogic.seconds(s)).coerceIn(0.0, 1.0)
                if (player.playbackState == Player.STATE_ENDED) progress = 1.0
            } else {
                if (!ready || pausedNow) continue
                progress = (progress + step / StoryLogic.seconds(s)).coerceAtMost(1.0)
            }
            if (progress >= 1.0) { advance(); break }
        }
    }

    BackHandler { if (replyFocused) focus.clearFocus() else close() }

    val closeDistance = with(density) { 120.dp.toPx() }
    val swipeDistance = with(density) { 80.dp.toPx() }
    val tapSlop = with(density) { 12.dp.toPx() }

    Box(
        Modifier
            .fillMaxSize()
            .background(Color.Black)
            .offset { IntOffset(0, drag.coerceAtLeast(0f).toInt()) }
            .alpha(1f - (drag.coerceAtLeast(0f) / 900f).coerceIn(0f, 0.6f)),
    ) {
        if (story == null) return@Box
        // Un solo gesto: toque corto = avanzar/regresar, mantener = pausa, deslizar abajo = cerrar, a los lados = otra persona.
        BoxWithConstraints(
            Modifier
                .fillMaxSize()
                .windowInsetsPadding(WindowInsets.safeDrawing)
                .clip(RoundedCornerShape(18.dp))
                .pointerInput(story.id) {
                    awaitEachGesture {
                        val down = awaitFirstDown()
                        val started = System.currentTimeMillis()
                        var hold: Job? = scope.launch { delay(200); holding = true }
                        var last = down.position
                        while (true) {
                            val event = awaitPointerEvent()
                            val change = event.changes.firstOrNull { it.id == down.id } ?: break
                            last = change.position
                            val dy = last.y - down.position.y
                            if (dy > 0 && abs(dy) > abs(last.x - down.position.x)) drag = dy
                            if (!change.pressed) break
                        }
                        hold?.cancel(); hold = null
                        holding = false
                        val dx = last.x - down.position.x
                        val dy = last.y - down.position.y
                        drag = 0f
                        when {
                            dy > closeDistance -> close()
                            abs(dx) > swipeDistance && abs(dx) > abs(dy) -> skip(forward = dx < 0)
                            System.currentTimeMillis() - started < 250 && abs(dx) < tapSlop && abs(dy) < tapSlop -> {
                                if (replyFocused) focus.clearFocus()
                                else if (StoryLogic.tapGoesBack(down.position.x, size.width.toFloat())) goBack() else advance()
                            }
                        }
                    }
                },
        ) {
            StoryMedia(story, player, ready, videoFailed, onImageReady = { ready = true })
        }

        Column(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing).imePadding()) {
            // Arriba: barras, autor y botones.
            Column(Modifier.fillMaxWidth().background(ScrimTop).padding(horizontal = 12.dp).padding(top = 8.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    StoryLogic.bars(group.stories.size, pos.story, progress).forEach { fill ->
                        Box(Modifier.weight(1f).height(3.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.3f))) {
                            Box(Modifier.fillMaxWidth(fill.toFloat()).height(3.dp).background(Color.White))
                        }
                    }
                }
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Avatar(story.user.displayName ?: story.user.username, story.user.avatarUrl, size = 34.dp)
                    Column(Modifier.weight(1f)) {
                        Text(story.user.username?.let { "@$it" } ?: stringResource(R.string.common_someone), fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Color.White)
                        val ago = story.createdAt?.let { Format.timeAgo(it) }.orEmpty()
                        Text(highlight?.let { "${it.title} · $ago" } ?: ago, fontSize = 12.sp, color = Color.White.copy(alpha = 0.75f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                    if (story.isVideo) {
                        WhiteIconButton(if (muted) Icons.AutoMirrored.Filled.VolumeOff else Icons.AutoMirrored.Filled.VolumeUp, stringResource(if (muted) R.string.story_unmute else R.string.story_mute)) {
                            muted = !muted
                            player.volume = if (muted) 0f else 1f
                        }
                    }
                    Box {
                        WhiteIconButton(Icons.Filled.MoreHoriz, stringResource(R.string.story_more)) { menu = true }
                        DropdownMenu(expanded = menu, onDismissRequest = { menu = false }, containerColor = Brand.Card, shape = RoundedCornerShape(16.dp)) {
                            val item: @Composable (Int, Boolean, () -> Unit) -> Unit = { label, danger, action ->
                                DropdownMenuItem(
                                    text = { Text(stringResource(label), fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = if (danger) Brand.Error else Brand.Ink) },
                                    onClick = { menu = false; action() },
                                )
                            }
                            val h = highlight
                            when {
                                mine && h != null -> {
                                    item(R.string.highlight_edit, false) { editingHighlight = h }
                                    item(R.string.highlight_remove_from, true) {
                                        scope.launch {
                                            runCatching { session.client.call { HighlightBodies.decode(session.client.api.updateHighlight(h.id, HighlightChange(removeStoryIds = listOf(story.id)).json())) } }
                                                .onSuccess {
                                                    highlight = it
                                                    session.highlightsVersion += 1
                                                    removeCurrent(story)
                                                    context.say(context.getString(R.string.highlight_removed_from, h.title))
                                                }
                                                .onFailure { context.say(it.message ?: context.getString(R.string.highlight_save_failed)) }
                                        }
                                    }
                                }
                                mine -> {
                                    item(R.string.story_highlight, false) { highlighting = story }
                                    if (!start.archive) item(R.string.story_archive_title, false) { close(); nav.storyArchive() }
                                    item(R.string.story_delete, true) { confirmDelete = story }
                                }
                                else -> {
                                    item(R.string.story_report, false) { reporting = story }
                                    if (session.admin) item(R.string.story_admin_delete, true) { confirmDelete = story }
                                }
                            }
                        }
                    }
                    WhiteIconButton(null, stringResource(R.string.common_close), icon2 = AppIcons.Close) { close() }
                }
            }

            Spacer(Modifier.weight(1f))

            // Abajo: texto, lugar/bebida y "Visto por" (tuyas) o responder (de otros, no en destacadas).
            Column(Modifier.fillMaxWidth().background(ScrimBottom).padding(horizontal = 16.dp).padding(bottom = 12.dp, top = 24.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                story.caption?.takeIf { it.isNotBlank() }?.let {
                    Text(it, fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Color.White, style = TextStyle(shadow = androidx.compose.ui.graphics.Shadow(Color.Black.copy(alpha = 0.6f), blurRadius = 8f)))
                }
                if (story.cafe != null || !story.drink.isNullOrBlank()) StoryTag(story.cafe, story.drink)
                if (mine) {
                    OwnFooter(story) { showViewers = true }
                } else if (!inHighlight) {
                    ReplyBar(
                        value = reply,
                        placeholder = stringResource(R.string.story_reply_to, story.user.username?.let { "@$it" } ?: stringResource(R.string.common_someone)),
                        sending = sending,
                        onChange = { reply = it.take(StoryBodies.REPLY_MAX) },
                        onFocus = { replyFocused = it },
                    ) {
                        val text = reply.trim()
                        if (text.isEmpty() || sending) return@ReplyBar
                        sending = true
                        scope.launch {
                            val who = story.user.username?.let { "@$it" } ?: context.getString(R.string.common_someone)
                            runCatching { session.client.call { session.client.api.replyToStory(story.id, StoryBodies.reply(text)) } }
                                .onSuccess {
                                    reply = ""
                                    focus.clearFocus()
                                    context.say(context.getString(R.string.story_reply_sent, who))
                                }
                                .onFailure { context.say(it.message ?: context.getString(R.string.story_reply_failed)) }
                            sending = false
                        }
                    }
                }
            }
        }
    }

    if (showViewers && story != null) StoryViewersSheet(session, story) { showViewers = false; session.debugStoryFlag = null }
    reporting?.let { s ->
        val who = s.user.username?.let { "@$it" } ?: stringResource(R.string.common_someone)
        ReportSheet(session, ReportTarget.StoryTarget(s.id), stringResource(R.string.story_report_title, who)) { reporting = null }
    }
    confirmDelete?.let { target ->
        ConfirmDialog(
            title = stringResource(R.string.story_delete_title),
            text = stringResource(R.string.story_delete_text),
            confirm = stringResource(R.string.story_delete),
            onConfirm = {
                confirmDelete = null
                scope.launch {
                    runCatching { session.client.expectOk { deleteStory(target.id) } }
                        .onSuccess {
                            session.storiesVersion += 1
                            session.deletedStories[target.id] = true
                            session.highlightsVersion += 1
                            removeCurrent(target)
                            context.say(context.getString(R.string.story_deleted))
                        }
                        .onFailure { context.say(it.message ?: context.getString(R.string.story_delete_failed)) }
                }
            },
            onDismiss = { confirmDelete = null },
        )
    }
    highlighting?.let { s -> HighlightPickerSheet(session, s) { highlighting = null; session.debugStoryFlag = null } }
    editingHighlight?.let { h ->
        HighlightEditSheet(session, h, onDismiss = { editingHighlight = null }, onDeleted = { close() }, onSaved = { highlight = it })
    }
}

/** La foto o el video (con su póster mientras carga o si falla). */
@OptIn(UnstableApi::class)
@Composable
private fun StoryMedia(story: Story, player: ExoPlayer, ready: Boolean, videoFailed: Boolean, onImageReady: () -> Unit) {
    val label = stringResource(R.string.story_of, story.user.username?.let { "@$it" } ?: stringResource(R.string.common_someone))
    Box(Modifier.fillMaxSize().background(Brand.Card).semantics { contentDescription = label }) {
        if (story.isVideo && !videoFailed) {
            AndroidView(
                factory = { ctx ->
                    PlayerView(ctx).apply {
                        useController = false
                        resizeMode = AspectRatioFrameLayout.RESIZE_MODE_ZOOM
                        setShutterBackgroundColor(android.graphics.Color.TRANSPARENT)
                        this.player = player
                    }
                },
                modifier = Modifier.fillMaxSize(),
            )
            if (!ready) story.posterUrl?.let { AsyncImage(it, null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize()) }
        } else {
            val url = if (story.isVideo) story.posterUrl else story.mediaUrl
            if (url == null) LaunchedEffect(story.id) { onImageReady() }
            else AsyncImage(
                url, null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize(),
                onSuccess = { onImageReady() }, onError = { onImageReady() },
            )
        }
        if (!ready) CircularProgressIndicator(color = Color.White, strokeWidth = 2.dp, modifier = Modifier.size(28.dp).align(Alignment.Center))
    }
}

@Composable
private fun WhiteIconButton(icon: androidx.compose.ui.graphics.vector.ImageVector?, label: String, icon2: androidx.compose.ui.graphics.vector.ImageVector? = null, onClick: () -> Unit) {
    Box(
        Modifier.size(40.dp).clip(CircleShape).clickable(onClick = onClick).semantics { contentDescription = label; role = Role.Button },
        contentAlignment = Alignment.Center,
    ) {
        Icon(icon ?: icon2!!, null, tint = Color.White, modifier = Modifier.size(if (icon != null) 22.dp else 18.dp))
    }
}

/** "Visto por N" con lo que le queda (solo en tus stories). */
@Composable
private fun OwnFooter(story: Story, onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .height(48.dp)
            .clip(CircleShape)
            .background(Color.Black.copy(alpha = 0.35f))
            .clickable(onClick = onClick)
            .padding(horizontal = 16.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Icon(Icons.Outlined.Visibility, null, tint = Color.White, modifier = Modifier.size(18.dp))
        Text(stringResource(R.string.story_seen_by, story.viewsCount ?: 0), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Color.White, modifier = Modifier.weight(1f))
        Text(StoryLogic.remaining(story).text(), fontSize = 13.sp, color = Color.White.copy(alpha = 0.7f))
    }
}

@Composable
private fun ReplyBar(value: String, placeholder: String, sending: Boolean, onChange: (String) -> Unit, onFocus: (Boolean) -> Unit, onSend: () -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        BasicTextField(
            value = value,
            onValueChange = onChange,
            singleLine = true,
            textStyle = TextStyle(fontFamily = Inter, fontSize = 15.sp, color = Color.White),
            cursorBrush = SolidColor(Brand.Accent),
            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Send),
            keyboardActions = KeyboardActions(onSend = { onSend() }),
            modifier = Modifier.weight(1f).onFocusChanged { onFocus(it.isFocused) }.semantics { contentDescription = placeholder },
            decorationBox = { inner ->
                Box(
                    Modifier.heightIn(min = 46.dp).border(1.2.dp, Color.White.copy(alpha = 0.6f), CircleShape).padding(horizontal = 16.dp),
                    contentAlignment = Alignment.CenterStart,
                ) {
                    if (value.isEmpty()) Text(placeholder, fontSize = 15.sp, color = Color.White.copy(alpha = 0.7f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                    inner()
                }
            },
        )
        if (value.isNotBlank()) {
            val label = stringResource(R.string.chat_send)
            Box(
                Modifier.size(46.dp).clip(CircleShape).background(Brand.Accent).clickable(enabled = !sending, onClick = onSend)
                    .semantics { contentDescription = label; role = Role.Button },
                contentAlignment = Alignment.Center,
            ) {
                if (sending) CircularProgressIndicator(color = Brand.OnAccent, strokeWidth = 2.dp, modifier = Modifier.size(18.dp))
                else Icon(com.spotmybrew.app.ui.components.ChatIcons.PaperPlane, null, tint = Brand.OnAccent, modifier = Modifier.size(20.dp))
            }
        }
    }
}

/** Etiqueta de lugar y bebida en la story. */
@Composable
fun StoryTag(cafe: StoryCafe?, drink: String?, modifier: Modifier = Modifier) {
    Row(
        modifier.height(32.dp).clip(CircleShape).background(Brand.Star).padding(horizontal = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(AppIcons.Pin, null, tint = Brand.OnAccent, modifier = Modifier.size(14.dp))
        Text(listOfNotNull(cafe?.name, drink?.takeIf { it.isNotBlank() }).joinToString(" · "), fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Brand.OnAccent, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

// MARK: - Quién la vio

/** "Visto por N": quién la vio y a qué hora (solo el autor). */
@kotlin.OptIn(ExperimentalMaterial3Api::class)
@Composable
fun StoryViewersSheet(session: Session, story: Story, onDismiss: () -> Unit) {
    val context = LocalContext.current
    var items by remember { mutableStateOf<List<StoryViewer>>(emptyList()) }
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var count by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    // Hora corta como la del sistema (respeta 12/24 h).
    val time = remember { android.text.format.DateFormat.getTimeFormat(context) }

    suspend fun load(more: Boolean = false) {
        if (more && nextBefore == null) return
        runCatching { session.client.call { session.client.api.storyViewers(story.id, if (more) nextBefore else null) } }
            .onSuccess { page ->
                items = if (more) items + page.items else page.items
                nextBefore = page.nextBefore
                count = page.viewsCount ?: count
            }
            .onFailure { if (!more) error = it.message ?: context.getString(R.string.story_viewers_failed) }
        loaded = true
    }
    LaunchedEffect(story.id) { load() }

    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = false), containerColor = Brand.Bg) {
        Column(Modifier.fillMaxWidth().navigationBarsPadding()) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(stringResource(R.string.story_seen_by, count ?: story.viewsCount ?: 0), style = Brand.display(26, lineHeight = 1.0), modifier = Modifier.semantics { heading() })
                    Text(StoryLogic.remaining(story).text(), fontSize = 13.sp, color = Brand.Muted)
                }
                RoundIconButton(AppIcons.Close, stringResource(R.string.common_close), onClick = onDismiss)
            }
            LazyColumn(Modifier.fillMaxWidth().heightIn(min = 200.dp, max = 560.dp), contentPadding = androidx.compose.foundation.layout.PaddingValues(start = 20.dp, end = 20.dp, bottom = 24.dp)) {
                if (!loaded) item { Box(Modifier.fillMaxWidth().padding(top = 40.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = Brand.Accent, strokeWidth = 3.dp, modifier = Modifier.size(28.dp)) } }
                error?.let { item { Text(it, fontSize = 14.sp, color = Brand.Error, modifier = Modifier.padding(top = 20.dp)) } }
                if (loaded && items.isEmpty() && error == null) item { Text(stringResource(R.string.story_viewers_empty), fontSize = 15.sp, color = Brand.Muted, modifier = Modifier.padding(top = 30.dp)) }
                items(items, key = { it.user.id }) { v ->
                    Row(Modifier.fillMaxWidth().padding(vertical = 6.dp).semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        Avatar(v.user.displayName ?: v.user.username, v.user.avatarUrl, size = 44.dp)
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Text(v.user.username?.let { "@$it" } ?: stringResource(R.string.common_someone), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Brand.Ink)
                            v.user.displayName?.takeIf { it.isNotBlank() }?.let { Text(it, fontSize = 13.sp, color = Brand.Muted) }
                        }
                        v.viewedInstant?.let { Text(time.format(java.util.Date.from(it)), fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted) }
                    }
                    if (v == items.last()) LaunchedEffect(v.user.id) { load(more = true) }
                }
            }
        }
    }
}
