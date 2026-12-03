package com.spotmybrew.app.ui.screens

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.foundation.clickable
import androidx.compose.ui.text.style.TextOverflow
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.Area
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.Drink
import com.spotmybrew.app.data.LocationState
import com.spotmybrew.app.data.rememberCurrentLocation
import com.spotmybrew.app.data.toTarget
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.SecondaryButton
import com.spotmybrew.app.ui.color
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.KindBadge
import com.spotmybrew.app.ui.components.PhotoGrid
import com.spotmybrew.app.ui.components.PhotoItem
import com.spotmybrew.app.ui.components.RatingNumber
import com.spotmybrew.app.ui.components.ReviewRow
import com.spotmybrew.app.ui.components.CheckinMenu
import com.spotmybrew.app.ui.components.BookmarkButton
import com.spotmybrew.app.data.FavoriteKey
import com.spotmybrew.app.data.FavoriteType
import com.spotmybrew.app.ui.components.LikeButton
import com.spotmybrew.app.ui.components.RoundIconButton
import com.spotmybrew.app.ui.components.SectionLabel
import com.spotmybrew.app.ui.components.Stars

import android.widget.Toast
import androidx.compose.runtime.rememberCoroutineScope
import com.spotmybrew.app.data.ClaimStatus
import com.spotmybrew.app.data.Claims
import com.spotmybrew.app.ui.components.ConfirmDialog
import com.spotmybrew.app.ui.components.MenuAction
import com.spotmybrew.app.ui.components.OverflowMenu
import kotlinx.coroutines.launch

private const val DRINKS_SHOWN = 5

/** Menú del lugar: una tarjeta con cada bebida, cuántas calificaciones y su promedio. */
@Composable
private fun DrinkMenu(session: Session, drinks: List<Drink>) {
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(Brand.Card)) {
        drinks.forEachIndexed { i, d ->
            if (i > 0) HorizontalDivider(color = Brand.Line, thickness = 1.dp, modifier = Modifier.padding(horizontal = 18.dp))
            Row(
                Modifier.fillMaxWidth().padding(start = 18.dp, end = 8.dp, top = 8.dp, bottom = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(d.name, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(if (d.checkinsCount > 0) Format.ratings(d.checkinsCount) else "En el menú", fontSize = 12.sp, color = Brand.Muted)
                }
                if (d.ratingAvg != null) RatingNumber(d.ratingAvg, 18) else Text("—", fontSize = 16.sp, color = Brand.Faint)
                BookmarkButton(session, FavoriteKey(FavoriteType.Drink, d.id), d.favorited, size = 36.dp, iconSize = 20.dp, what = d.name)
            }
        }
    }
}

