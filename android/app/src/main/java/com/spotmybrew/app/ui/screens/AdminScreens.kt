package com.spotmybrew.app.ui.screens

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.AdminReport
import com.spotmybrew.app.data.AdminSummary
import com.spotmybrew.app.data.AdminUser
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.Claim
import com.spotmybrew.app.data.ClaimStatus
import com.spotmybrew.app.data.Notifications
import com.spotmybrew.app.data.Place
import com.spotmybrew.app.data.ReviewAction
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Nav
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.Avatar
import com.spotmybrew.app.ui.components.ConfirmDialog
import com.spotmybrew.app.ui.components.FormField
import com.spotmybrew.app.ui.components.KindTile
import com.spotmybrew.app.ui.components.MenuAction
import com.spotmybrew.app.ui.components.OverflowMenu
import com.spotmybrew.app.ui.components.PillToggle
import com.spotmybrew.app.ui.components.RoundIconButton
import com.spotmybrew.app.ui.components.TagPill
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

/** Secciones del panel (ruta admin/{section}). */
enum class AdminSection(val route: String, val title: String) {
    Reports("reportes", "Reportes"),
    Claims("reclamos", "Reclamos"),
    Users("usuarios", "Usuarios"),
    Places("lugares", "Lugares");

    companion object {
        fun of(route: String?): AdminSection = entries.firstOrNull { it.route == route } ?: Reports
    }
}

/** Acción pendiente de confirmar (toda acción destructiva pasa por aquí). */
private class Pending(
    val title: String,
    val text: String,
    val confirm: String,
    val danger: Boolean = true,
    val run: suspend () -> Unit,
)

@Composable
private fun PendingDialog(pending: Pending?, onError: (String?) -> Unit, onClose: () -> Unit) {
    val p = pending ?: return
    val scope = rememberCoroutineScope()
    ConfirmDialog(
        title = p.title,
        text = p.text,
        confirm = p.confirm,
        danger = p.danger,
        onConfirm = {
            onClose()
            scope.launch { runCatching { p.run() }.onSuccess { onError(null) }.onFailure { onError(it.message) } }
        },
        onDismiss = onClose,
    )
}

@Composable
private fun AdminHeader(title: String, nav: Nav) {
    Row(Modifier.fillMaxWidth().padding(bottom = 6.dp), verticalAlignment = Alignment.CenterVertically) {
        RoundIconButton(AppIcons.Back, "Regresar") { nav.back() }
        Box(Modifier.weight(1f).padding(start = 14.dp)) { ScreenTitle(title, size = 30) }
    }
}

/** Admin · Resumen: números y entradas a cada sección. */
@Composable
fun AdminScreen(session: Session, nav: Nav) {
    var summary by remember { mutableStateOf<AdminSummary?>(null) }
    var error by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(Unit) {
        runCatching { session.client.call { session.client.api.adminSummary() } }
            .onSuccess { summary = it; error = null }
            .onFailure { error = it.message }
    }
    ScreenList(spacing = 14.dp) {
        item { AdminHeader("Admin", nav) }
        error?.let { item { ErrorText(it) } }
        item {
            val s = summary
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Stat("Reportes abiertos", s?.openReports, Modifier.weight(1f), highlight = (s?.openReports ?: 0) > 0)
                    Stat("Reclamos pendientes", s?.pendingClaims, Modifier.weight(1f), highlight = (s?.pendingClaims ?: 0) > 0)
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Stat("Usuarios", s?.users, modifier = Modifier.weight(1f))
                    Stat("Lugares", s?.cafes, modifier = Modifier.weight(1f))
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Stat("Check-ins", s?.checkins, modifier = Modifier.weight(1f))
                    Stat("Check-ins hoy", s?.checkinsToday, modifier = Modifier.weight(1f))
                }
            }
        }
        items(AdminSection.entries) { section ->
            val badge = when (section) {
                AdminSection.Reports -> summary?.openReports
                AdminSection.Claims -> summary?.pendingClaims
                else -> null
            }
            Row(
                Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(20.dp))
                    .background(Brand.Card)
                    .clickable { nav.admin(section.route) }
                    .padding(horizontal = 18.dp, vertical = 16.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(section.title, fontSize = 16.sp, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                badge?.takeIf { it > 0 }?.let { TagPill("$it") }
                Icon(AppIcons.Arrow, null, tint = Brand.Muted, modifier = Modifier.size(18.dp))
            }
        }
    }
}

