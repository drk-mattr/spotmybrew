package com.spotmybrew.app.ui.stories

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Undo
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.outlined.Circle
import androidx.compose.material.icons.outlined.Visibility
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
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
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.AppLocale
import com.spotmybrew.app.data.Highlight
import com.spotmybrew.app.data.HighlightBodies
import com.spotmybrew.app.data.HighlightChange
import com.spotmybrew.app.data.HighlightLogic
import com.spotmybrew.app.data.Story
import com.spotmybrew.app.data.StoryGroup
import com.spotmybrew.app.data.StoryLogic
import com.spotmybrew.app.data.StorySession
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.ConfirmDialog
import com.spotmybrew.app.ui.components.RoundIconButton
import com.spotmybrew.app.ui.components.SectionLabel
import kotlinx.coroutines.launch
import retrofit2.HttpException
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle

/** "12 dic." / "Dec 12" de una story (para miniaturas y lectores de pantalla). */
internal fun Story.shortDay(): String = DateTimeFormatter.ofPattern(if (AppLocale.current.language == "en") "MMM d" else "d MMM", AppLocale.current)
    .withZone(ZoneId.systemDefault()).format(createdInstant)

internal fun Story.longDate(): String = DateTimeFormatter.ofLocalizedDateTime(FormatStyle.MEDIUM, FormatStyle.SHORT).withLocale(AppLocale.current)
    .withZone(ZoneId.systemDefault()).format(createdInstant)

/** Borde punteado redondo ("+ Nueva"). */
internal fun Modifier.dashedCircle(color: Color): Modifier = drawBehind {
    drawCircle(color, radius = size.minDimension / 2 - 1.dp.toPx(), style = Stroke(2.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(), 4.dp.toPx()))))
}

// MARK: - Fila del perfil

