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
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.annotation.StringRes
import com.spotmybrew.app.R
import com.spotmybrew.app.data.text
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
enum class AdminSection(val route: String, @StringRes val titleRes: Int) {
    Reports("reportes", R.string.admin_section_reports),
    Claims("reclamos", R.string.admin_section_claims),
    Users("usuarios", R.string.admin_section_users),
    Places("lugares", R.string.admin_section_places);

    val title: String @Composable get() = stringResource(titleRes)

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
        RoundIconButton(AppIcons.Back, stringResource(R.string.common_back)) { nav.back() }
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
        item { AdminHeader(stringResource(R.string.admin_title), nav) }
        error?.let { item { ErrorText(it) } }
        item {
            val s = summary
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Stat(stringResource(R.string.admin_stat_open_reports), s?.openReports, Modifier.weight(1f), highlight = (s?.openReports ?: 0) > 0)
                    Stat(stringResource(R.string.admin_stat_pending_claims), s?.pendingClaims, Modifier.weight(1f), highlight = (s?.pendingClaims ?: 0) > 0)
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Stat(stringResource(R.string.admin_section_users), s?.users, modifier = Modifier.weight(1f))
                    Stat(stringResource(R.string.admin_section_places), s?.cafes, modifier = Modifier.weight(1f))
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Stat(stringResource(R.string.admin_stat_checkins), s?.checkins, modifier = Modifier.weight(1f))
                    Stat(stringResource(R.string.admin_stat_checkins_today), s?.checkinsToday, modifier = Modifier.weight(1f))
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
    val context = LocalContext.current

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
        val who = report.authorUsername?.let { "@$it" } ?: context.getString(R.string.admin_this_person)
        val isUser = report.targetType == AdminReport.TARGET_USER
        pending = Pending(
            title = when (action) {
                ReviewAction.Dismiss -> context.getString(R.string.admin_report_dismiss_title)
                ReviewAction.Remove -> if (isUser) context.getString(R.string.admin_ban_title, who) else context.getString(R.string.admin_report_remove_title)
                ReviewAction.Ban -> context.getString(R.string.admin_ban_title, who)
            },
            text = when (action) {
                ReviewAction.Dismiss -> context.getString(R.string.admin_report_dismiss_text)
                ReviewAction.Remove -> context.getString(if (isUser) R.string.admin_report_remove_user_text else R.string.admin_report_remove_text)
                ReviewAction.Ban -> context.getString(R.string.admin_ban_text)
            },
            confirm = context.getString(action.labelRes),
            danger = action != ReviewAction.Dismiss,
        ) {
            session.client.call { api.adminReview(report.id, buildJsonObject { put("action", action.api) }) }
            load()
        }
    }

