package com.spotmybrew.app.ui.components

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import com.spotmybrew.app.R
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.REPORT_DETAILS_MAX
import com.spotmybrew.app.data.ReportReason
import com.spotmybrew.app.data.ReportTarget
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Inter
import com.spotmybrew.app.ui.PrimaryButton
import kotlinx.coroutines.launch

/** Botón "⋯" redondo (menú de opciones). */
@Composable
fun OverflowButton(label: String, size: Dp = 36.dp, background: Color = Color.Transparent, onClick: () -> Unit) {
    Box(
        Modifier
            .size(size)
            .clip(CircleShape)
            .background(background)
            .clickable(onClick = onClick)
            .semantics { contentDescription = label; role = Role.Button },
        contentAlignment = Alignment.Center,
    ) {
        Icon(Icons.Filled.MoreVert, null, tint = Brand.Muted, modifier = Modifier.size(20.dp))
    }
}

/** Una opción del menú con el estilo de la app. */
data class MenuAction(val label: String, val danger: Boolean = false, val onClick: () -> Unit)

/** "⋯" con su DropdownMenu. */
@Composable
fun OverflowMenu(label: String, actions: List<MenuAction>, size: Dp = 36.dp, background: Color = Color.Transparent) {
    var open by remember { mutableStateOf(false) }
    Box {
        OverflowButton(label, size, background) { open = true }
        DropdownMenu(
            expanded = open,
            onDismissRequest = { open = false },
            containerColor = Brand.Card,
            shape = RoundedCornerShape(16.dp),
            modifier = Modifier.border(1.dp, Brand.Line, RoundedCornerShape(16.dp)),
        ) {
            actions.forEach { action ->
                DropdownMenuItem(
                    text = {
                        Text(
                            action.label, fontSize = 15.sp, fontWeight = FontWeight.SemiBold,
                            color = if (action.danger) Brand.Error else Brand.Ink,
                        )
                    },
                    onClick = { open = false; action.onClick() },
                )
            }
        }
    }
}

/**
 * Menú "⋯" de un check-in: "Editar" en los tuyos, "Reportar" en los demás. Si eres admin agrega "Borrar (admin)",
 * con confirmación; `onDeleted` quita el check-in de la lista de quien llama.
 */
@Composable
fun CheckinMenu(session: Session, checkin: Checkin, onDeleted: (() -> Unit)? = null) {
    if (!session.signedIn || checkin.user.username == null) return
    val mine = checkin.user.username == session.username
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var reporting by remember { mutableStateOf(false) }
    var deleting by remember { mutableStateOf(false) }
    val actions = buildList {
        if (mine) add(MenuAction(context.getString(R.string.common_edit)) { session.editingCheckin = checkin })
        if (!mine) add(MenuAction(context.getString(R.string.mod_report)) { reporting = true })
        if (session.admin) add(MenuAction(context.getString(R.string.mod_admin_delete), danger = true) { deleting = true })
    }
    OverflowMenu(stringResource(R.string.mod_checkin_options), actions)
    if (reporting) {
        ReportSheet(session, ReportTarget.CheckinTarget(checkin.id), stringResource(R.string.mod_report_checkin)) { reporting = false }
    }
    if (deleting) {
        ConfirmDialog(
            title = stringResource(R.string.mod_delete_checkin_title),
            text = stringResource(R.string.mod_delete_checkin_text, "@${checkin.user.username}", checkin.cafe.name),
            confirm = stringResource(R.string.admin_delete),
            onConfirm = {
                deleting = false
                scope.launch {
                    runCatching { session.client.expectOk { adminDeleteCheckin(checkin.id) } }
                        .onSuccess {
                            Toast.makeText(context, context.getString(R.string.mod_checkin_deleted), Toast.LENGTH_SHORT).show()
                            onDeleted?.invoke()
                        }
                        .onFailure { Toast.makeText(context, it.message ?: context.getString(R.string.mod_delete_failed), Toast.LENGTH_LONG).show() }
                }
            },
            onDismiss = { deleting = false },
        )
    }
}

