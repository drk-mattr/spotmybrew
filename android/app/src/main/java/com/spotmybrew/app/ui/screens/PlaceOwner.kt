package com.spotmybrew.app.ui.screens

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.res.stringResource
import com.spotmybrew.app.R
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.CAFE_DESCRIPTION_MAX
import com.spotmybrew.app.data.CAFE_INSTAGRAM_MAX
import com.spotmybrew.app.data.CAFE_WEBSITE_MAX
import com.spotmybrew.app.data.CLAIM_MESSAGE_MAX
import com.spotmybrew.app.data.CLAIM_PHONE_MAX
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.ClaimRole
import com.spotmybrew.app.data.Claims
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.ChoiceChips
import com.spotmybrew.app.ui.components.FormField
import kotlinx.coroutines.launch

/** Hoja con el estilo de la app (fondo de tarjeta, scroll y teclado). */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun AppSheet(title: String, subtitle: String? = null, onDismiss: () -> Unit, content: @Composable () -> Unit) {
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Brand.Card,
        contentColor = Brand.Ink,
    ) {
        Column(
            Modifier
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp)
                .padding(bottom = 24.dp)
                .navigationBarsPadding()
                .imePadding(),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Text(title, style = Brand.display(28, tracking = -0.03, lineHeight = 1.0))
            subtitle?.let { Text(it, fontSize = 14.sp, color = Brand.Muted) }
            content()
        }
    }
}

/** "¿Es tu lugar? Reclámalo": rol, teléfono y mensaje → POST /v1/cafes/:id/claim. */
@Composable
fun ClaimSheet(session: Session, cafe: Cafe, onSent: () -> Unit, onDismiss: () -> Unit) {
    val scope = rememberCoroutineScope()
    var role by remember { mutableStateOf<ClaimRole?>(null) }
    var phone by remember { mutableStateOf("") }
    var message by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    AppSheet(
        stringResource(R.string.claim_title),
        stringResource(R.string.claim_subtitle, cafe.name),
        onDismiss = { if (!busy) onDismiss() },
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(stringResource(R.string.claim_role), fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted)
            ChoiceChips(ClaimRole.entries, role, { it.label }) { role = it }
        }
        FormField(stringResource(R.string.claim_phone), phone, { phone = it }, placeholder = "+52 664 123 4567", max = CLAIM_PHONE_MAX, keyboardType = KeyboardType.Phone)
        FormField(stringResource(R.string.claim_message), message, { message = it }, placeholder = stringResource(R.string.claim_message_hint), max = CLAIM_MESSAGE_MAX, minLines = 3)
        ErrorText(error)
        PrimaryButton(stringResource(if (busy) R.string.claim_sending else R.string.claim_send), enabled = !busy && Claims.formValid(role, phone)) {
            val r = role ?: return@PrimaryButton
            scope.launch {
                busy = true
                error = null
                runCatching { session.client.call { session.client.api.claimCafe(cafe.id, Claims.claimBody(r, phone, message)) } }
                    .onSuccess { onSent() }
                    .onFailure { error = it.message }
                busy = false
            }
        }
    }
}