@Composable
private fun Stat(label: String, value: Int?, modifier: Modifier = Modifier, highlight: Boolean = false) {
    Column(
        modifier.clip(RoundedCornerShape(20.dp)).background(Brand.Card).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Text(value?.toString() ?: "—", style = Brand.display(32, tracking = -0.03, lineHeight = 1.0, color = if (highlight) Brand.Accent else Brand.Ink))
        Text(label, fontSize = 12.sp, color = Brand.Muted)
    }
}

/** Una sección del panel. */
@Composable
fun AdminSectionScreen(session: Session, nav: Nav, route: String?) {
    when (AdminSection.of(route)) {
        AdminSection.Reports -> ReportsSection(session, nav)
        AdminSection.Claims -> ClaimsSection(session, nav)
        AdminSection.Users -> UsersSection(session, nav)
        AdminSection.Places -> PlacesSection(session, nav)
    }
}

// ---------- Reportes ----------

@Composable
private fun ReportsSection(session: Session, nav: Nav) {
    val api = session.client.api
    var reviewed by rememberSaveable { mutableStateOf(false) }
    val items = remember { mutableStateListOf<AdminReport>() }
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var pending by remember { mutableStateOf<Pending?>(null) }

    suspend fun load(more: Boolean = false) {
        if (more && nextBefore == null) return
        runCatching { session.client.call { api.adminReports(if (reviewed) "reviewed" else "open", if (more) nextBefore else null) } }
            .onSuccess { page ->
                if (!more) items.clear()
                items.addAll(page.items)
                nextBefore = page.nextBefore
                error = null
            }
            .onFailure { error = it.message }
        loaded = true
    }
    LaunchedEffect(reviewed) { loaded = false; load() }

    fun review(report: AdminReport, action: ReviewAction) {
        val who = report.authorUsername?.let { "@$it" } ?: "esta persona"
        pending = Pending(
            title = when (action) {
                ReviewAction.Dismiss -> "¿Descartar el reporte?"
                ReviewAction.Remove -> if (report.targetType == AdminReport.TARGET_USER) "¿Banear a $who?" else "¿Borrar el check-in?"
                ReviewAction.Ban -> "¿Banear a $who?"
            },
            text = when (action) {
                ReviewAction.Dismiss -> "Se marcan como revisados todos los reportes abiertos de este contenido, sin cambios."
                ReviewAction.Remove -> if (report.targetType == AdminReport.TARGET_USER) "No podrá entrar y su contenido desaparece." else "Se borra con su foto y sus likes. No se puede deshacer."
                ReviewAction.Ban -> "No podrá entrar y su contenido desaparece de feeds, búsquedas y lugares."
            },
            confirm = action.label,
            danger = action != ReviewAction.Dismiss,
        ) {
            session.client.call { api.adminReview(report.id, buildJsonObject { put("action", action.api) }) }
            load()
        }
    }

    ScreenList(spacing = 12.dp) {
        item { AdminHeader("Reportes", nav) }
        item { PillToggle(listOf("Abiertos", "Revisados"), if (reviewed) 1 else 0) { reviewed = it == 1 } }
        error?.let { item { ErrorText(it) } }
        if (loaded && items.isEmpty() && error == null) item { MutedText(if (reviewed) "Nada revisado todavía." else "No hay reportes abiertos.") }
        items(items, key = { it.id }) { r ->
            ReportCard(r, nav, onAction = if (reviewed) null else { action -> review(r, action) })
            if (r == items.last()) LaunchedEffect(r.id) { load(more = true) }
        }
    }
    PendingDialog(pending, { error = it }) { pending = null }
}