/** Hoja para reportar: motivo (Spam, Ofensivo, Inapropiado, Otro) + detalles opcionales. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ReportSheet(session: Session, target: ReportTarget, title: String, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var reason by remember { mutableStateOf<ReportReason?>(null) }
    var details by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    val detailsLabel = stringResource(R.string.mod_report_details)

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Brand.Card,
        contentColor = Brand.Ink,
    ) {
        Column(
            Modifier.padding(horizontal = 20.dp).padding(bottom = 24.dp).navigationBarsPadding().imePadding(),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Text(title, style = Brand.display(28, tracking = -0.03, lineHeight = 1.0))
            Text(stringResource(R.string.mod_report_prompt), fontSize = 14.sp, color = Brand.Muted)
            Column(Modifier.selectableGroup(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                ReportReason.entries.forEach { r ->
                    ReasonRow(r.label, selected = reason == r) { reason = r }
                }
            }
            BasicTextField(
                value = details,
                onValueChange = { details = it.take(REPORT_DETAILS_MAX) },
                textStyle = TextStyle(fontFamily = Inter, fontSize = 15.sp, color = Brand.Ink),
                cursorBrush = SolidColor(Brand.Accent),
                minLines = 2,
                modifier = Modifier.fillMaxWidth().semantics { contentDescription = detailsLabel },
                decorationBox = { inner ->
                    Box(
                        Modifier
                            .fillMaxWidth()
                            .background(Brand.Bg, RoundedCornerShape(16.dp))
                            .border(1.dp, Brand.Line, RoundedCornerShape(16.dp))
                            .padding(14.dp),
                    ) {
                        if (details.isEmpty()) Text(detailsLabel, fontSize = 15.sp, color = Brand.Faint)
                        inner()
                    }
                },
            )
            error?.let { Text(it, color = Brand.Error, fontSize = 14.sp) }
            PrimaryButton(stringResource(if (busy) R.string.mod_report_sending else R.string.mod_report_send), enabled = !busy && reason != null) {
                val r = reason ?: return@PrimaryButton
                scope.launch {
                    busy = true
                    error = null
                    runCatching { session.client.report(target, r, details) }
                        .onSuccess {
                            Toast.makeText(context, context.getString(R.string.mod_report_thanks), Toast.LENGTH_LONG).show()
                            onDismiss()
                        }
                        .onFailure { error = it.message }
                    busy = false
                }
            }
        }
    }
}

@Composable
private fun ReasonRow(label: String, selected: Boolean, onClick: () -> Unit) {
    val shape = RoundedCornerShape(16.dp)
    Row(
        Modifier
            .fillMaxWidth()
            .height(52.dp)
            .clip(shape)
            .background(if (selected) Brand.Tint else Brand.Bg)
            .border(1.dp, if (selected) Brand.Accent else Brand.Line, shape)
            .selectable(selected = selected, role = Role.RadioButton, onClick = onClick)
            .padding(horizontal = 16.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(
            Modifier.size(20.dp).clip(CircleShape).border(2.dp, if (selected) Brand.Accent else Brand.Faint, CircleShape),
            contentAlignment = Alignment.Center,
        ) {
            if (selected) Box(Modifier.size(10.dp).clip(CircleShape).background(Brand.Accent))
        }
        Text(label, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
    }
}

/** Diálogo de confirmación con los colores de la app. */
@Composable
fun ConfirmDialog(
    title: String,
    text: String,
    confirm: String,
    danger: Boolean = true,
    confirmEnabled: Boolean = true,
    dismiss: String = stringResource(R.string.common_cancel),
    onConfirm: () -> Unit,
    onDismiss: () -> Unit,
    content: (@Composable () -> Unit)? = null,
) {
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = Brand.Card,
        titleContentColor = Brand.Ink,
        textContentColor = Brand.InkSoft,
        shape = RoundedCornerShape(28.dp),
        title = { Text(title, style = Brand.display(24, tracking = -0.02, lineHeight = 1.05)) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                Text(text, fontSize = 15.sp)
                content?.invoke()
            }
        },
        confirmButton = {
            TextButton(onClick = onConfirm, enabled = confirmEnabled) {
                Text(
                    confirm, fontSize = 15.sp, fontWeight = FontWeight.Bold,
                    color = (if (danger) Brand.Error else Brand.Accent).copy(alpha = if (confirmEnabled) 1f else 0.4f),
                )
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text(dismiss, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Brand.Ink) }
        },
    )
}