/** "Destacadas": círculos fijos bajo los datos del perfil. En el tuyo, "+ Nueva" y mantener para editar o mover. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun HighlightsRow(session: Session, username: String, isMe: Boolean) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var items by remember(username) { mutableStateOf<List<Highlight>>(emptyList()) }
    var available by remember { mutableStateOf(true) }
    var loaded by remember(username) { mutableStateOf(false) }
    var opening by remember { mutableStateOf<Int?>(null) }
    var creating by remember { mutableStateOf(false) }
    var editing by remember { mutableStateOf<Highlight?>(null) }
    var menuFor by remember { mutableStateOf<Int?>(null) }

    fun open(h: Highlight) {
        if (opening != null) return
        opening = h.id
        scope.launch {
            runCatching { session.client.call { session.client.api.highlight(h.id) } }
                .onSuccess { detail ->
                    val stories = detail.stories.filter { session.deletedStories[it.id] != true }
                    val user = stories.firstOrNull()?.user
                    if (user == null) context.say(context.getString(if (isMe) R.string.highlight_empty_mine else R.string.highlight_empty_other))
                    else session.storyViewer = StorySession(listOf(StoryGroup(user, stories)), StoryLogic.Position(0, 0), highlight = detail.highlight)
                }
                .onFailure { context.say(it.message ?: context.getString(R.string.highlight_open_failed)) }
            opening = null
        }
    }

    fun move(from: Int, to: Int) {
        val before = items
        val ids = HighlightLogic.move(items.map { it.id }, from, to)
        items = ids.mapNotNull { id -> before.firstOrNull { it.id == id } }
        scope.launch {
            runCatching { session.client.expectOk { reorderHighlights(HighlightBodies.order(ids)) } }
                .onFailure { items = before; context.say(context.getString(R.string.highlight_order_failed)) }
        }
    }

    LaunchedEffect(username, session.highlightsVersion) {
        try {
            items = session.client.api.highlights(username).items
            available = true
        } catch (e: HttpException) {
            // API sin destacadas todavía (o perfil que no puedes ver): no se muestra la fila.
            if (e.code() == 404 || e.code() == 401) available = false
        } catch (e: Exception) {
            // Sin red: se queda lo que había.
        }
        loaded = true
        when (session.debugStoryFlag) {
            "openHighlight" -> items.firstOrNull()?.let { session.debugStoryFlag = null; open(it) }
            "editHighlight" -> items.firstOrNull()?.let { editing = it }
            "newHighlight" -> if (isMe) creating = true
        }
    }

    // Una destacada nueva sale primero: la fila regresa al inicio para que se vea.
    val rowState = rememberLazyListState()
    LaunchedEffect(items.firstOrNull()?.id) { if (items.isNotEmpty()) rowState.scrollToItem(0) }
    if (!available || !(isMe || items.isNotEmpty())) return
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        SectionLabel(stringResource(R.string.highlight_section))
        LazyRow(Modifier.bleed(20.dp), state = rowState, contentPadding = PaddingValues(horizontal = 20.dp, vertical = 2.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            itemsIndexed(items, key = { _, h -> h.id }) { i, h ->
                val a11y = stringResource(R.string.highlight_a11y, h.title, pluralStringResource(R.plurals.highlight_stories_count, h.storiesCount, h.storiesCount))
                Box {
                    HighlightCircle(
                        h, loading = opening == h.id,
                        modifier = Modifier
                            .combinedClickable(onLongClick = if (isMe) ({ menuFor = h.id }) else null) { open(h) }
                            .semantics(mergeDescendants = true) { contentDescription = a11y; role = Role.Button },
                    )
                    DropdownMenu(expanded = menuFor == h.id, onDismissRequest = { menuFor = null }, containerColor = Brand.Card, shape = RoundedCornerShape(16.dp)) {
                        val item: @Composable (Int, () -> Unit) -> Unit = { label, action ->
                            DropdownMenuItem(text = { Text(stringResource(label), fontSize = 15.sp, fontWeight = FontWeight.SemiBold) }, onClick = { menuFor = null; action() })
                        }
                        item(R.string.highlight_edit) { editing = h }
                        if (i > 0) item(R.string.highlight_move_left) { move(i, i - 1) }
                        if (i < items.size - 1) item(R.string.highlight_move_right) { move(i, i + 1) }
                    }
                }
            }
            if (isMe) item(key = "new") {
                val label = stringResource(R.string.highlight_new)
                Column(
                    Modifier.width(72.dp).clickable { creating = true }.semantics(mergeDescendants = true) { contentDescription = label; role = Role.Button },
                    horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Box(Modifier.size(64.dp).dashedCircle(Brand.Line), contentAlignment = Alignment.Center) {
                        Icon(AppIcons.PlusThin, null, tint = Brand.Ink, modifier = Modifier.size(22.dp))
                    }
                    Text(stringResource(R.string.highlight_new_short), fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = Brand.Ink, maxLines = 1)
                }
            }
        }
        if (isMe && loaded && items.isEmpty()) Text(stringResource(R.string.highlight_empty_hint), fontSize = 13.sp, color = Brand.Muted)
    }
    if (creating) HighlightCreateSheet(session) { creating = false; session.debugStoryFlag = null }
    editing?.let { h -> HighlightEditSheet(session, h, onDismiss = { editing = null; session.debugStoryFlag = null }) }
}

/** Círculo de una destacada: portada y título abajo. */
@Composable
fun HighlightCircle(highlight: Highlight, modifier: Modifier = Modifier, loading: Boolean = false, size: Dp = 64.dp) {
    Column(modifier.width(size + 8.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Box(Modifier.size(size).border(2.dp, Brand.Line, CircleShape).padding(5.dp), contentAlignment = Alignment.Center) {
            HighlightCover(highlight.coverUrl, size - 10.dp)
            if (loading) CircularProgressIndicator(color = Brand.Ink, strokeWidth = 2.dp, modifier = Modifier.size(22.dp))
        }
        Text(highlight.title, fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = Brand.Ink, maxLines = 1, overflow = TextOverflow.Ellipsis, textAlign = TextAlign.Center)
    }
}

/** Portada redonda (estrella si no tiene imagen). */
@Composable
fun HighlightCover(url: String?, size: Dp = 54.dp) {
    Box(Modifier.size(size).clip(CircleShape).background(Brand.Card), contentAlignment = Alignment.Center) {
        if (url != null) AsyncImage(url, null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
        else Icon(Icons.Filled.Star, null, tint = Brand.Star, modifier = Modifier.size(size * 0.36f))
    }
}

/** Miniatura 9:16 de una story para cuadrículas (con número de selección, marca de portada o de video). */
@Composable
fun StoryThumb(story: Story, modifier: Modifier = Modifier, number: Int? = null, cover: Boolean = false, dimmed: Boolean = false, views: Boolean = false, badges: Boolean = true) {
    val shape = RoundedCornerShape(12.dp)
    Box(modifier.aspectRatio(9f / 16f).clip(shape).background(Brand.Card)) {
        story.thumbUrl?.let { AsyncImage(it, null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize()) }
        if (dimmed) Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.6f)))
        if (number != null || cover) Box(Modifier.fillMaxSize().border(3.dp, Brand.Accent, shape))
        if (number != null) {
            Box(Modifier.align(Alignment.TopEnd).padding(6.dp).size(24.dp).clip(CircleShape).background(Brand.Accent), contentAlignment = Alignment.Center) {
                Text("$number", fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = Brand.OnAccent)
            }
        } else if (story.isVideo && badges) {
            Box(Modifier.align(Alignment.TopEnd).padding(6.dp).size(24.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.45f)), contentAlignment = Alignment.Center) {
                Icon(Icons.Filled.PlayArrow, null, tint = Color.White, modifier = Modifier.size(14.dp))
            }
        }
        val badge: @Composable (String, Color, Color) -> Unit = { text, bg, fg ->
            Box(Modifier.align(Alignment.BottomStart).padding(6.dp).height(20.dp).clip(CircleShape).background(bg).padding(horizontal = 7.dp), contentAlignment = Alignment.Center) {
                Text(text, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = fg, maxLines = 1)
            }
        }
        if (badges) when {
            cover -> badge(stringResource(R.string.highlight_cover_badge), Brand.Accent, Brand.OnAccent)
            views -> Row(
                Modifier.align(Alignment.BottomStart).padding(6.dp).height(20.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.5f)).padding(horizontal = 6.dp),
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(3.dp),
            ) {
                Icon(Icons.Outlined.Visibility, null, tint = Color.White, modifier = Modifier.size(11.dp))
                Text("${story.viewsCount ?: 0}", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Color.White)
            }
            else -> badge(story.shortDay(), Color.Black.copy(alpha = 0.5f), Color.White)
        }
    }
}

