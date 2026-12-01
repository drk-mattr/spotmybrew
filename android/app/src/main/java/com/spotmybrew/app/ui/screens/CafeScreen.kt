package com.spotmybrew.app.ui.screens

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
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
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.toTarget
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.SecondaryButton
import com.spotmybrew.app.ui.components.CheckinCard
import com.spotmybrew.app.ui.components.SectionLabel
import com.spotmybrew.app.ui.components.Stars

/** 6 · Cafetería */
@Composable
fun CafeScreen(session: Session, nav: Nav, cafeId: Int) {
    val context = LocalContext.current
    var cafe by remember { mutableStateOf<Cafe?>(null) }
    var checkins by remember { mutableStateOf<List<Checkin>>(emptyList()) }
    var error by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(cafeId) {
        runCatching {
            session.client.call {
                cafe = session.client.api.cafe(cafeId)
                checkins = session.client.api.cafeCheckins(cafeId).items
            }
        }.onFailure { error = it.message }
    }

    ScreenList {
        item { ErrorText(error) }
        val c = cafe ?: return@ScreenList
        item {
            val photo = checkins.firstOrNull { it.photoUrl != null }?.photoUrl
            AsyncImage(
                model = photo, contentDescription = null, contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxWidth().height(200.dp).clip(RoundedCornerShape(18.dp)).background(Brand.Tint),
            )
        }
        item {
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(c.name, style = Brand.display(30))
                c.address?.let { Text(it, color = Brand.Muted, fontSize = 13.sp) }
            }
        }
        item {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(Format.rating(c.ratingAvg), style = Brand.display(40))
                Column {
                    Stars(c.ratingAvg)
                    Text("${c.checkinsCount} calificaciones", color = Brand.Muted, fontSize = 13.sp)
                }
            }
        }
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                PrimaryButton("Calificar aquí", modifier = Modifier.weight(1f)) { nav.rate(c.toTarget()) }
                SecondaryButton("Cómo llegar", modifier = Modifier.weight(1f)) {
                    val uri = Uri.parse("geo:${c.lat},${c.lng}?q=${c.lat},${c.lng}(${Uri.encode(c.name)})")
                    context.startActivity(Intent(Intent.ACTION_VIEW, uri))
                }
            }
        }
        item { SectionLabel("Check-ins recientes") }
        if (checkins.isEmpty()) item { MutedText("Nadie la ha calificado todavía.") }
        items(checkins, key = { it.id }) { CheckinCard(it, showCafe = false, onUser = nav::user, onCafe = nav::cafe) }
    }
}
