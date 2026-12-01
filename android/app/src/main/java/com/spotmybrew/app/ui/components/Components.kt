package com.spotmybrew.app.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format

@Composable
fun Stars(value: Double?, size: Dp = 18.dp) {
    val full = Math.round(value ?: 0.0).toInt()
    Row(Modifier.semantics { contentDescription = "${Format.rating(value)} de 5 estrellas" }) {
        repeat(5) { i ->
            Icon(Icons.Filled.Star, null, tint = if (i < full) Brand.Star else Brand.StarOff, modifier = Modifier.size(size))
        }
    }
}

/** 5 estrellas grandes: tocar o arrastrar, con medias estrellas. */
@Composable
fun StarPicker(value: Double, onChange: (Double) -> Unit) {
    val haptics = LocalHapticFeedback.current
    val current by rememberUpdatedState(value)
    val starSize = 52.dp

    fun update(x: Float, width: Int) {
        val raw = x / width * 5
        val half = Math.ceil(raw * 2.0) / 2
        val next = half.coerceIn(0.5, 5.0)
        if (next != current) {
            onChange(next)
            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        }
    }

    Row(
        Modifier
            .semantics { contentDescription = if (value > 0) "Calificación ${Format.rating(value)} de 5" else "Sin calificar" }
            .pointerInput(Unit) { detectTapGestures { update(it.x, size.width) } }
            .pointerInput(Unit) { detectDragGestures { change, _ -> update(change.position.x, size.width) } }
    ) {
        for (n in 1..5) {
            val fill = (value - (n - 1)).coerceIn(0.0, 1.0).toFloat()
            Box(Modifier.size(starSize)) {
                Icon(Icons.Filled.Star, null, tint = Brand.StarOff, modifier = Modifier.size(starSize))
                Icon(
                    Icons.Filled.Star, null, tint = Brand.Star,
                    modifier = Modifier.size(starSize).drawWithContent {
                        clipRect(right = size.width * fill) { this@drawWithContent.drawContent() }
                    }
                )
            }
        }
    }
}

@Composable
fun Avatar(name: String?, url: String?, size: Dp = 40.dp) {
    val big = size > 50.dp
    Box(
        Modifier.size(size).clip(CircleShape).background(if (big) Brand.Accent else Color(0xFFF3D9C6)),
        contentAlignment = Alignment.Center,
    ) {
        if (url != null) {
            AsyncImage(model = url, contentDescription = null, contentScale = ContentScale.Crop, modifier = Modifier.size(size))
        } else {
            Text(
                Format.initials(name),
                fontWeight = FontWeight.Bold,
                fontSize = (size.value * 0.36f).sp,
                color = if (big) Brand.OnAccent else Color(0xFF7A300C),
            )
        }
    }
}

fun Modifier.card(): Modifier = this
    .fillMaxWidth()
    .clip(RoundedCornerShape(18.dp))
    .background(Brand.Card)
    .border(1.dp, Brand.Line, RoundedCornerShape(18.dp))
    .padding(16.dp)

@Composable
fun CheckinCard(checkin: Checkin, showCafe: Boolean = true, onUser: (String) -> Unit, onCafe: (Int) -> Unit) {
    Column(Modifier.card(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Avatar(checkin.user.displayName ?: checkin.user.username, checkin.user.avatarUrl)
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(
                        checkin.user.username?.let { "@$it" } ?: "Alguien",
                        fontWeight = FontWeight.Bold, color = Brand.Ink, fontSize = 15.sp,
                        modifier = Modifier.clickable(enabled = checkin.user.username != null) { checkin.user.username?.let(onUser) },
                    )
                    if (showCafe) {
                        Text("calificó", color = Brand.Ink, fontSize = 15.sp)
                        Text(
                            checkin.cafe.name, color = Brand.Accent, fontWeight = FontWeight.SemiBold, fontSize = 15.sp,
                            maxLines = 1, overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.clickable { onCafe(checkin.cafe.id) },
                        )
                    }
                }
                Text(listOfNotNull(Format.timeAgo(checkin.createdAt), checkin.drink).joinToString(" · "), color = Brand.Muted, fontSize = 13.sp)
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Stars(checkin.rating)
            Text(Format.rating(checkin.rating), fontWeight = FontWeight.SemiBold)
        }
        checkin.photoUrl?.let {
            AsyncImage(
                model = it, contentDescription = "Foto en ${checkin.cafe.name}", contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxWidth().heightIn(min = 200.dp, max = 280.dp).clip(RoundedCornerShape(12.dp)).background(Brand.Tint),
            )
        }
        checkin.note?.let { Text(it, fontSize = 15.sp) }
    }
}

@Composable
fun CafeRow(
    name: String,
    subtitle: String,
    rating: Double?,
    rank: Int? = null,
    featured: Boolean = false,
    onClick: () -> Unit,
) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .background(Brand.Card)
            .border(if (featured) 2.dp else 1.dp, if (featured) Brand.Accent else Brand.Line, RoundedCornerShape(16.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        rank?.let {
            Text("$it", style = Brand.display(22).copy(color = Brand.Accent), modifier = Modifier.width(32.dp))
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            if (featured) Text("MÁS CERCANA", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Brand.Accent)
            Text(name, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Brand.Ink)
            Text(subtitle, fontSize = 13.sp, color = Brand.Muted)
        }
        Spacer(Modifier.width(8.dp))
        rating?.let {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Filled.Star, null, tint = Brand.Star, modifier = Modifier.size(18.dp))
                Text(" ${Format.rating(it)}", fontWeight = FontWeight.Bold)
            }
        }
    }
}

@Composable
fun SectionLabel(text: String) {
    Text(text.uppercase(), fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted, letterSpacing = 0.8.sp)
}