    ScreenList(spacing = 12.dp) {
        item { AdminHeader(stringResource(R.string.admin_section_reports), nav) }
        item { PillToggle(listOf(stringResource(R.string.admin_reports_open), stringResource(R.string.admin_reports_reviewed)), if (reviewed) 1 else 0) { reviewed = it == 1 } }
        error?.let { item { ErrorText(it) } }
        if (loaded && items.isEmpty() && error == null) item { MutedText(stringResource(if (reviewed) R.string.admin_reports_empty_reviewed else R.string.admin_reports_empty_open)) }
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
            TagPill(r.reasonLabel?.text() ?: stringResource(R.string.admin_report), Brand.Error)
            if (r.reportsCount > 1) TagPill(pluralStringResource(R.plurals.admin_reports_count, r.reportsCount, r.reportsCount))
            val by = r.reporter?.handle?.let { stringResource(R.string.admin_reported_by, it) }
            Text(
                listOfNotNull(r.createdAt?.let { Notifications.ago(it) }, by).joinToString(" · "),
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
                        "${checkin.user.username?.let { "@$it" } ?: stringResource(R.string.common_someone)} · ★ ${Format.rating(checkin.rating)}",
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
                if (user.banned) TagPill(stringResource(R.string.admin_suspended), Brand.Error)
            }
            else -> MutedText(stringResource(R.string.admin_content_gone))
        }
        if (onAction != null) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                ActionPill(stringResource(R.string.admin_action_dismiss), Modifier.weight(1f)) { onAction(ReviewAction.Dismiss) }
                if (r.targetType == AdminReport.TARGET_CHECKIN && checkin != null) {
                    ActionPill(stringResource(R.string.admin_delete), Modifier.weight(1f), danger = true) { onAction(ReviewAction.Remove) }
                }
                if (r.authorUsername != null) ActionPill(stringResource(R.string.admin_action_ban), Modifier.weight(1f), danger = true) { onAction(ReviewAction.Ban) }
            }
        } else {
            r.reviewedAt?.let { Text(stringResource(R.string.admin_reviewed_ago, Notifications.ago(it)), fontSize = 12.sp, color = Brand.Faint) }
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

private val claimTabs = listOf(
    ClaimStatus.PENDING to R.string.admin_claims_pending,
    ClaimStatus.APPROVED to R.string.admin_claims_approved,
    ClaimStatus.REJECTED to R.string.admin_claims_rejected,
)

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
    val context = LocalContext.current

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
        item { AdminHeader(stringResource(R.string.admin_section_claims), nav) }
        item { PillToggle(claimTabs.map { stringResource(it.second) }, tab) { tab = it } }
        error?.let { item { ErrorText(it) } }
        if (loaded && items.isEmpty() && error == null) item { MutedText(stringResource(R.string.admin_claims_empty)) }
        items(items, key = { it.id }) { claim ->
            ClaimCard(
                claim, nav,
                onApprove = {
                    pending = Pending(
                        context.getString(R.string.admin_claim_approve_title),
                        context.getString(
                            R.string.admin_claim_approve_text,
                            claim.user?.handle ?: context.getString(R.string.admin_this_person_cap),
                            claim.cafe?.name ?: context.getString(R.string.admin_this_place),
                        ),
                        context.getString(R.string.admin_approve), danger = false,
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
            title = stringResource(R.string.admin_claim_reject_title),
            text = stringResource(R.string.admin_claim_reject_text, claim.cafe?.name ?: stringResource(R.string.admin_the_place)),
            confirm = stringResource(R.string.admin_reject),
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
            FormField(stringResource(R.string.admin_reason_optional), reason, { reason = it }, max = 300, minLines = 2)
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
            listOfNotNull(claim.user?.handle, claim.roleLabel?.text(), claim.createdAt?.let { Notifications.ago(it) }).joinToString(" · "),
            fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
            modifier = Modifier.clickable(enabled = claim.user?.username != null) { claim.user?.username?.let(nav::user) },
        )
        listOfNotNull(claim.user?.email, claim.contactPhone).takeIf { it.isNotEmpty() }?.let {
            Text(it.joinToString(" · "), fontSize = 13.sp, color = Brand.Muted)
        }
        claim.message?.takeIf { it.isNotBlank() }?.let { Text("“$it”", fontSize = 14.sp, color = Brand.InkSoft) }
        claim.rejectReason?.takeIf { it.isNotBlank() }?.let { Text(stringResource(R.string.admin_reason_value, it), fontSize = 13.sp, color = Brand.Error) }
        if (claim.status == ClaimStatus.PENDING) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(top = 4.dp)) {
                ActionPill(stringResource(R.string.admin_approve), Modifier.weight(1f), accent = true, onClick = onApprove)
                ActionPill(stringResource(R.string.admin_reject), Modifier.weight(1f), danger = true, onClick = onReject)
            }
        } else {
            Text(ClaimStatus.label(claim.status).text(), fontSize = 12.sp, color = Brand.Faint)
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
        item { AdminHeader(stringResource(R.string.admin_section_users), nav) }
        item { PillField(query, stringResource(R.string.admin_users_search), leading = true) { query = it } }
        error?.let { item { ErrorText(it) } }
        if (loaded && items.isEmpty() && error == null) item { MutedText(stringResource(R.string.admin_users_empty)) }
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
                        if (u.admin) TagPill(stringResource(R.string.admin_title))
                        if (u.banned) TagPill(stringResource(R.string.admin_suspended), Brand.Error)
                    }
                    Text(
                        listOfNotNull(u.email, u.createdAt?.let { Format.day(it) }).joinToString(" · "),
                        fontSize = 12.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis,
                    )
                }
                if (name != null && !u.admin) {
                    OverflowMenu(
                        stringResource(R.string.admin_options_for, u.handle),
                        listOf(
                            if (u.banned) MenuAction(stringResource(R.string.admin_unban)) {
                                pending = Pending(context.getString(R.string.admin_unban_title, u.handle), context.getString(R.string.admin_unban_text), context.getString(R.string.admin_unban), danger = false) {
                                    session.client.call { api.adminUnban(name) }
                                    replace(u, u.copy(bannedAt = null))
                                }
                            } else MenuAction(stringResource(R.string.admin_action_ban), danger = true) {
                                pending = Pending(context.getString(R.string.admin_ban_title, u.handle), context.getString(R.string.admin_ban_text), context.getString(R.string.admin_action_ban)) {
                                    session.client.call { api.adminBan(name) }
                                    replace(u, u.copy(bannedAt = java.time.Instant.now().toString()))
                                }
                            },
                            MenuAction(stringResource(R.string.admin_delete_account), danger = true) {
                                pending = Pending(context.getString(R.string.admin_delete_account_title, u.handle), context.getString(R.string.admin_delete_account_text), context.getString(R.string.admin_delete)) {
                                    session.client.expectOk { adminDeleteUser(name) }
                                    items.remove(u)
                                    Toast.makeText(context, context.getString(R.string.admin_account_deleted), Toast.LENGTH_SHORT).show()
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
        item { AdminHeader(stringResource(R.string.admin_section_places), nav) }
        item { PillField(query, stringResource(R.string.admin_places_search), leading = true) { query = it } }
        error?.let { item { ErrorText(it) } }
        if (query.trim().length < 2) item { MutedText(stringResource(R.string.admin_places_min_chars)) }
        else if (loaded && results.isEmpty() && error == null) item { MutedText(stringResource(R.string.admin_places_empty)) }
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
                    stringResource(R.string.admin_options_for, p.name),
                    listOf(
                        MenuAction(stringResource(R.string.admin_edit)) {
                            scope.launch {
                                runCatching { session.client.call { api.cafe(id) } }.onSuccess { editing = it }.onFailure { error = it.message }
                            }
                        },
                        MenuAction(stringResource(R.string.admin_delete_place), danger = true) {
                            pending = Pending(context.getString(R.string.admin_delete_place_title, p.name), context.getString(R.string.admin_delete_place_text), context.getString(R.string.admin_delete_place)) {
                                session.client.expectOk { adminDeleteCafe(id) }
                                results = results - p
                                Toast.makeText(context, context.getString(R.string.admin_place_deleted), Toast.LENGTH_SHORT).show()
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