// MARK: - Hojas

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun TallSheet(onDismiss: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = Brand.Bg) {
        Column(Modifier.fillMaxWidth().fillMaxHeight(0.92f).navigationBarsPadding().imePadding(), content = content)
    }
}

@Composable
private fun SheetHeader(title: String, subtitle: String, onBack: (() -> Unit)? = null, leading: (@Composable () -> Unit)? = null, onClose: () -> Unit) {
    Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 12.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        onBack?.let { RoundIconButton(AppIcons.Back, stringResource(R.string.common_back), onClick = it) }
        leading?.invoke()
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, style = Brand.display(26, lineHeight = 1.0), modifier = Modifier.semantics { heading() })
            Text(subtitle, fontSize = 13.sp, color = Brand.Muted)
        }
        RoundIconButton(AppIcons.Close, stringResource(R.string.common_close), onClick = onClose)
    }
}

@Composable
private fun SheetFooter(text: String, enabled: Boolean, onClick: () -> Unit) {
    Box(Modifier.fillMaxWidth().background(Brand.Bg).padding(horizontal = 20.dp).padding(top = 8.dp, bottom = 16.dp)) {
        PrimaryButton(text, enabled = enabled, height = 54.dp, fontSize = 16, onClick = onClick)
    }
}

private enum class CreateStep { Pick, Name, Cover }

