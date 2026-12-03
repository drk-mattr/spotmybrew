package com.spotmybrew.app.ui.components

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

/** Estrellas de solo lectura: se encienden por piso (4.6 → 4). */
@Composable
fun Stars(value: Double?, fontSize: Int = 18) {
    val lit = floor(value ?: 0.0).toInt().coerceIn(0, 5)
    Text(
        buildAnnotatedString {
            withStyle(SpanStyle(color = Brand.Star)) { append("★".repeat(lit)) }
            withStyle(SpanStyle(color = Brand.StarOff)) { append("★".repeat(5 - lit)) }
        },
        fontSize = fontSize.sp,
        letterSpacing = 2.sp,
        modifier = Modifier.semantics { contentDescription = "${Format.rating(value)} de 5 estrellas" },
    )
}

/** 5 estrellas en cuadros de 60 dp: tocar o arrastrar, con medias estrellas. */
@Composable
fun StarPicker(value: Double, onChange: (Double) -> Unit) {
    val haptics = LocalHapticFeedback.current
    val current by rememberUpdatedState(value)
    val gap = 4.dp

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
                .semantics { contentDescription = if (value > 0) "Calificación ${Format.rating(value)} de 5" else "Sin calificar" }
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
            Icon(AppIcons.kind(kind), null, tint = kind.color, modifier = Modifier.size(15.dp).semantics { contentDescription = kind.label })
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
        "NUEVO",
        fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Brand.OnAccent,
        modifier = Modifier.clip(RoundedCornerShape(10.dp)).background(Brand.Star).padding(horizontal = 8.dp, vertical = 4.dp),
    )
}

@Composable
private fun CheckinHeadline(checkin: Checkin, underline: Boolean, onUser: (String) -> Unit, onCafe: (Int) -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(
            checkin.user.username?.let { "@$it" } ?: "Alguien",
            fontSize = 15.sp, fontWeight = FontWeight.Bold,
            modifier = Modifier.clickable(enabled = checkin.user.username != null) { checkin.user.username?.let(onUser) },
        )
        if (checkin.byOwner == true) TagPill("Dueño", modifier = Modifier.padding(start = 6.dp))
        Text(" en ", fontSize = 15.sp)
        Text(
            checkin.cafe.name,
            fontSize = 15.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis,
            modifier = Modifier
                .weight(1f, fill = false)
                .then(if (underline) Modifier.accentUnderline() else Modifier)
                .clickable { onCafe(checkin.cafe.id) },
        )
    }
}

/** Subrayado naranja separado del texto (text-underline-offset del mockup). */
private fun Modifier.accentUnderline(): Modifier = drawBehind {
    val y = size.height - 1.dp.toPx()
    drawLine(Brand.Accent, androidx.compose.ui.geometry.Offset(0f, y), androidx.compose.ui.geometry.Offset(size.width, y), strokeWidth = 1.5.dp.toPx())
}

/**
 * Tarjeta del feed. Con foto: foto de 230 dp con badge naranja y chip de bebida.
 * Sin foto: versión compacta con miniatura de 64 dp y la calificación a la derecha.
 */
@Composable
fun CheckinCard(
    checkin: Checkin,
    onUser: (String) -> Unit,
    onCafe: (Int) -> Unit,
    likes: (@Composable () -> Unit)? = null,
    menu: (@Composable () -> Unit)? = null,
) {
    if (checkin.photoUrl != null) PhotoCheckinCard(checkin, onUser, onCafe, likes, menu) else CompactCheckinCard(checkin, onUser, onCafe, likes, menu)
}

