package com.spotmybrew.app.ui.components

import com.spotmybrew.app.R
import androidx.compose.ui.res.stringResource
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.text.TextStyle
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.min
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.ui.Bricolage
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.color
import kotlin.math.floor
import com.spotmybrew.app.ui.Inter

/** Estrellas de solo lectura: se encienden por piso (4.6 → 4). */
@Composable
fun Stars(value: Double?, fontSize: Int = 18) {
    val lit = floor(value ?: 0.0).toInt().coerceIn(0, 5)
    val starsLabel = stringResource(R.string.card_stars_of_5, Format.rating(value))
    Text(
        buildAnnotatedString {
            withStyle(SpanStyle(color = Brand.Star)) { append("★".repeat(lit)) }
            withStyle(SpanStyle(color = Brand.StarOff)) { append("★".repeat(5 - lit)) }
        },
        fontSize = fontSize.sp,
        letterSpacing = 2.sp,
        modifier = Modifier.semantics { contentDescription = starsLabel },
    )
}

/** 5 estrellas en cuadros de 60 dp: tocar o arrastrar, con medias estrellas. */
@Composable
fun StarPicker(value: Double, onChange: (Double) -> Unit) {
    val haptics = LocalHapticFeedback.current
    val current by rememberUpdatedState(value)
    val gap = 4.dp
    val ratingLabel = if (value > 0) stringResource(R.string.card_rating_of_5, Format.rating(value)) else stringResource(R.string.card_unrated)

    fun update(x: Float, width: Int) {
        val raw = x / width * 5
        val next = (Math.ceil(raw * 2.0) / 2).coerceIn(0.5, 5.0)
        if (next != current) {
            onChange(next)
            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        }
    }

    BoxWithConstraints(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
        val box = min(60.dp, (maxWidth - gap * 4) / 5)
        Row(
            Modifier
                .semantics { contentDescription = ratingLabel }
                .pointerInput(Unit) { detectTapGestures { update(it.x, size.width) } }
                .pointerInput(Unit) { detectDragGestures { change, _ -> update(change.position.x, size.width) } },
            horizontalArrangement = Arrangement.spacedBy(gap),
        ) {
            for (n in 1..5) {
                val fill = (value - (n - 1)).coerceIn(0.0, 1.0).toFloat()
                Box(
                    Modifier.size(box).clip(RoundedCornerShape(18.dp)).background(if (fill > 0f) Brand.StarBoxOn else Brand.StarBoxOff),
                    contentAlignment = Alignment.Center,
                ) {
                    val glyph = (box.value * 0.6f).sp
                    Text("★", fontSize = glyph, color = Brand.StarOff)
                    Text(
                        "★", fontSize = glyph, color = Brand.Star,
                        modifier = Modifier.drawWithContent { clipRect(right = size.width * fill) { this@drawWithContent.drawContent() } },
                    )
                }
            }
        }
    }
}

/**
 * Avatar circular. El propio (`own`) es naranja con la inicial en Bricolage;
 * los demás, crema con dos iniciales café.
 */
