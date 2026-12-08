package com.spotmybrew.app.ui.components

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.FollowButtonState
import com.spotmybrew.app.data.FollowTap
import com.spotmybrew.app.data.User
import com.spotmybrew.app.data.tap
import com.spotmybrew.app.ui.Brand
import kotlinx.coroutines.launch

/**
 * Contrato v10: "Seguir" (naranja) / "Solicitado" (contorno; tocarlo cancela la solicitud) / "Siguiendo" (contorno;
 * dejar de seguir pide confirmación). El estado vive en [Session.follows] para que todas las pantallas coincidan.
 * `followBack` cambia "Seguir" por "Seguir también" (avisos, o si esa persona ya te sigue).
 */
@Composable
fun FollowButton(
    session: Session,
    user: User,
    modifier: Modifier = Modifier,
    followBack: Boolean = false,
    compact: Boolean = false,
    fill: Boolean = false,
    onChanged: (com.spotmybrew.app.data.FollowStatus) -> Unit = {},
) {
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    var confirming by remember { mutableStateOf(false) }
    val state = FollowButtonState.of(session.followStatus(user), followBack || user.followsYou == true)

    fun set(on: Boolean) {
        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
        scope.launch {
            runCatching { session.toggleFollow(user, on) }
                .onSuccess(onChanged)
                .onFailure { Toast.makeText(context, it.message ?: context.getString(R.string.privacy_save_failed), Toast.LENGTH_LONG).show() }
        }
    }

    val height: Dp = if (compact) 34.dp else 40.dp
    val shape = RoundedCornerShape(height / 2)
    val hint = if (state == FollowButtonState.Requested) stringResource(R.string.privacy_cancel_request_hint) else null
    Box(
        modifier
            .then(if (fill) Modifier.fillMaxWidth() else Modifier)
            .height(height)
            .clip(shape)
            .background(if (state.filled) Brand.Accent else Brand.Bg.copy(alpha = 0f))
            .border(1.5.dp, if (state.filled) Brand.Accent else Brand.Line, shape)
            .clickable {
                when (state.tap()) {
                    FollowTap.Follow -> set(true)
                    FollowTap.CancelRequest -> set(false)
                    FollowTap.ConfirmUnfollow -> confirming = true
                }
            }
            .semantics { role = Role.Button; if (hint != null) stateDescription = hint }
            .padding(horizontal = if (compact) 12.dp else 16.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            stringResource(state.label),
            fontSize = if (compact) 13.sp else 14.sp, fontWeight = FontWeight.Bold, maxLines = 1,
            color = if (state.filled) Brand.OnAccent else Brand.Ink,
        )
    }
    if (confirming) {
        ConfirmDialog(
            title = stringResource(R.string.people_unfollow_title, user.handle),
            text = stringResource(if (user.privateAccount) R.string.privacy_unfollow_private_text else R.string.people_unfollow_text),
            confirm = stringResource(R.string.people_unfollow),
            onConfirm = { confirming = false; set(false) },
            onDismiss = { confirming = false },
        )
    }
}

/** Contrato v10: candado junto al nombre de una cuenta privada. */
@Composable
fun PrivateBadge(size: Dp = 12.dp) {
    val label = stringResource(R.string.privacy_badge)
    Icon(Icons.Filled.Lock, label, tint = Brand.Muted, modifier = Modifier.size(size).semantics { contentDescription = label })
}
