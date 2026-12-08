package com.spotmybrew.app.ui.components

import com.spotmybrew.app.R
import androidx.compose.ui.res.stringResource
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.data.Notifications
import com.spotmybrew.app.data.User
import com.spotmybrew.app.ui.Brand

/** Campana redonda de 44 dp con badge naranja (número o "9+"; sin badge en 0). */
@Composable
fun BellButton(unread: Int, onClick: () -> Unit) {
    val badge = Notifications.badge(unread)
    Box {
        RoundIconButton(AppIcons.Bell, if (badge == null) stringResource(R.string.notif_title) else stringResource(R.string.notif_bell_unread, unread), onClick = onClick)
        if (badge != null) {
            Box(
                Modifier
                    .align(Alignment.TopEnd)
                    .offset(x = 4.dp, y = (-2).dp)
                    .height(20.dp)
                    .widthIn(min = 20.dp)
                    .clip(RoundedCornerShape(10.dp))
                    .background(Brand.Accent)
                    .border(2.dp, Brand.Bg, RoundedCornerShape(10.dp))
                    .padding(horizontal = 5.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(badge, fontSize = 11.sp, fontWeight = FontWeight.ExtraBold, color = Brand.OnAccent, lineHeight = 11.sp)
            }
        }
    }
}

/** Píldora Seguir (naranja) / Siguiendo (contorno). `label` permite "Seguir también". */
@Composable
fun FollowPill(following: Boolean, label: String = stringResource(if (following) R.string.people_following else R.string.people_follow), height: Int = 36, onClick: () -> Unit) {
    val shape = RoundedCornerShape((height / 2).dp)
    Box(
        Modifier
            .height(height.dp)
            .clip(shape)
            .background(if (following) Brand.Card else Brand.Accent)
            .border(1.dp, if (following) Brand.Line else Brand.Accent, shape)
            .clickable(onClick = onClick)
            .semantics { role = Role.Button }
            .padding(horizontal = 14.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(label, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = if (following) Brand.Ink else Brand.OnAccent, maxLines = 1)
    }
}

/** Etiqueta "Te sigue". */
@Composable
fun FollowsYouTag() {
    Text(
        stringResource(R.string.people_follows_you),
        fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Brand.Muted,
        modifier = Modifier.clip(RoundedCornerShape(6.dp)).background(Brand.Line).padding(horizontal = 6.dp, vertical = 2.dp),
    )
}

/**
 * Fila de persona: avatar, nombre, @usuario con "Te sigue" y a la derecha Seguir/Siguiendo y un menú opcional.
 * `me` oculta el botón (eres tú).
 */
@Composable
fun PersonRow(
    user: User,
    me: Boolean,
    showFollowsYou: Boolean = true,
    onOpen: () -> Unit,
    onFollow: (() -> Unit)?,
    menu: (@Composable () -> Unit)? = null,
    /** Contrato v10: con sesión, el botón compartido (Seguir / Solicitado / Siguiendo) en lugar de [onFollow]. */
    session: com.spotmybrew.app.Session? = null,
    subtitle: String? = null,
) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .clickable(onClickLabel = stringResource(R.string.people_view_profile), onClick = onOpen)
            .padding(horizontal = 4.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Avatar(user.displayName ?: user.username, user.avatarUrl, size = 44.dp, own = me)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                Text(
                    user.displayName?.takeIf { it.isNotBlank() } ?: user.handle,
                    fontSize = 16.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f, fill = false),
                )
                if (user.privateAccount) PrivateBadge()
            }
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(user.handle, fontSize = 13.sp, color = Brand.Muted, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f, fill = false))
                if (showFollowsYou && user.followsYou == true && !me) FollowsYouTag()
            }
            subtitle?.let { Text(it, fontSize = 12.sp, color = Brand.InkSoft, maxLines = 1, overflow = TextOverflow.Ellipsis) }
        }
        if (!me && onFollow != null) {
            if (user.blocked == true) Text(stringResource(R.string.people_blocked), fontSize = 13.sp, color = Brand.Muted)
            else if (session != null) FollowButton(session, user, compact = true)
            else FollowPill(user.following == true, onClick = onFollow)
        }
        menu?.invoke()
    }
}