@Composable
private fun PhotoCheckinCard(checkin: Checkin, onUser: (String) -> Unit, onCafe: (Int) -> Unit, likes: (@Composable () -> Unit)?, menu: (@Composable () -> Unit)?) {
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp)).background(Brand.Card)) {
        Box(Modifier.fillMaxWidth().height(230.dp).background(Brand.Tint)) {
            AsyncImage(
                model = checkin.photoUrl, contentDescription = "Foto en ${checkin.cafe.name}", contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
            )
            Box(
                Modifier
                    .padding(16.dp)
                    .align(Alignment.TopStart)
                    .height(36.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .background(Brand.Accent)
                    .padding(horizontal = 14.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text("★ ${Format.rating(checkin.rating)}", style = Brand.display(16, tracking = 0.0, lineHeight = 1.0, color = Brand.OnAccent))
            }
            checkin.drink?.let {
                Box(
                    Modifier
                        .padding(16.dp)
                        .align(Alignment.BottomStart)
                        .height(30.dp)
                        .clip(RoundedCornerShape(15.dp))
                        .background(Brand.Bg)
                        .padding(horizontal = 12.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(it, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                }
            }
        }
        Column(Modifier.padding(start = 18.dp, end = 18.dp, top = 16.dp, bottom = 18.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Avatar(checkin.user.displayName ?: checkin.user.username, checkin.user.avatarUrl, size = 34.dp)
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(1.dp)) {
                    CheckinHeadline(checkin, underline = true, onUser = onUser, onCafe = onCafe)
                    Text(Format.timeAgo(checkin.createdAt), fontSize = 12.sp, color = Brand.Muted)
                }
                menu?.invoke()
            }
            checkin.note?.let { Text(it, fontSize = 15.sp, lineHeight = 1.45.em, color = Brand.InkSoft) }
            likes?.let { Box(Modifier.offset(x = (-9).dp, y = (-6).dp).height(32.dp)) { it() } }
        }
    }
}

@Composable
private fun CompactCheckinCard(checkin: Checkin, onUser: (String) -> Unit, onCafe: (Int) -> Unit, likes: (@Composable () -> Unit)?, menu: (@Composable () -> Unit)?) {
    Row(
        Modifier.card(padding = PaddingValues(horizontal = 18.dp, vertical = 16.dp)),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        DrinkThumb(checkin.cafe.kind, checkin.drink)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            CheckinHeadline(checkin, underline = false, onUser = onUser, onCafe = onCafe)
            Text(
                listOfNotNull(checkin.drink, Format.timeAgo(checkin.createdAt)).joinToString(" · "),
                fontSize = 13.sp, color = Brand.Muted,
            )
            checkin.note?.let { Text(it, fontSize = 14.sp, lineHeight = 1.4.em, color = Brand.InkSoft, maxLines = 2, overflow = TextOverflow.Ellipsis) }
            likes?.let { Box(Modifier.offset(x = (-9).dp, y = (-4).dp).height(36.dp)) { it() } }
        }
        RatingNumber(checkin.rating, 22)
        menu?.invoke()
    }
}

/** Miniatura ilustrada de la bebida: tarro para cerveza, vaso azul para cold brew, taza para lo demás. */
@Composable
private fun DrinkThumb(kind: Kind, drink: String?) {
    if (kind == Kind.Beer) return KindTile(kind, 64.dp, 34.dp)
    val cold = drink?.contains("cold", ignoreCase = true) == true
    Box(
        Modifier.size(64.dp).clip(RoundedCornerShape(18.dp)).background(if (cold) Color(0xFF26313A) else Brand.Tint),
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            if (cold) AppIcons.Glass else AppIcons.Cup, null,
            tint = if (cold) Color(0xFF9FC3D9) else Color(0xFFD9A27A),
            modifier = Modifier.size(34.dp),
        )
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
    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.Top) {
        Box(Modifier.clickable(enabled = checkin.user.username != null) { checkin.user.username?.let(onUser) }) {
            Avatar(checkin.user.displayName ?: checkin.user.username, checkin.user.avatarUrl, size = 36.dp)
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(
                buildAnnotatedString {
                    withStyle(SpanStyle(fontWeight = FontWeight.Bold)) { append(checkin.user.username?.let { "@$it" } ?: "Alguien") }
                    append(" ")
                    withStyle(SpanStyle(color = Brand.Star, fontWeight = FontWeight.Bold)) { append("★ ${Format.rating(checkin.rating)}") }
                    checkin.drink?.let { withStyle(SpanStyle(color = Brand.Muted)) { append(" · $it") } }
                },
                fontSize = 14.sp,
            )
            if (owner) TagPill("Dueño")
            checkin.note?.let { Text(it, fontSize = 14.sp, lineHeight = 1.4.em, color = Brand.InkSoft) }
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
