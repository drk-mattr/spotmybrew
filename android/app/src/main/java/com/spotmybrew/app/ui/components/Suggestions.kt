package com.spotmybrew.app.ui.components

import android.content.Intent
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.IosShare
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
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
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Invite
import com.spotmybrew.app.data.ShortLinks
import com.spotmybrew.app.data.LocationState
import com.spotmybrew.app.data.Suggestion
import com.spotmybrew.app.data.SuggestionLogic
import com.spotmybrew.app.data.resolve
import com.spotmybrew.app.data.text
import com.spotmybrew.app.ui.Brand
import kotlinx.coroutines.launch

// Contrato v8 §2 y §3: sugerencias de gente a seguir e invitar amigos.

/** Abre la hoja de compartir de Android con el texto de invitación y tu link (null si no hay link). */
@Composable
fun rememberInviteShare(session: Session): () -> Unit {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    return {
        Invite.url(session.inviteUrl, session.username)?.let { long ->
            // Link corto (cuenta los clics); si el API tarda, el link largo.
            scope.launch {
                val url = ShortLinks.shorten(session.client.api, long)
                val text = Invite.text(url).resolve(context.resources)
                val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text)
                runCatching { context.startActivity(Intent.createChooser(send, context.getString(R.string.invite_title)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
            }
        }
    }
}

/** GET /v1/suggestions (con tu ubicación si ya diste permiso). null = el API todavía no las tiene (o falló). */
suspend fun loadSuggestions(session: Session, location: LocationState?, limit: Int = 20): List<Suggestion>? {
    val here = (location as? LocationState.Ready)?.position
    return runCatching { session.client.call { session.client.api.suggestions(limit, here?.lat, here?.lng).items } }.getOrNull()
}

/** Carrusel "Sugerencias para ti" (Inicio): tarjetas con avatar, nombre, razón, Seguir y ✕, y al final invitar. */
@Composable
fun SuggestionsCarousel(session: Session, items: List<Suggestion>, onUser: (String) -> Unit, onSeeAll: () -> Unit) {
    val shown = SuggestionLogic.visible(items, session.dismissedSuggestions.keys, session.username)
    if (shown.isEmpty()) return
    Column(Modifier.fillMaxWidth().padding(vertical = 4.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            SectionLabel(stringResource(R.string.suggest_title), Modifier.weight(1f))
            Text(
                stringResource(R.string.suggest_see_all), fontSize = 13.sp, fontWeight = FontWeight.Bold, color = Brand.Accent,
                modifier = Modifier.clip(RoundedCornerShape(10.dp)).clickable(onClick = onSeeAll).padding(horizontal = 6.dp, vertical = 4.dp),
            )
        }
        LazyRow(
            Modifier.fillMaxWidth().bleedRow(),
            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 2.dp),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            items(shown, key = { it.user.id }) { s -> SuggestionCard(session, s, onUser) }
            item(key = "invite") { InviteCardSmall(session) }
        }
    }
}

/** El carrusel se sale del padding de la lista para que las tarjetas lleguen al borde. */
private fun Modifier.bleedRow(horizontal: androidx.compose.ui.unit.Dp = 20.dp): Modifier = this.then(
    Modifier.layout { measurable, constraints ->
        val extra = horizontal.roundToPx() * 2
        val width = if (constraints.hasBoundedWidth) constraints.maxWidth + extra else constraints.maxWidth
        val placeable = measurable.measure(constraints.copy(minWidth = width, maxWidth = width))
        layout(constraints.maxWidth, placeable.height) { placeable.place(-horizontal.roundToPx(), 0) }
    },
)

/** Una tarjeta del carrusel (164 dp). */
@Composable
fun SuggestionCard(session: Session, suggestion: Suggestion, onUser: (String) -> Unit) {
    val user = suggestion.user
    val scope = rememberCoroutineScope()
    Box(Modifier.width(164.dp).clip(RoundedCornerShape(22.dp)).background(Brand.Card)) {
        Column(
            Modifier.fillMaxWidth().padding(start = 12.dp, end = 12.dp, top = 18.dp, bottom = 14.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Column(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).clickable { user.username?.let(onUser) }.semantics(mergeDescendants = true) {},
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Avatar(user.displayName ?: user.username, user.avatarUrl, size = 64.dp)
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(
                        user.displayName?.takeIf { it.isNotBlank() } ?: user.handle, fontSize = 14.sp, fontWeight = FontWeight.Bold,
                        maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f, fill = false),
                    )
                    if (user.privateAccount) PrivateBadge(10.dp)
                }
                Text(user.handle, fontSize = 12.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(
                    SuggestionLogic.reasonText(suggestion).text(), fontSize = 12.sp, color = Brand.InkSoft, textAlign = TextAlign.Center,
                    maxLines = 2, overflow = TextOverflow.Ellipsis, lineHeight = 16.sp, modifier = Modifier.height(32.dp),
                )
            }
            FollowButton(session, user, compact = true)
        }
        val dismiss = stringResource(R.string.suggest_dismiss, user.handle)
        Box(
            Modifier.align(Alignment.TopEnd).padding(4.dp).size(32.dp).clip(CircleShape)
                .clickable { user.username?.let { scope.launch { session.dismissSuggestion(it) } } }
                .semantics { contentDescription = dismiss; role = Role.Button },
            contentAlignment = Alignment.Center,
        ) { Icon(AppIcons.Close, null, tint = Brand.Muted, modifier = Modifier.size(12.dp)) }
    }
}