@Composable
fun Avatar(name: String?, url: String?, size: Dp = 34.dp, own: Boolean = false) {
    Box(
        Modifier.size(size).clip(CircleShape).background(if (own) Brand.Accent else Brand.AvatarBg),
        contentAlignment = Alignment.Center,
    ) {
        if (own) {
            Text(Format.initial(name), fontFamily = Bricolage, fontWeight = FontWeight.ExtraBold, fontSize = (size.value * 0.43f).sp, color = Brand.OnAccent)
        } else {
            Text(Format.initials(name), fontWeight = FontWeight.Bold, fontSize = 13.sp, color = Brand.AvatarInk)
        }
        if (url != null) {
            AsyncImage(model = url, contentDescription = null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
        }
    }
}

/** Toggle de dos (o más) segmentos en píldora: activo naranja, inactivo transparente. */
@Composable
fun PillToggle(options: List<String>, selected: Int, onSelect: (Int) -> Unit) {
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(Brand.Card).padding(4.dp),
        horizontalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        options.forEachIndexed { i, label ->
            val on = i == selected
            Box(
                Modifier
                    .weight(1f)
                    .height(40.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .background(if (on) Brand.Accent else Color.Transparent)
                    .clickable { onSelect(i) }
                    .semantics { role = Role.Tab; this.selected = on },
                contentAlignment = Alignment.Center,
            ) {
                Text(label, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = if (on) Brand.OnAccent else Brand.Muted)
            }
        }
    }
}

/** Tarjeta sin borde (24–32 dp de radio). */
fun Modifier.card(radius: Dp = 28.dp, padding: PaddingValues = PaddingValues(20.dp)): Modifier = this
    .fillMaxWidth()
    .clip(RoundedCornerShape(radius))
    .background(Brand.Card)
    .padding(padding)

/** Borde punteado (botón "¿No está? Agrégalo"). */
fun Modifier.dashedBorder(color: Color, radius: Dp, width: Dp = 1.5.dp): Modifier = drawBehind {
    val stroke = width.toPx()
    drawRoundRect(
        color = color,
        topLeft = androidx.compose.ui.geometry.Offset(stroke / 2, stroke / 2),
        size = androidx.compose.ui.geometry.Size(size.width - stroke, size.height - stroke),
        cornerRadius = CornerRadius(radius.toPx()),
        style = Stroke(width = stroke, pathEffect = PathEffect.dashPathEffect(floatArrayOf(6.dp.toPx(), 4.dp.toPx()))),
    )
}

/** Número de calificación en Bricolage amarillo. */
@Composable
fun RatingNumber(value: Double?, size: Int = 18) {
    Text(Format.rating(value), style = Brand.display(size, tracking = 0.0, lineHeight = 1.0, color = Brand.Star))
}

/** Fila de cafetería: nombre 16/700, subtítulo, calificación amarilla a la derecha. */
@Composable
fun CafeRow(
    name: String,
    subtitle: String,
    rating: Double?,
    kind: Kind? = null,
    ratingSize: Int = 18,
    trailing: (@Composable () -> Unit)? = null,
    onClick: () -> Unit,
) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(Brand.Card)
            .clickable(onClick = onClick)
            .padding(horizontal = 18.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(name, fontSize = 16.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
            KindSubtitle(kind, subtitle)
        }
        when {
            trailing != null -> trailing()
            rating != null -> RatingNumber(rating, ratingSize)
        }
    }
}

/** Fila del ranking: cuadro de 56 dp con el número naranja. */
@Composable
fun RankRow(rank: Int, name: String, subtitle: String, rating: Double?, kind: Kind? = null, onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(22.dp))
            .background(Brand.Card)
            .clickable(onClick = onClick)
            .padding(start = 10.dp, top = 10.dp, bottom = 10.dp, end = 16.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Box(Modifier.size(56.dp).clip(RoundedCornerShape(16.dp)).background(Brand.Tint), contentAlignment = Alignment.Center) {
            Text("$rank", style = Brand.display(22, tracking = 0.0, lineHeight = 1.0, color = Brand.Accent))
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(name, fontSize = 16.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
            KindSubtitle(kind, subtitle)
        }
        rating?.let { RatingNumber(it, 20) }
    }
}