/** "+ Nueva": elegir stories (vivas y del Archivo) → nombre → portada. */
@Composable
fun HighlightCreateSheet(session: Session, preselected: Story? = null, onCreated: ((Highlight) -> Unit)? = null, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var step by remember { mutableStateOf(CreateStep.Pick) }
    var live by remember { mutableStateOf<List<Story>>(emptyList()) }
    var archive by remember { mutableStateOf<List<Story>>(emptyList()) }
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }
    var selection by remember { mutableStateOf(listOfNotNull(preselected?.id)) }
    var title by remember { mutableStateOf("") }
    var cover by remember { mutableStateOf<Int?>(null) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    val all = HighlightLogic.pickable(live + listOfNotNull(preselected), archive).filter { session.deletedStories[it.id] != true }
    val chosen = selection.mapNotNull { id -> all.firstOrNull { it.id == id } }
    val coverId = HighlightLogic.cover(cover, selection)
    val coverUrl = chosen.firstOrNull { it.id == coverId }?.thumbUrl

    LaunchedEffect(Unit) {
        val me = session.username ?: return@LaunchedEffect
        live = runCatching { session.client.api.userStories(me).items }.getOrDefault(emptyList())
        runCatching { session.client.api.storyArchive() }.onSuccess { archive = it.items; nextBefore = it.nextBefore }
        loaded = true
    }

    suspend fun loadMore() {
        val before = nextBefore ?: return
        nextBefore = null
        runCatching { session.client.api.storyArchive(before) }
            .onSuccess { archive = archive + it.items; nextBefore = it.nextBefore }
            .onFailure { nextBefore = before }
    }

    fun create() {
        busy = true
        error = null
        scope.launch {
            runCatching { session.client.call { HighlightBodies.decode(session.client.api.createHighlight(HighlightBodies.create(title, selection, coverId))) } }
                .onSuccess { h ->
                    session.highlightsVersion += 1
                    context.say(context.getString(R.string.highlight_created, h.title))
                    onCreated?.invoke(h)
                    onDismiss()
                }
                .onFailure { error = it.message ?: context.getString(R.string.highlight_create_failed) }
            busy = false
        }
    }

    TallSheet(onDismiss) {
        SheetHeader(
            stringResource(R.string.highlight_new),
            when (step) {
                CreateStep.Pick -> if (selection.isEmpty()) stringResource(R.string.highlight_pick_subtitle) else pluralStringResource(R.plurals.highlight_picked, selection.size, selection.size)
                CreateStep.Name -> stringResource(R.string.highlight_name_subtitle)
                CreateStep.Cover -> stringResource(R.string.highlight_cover_subtitle)
            },
            onBack = if (step == CreateStep.Pick) null else ({ step = if (step == CreateStep.Cover) CreateStep.Name else CreateStep.Pick }),
            onClose = onDismiss,
        )
        when (step) {
            CreateStep.Pick -> {
                LazyVerticalGrid(GridCells.Fixed(3), Modifier.weight(1f), contentPadding = PaddingValues(horizontal = 20.dp, vertical = 4.dp), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    if (!loaded) item(span = { GridItemSpan(3) }) { Loading() }
                    if (loaded && all.isEmpty()) item(span = { GridItemSpan(3) }) {
                        Column(Modifier.fillMaxWidth().padding(top = 48.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            Text(stringResource(R.string.highlight_no_stories_title), fontSize = 17.sp, fontWeight = FontWeight.Bold, color = Brand.Ink)
                            Text(stringResource(R.string.highlight_no_stories_text), fontSize = 14.sp, color = Brand.Muted, textAlign = TextAlign.Center)
                        }
                    }
                    items(all, key = { it.id }) { story ->
                        val index = selection.indexOf(story.id).takeIf { it >= 0 }
                        val a11y = stringResource(R.string.highlight_story_a11y, story.longDate())
                        StoryThumb(
                            story, number = index?.plus(1),
                            modifier = Modifier.clickable { selection = HighlightLogic.toggle(story.id, selection) }
                                .semantics { contentDescription = a11y; selected = index != null },
                        )
                        if (story == all.last()) LaunchedEffect(story.id) { loadMore() }
                    }
                }
                SheetFooter(stringResource(R.string.highlight_next), enabled = selection.isNotEmpty()) { step = CreateStep.Name }
            }
            CreateStep.Name -> {
                val focus = remember { FocusRequester() }
                LaunchedEffect(Unit) { runCatching { focus.requestFocus() } }
                Column(Modifier.weight(1f).padding(horizontal = 20.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                    Box(Modifier.fillMaxWidth().padding(top = 8.dp), contentAlignment = Alignment.Center) {
                        Box(Modifier.border(2.dp, Brand.Line, CircleShape).padding(6.dp)) { HighlightCover(coverUrl, 96.dp) }
                    }
                    SheetField(title, { title = it.take(HighlightLogic.MAX_TITLE) }, stringResource(R.string.highlight_name_hint), ImeAction.Next, modifier = Modifier.focusRequester(focus)) {
                        if (HighlightLogic.canSave(title)) step = CreateStep.Cover
                    }
                    Text("${title.length}/${HighlightLogic.MAX_TITLE}", fontSize = 12.sp, color = Brand.Faint, modifier = Modifier.align(Alignment.End))
                }
                SheetFooter(stringResource(R.string.highlight_next), enabled = HighlightLogic.canSave(title)) { step = CreateStep.Cover }
            }
            CreateStep.Cover -> {
                LazyVerticalGrid(GridCells.Fixed(3), Modifier.weight(1f), contentPadding = PaddingValues(horizontal = 20.dp, vertical = 4.dp), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    item(span = { GridItemSpan(3) }) {
                        Column(Modifier.fillMaxWidth().padding(bottom = 10.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Box(Modifier.border(2.dp, Brand.Line, CircleShape).padding(6.dp)) { HighlightCover(coverUrl, 96.dp) }
                            Text(HighlightLogic.clean(title), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Brand.Ink)
                        }
                    }
                    items(chosen, key = { it.id }) { story ->
                        val label = stringResource(R.string.highlight_use_cover)
                        StoryThumb(story, cover = story.id == coverId, modifier = Modifier.clickable { cover = story.id }.semantics { contentDescription = label; selected = story.id == coverId })
                    }
                }
                error?.let { Text(it, fontSize = 13.sp, color = Brand.Error, modifier = Modifier.padding(horizontal = 20.dp)) }
                SheetFooter(stringResource(if (busy) R.string.highlight_saving else R.string.highlight_create), enabled = !busy) { create() }
            }
        }
    }
}

/** Campo de una línea con el estilo de la app (nombre de la destacada). */
@Composable
internal fun SheetField(value: String, onChange: (String) -> Unit, placeholder: String, ime: ImeAction, background: Color = Brand.Card, modifier: Modifier = Modifier, onIme: () -> Unit) {
    androidx.compose.foundation.text.BasicTextField(
        value = value,
        onValueChange = onChange,
        singleLine = true,
        textStyle = androidx.compose.ui.text.TextStyle(fontFamily = com.spotmybrew.app.ui.Inter, fontSize = 16.sp, color = Brand.Ink),
        cursorBrush = androidx.compose.ui.graphics.SolidColor(Brand.Accent),
        keyboardOptions = KeyboardOptions(imeAction = ime),
        keyboardActions = KeyboardActions(onAny = { onIme() }),
        modifier = modifier.fillMaxWidth().semantics { contentDescription = placeholder },
        decorationBox = { inner ->
            Box(
                Modifier.fillMaxWidth().height(52.dp).clip(RoundedCornerShape(16.dp)).background(background).border(1.dp, Brand.Line, RoundedCornerShape(16.dp)).padding(horizontal = 16.dp),
                contentAlignment = Alignment.CenterStart,
            ) {
                if (value.isEmpty()) Text(placeholder, fontSize = 16.sp, color = Brand.Faint, maxLines = 1, overflow = TextOverflow.Ellipsis)
                inner()
            }
        },
    )
}

@Composable
private fun Loading() {
    Box(Modifier.fillMaxWidth().padding(top = 60.dp), contentAlignment = Alignment.Center) {
        CircularProgressIndicator(color = Brand.Accent, strokeWidth = 3.dp, modifier = Modifier.size(28.dp))
    }
}

// MARK: - Destacar (desde el visor o el Archivo)

/** "Destacar": agrega (o quita) la story de tus destacadas, o crea una nueva con ella de portada. */
@Composable
fun HighlightPickerSheet(session: Session, story: Story, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var items by remember { mutableStateOf<List<Highlight>>(emptyList()) }
    var inside by remember { mutableStateOf(story.highlightIds.orEmpty().toSet()) }
    var loaded by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf<Int?>(null) }
    var newTitle by remember { mutableStateOf("") }
    var creatingNew by remember { mutableStateOf(false) }

    LaunchedEffect(Unit) {
        val me = session.username ?: return@LaunchedEffect
        runCatching { session.client.call { session.client.api.highlights(me) } }
            .onSuccess { items = it.items; if (it.items.isEmpty()) creatingNew = true }
            .onFailure { context.say(it.message ?: context.getString(R.string.highlight_load_failed)) }
        loaded = true
    }

    fun toggle(h: Highlight) {
        val adding = h.id !in inside
        busy = h.id
        scope.launch {
            val change = if (adding) HighlightChange(addStoryIds = listOf(story.id)) else HighlightChange(removeStoryIds = listOf(story.id))
            runCatching { session.client.call { HighlightBodies.decode(session.client.api.updateHighlight(h.id, change.json())) } }
                .onSuccess { updated ->
                    inside = if (adding) inside + h.id else inside - h.id
                    items = items.map { if (it.id == h.id) updated else it }
                    session.highlightsVersion += 1
                    context.say(context.getString(if (adding) R.string.highlight_added_to else R.string.highlight_removed_from, h.title))
                }
                .onFailure { context.say(it.message ?: context.getString(R.string.highlight_save_failed)) }
            busy = null
        }
    }

    fun createNew() {
        if (!HighlightLogic.canSave(newTitle) || busy != null) return
        busy = -1
        scope.launch {
            runCatching { session.client.call { HighlightBodies.decode(session.client.api.createHighlight(HighlightBodies.create(newTitle, listOf(story.id), story.id))) } }
                .onSuccess { h ->
                    session.highlightsVersion += 1
                    context.say(context.getString(R.string.highlight_created, h.title))
                    onDismiss()
                }
                .onFailure { context.say(it.message ?: context.getString(R.string.highlight_create_failed)) }
            busy = null
        }
    }

    TallSheet(onDismiss) {
        SheetHeader(
            stringResource(R.string.story_highlight), stringResource(R.string.highlight_picker_subtitle),
            leading = { StoryThumb(story, Modifier.width(40.dp), badges = false) }, onClose = onDismiss,
        )
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 24.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            if (creatingNew) {
                Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(Brand.Card).padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    SheetField(newTitle, { newTitle = it.take(HighlightLogic.MAX_TITLE) }, stringResource(R.string.highlight_name_field), ImeAction.Done, background = Brand.Bg) { createNew() }
                    PrimaryButton(stringResource(if (busy == -1) R.string.highlight_saving else R.string.highlight_create), enabled = busy == null && HighlightLogic.canSave(newTitle), height = 50.dp, fontSize = 16) { createNew() }
                }
            } else {
                Row(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(Brand.Card).clickable { creatingNew = true }.padding(14.dp),
                    verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Box(Modifier.size(44.dp).dashedCircle(Brand.Line), contentAlignment = Alignment.Center) { Icon(AppIcons.PlusThin, null, tint = Brand.Ink, modifier = Modifier.size(18.dp)) }
                    Text(stringResource(R.string.highlight_new), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Brand.Ink)
                }
            }
            if (!loaded) Loading()
            items.forEach { h ->
                val on = h.id in inside
                Row(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(Brand.Card).clickable(enabled = busy == null) { toggle(h) }
                        .semantics(mergeDescendants = true) { selected = on }.padding(14.dp),
                    verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    HighlightCover(h.coverUrl, 44.dp)
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(h.title, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Brand.Ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text(pluralStringResource(R.plurals.highlight_stories_count, h.storiesCount, h.storiesCount), fontSize = 13.sp, color = Brand.Muted)
                    }
                    if (busy == h.id) CircularProgressIndicator(color = Brand.Accent, strokeWidth = 2.dp, modifier = Modifier.size(22.dp))
                    else Icon(if (on) Icons.Filled.CheckCircle else Icons.Outlined.Circle, null, tint = if (on) Brand.Accent else Brand.Faint, modifier = Modifier.size(24.dp))
                }
            }
        }
    }
}

