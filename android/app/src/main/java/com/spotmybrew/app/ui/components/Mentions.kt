package com.spotmybrew.app.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.LinkAnnotation
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextLinkStyles
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withLink
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Mention
import com.spotmybrew.app.data.MentionSuggestion
import com.spotmybrew.app.data.Mentions
import com.spotmybrew.app.ui.Brand
import kotlinx.coroutines.delay

/** Qué hacer al tocar una @mención (Root abre el perfil o el lugar; la hoja de comentarios se cierra antes). */
val LocalMentionOpen = compositionLocalOf<(Mention) -> Unit> { {} }

/** Texto con las @menciones como links. `onAccent`: en burbujas de acento (mis mensajes) van subrayadas. */
@Composable
fun MentionText(
    text: String,
    mentions: List<Mention>?,
    style: TextStyle,
    modifier: Modifier = Modifier,
    onAccent: Boolean = false,
    maxLines: Int = Int.MAX_VALUE,
) {
    val open = LocalMentionOpen.current
    val linkStyle = TextLinkStyles(
        SpanStyle(
            color = if (onAccent) style.color else Brand.Accent,
            fontWeight = FontWeight.SemiBold,
            textDecoration = if (onAccent) TextDecoration.Underline else null,
        ),
    )
    val annotated = remember(text, mentions, onAccent) {
        buildAnnotatedString {
            Mentions.parts(text, mentions).forEach { part ->
                val mention = part.mention
                if (mention == null) append(part.text)
                else withLink(LinkAnnotation.Clickable("mention-${mention.type}-${mention.handle}", linkStyle) { open(mention) }) { append(part.text) }
            }
        }
    }
    Text(annotated, style = style, modifier = modifier, maxLines = maxLines, overflow = TextOverflow.Ellipsis)
}

/** Sugerencias al escribir "@…" (personas que sigues primero, luego lugares). Tocar una completa el texto. */
@Composable
fun MentionSuggestionsBar(session: Session, text: String, onPick: (String) -> Unit, modifier: Modifier = Modifier) {
    val query = Mentions.trailingQuery(text)
    var items by remember { mutableStateOf<List<MentionSuggestion>>(emptyList()) }
    LaunchedEffect(query) {
        if (query == null) {
            items = emptyList()
            return@LaunchedEffect
        }
        delay(150)
        items = runCatching { session.client.call { session.client.api.mentionSuggestions(query) }.items }.getOrDefault(emptyList())
    }
    if (query == null || items.isEmpty()) return
    LazyRow(modifier, horizontalArrangement = Arrangement.spacedBy(8.dp), contentPadding = PaddingValues(horizontal = 2.dp)) {
        items(items, key = { it.key }) { item ->
            Row(
                Modifier
                    .clip(RoundedCornerShape(24.dp))
                    .background(Brand.Card)
                    .border(1.dp, Brand.Line, RoundedCornerShape(24.dp))
                    .clickable { onPick(Mentions.complete(text, item.handle)); items = emptyList() }
                    .padding(start = 6.dp, end = 12.dp, top = 6.dp, bottom = 6.dp)
                    .semantics(mergeDescendants = true) { contentDescription = "@${item.handle}, ${item.subtitle}" },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                if (item.type == "cafe") KindTile(item.kind, 28.dp, 14.dp, radius = 14.dp)
                else Avatar(item.displayName ?: item.username, item.avatarUrl, size = 28.dp)
                Column {
                    Text("@${item.handle}", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Brand.Ink, maxLines = 1)
                    if (item.subtitle.isNotEmpty()) Text(item.subtitle, fontSize = 12.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
        }
    }
}