/** Subtítulo de fila con el ícono del tipo de lugar al inicio (si se conoce). */
@Composable
private fun KindSubtitle(kind: Kind?, subtitle: String) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        if (kind != null) {
            val label = kind.label
            Icon(AppIcons.kind(kind), null, tint = kind.color, modifier = Modifier.size(15.dp).semantics { contentDescription = label })
        }
        Text(subtitle, fontSize = 13.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

/** Etiqueta del tipo de lugar: ícono + "Café" / "Cerveza" en su color sobre un tinte. */
@Composable
fun KindBadge(kind: Kind, modifier: Modifier = Modifier) {
    Row(
        modifier
            .height(28.dp)
            .clip(RoundedCornerShape(14.dp))
            // Fondo oscuro debajo del tinte: se lee igual sobre una foto.
            .background(Brand.Bg.copy(alpha = 0.88f))
            .background(kind.color.copy(alpha = 0.14f))
            .padding(horizontal = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(AppIcons.kind(kind), null, tint = kind.color, modifier = Modifier.size(15.dp))
        Text(kind.label, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = kind.color)
    }
}

/** Cuadro con el ícono del tipo de lugar (cuando no hay foto). */
@Composable
fun KindTile(kind: Kind, size: Dp, iconSize: Dp, radius: Dp = 18.dp, modifier: Modifier = Modifier) {
    Box(
        modifier.size(size).clip(RoundedCornerShape(radius)).background(kind.color.copy(alpha = 0.12f)),
        contentAlignment = Alignment.Center,
    ) {
        Icon(AppIcons.kind(kind), kind.label, tint = kind.color, modifier = Modifier.size(iconSize))
    }
}

/** Badge amarillo "NUEVO" para lugares sin calificaciones. */
@Composable
fun NewBadge() {
    Text(
        stringResource(R.string.card_new),
        fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Brand.OnAccent,
        modifier = Modifier.clip(RoundedCornerShape(10.dp)).background(Brand.Star).padding(horizontal = 8.dp, vertical = 4.dp),
    )
}

/**
 * Tarjeta de calificación (feed, perfil). Cada cosa en su renglón para que nada se parta a media palabra:
 * 1. foto o inicial + @usuario (una línea) + "· hace 4 h" + ⋯
 * 2. nombre del lugar en Bricolage (hasta 2 líneas) con el ícono del tipo, la bebida abajo y la calificación a la derecha
 * 3. nota a todo lo ancho (hasta 4 líneas), 4. foto a todo lo ancho, 5. corazón + conteo y "Dueño".
 * Tocar la tarjeta abre el lugar; tocar la foto de perfil o el @usuario abre su perfil.
 */
@Composable
fun CheckinCard(
    checkin: Checkin,
    onUser: (String) -> Unit,
    onCafe: (Int) -> Unit,
    likes: (@Composable () -> Unit)? = null,
    /** En "Posts" del perfil la línea del repost va fuera, arriba de la tarjeta ([RepostLine]); en Inicio, adentro. */
    repostInside: Boolean = true,
    menu: (@Composable () -> Unit)? = null,
) {
    val cafe = checkin.cafe
    Column(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(26.dp))
            .background(Brand.Card)
            .clickable(onClickLabel = stringResource(R.string.card_open, cafe.name)) { onCafe(cafe.id) }
            .padding(start = 18.dp, end = 10.dp, top = 14.dp, bottom = if (likes != null || checkin.byOwner == true) 6.dp else 18.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        // Llegó por un repost: "↻ @ana reposteó" arriba de todo (contrato v6).
        if (repostInside) checkin.repostedBy?.let { RepostBanner(it, onUser) }
        CheckinAuthor(checkin, onUser, menu)
        Row(Modifier.padding(end = 8.dp), verticalAlignment = Alignment.Top, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Row(verticalAlignment = Alignment.Top, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    val kindLabel = cafe.kind.label
                    Icon(
                        AppIcons.kind(cafe.kind), null, tint = cafe.kind.color,
                        modifier = Modifier.padding(top = 3.dp).size(18.dp).semantics { contentDescription = kindLabel },
                    )
                    Text(
                        cafe.name,
                        style = Brand.display(21, tracking = -0.02, lineHeight = 1.1),
                        maxLines = 2, overflow = TextOverflow.Ellipsis,
                    )
                }
                checkin.drink?.let {
                    Text(
                        it, fontSize = 14.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.padding(start = 26.dp),
                    )
                }
            }
            RatingPill(checkin.rating)
        }
        checkin.note?.takeIf { it.isNotBlank() }?.let {
            TranslatableText(
                it, checkin.mentions, TextStyle(fontFamily = Inter, fontSize = 15.sp, lineHeight = 1.45.em, color = Brand.InkSoft),
                maxLines = 4, modifier = Modifier.padding(end = 8.dp), author = checkin.user.username,
            )
        }
        CheckinPhotos(checkin.allPhotoUrls, stringResource(R.string.card_photo_at, cafe.name), Modifier.padding(end = 8.dp))
        if (likes != null || checkin.byOwner == true) {
            Row(Modifier.fillMaxWidth().padding(end = 8.dp).offset(x = (-10).dp), verticalAlignment = Alignment.CenterVertically) {
                likes?.let { Box(Modifier.height(44.dp), contentAlignment = Alignment.Center) { it() } }
                Spacer(Modifier.weight(1f))
                if (checkin.byOwner == true) TagPill(stringResource(R.string.card_owner), modifier = Modifier.offset(x = 10.dp))
            }
        }
    }
}

/** Fotos de la calificación: una sola, o varias para deslizar con "1 / 3" en la esquina (contrato v12). */
@Composable
private fun CheckinPhotos(urls: List<String>, description: String, modifier: Modifier = Modifier) {
    if (urls.isEmpty()) return
    val box = modifier.fillMaxWidth().height(220.dp).clip(RoundedCornerShape(20.dp)).background(Brand.Tint)
    if (urls.size == 1) {
        AsyncImage(model = urls[0], contentDescription = description, contentScale = ContentScale.Crop, modifier = box)
        return
    }
    val pager = androidx.compose.foundation.pager.rememberPagerState { urls.size }
    Box(box) {
        androidx.compose.foundation.pager.HorizontalPager(pager, modifier = Modifier.fillMaxSize()) { page ->
            AsyncImage(model = urls[page], contentDescription = description, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
        }
        Text(
            stringResource(R.string.photo_position, pager.currentPage + 1, urls.size),
            fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Brand.Ink,
            modifier = Modifier.align(Alignment.TopEnd).padding(10.dp).clip(RoundedCornerShape(12.dp)).background(Brand.Bg.copy(alpha = 0.75f)).padding(horizontal = 10.dp, vertical = 5.dp),
        )
    }
}

/** Renglón de arriba: foto o inicial, @usuario en una línea, "· hace 4 h" sin partirse y el menú ⋯. */
@Composable
private fun CheckinAuthor(checkin: Checkin, onUser: (String) -> Unit, menu: (@Composable () -> Unit)?) {
    val username = checkin.user.username
    Row(verticalAlignment = Alignment.CenterVertically) {
        Row(
            Modifier
                .weight(1f)
                .clip(RoundedCornerShape(18.dp))
                .clickable(enabled = username != null, onClickLabel = stringResource(R.string.people_view_profile)) { username?.let(onUser) },
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Avatar(checkin.user.displayName ?: username, checkin.user.avatarUrl, size = 34.dp)
            Row(Modifier.weight(1f), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(
                    username?.let { "@$it" } ?: stringResource(R.string.common_someone),
                    fontSize = 15.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f, fill = false),
                )
                val ago = Format.timeAgo(checkin.createdAt)
                if (ago.isNotEmpty()) Text("· $ago", fontSize = 13.sp, color = Brand.Muted, maxLines = 1, softWrap = false)
                EditedLabel(checkin.editedAt, 13)
            }
        }
        menu?.invoke()
    }
}

/** Calificación en píldora: estrella + número en Bricolage amarillo sobre su tinte. */
@Composable
private fun RatingPill(rating: Double) {
    val starsLabel = stringResource(R.string.card_stars_of_5, Format.rating(rating))
    Row(
        Modifier
            .clip(RoundedCornerShape(14.dp))
            .background(Brand.StarBoxOn)
            .padding(horizontal = 10.dp, vertical = 7.dp)
            .semantics(mergeDescendants = true) { contentDescription = starsLabel },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        Text("★", fontSize = 15.sp, color = Brand.Star)
        RatingNumber(rating, 20)
    }
}

/** Comentario compacto en la cafetería: "@ana ★ 4.5 · Latte" y la nota. */
@Composable
fun ReviewRow(
    checkin: Checkin,
    onUser: (String) -> Unit,
    likes: (@Composable () -> Unit)? = null,
    owner: Boolean = false,
    menu: (@Composable () -> Unit)? = null,
) {
    val someone = stringResource(R.string.common_someone)
    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.Top) {
        Box(Modifier.clickable(enabled = checkin.user.username != null) { checkin.user.username?.let(onUser) }) {
            Avatar(checkin.user.displayName ?: checkin.user.username, checkin.user.avatarUrl, size = 36.dp)
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(
                buildAnnotatedString {
                    withStyle(SpanStyle(fontWeight = FontWeight.Bold)) { append(checkin.user.username?.let { "@$it" } ?: someone) }
                    append(" ")
                    withStyle(SpanStyle(color = Brand.Star, fontWeight = FontWeight.Bold)) { append("★ ${Format.rating(checkin.rating)}") }
                    checkin.drink?.let { withStyle(SpanStyle(color = Brand.Muted)) { append(" · $it") } }
                },
                fontSize = 14.sp,
            )
            if (owner) TagPill(stringResource(R.string.card_owner))
            checkin.note?.let { TranslatableText(it, checkin.mentions, TextStyle(fontFamily = Inter, fontSize = 14.sp, lineHeight = 1.4.em, color = Brand.InkSoft), author = checkin.user.username) }
            likes?.let { Box(Modifier.offset(x = (-9).dp).height(36.dp)) { it() } }
        }
        menu?.invoke()
    }
}