@Composable
private fun ReportCard(r: AdminReport, nav: Nav, onAction: ((ReviewAction) -> Unit)?) {
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(Brand.Card).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            TagPill(r.reasonLabel.ifEmpty { "Reporte" }, Brand.Error)
            if (r.reportsCount > 1) TagPill("${r.reportsCount} reportes")
            Text(
                listOfNotNull(r.createdAt?.let { Notifications.ago(it) }, r.reporter?.handle?.let { "por $it" }).joinToString(" · "),
                fontSize = 12.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f),
            )
        }
        r.details?.takeIf { it.isNotBlank() }?.let { Text("“$it”", fontSize = 14.sp, color = Brand.InkSoft) }
        val checkin = r.checkin
        val user = r.user
        when {
            checkin != null -> Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Brand.Bg).clickable { nav.cafe(checkin.cafe.id) }.padding(12.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                checkin.photoUrl?.let {
                    AsyncImage(it, null, contentScale = ContentScale.Crop, modifier = Modifier.size(56.dp).clip(RoundedCornerShape(12.dp)).background(Brand.Tint))
                }
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(
                        "${checkin.user.username?.let { "@$it" } ?: "Alguien"} · ★ ${Format.rating(checkin.rating)}",
                        fontSize = 14.sp, fontWeight = FontWeight.Bold,
                    )
                    Text(listOfNotNull(checkin.cafe.name, checkin.drink).joinToString(" · "), fontSize = 13.sp, color = Brand.Muted)
                    checkin.note?.let { Text(it, fontSize = 14.sp, color = Brand.InkSoft, maxLines = 3, overflow = TextOverflow.Ellipsis) }
                }
            }
            user != null -> Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Brand.Bg)
                    .clickable(enabled = user.username != null) { user.username?.let(nav::user) }.padding(12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Avatar(user.displayName ?: user.username, user.avatarUrl, size = 40.dp)
                Column(Modifier.weight(1f)) {
                    Text(user.handle, fontSize = 14.sp, fontWeight = FontWeight.Bold)
                    user.email?.let { Text(it, fontSize = 13.sp, color = Brand.Muted) }
                }
                if (user.banned) TagPill("Suspendido", Brand.Error)
            }
            else -> MutedText("El contenido ya no existe.")
        }
        if (onAction != null) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                ActionPill("Descartar", Modifier.weight(1f)) { onAction(ReviewAction.Dismiss) }
                if (r.targetType == AdminReport.TARGET_CHECKIN && checkin != null) {
                    ActionPill("Borrar", Modifier.weight(1f), danger = true) { onAction(ReviewAction.Remove) }
                }
                if (r.authorUsername != null) ActionPill("Banear", Modifier.weight(1f), danger = true) { onAction(ReviewAction.Ban) }
            }
        } else {
            r.reviewedAt?.let { Text("Revisado ${Notifications.ago(it)}", fontSize = 12.sp, color = Brand.Faint) }
        }
    }
}

@Composable
private fun ActionPill(text: String, modifier: Modifier = Modifier, danger: Boolean = false, accent: Boolean = false, onClick: () -> Unit) {
    val color = when {
        accent -> Brand.OnAccent
        danger -> Brand.Error
        else -> Brand.Ink
    }
    Box(
        modifier
            .height(40.dp)
            .clip(RoundedCornerShape(20.dp))
            .background(
                when {
                    accent -> Brand.Accent
                    danger -> Brand.Error.copy(alpha = 0.14f)
                    else -> Brand.Bg
                },
            )
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(text, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = color, maxLines = 1)
    }
}

// ---------- Reclamos ----------

private val claimTabs = listOf(ClaimStatus.PENDING to "Pendientes", ClaimStatus.APPROVED to "Aprobados", ClaimStatus.REJECTED to "Rechazados")

@Composable
private fun ClaimsSection(session: Session, nav: Nav) {
    val api = session.client.api
    val scope = rememberCoroutineScope()
    var tab by rememberSaveable { mutableIntStateOf(0) }
    val items = remember { mutableStateListOf<Claim>() }
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var pending by remember { mutableStateOf<Pending?>(null) }
    var rejecting by remember { mutableStateOf<Claim?>(null) }

    suspend fun load(more: Boolean = false) {
        if (more && nextBefore == null) return
        runCatching { session.client.call { api.adminClaims(claimTabs[tab].first, if (more) nextBefore else null) } }
            .onSuccess { page ->
                if (!more) items.clear()
                items.addAll(page.items)
                nextBefore = page.nextBefore
                error = null
            }
            .onFailure { error = it.message }
        loaded = true
    }
    LaunchedEffect(tab) { loaded = false; load() }

    ScreenList(spacing = 12.dp) {
        item { AdminHeader("Reclamos", nav) }
        item { PillToggle(claimTabs.map { it.second }, tab) { tab = it } }
        error?.let { item { ErrorText(it) } }
        if (loaded && items.isEmpty() && error == null) item { MutedText("No hay reclamos aquí.") }
        items(items, key = { it.id }) { claim ->
            ClaimCard(
                claim, nav,
                onApprove = {
                    pending = Pending(
                        "¿Aprobar el reclamo?",
                        "${claim.user?.handle ?: "Esta persona"} queda como dueño de ${claim.cafe?.name ?: "este lugar"} y le avisamos.",
                        "Aprobar", danger = false,
                    ) {
                        session.client.call { api.adminApproveClaim(claim.id) }
                        items.remove(claim)
                    }
                },
                onReject = { rejecting = claim },
            )
            if (claim == items.last()) LaunchedEffect(claim.id) { load(more = true) }
        }
    }
    PendingDialog(pending, { error = it }) { pending = null }
    rejecting?.let { claim ->
        var reason by remember(claim.id) { mutableStateOf("") }
        ConfirmDialog(
            title = "¿Rechazar el reclamo?",
            text = "Le avisamos que no pudimos confirmar que ${claim.cafe?.name ?: "el lugar"} es suyo.",
            confirm = "Rechazar",
            onConfirm = {
                rejecting = null
                scope.launch {
                    runCatching {
                        session.client.call {
                            api.adminRejectClaim(claim.id, buildJsonObject { reason.trim().takeIf { it.isNotEmpty() }?.let { put("reason", it) } })
                        }
                    }.onSuccess { items.remove(claim); error = null }.onFailure { error = it.message }
                }
            },
            onDismiss = { rejecting = null },
        ) {
            FormField("Motivo (opcional)", reason, { reason = it }, max = 300, minLines = 2)
        }
    }
}

