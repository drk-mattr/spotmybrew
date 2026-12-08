package com.spotmybrew.app.ui.stories

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.CheckinUser
import com.spotmybrew.app.data.StoryGroup
import com.spotmybrew.app.data.StoryLogic
import com.spotmybrew.app.data.StorySession
import com.spotmybrew.app.data.currentPosition
import com.spotmybrew.app.data.hasLocationPermission
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.Avatar
import retrofit2.HttpException

/** Deja que una fila horizontal llegue a los bordes de la pantalla aunque la lista tenga padding a los lados. */
fun Modifier.bleed(horizontal: Dp): Modifier = layout { measurable, constraints ->
    val extra = horizontal.roundToPx() * 2
    val placeable = measurable.measure(constraints.copy(minWidth = constraints.minWidth + extra, maxWidth = constraints.maxWidth + extra))
    layout(placeable.width - extra, placeable.height) { placeable.place(-extra / 2, 0) }
}

/** Los grupos del rail con lo que ya viste en esta sesión. */
fun Session.shownStories(groups: List<StoryGroup>): List<StoryGroup> {
    var result = StoryLogic.live(groups, me = userId)
    viewedStories.keys.forEach { result = StoryLogic.markViewed(it, result, userId) }
    return result
}

/**
 * Círculos arriba del feed (solo con sesión): tú primero ("Tu story" con "+"), luego gente que sigues y de cerca.
 * Anillo naranja = sin ver. Si el API no tiene stories (404/401) no se muestra.
 */
@Composable
fun StoryRail(session: Session, modifier: Modifier = Modifier) {
    val context = LocalContext.current
    var groups by remember { mutableStateOf<List<StoryGroup>>(emptyList()) }
    var available by remember { mutableStateOf(true) }

    LaunchedEffect(session.storiesVersion) {
        val here = if (hasLocationPermission(context)) runCatching { currentPosition(context) }.getOrNull() else null
        try {
            groups = session.client.api.storyRail(here?.lat, here?.lng).items
            available = true
        } catch (e: HttpException) {
            // API sin stories todavía o sin sesión: no se muestra el rail.
            if (e.code() == 404 || e.code() == 401) available = false
        } catch (e: Exception) {
            // Sin red: se queda lo que había.
        }
    }
    if (!available || !session.signedIn) return

    val shown = session.shownStories(groups)
    val mine = shown.firstOrNull { it.user.id == session.userId }
    fun open(group: StoryGroup) {
        val index = shown.indexOfFirst { it.id == group.id }.takeIf { it >= 0 } ?: return
        session.storyViewer = StorySession(shown, StoryLogic.Position(index, StoryLogic.startIndex(shown[index])))
    }

    LazyRow(
        modifier.bleed(20.dp),
        contentPadding = PaddingValues(horizontal = 20.dp, vertical = 2.dp),
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        item(key = "mine") {
            val me = CheckinUser(session.userId ?: 0, session.username, session.displayName, session.avatarUrl)
            val label = stringResource(if (mine != null) R.string.story_view_yours else R.string.story_add)
            val addLabel = stringResource(R.string.story_add)
            Box {
                StoryCircle(
                    me, unseen = false, label = stringResource(R.string.story_yours), own = true, hasStories = mine != null,
                    modifier = Modifier.clickable(onClickLabel = label) { if (mine != null) open(mine) else session.composingStory = true },
                )
                Box(
                    Modifier
                        .align(Alignment.TopEnd)
                        .offset(x = 2.dp, y = 40.dp)
                        .size(24.dp)
                        .clip(CircleShape)
                        .background(Brand.Accent)
                        .border(3.dp, Brand.Bg, CircleShape)
                        .clickable { session.composingStory = true }
                        .semantics { contentDescription = addLabel; role = Role.Button },
                    contentAlignment = Alignment.Center,
                ) { Icon(AppIcons.Plus, null, tint = Brand.OnAccent, modifier = Modifier.size(12.dp)) }
            }
        }
        items(shown.filter { it.user.id != session.userId }, key = { it.id }) { group ->
            val handle = group.user.username?.let { "@$it" } ?: stringResource(R.string.common_someone)
            val a11y = stringResource(if (group.hasUnseen) R.string.story_of_unseen else R.string.story_of, handle)
            StoryCircle(
                group.user, unseen = group.hasUnseen, label = group.user.username.orEmpty(),
                modifier = Modifier.clickable { open(group) }.semantics(mergeDescendants = true) { contentDescription = a11y; role = Role.Button },
            )
        }
    }
}

/** Degradado del anillo "sin ver" (estrella → naranja). */
val UnseenRing = Brush.linearGradient(listOf(Brand.Star, Brand.Accent))

/** Un círculo del rail: foto con anillo (degradado si hay algo sin ver) y el @usuario abajo. */
@Composable
fun StoryCircle(
    user: CheckinUser,
    unseen: Boolean,
    label: String,
    modifier: Modifier = Modifier,
    own: Boolean = false,
    hasStories: Boolean = true,
    size: Dp = 64.dp,
) {
    Column(modifier.width(size + 8.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
        val ring = when {
            unseen -> Modifier.border(3.dp, UnseenRing, CircleShape)
            own && !hasStories -> Modifier
            else -> Modifier.border(2.dp, Brand.Line, CircleShape)
        }
        Box(Modifier.size(size).then(ring).padding(5.dp), contentAlignment = Alignment.Center) {
            Avatar(user.displayName ?: user.username, user.avatarUrl, size = size - 10.dp, own = own)
        }
        Text(
            label, fontSize = 11.sp, fontWeight = if (unseen) FontWeight.Bold else FontWeight.SemiBold,
            color = if (unseen || own) Brand.Ink else Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis, textAlign = TextAlign.Center,
        )
    }
}

internal val ScrimTop = Brush.verticalGradient(listOf(Color.Black.copy(alpha = 0.5f), Color.Transparent))
internal val ScrimBottom = Brush.verticalGradient(listOf(Color.Transparent, Color.Black.copy(alpha = 0.55f)))