@Composable
fun SectionLabel(text: String, modifier: Modifier = Modifier) {
    Text(text.uppercase(), fontSize = 13.sp, fontWeight = FontWeight.Bold, color = Brand.Muted, letterSpacing = 0.08.em, modifier = modifier)
}

/** Botón redondo de 44 dp (cerrar, regresar). */
@Composable
fun RoundIconButton(icon: ImageVector, label: String, background: Color = Brand.Card, onClick: () -> Unit) {
    Box(
        Modifier
            .size(44.dp)
            .clip(CircleShape)
            .background(background)
            .clickable(onClick = onClick)
            .semantics { contentDescription = label; role = Role.Button },
        contentAlignment = Alignment.Center,
    ) {
        Icon(icon, null, tint = Brand.Ink, modifier = Modifier.size(20.dp))
    }
}

/** Encabezado del flujo de calificar: botón a la izquierda y "PASO N DE 2" centrado. */
@Composable
fun StepHeader(step: String, icon: ImageVector, iconLabel: String, onIcon: () -> Unit) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        RoundIconButton(icon, iconLabel, onClick = onIcon)
        Box(Modifier.weight(1f), contentAlignment = Alignment.Center) { SectionLabel(step) }
        Spacer(Modifier.width(44.dp))
    }
}