// MARK: - Editar

/** Editar destacada: nombre, portada (tocar una story), quitar stories (✕) y borrar. */
@Composable
fun HighlightEditSheet(session: Session, highlight: Highlight, onDismiss: () -> Unit, onDeleted: (() -> Unit)? = null, onSaved: ((Highlight) -> Unit)? = null) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var stories by remember { mutableStateOf<List<Story>>(emptyList()) }
    var original by remember { mutableStateOf<Highlight?>(null) }
    var title by remember { mutableStateOf(highlight.title) }
    var cover by remember { mutableStateOf<Int?>(null) }
    var removed by remember { mutableStateOf<Set<Int>>(emptySet()) }
    var loaded by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var confirmDelete by remember { mutableStateOf(false) }
    val remaining = stories.map { it.id }.filter { it !in removed }
    val shownCover = HighlightLogic.cover(cover, remaining)

    LaunchedEffect(highlight.id) {
        runCatching { session.client.call { session.client.api.highlight(highlight.id) } }
            .onSuccess { d ->
                original = d.highlight
                stories = d.stories.filter { session.deletedStories[it.id] != true }
                cover = d.highlight.coverStoryId
            }
            .onFailure { error = it.message ?: context.getString(R.string.highlight_open_failed) }
        loaded = true
    }

    fun save() {
        val change = HighlightLogic.change(original ?: highlight, stories, title, cover, removed)
        if (change.isEmpty) { onDismiss(); return }
        busy = true
        error = null
        scope.launch {
            runCatching { session.client.call { HighlightBodies.decode(session.client.api.updateHighlight(highlight.id, change.json())) } }
                .onSuccess {
                    session.highlightsVersion += 1
                    context.say(context.getString(R.string.highlight_saved))
                    onSaved?.invoke(it)
                    onDismiss()
                }
                .onFailure { error = it.message ?: context.getString(R.string.highlight_save_failed) }
            busy = false
        }
    }

    fun delete() {
        busy = true
        scope.launch {
            runCatching { session.client.expectOk { deleteHighlight(highlight.id) } }
                .onSuccess {
                    session.highlightsVersion += 1
                    context.say(context.getString(R.string.highlight_deleted))
                    onDismiss()
                    onDeleted?.invoke()
                }
                .onFailure { error = it.message ?: context.getString(R.string.highlight_delete_failed) }
            busy = false
        }
    }

    TallSheet(onDismiss) {
        SheetHeader(stringResource(R.string.highlight_edit), stringResource(R.string.highlight_edit_subtitle), onClose = onDismiss)
        LazyVerticalGrid(GridCells.Fixed(3), Modifier.weight(1f), contentPadding = PaddingValues(horizontal = 20.dp, vertical = 4.dp), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            item(span = { GridItemSpan(3) }) {
                Row(Modifier.fillMaxWidth().padding(bottom = 10.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    HighlightCover(stories.firstOrNull { it.id == shownCover }?.thumbUrl ?: if (loaded) null else highlight.coverUrl, 64.dp)
                    Box(Modifier.weight(1f)) {
                        SheetField(title, { title = it.take(HighlightLogic.MAX_TITLE) }, stringResource(R.string.highlight_name), ImeAction.Done) {}
                    }
                }
            }
            if (!loaded) item(span = { GridItemSpan(3) }) { Loading() }
            if (loaded && stories.isEmpty()) item(span = { GridItemSpan(3) }) { Text(stringResource(R.string.highlight_edit_empty), fontSize = 14.sp, color = Brand.Muted) }
            items(stories, key = { it.id }) { story ->
                val out = story.id in removed
                val coverLabel = stringResource(R.string.highlight_use_cover)
                val toggleLabel = stringResource(if (out) R.string.highlight_put_back else R.string.highlight_remove_from)
                Box {
                    StoryThumb(
                        story, cover = !out && story.id == shownCover, dimmed = out,
                        modifier = Modifier.clickable(enabled = !out) { cover = story.id }.semantics { contentDescription = coverLabel; selected = story.id == shownCover },
                    )
                    Box(
                        Modifier.align(Alignment.TopStart).padding(6.dp).size(26.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.6f))
                            .clickable { removed = if (out) removed - story.id else removed + story.id }
                            .semantics { contentDescription = toggleLabel; role = Role.Button },
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(if (out) Icons.AutoMirrored.Filled.Undo else AppIcons.Close, null, tint = Color.White, modifier = Modifier.size(13.dp))
                    }
                }
            }
            item(span = { GridItemSpan(3) }) {
                Column(Modifier.fillMaxWidth().padding(top = 8.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                    error?.let { Text(it, fontSize = 13.sp, color = Brand.Error) }
                    TextButton(onClick = { confirmDelete = true }) {
                        Text(stringResource(R.string.highlight_delete), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Brand.Error)
                    }
                }
            }
        }
        SheetFooter(stringResource(if (busy) R.string.highlight_saving else R.string.common_save), enabled = !busy && loaded && HighlightLogic.canSave(title)) { save() }
    }
    if (confirmDelete) {
        ConfirmDialog(
            title = stringResource(R.string.highlight_delete_title, highlight.title),
            text = stringResource(R.string.highlight_delete_text),
            confirm = stringResource(R.string.highlight_delete),
            onConfirm = { confirmDelete = false; delete() },
            onDismiss = { confirmDelete = false },
        )
    }
}