/** Fila de sugerencia (Buscar personas con la caja vacía y la lista completa). */
@Composable
fun SuggestionRow(session: Session, suggestion: Suggestion, onUser: (String) -> Unit) {
    val user = suggestion.user
    val scope = rememberCoroutineScope()
    val dismiss = stringResource(R.string.suggest_dismiss, user.handle)
    PersonRow(
        user = user,
        me = false,
        onOpen = { user.username?.let(onUser) },
        onFollow = {},
        session = session,
        subtitle = SuggestionLogic.reasonText(suggestion).text(),
        menu = {
            Box(
                Modifier.size(30.dp, 40.dp).clip(RoundedCornerShape(10.dp))
                    .clickable { user.username?.let { scope.launch { session.dismissSuggestion(it) } } }
                    .semantics { contentDescription = dismiss; role = Role.Button },
                contentAlignment = Alignment.Center,
            ) { Icon(AppIcons.Close, null, tint = Brand.Muted, modifier = Modifier.size(12.dp)) }
        },
    )
}

/** Tarjeta "Invitar amigos" (listas y perfil): logo, cuántos se unieron y compartir el link. */
@Composable
fun InviteCard(session: Session) {
    if (Invite.url(session.inviteUrl, session.username) == null) return
    val share = rememberInviteShare(session)
    val subtitle = Invite.countText(session.invitedCount).text()
    val title = stringResource(R.string.invite_title)
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(Brand.Card)
            .clickable(onClick = share)
            .semantics(mergeDescendants = true) { contentDescription = "$title. $subtitle"; role = Role.Button }
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        BrandLogo(40.dp, decorative = true)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, fontSize = 16.sp, fontWeight = FontWeight.Bold)
            Text(subtitle, fontSize = 13.sp, color = Brand.Muted, maxLines = 2)
        }
        Box(Modifier.size(36.dp).clip(CircleShape).background(Brand.Accent), contentAlignment = Alignment.Center) {
            Icon(Icons.Filled.IosShare, null, tint = Brand.OnAccent, modifier = Modifier.size(18.dp))
        }
    }
}

/** Botón "Invitar amigos" para estados vacíos. */
@Composable
fun InviteButton(session: Session) {
    if (Invite.url(session.inviteUrl, session.username) == null) return
    val share = rememberInviteShare(session)
    val shape = RoundedCornerShape(25.dp)
    Row(
        Modifier.fillMaxWidth().heightIn(min = 50.dp).clip(shape).background(Brand.Card).clickable(onClick = share).semantics { role = Role.Button },
        horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Filled.IosShare, null, tint = Brand.Ink, modifier = Modifier.size(18.dp))
        Text(stringResource(R.string.invite_title), fontSize = 15.sp, fontWeight = FontWeight.Bold, modifier = Modifier.padding(start = 8.dp))
    }
}

/** Última tarjeta del carrusel: invitar. */
@Composable
fun InviteCardSmall(session: Session) {
    if (Invite.url(session.inviteUrl, session.username) == null) return
    val share = rememberInviteShare(session)
    Column(
        Modifier
            .width(164.dp)
            .clip(RoundedCornerShape(22.dp))
            .background(Brand.Card)
            .clickable(onClickLabel = stringResource(R.string.invite_title), onClick = share)
            .padding(start = 12.dp, end = 12.dp, top = 18.dp, bottom = 14.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        BrandLogo(64.dp, decorative = true)
        Text(stringResource(R.string.invite_small_title), fontSize = 14.sp, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center, maxLines = 2)
        Text(stringResource(R.string.invite_small_text), fontSize = 12.sp, color = Brand.Muted, textAlign = TextAlign.Center, maxLines = 2, modifier = Modifier.height(32.dp))
        Box(Modifier.height(34.dp).clip(RoundedCornerShape(17.dp)).background(Brand.Accent).padding(horizontal = 14.dp), contentAlignment = Alignment.Center) {
            Text(stringResource(R.string.profile_invite), fontSize = 13.sp, fontWeight = FontWeight.Bold, color = Brand.OnAccent)
        }
    }
}