@Composable
private fun ClaimCard(claim: Claim, nav: Nav, onApprove: () -> Unit, onReject: () -> Unit) {
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(Brand.Card).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        claim.cafe?.let { cafe ->
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).clickable { nav.cafe(cafe.id) },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                KindTile(cafe.kind, 44.dp, 22.dp, radius = 12.dp)
                Column(Modifier.weight(1f)) {
                    Text(cafe.name, fontSize = 16.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(listOfNotNull(cafe.address, cafe.cityName).joinToString(" · "), fontSize = 13.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
        }
        Text(
            listOfNotNull(claim.user?.handle, claim.roleLabel.ifEmpty { null }, claim.createdAt?.let { Notifications.ago(it) }).joinToString(" · "),
            fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
            modifier = Modifier.clickable(enabled = claim.user?.username != null) { claim.user?.username?.let(nav::user) },
        )
        listOfNotNull(claim.user?.email, claim.contactPhone).takeIf { it.isNotEmpty() }?.let {
            Text(it.joinToString(" · "), fontSize = 13.sp, color = Brand.Muted)
        }
        claim.message?.takeIf { it.isNotBlank() }?.let { Text("“$it”", fontSize = 14.sp, color = Brand.InkSoft) }
        claim.rejectReason?.takeIf { it.isNotBlank() }?.let { Text("Motivo: $it", fontSize = 13.sp, color = Brand.Error) }
        if (claim.status == ClaimStatus.PENDING) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(top = 4.dp)) {
                ActionPill("Aprobar", Modifier.weight(1f), accent = true, onClick = onApprove)
                ActionPill("Rechazar", Modifier.weight(1f), danger = true, onClick = onReject)
            }
        } else {
            Text(ClaimStatus.label(claim.status), fontSize = 12.sp, color = Brand.Faint)
        }
    }
}

// ---------- Usuarios ----------

@Composable
private fun UsersSection(session: Session, nav: Nav) {
    val api = session.client.api
    val context = LocalContext.current
    var query by rememberSaveable { mutableStateOf("") }
    val items = remember { mutableStateListOf<AdminUser>() }
    var nextBefore by remember { mutableStateOf<Int?>(null) }
    var loaded by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var pending by remember { mutableStateOf<Pending?>(null) }

    suspend fun load(more: Boolean = false) {
        if (more && nextBefore == null) return
        runCatching { session.client.call { api.adminUsers(query.trim().ifEmpty { null }, if (more) nextBefore else null) } }
            .onSuccess { page ->
                if (!more) items.clear()
                items.addAll(page.items)
                nextBefore = page.nextBefore
                error = null
            }
            .onFailure { error = it.message }
        loaded = true
    }
    LaunchedEffect(query) {
        delay(300)
        load()
    }

    fun replace(user: AdminUser, updated: AdminUser) {
        val i = items.indexOfFirst { it.id == user.id }
        if (i >= 0) items[i] = updated
    }

    ScreenList(spacing = 10.dp) {
        item { AdminHeader("Usuarios", nav) }
        item { PillField(query, "Buscar por @usuario, nombre o correo", leading = true) { query = it } }
        error?.let { item { ErrorText(it) } }
        if (loaded && items.isEmpty() && error == null) item { MutedText("Nadie con ese nombre o correo.") }
        items(items, key = { it.id }) { u ->
            val name = u.username
            Row(
                Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(20.dp))
                    .background(Brand.Card)
                    .clickable(enabled = name != null) { name?.let(nav::user) }
                    .padding(start = 12.dp, end = 4.dp, top = 10.dp, bottom = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Avatar(u.displayName ?: u.username, u.avatarUrl, size = 40.dp)
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(u.handle, fontSize = 15.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f, fill = false))
                        if (u.admin) TagPill("Admin")
                        if (u.banned) TagPill("Suspendido", Brand.Error)
                    }
                    Text(
                        listOfNotNull(u.email, u.createdAt?.let { Format.day(it) }).joinToString(" · "),
                        fontSize = 12.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis,
                    )
                }
                if (name != null && !u.admin) {
                    OverflowMenu(
                        "Opciones de ${u.handle}",
                        listOf(
                            if (u.banned) MenuAction("Quitar baneo") {
                                pending = Pending("¿Quitar el baneo a ${u.handle}?", "Podrá volver a entrar y su contenido vuelve a verse.", "Quitar baneo", danger = false) {
                                    session.client.call { api.adminUnban(name) }
                                    replace(u, u.copy(bannedAt = null))
                                }
                            } else MenuAction("Banear", danger = true) {
                                pending = Pending("¿Banear a ${u.handle}?", "No podrá entrar y su contenido desaparece de feeds, búsquedas y lugares.", "Banear") {
                                    session.client.call { api.adminBan(name) }
                                    replace(u, u.copy(bannedAt = java.time.Instant.now().toString()))
                                }
                            },
                            MenuAction("Borrar cuenta", danger = true) {
                                pending = Pending("¿Borrar la cuenta de ${u.handle}?", "Se borra su perfil, calificaciones, fotos y avisos. No se puede deshacer.", "Borrar") {
                                    session.client.expectOk { adminDeleteUser(name) }
                                    items.remove(u)
                                    Toast.makeText(context, "Cuenta borrada.", Toast.LENGTH_SHORT).show()
                                }
                            },
                        ),
                    )
                }
            }
            if (u == items.last()) LaunchedEffect(u.id) { load(more = true) }
        }
    }
    PendingDialog(pending, { error = it }) { pending = null }
}

