package com.spotmybrew.app.ui.stories

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.History
import androidx.compose.material.icons.outlined.StarOutline
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.AppLocale
import com.spotmybrew.app.data.ChatLogic
import com.spotmybrew.app.data.Story
import com.spotmybrew.app.data.StoryGroup
import com.spotmybrew.app.data.StoryLogic
import com.spotmybrew.app.data.StorySession
import com.spotmybrew.app.data.text
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.RoundIconButton
import com.spotmybrew.app.ui.components.SectionLabel
import com.spotmybrew.app.ui.screens.NavClearance
import retrofit2.HttpException
import java.time.LocalDate

/**
 * Archivo de stories: las tuyas que ya pasaron sus 24 h (solo tú las ves), en cuadrícula por día.
 * Tocar una abre el visor (con "Visto por N", borrar y Destacar); mantener = "Destacar"; la estrella = nueva destacada.
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun StoryArchiveScreen(session: Session, nav: Nav) {
    var stories by remember { mutableStateOf<List<Story>>(emptyList()) }
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }
    var loadingMore by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var highlighting by remember { mutableStateOf<Story?>(null) }
    var creating by remember { mutableStateOf(false) }
    var menuFor by remember { mutableStateOf<Int?>(null) }

    LaunchedEffect(session.storiesVersion) {
        try {
            val page = session.client.call { session.client.api.storyArchive() }
            stories = page.items
            nextBefore = page.nextBefore
            error = null
        } catch (e: HttpException) {
            stories = emptyList()
        } catch (e: Exception) {
            if (stories.isEmpty()) error = e.message
        }
        loaded = true
    }

    suspend fun loadMore() {
        val before = nextBefore ?: return
        if (loadingMore) return
        loadingMore = true
        runCatching { session.client.api.storyArchive(before) }.onSuccess { stories = stories + it.items; nextBefore = it.nextBefore }
        loadingMore = false
    }

    val shown = stories.filter { session.deletedStories[it.id] != true }
    fun open(story: Story) {
        val index = shown.indexOfFirst { it.id == story.id }.takeIf { it >= 0 } ?: return
        session.storyViewer = StorySession(listOf(StoryGroup(story.user, shown)), StoryLogic.Position(0, index), archive = true)
    }

    val status = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val today = LocalDate.now()
    LazyVerticalGrid(
        GridCells.Fixed(3),
        Modifier.fillMaxSize().background(Brand.Bg),
        contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = status + 20.dp, bottom = NavClearance),
        horizontalArrangement = Arrangement.spacedBy(6.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        item(span = { GridItemSpan(3) }) {
            Column(Modifier.padding(bottom = 10.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    RoundIconButton(AppIcons.Back, stringResource(R.string.common_back)) { nav.back() }
                    Box(Modifier.weight(1f))
                    val newLabel = stringResource(R.string.highlight_new)
                    Box(
                        Modifier.size(44.dp).background(Brand.Card, RoundedCornerShape(22.dp)).combinedClickable(onClick = { creating = true })
                            .semantics { contentDescription = newLabel; role = Role.Button },
                        contentAlignment = Alignment.Center,
                    ) { Icon(Icons.Outlined.StarOutline, null, tint = Brand.Ink, modifier = Modifier.size(21.dp)) }
                }
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(stringResource(R.string.story_archive_title), style = Brand.display(34, lineHeight = 1.0), modifier = Modifier.semantics { heading() })
                    Text(stringResource(R.string.story_archive_subtitle), fontSize = 14.sp, color = Brand.Muted)
                }
            }
        }
        if (!loaded) item(span = { GridItemSpan(3) }) {
            Box(Modifier.fillMaxWidth().padding(top = 60.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = Brand.Accent, strokeWidth = 3.dp, modifier = Modifier.size(28.dp)) }
        }
        error?.takeIf { shown.isEmpty() }?.let { item(span = { GridItemSpan(3) }) { Text(it, fontSize = 14.sp, color = Brand.Error) } }
        if (loaded && shown.isEmpty() && error == null) item(span = { GridItemSpan(3) }) {
            Column(Modifier.fillMaxWidth().padding(top = 48.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Icon(Icons.Outlined.History, null, tint = Brand.Faint, modifier = Modifier.size(34.dp))
                Text(stringResource(R.string.story_archive_empty_title), fontSize = 17.sp, fontWeight = FontWeight.Bold, color = Brand.Ink, textAlign = TextAlign.Center)
                Text(stringResource(R.string.story_archive_empty_text), fontSize = 14.sp, color = Brand.Muted, textAlign = TextAlign.Center)
                PrimaryButton(stringResource(R.string.story_archive_upload), modifier = Modifier.width(240.dp).padding(top = 4.dp), height = 48.dp, fontSize = 16) { session.composingStory = true }
            }
        }
        StoryLogic.archiveDays(shown).forEach { (day, items) ->
            item(span = { GridItemSpan(3) }, key = "day-$day") {
                SectionLabel(ChatLogic.dayLabel(day, today, AppLocale.current).text(), Modifier.padding(top = 10.dp, bottom = 2.dp))
            }
            items(items, key = { it.id }) { story ->
                val a11y = stringResource(R.string.story_archive_tile_a11y, story.longDate(), story.viewsCount ?: 0)
                Box {
                    StoryThumb(
                        story, views = true,
                        modifier = Modifier.combinedClickable(onLongClick = { menuFor = story.id }) { open(story) }
                            .semantics { contentDescription = a11y; role = Role.Button },
                    )
                    DropdownMenu(expanded = menuFor == story.id, onDismissRequest = { menuFor = null }, containerColor = Brand.Card, shape = RoundedCornerShape(16.dp)) {
                        DropdownMenuItem(text = { Text(stringResource(R.string.story_highlight), fontSize = 15.sp, fontWeight = FontWeight.SemiBold) }, onClick = { menuFor = null; highlighting = story })
                    }
                }
                if (story.id == shown.last().id) LaunchedEffect(story.id) { loadMore() }
            }
        }
        if (loadingMore) item(span = { GridItemSpan(3) }) {
            Box(Modifier.fillMaxWidth().padding(12.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = Brand.Accent, strokeWidth = 2.dp, modifier = Modifier.size(22.dp)) }
        }
    }
    highlighting?.let { s -> HighlightPickerSheet(session, s) { highlighting = null } }
    if (creating) HighlightCreateSheet(session) { creating = false }
}