/** 6 · Lugar (cafetería o cervecería) */
@Composable
fun CafeScreen(session: Session, nav: Nav, cafeId: Int) {
    val context = LocalContext.current
    // Distancia opcional: solo si ya diste permiso de ubicación (aquí no lo pedimos).
    val location = rememberCurrentLocation(prompt = false)
    val position = (location as? LocationState.Ready)?.position
    var cafe by remember { mutableStateOf<Cafe?>(null) }
    var checkins by remember { mutableStateOf<List<Checkin>>(emptyList()) }
    var drinks by remember { mutableStateOf<List<Drink>>(emptyList()) }
    var allDrinks by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var claiming by remember { mutableStateOf(false) }
    var editing by remember { mutableStateOf(false) }
    var adminEditing by remember { mutableStateOf(false) }
    var confirmDelete by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()

    LaunchedEffect(cafeId) {
        runCatching { session.client.api.cafeDrinks(cafeId).items }.onSuccess { drinks = it }
    }
    // Carga de inmediato; cuando llega la ubicación, recarga con la distancia.
    LaunchedEffect(cafeId, position) {
        runCatching {
            session.client.call {
                cafe = session.client.api.cafe(cafeId, position?.lat, position?.lng)
                checkins = session.client.api.cafeCheckins(cafeId).items
            }
        }.onFailure { error = it.message }
    }

    val status = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    Box(Modifier.fillMaxSize()) {
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
            val c = cafe
            // Hero de 300 dp a sangre; foto del lugar o la primera de los check-ins.
            Box(Modifier.fillMaxWidth().height(300.dp).background(Brand.Tint)) {
                val photo = c?.photoUrl ?: checkins.firstOrNull { it.photoUrl != null }?.photoUrl
                if (photo != null) {
                    AsyncImage(model = photo, contentDescription = c?.name, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
                } else if (c != null) {
                    // Sin foto: el ícono del tipo de lugar en grande sobre el tinte.
                    Icon(
                        AppIcons.kind(c.kind), null, tint = c.kind.color.copy(alpha = 0.6f),
                        modifier = Modifier.align(Alignment.Center).offset(y = (-12).dp).size(88.dp),
                    )
                }
                c?.rank?.let { rank ->
                    Box(
                        Modifier
                            .align(Alignment.TopEnd)
                            .padding(top = status + 17.dp, end = 70.dp)
                            .height(34.dp)
                            .clip(RoundedCornerShape(17.dp))
                            .background(Brand.Star)
                            .padding(horizontal = 12.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(Area.rankBadge(rank, c.cityName), fontSize = 13.sp, fontWeight = FontWeight.ExtraBold, color = Brand.OnAccent)
                    }
                }
            }

            Column(
                Modifier
                    .offset(y = (-36).dp)
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(topStart = 32.dp, topEnd = 32.dp))
                    .background(Brand.Bg)
                    .padding(start = 20.dp, end = 20.dp, top = 24.dp, bottom = NavClearance - 36.dp),
                verticalArrangement = Arrangement.spacedBy(18.dp),
            ) {
                ErrorText(error)
                if (c == null) return@Column
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    KindBadge(c.kind, Modifier.padding(bottom = 4.dp))
                    Text(c.name, style = Brand.display(38, tracking = -0.035))
                    val meta = listOfNotNull(c.address, c.distanceM?.let { "a ${Format.distance(it)} de ti" }).joinToString(" · ")
                    if (meta.isNotEmpty()) Text(meta, fontSize = 14.sp, color = Brand.Muted)
                    Claims.ownerLine(c)?.let { line ->
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            Icon(AppIcons.Check, null, tint = Brand.Accent, modifier = Modifier.size(16.dp))
                            Text(line, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.InkSoft)
                        }
                    }
                }
                CafeInfo(c)
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    Text(Format.rating(c.ratingAvg), style = Brand.display(56, tracking = -0.04, lineHeight = 0.9, color = Brand.Star))
                    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Stars(c.ratingAvg)
                        Text(Format.ratings(c.checkinsCount), fontSize = 13.sp, color = Brand.Muted)
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    PrimaryButton("Calificar aquí", height = 56.dp, fontSize = 16, modifier = Modifier.weight(3f)) { nav.rate(c.toTarget()) }
                    SecondaryButton("Ir", leadingIcon = AppIcons.Pin, bordered = false, modifier = Modifier.weight(2f)) {
                        val uri = Uri.parse("geo:${c.lat},${c.lng}?q=${c.lat},${c.lng}(${Uri.encode(c.name)})")
                        context.startActivity(Intent(Intent.ACTION_VIEW, uri))
                    }
                }
                if (c.canEdit) {
                    SecondaryButton("Editar lugar", leadingIcon = AppIcons.Pencil, height = 48.dp) { editing = true }
                }
                PhotoGrid(
                    "Fotos",
                    checkins.filter { it.photoUrl != null }.map { ck ->
                        val who = ck.user.username?.let { "@$it" } ?: "alguien"
                        PhotoItem(
                            url = ck.photoUrl!!,
                            description = "foto de $who en ${c.name}",
                            caption = listOfNotNull(who, "★ ${Format.rating(ck.rating)}", ck.drink).joinToString(" · "),
                            checkin = ck,
                        )
                    },
                    modifier = Modifier.padding(top = 4.dp),
                )
                if (drinks.isNotEmpty()) {
                    SectionLabel("Bebidas", Modifier.padding(top = 4.dp))
                    DrinkMenu(session, if (allDrinks) drinks else drinks.take(DRINKS_SHOWN))
                    if (drinks.size > DRINKS_SHOWN) {
                        Text(
                            if (allDrinks) "Ver menos" else "Ver las ${drinks.size} bebidas",
                            fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Brand.Accent,
                            modifier = Modifier.clip(RoundedCornerShape(8.dp)).clickable { allDrinks = !allDrinks }.padding(vertical = 4.dp, horizontal = 2.dp),
                        )
                    }
                }
                SectionLabel("Lo que dice la gente", Modifier.padding(top = 4.dp))
                if (checkins.isEmpty()) MutedText("Nadie lo ha calificado todavía.")
                checkins.forEach { ck ->
                    ReviewRow(ck, onUser = nav::user, likes = { LikeButton(session, ck, nav::likes) }, owner = Claims.isOwner(c, ck.user.id)) {
                        CheckinMenu(session, ck) { checkins = checkins - ck }
                    }
                }
                ClaimFooter(c) { claiming = true }
            }
        }

        // Botón flotante de regresar sobre el hero.
        Box(Modifier.padding(start = 16.dp, top = status + 12.dp)) {
            RoundIconButton(AppIcons.Back, "Regresar", background = Brand.Bg) { nav.back() }
        }
        // Guardar el lugar en favoritos, arriba a la derecha.
        cafe?.let { c ->
            Row(
                Modifier.align(Alignment.TopEnd).padding(end = 16.dp, top = status + 12.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                if (session.admin) {
                    OverflowMenu(
                        "Opciones de admin",
                        listOf(
                            MenuAction("Editar (admin)") { adminEditing = true },
                            MenuAction("Borrar lugar (admin)", danger = true) { confirmDelete = true },
                        ),
                        size = 44.dp,
                        background = Brand.Bg,
                    )
                }
                BookmarkButton(session, FavoriteKey(FavoriteType.Cafe, c.id), c.favorited, size = 44.dp, background = Brand.Bg, idle = Brand.Ink, what = c.name)
            }
        }
    }

    val c = cafe ?: return
    if (claiming) {
        ClaimSheet(session, c, onSent = {
            claiming = false
            cafe = c.copy(myClaim = ClaimStatus.PENDING)
            Toast.makeText(context, "Recibimos tu solicitud. Te avisamos cuando la revisemos.", Toast.LENGTH_LONG).show()
        }, onDismiss = { claiming = false })
    }
    // El PATCH regresa el lugar sin distancia ni rank: conservamos lo que ya teníamos.
    fun merged(updated: Cafe) = updated.copy(distanceM = updated.distanceM ?: c.distanceM, rank = updated.rank ?: c.rank, favorited = updated.favorited ?: c.favorited)
    if (editing) EditCafeSheet(session, c, onSaved = { cafe = merged(it); editing = false }, onDismiss = { editing = false })
    if (adminEditing) AdminCafeSheet(session, c, onSaved = { cafe = merged(it); adminEditing = false }, onDismiss = { adminEditing = false })
    if (confirmDelete) {
        ConfirmDialog(
            title = "¿Borrar ${c.name}?",
            text = "Se borra el lugar con todos sus check-ins, bebidas y favoritos. No se puede deshacer.",
            confirm = "Borrar lugar",
            onConfirm = {
                confirmDelete = false
                scope.launch {
                    runCatching { session.client.expectOk { adminDeleteCafe(c.id) } }
                        .onSuccess {
                            Toast.makeText(context, "Lugar borrado.", Toast.LENGTH_SHORT).show()
                            nav.back()
                        }
                        .onFailure { error = it.message }
                }
            },
            onDismiss = { confirmDelete = false },
        )
    }
}

/** Pie discreto: "¿Es tu lugar? Reclámalo" o "Solicitud en revisión". */
@Composable
private fun ClaimFooter(cafe: Cafe, onClaim: () -> Unit) {
    when {
        Claims.pending(cafe) -> Text(
            "Solicitud en revisión · te avisamos cuando la revisemos",
            fontSize = 13.sp, color = Brand.Muted, modifier = Modifier.padding(top = 8.dp),
        )
        Claims.canClaim(cafe) -> Text(
            "¿Es tu lugar? Reclámalo",
            fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted,
            modifier = Modifier
                .padding(top = 8.dp)
                .clip(RoundedCornerShape(8.dp))
                .clickable(onClickLabel = "Reclamar este lugar", onClick = onClaim)
                .padding(vertical = 6.dp, horizontal = 2.dp),
        )
    }
}