// ---------- Lugares ----------

@Composable
private fun PlacesSection(session: Session, nav: Nav) {
    val api = session.client.api
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    var query by rememberSaveable { mutableStateOf("") }
    var results by remember { mutableStateOf<List<Place>>(emptyList()) }
    var loaded by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var pending by remember { mutableStateOf<Pending?>(null) }
    var editing by remember { mutableStateOf<Cafe?>(null) }

    suspend fun search() {
        val q = query.trim()
        if (q.length < 2) { results = emptyList(); loaded = false; return }
        // Solo lugares que ya están en SpotMyBrew (los de Google no tienen id).
        runCatching { session.client.call { api.search(q, null, null).items.filter { it.id != null } } }
            .onSuccess { results = it; error = null }
            .onFailure { error = it.message }
        loaded = true
    }
    LaunchedEffect(query) {
        delay(300)
        search()
    }

    ScreenList(spacing = 10.dp) {
        item { AdminHeader("Lugares", nav) }
        item { PillField(query, "Buscar lugar", leading = true) { query = it } }
        error?.let { item { ErrorText(it) } }
        if (query.trim().length < 2) item { MutedText("Escribe al menos 2 letras.") }
        else if (loaded && results.isEmpty() && error == null) item { MutedText("Sin resultados.") }
        items(results, key = { it.key }) { p ->
            val id = p.id ?: return@items
            Row(
                Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(20.dp))
                    .background(Brand.Card)
                    .clickable { nav.cafe(id) }
                    .padding(start = 12.dp, end = 4.dp, top = 10.dp, bottom = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                KindTile(p.kind, 40.dp, 20.dp, radius = 12.dp)
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(p.name, fontSize = 15.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(
                        listOfNotNull(p.address, Format.ratings(p.checkinsCount)).joinToString(" · "),
                        fontSize = 12.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis,
                    )
                }
                OverflowMenu(
                    "Opciones de ${p.name}",
                    listOf(
                        MenuAction("Editar") {
                            scope.launch {
                                runCatching { session.client.call { api.cafe(id) } }.onSuccess { editing = it }.onFailure { error = it.message }
                            }
                        },
                        MenuAction("Borrar lugar", danger = true) {
                            pending = Pending("¿Borrar ${p.name}?", "Se borra el lugar con todos sus check-ins, bebidas y favoritos. No se puede deshacer.", "Borrar lugar") {
                                session.client.expectOk { adminDeleteCafe(id) }
                                results = results - p
                                Toast.makeText(context, "Lugar borrado.", Toast.LENGTH_SHORT).show()
                            }
                        },
                    ),
                )
            }
        }
    }
    PendingDialog(pending, { error = it }) { pending = null }
    editing?.let { cafe ->
        AdminCafeSheet(session, cafe, onSaved = { updated ->
            editing = null
            results = results.map { if (it.id == updated.id) it.copy(name = updated.name, address = updated.address, kind = updated.kind) else it }
        }, onDismiss = { editing = null })
    }
}