/** "Editar lugar" (dueño o admin): nombre, dirección, descripción y contacto → PATCH /v1/cafes/:id. */
@Composable
fun EditCafeSheet(session: Session, cafe: Cafe, onSaved: (Cafe) -> Unit, onDismiss: () -> Unit) {
    val scope = rememberCoroutineScope()
    var name by remember { mutableStateOf(cafe.name) }
    var address by remember { mutableStateOf(cafe.address.orEmpty()) }
    var description by remember { mutableStateOf(cafe.description.orEmpty()) }
    var website by remember { mutableStateOf(cafe.website.orEmpty()) }
    var instagram by remember { mutableStateOf(cafe.instagram.orEmpty()) }
    var phone by remember { mutableStateOf(cafe.phone.orEmpty()) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    AppSheet(stringResource(R.string.owner_edit_title), onDismiss = { if (!busy) onDismiss() }) {
        FormField(stringResource(R.string.owner_name), name, { name = it }, max = 120)
        FormField(stringResource(R.string.owner_address), address, { address = it }, max = 255)
        FormField(stringResource(R.string.owner_description), description, { description = it }, placeholder = stringResource(R.string.owner_description_hint), max = CAFE_DESCRIPTION_MAX, minLines = 3)
        FormField(stringResource(R.string.owner_website), website, { website = it }, placeholder = stringResource(R.string.owner_website_hint), max = CAFE_WEBSITE_MAX, keyboardType = KeyboardType.Uri)
        FormField(stringResource(R.string.owner_instagram), instagram, { instagram = it }, placeholder = stringResource(R.string.owner_instagram_hint), max = CAFE_INSTAGRAM_MAX)
        FormField(stringResource(R.string.owner_phone), phone, { phone = it }, max = CLAIM_PHONE_MAX, keyboardType = KeyboardType.Phone)
        ErrorText(error)
        PrimaryButton(if (busy) stringResource(R.string.owner_saving) else stringResource(R.string.common_save), enabled = !busy && name.isNotBlank()) {
            scope.launch {
                busy = true
                error = null
                runCatching {
                    session.client.call {
                        session.client.api.updateCafe(cafe.id, Claims.editBody(name, address, description, website, instagram, phone))
                    }
                }.onSuccess(onSaved).onFailure { error = it.message }
                busy = false
            }
        }
    }
}

/** Admin: nombre, dirección y tipo → PATCH /v1/admin/cafes/:id. */
@Composable
fun AdminCafeSheet(session: Session, cafe: Cafe, onSaved: (Cafe) -> Unit, onDismiss: () -> Unit) {
    val scope = rememberCoroutineScope()
    var name by remember { mutableStateOf(cafe.name) }
    var address by remember { mutableStateOf(cafe.address.orEmpty()) }
    var kind by remember { mutableStateOf(cafe.kind) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    AppSheet(stringResource(R.string.owner_edit_admin_title), onDismiss = { if (!busy) onDismiss() }) {
        FormField(stringResource(R.string.owner_name), name, { name = it }, max = 120)
        FormField(stringResource(R.string.owner_address), address, { address = it }, max = 255)
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(stringResource(R.string.owner_kind), fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted)
            ChoiceChips(Kind.entries, kind, { it.label }) { kind = it }
        }
        ErrorText(error)
        PrimaryButton(if (busy) stringResource(R.string.owner_saving) else stringResource(R.string.common_save), enabled = !busy && name.isNotBlank()) {
            scope.launch {
                busy = true
                error = null
                runCatching { session.client.call { session.client.api.adminUpdateCafe(cafe.id, Claims.adminEditBody(name, address, kind)) } }
                    .onSuccess(onSaved).onFailure { error = it.message }
                busy = false
            }
        }
    }
}

/** Descripción y enlaces de contacto del lugar (web, Instagram, teléfono) si existen. */
@Composable
fun CafeInfo(cafe: Cafe) {
    val uri = LocalUriHandler.current
    val links = Claims.links(cafe)
    val description = cafe.description?.trim()?.takeIf { it.isNotEmpty() }
    if (description == null && links.isEmpty()) return
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        description?.let { Text(it, fontSize = 15.sp, color = Brand.InkSoft, lineHeight = 22.sp) }
        links.forEach { link ->
            val openLabel = stringResource(R.string.owner_open_link, link.label)
            Row(
                Modifier
                    .clip(RoundedCornerShape(10.dp))
                    .clickable(onClickLabel = openLabel) { runCatching { uri.openUri(link.url) } }
                    .padding(vertical = 4.dp, horizontal = 2.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Icon(AppIcons.Arrow, null, tint = Brand.Accent, modifier = Modifier.size(16.dp))
                Text(link.label, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Brand.Accent)
            }
        }
    }
}
