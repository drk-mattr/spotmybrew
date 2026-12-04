package com.spotmybrew.app.ui.components

import com.spotmybrew.app.R
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import android.widget.Toast
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.ui.Brand
import kotlinx.coroutines.launch

/**
 * Corazón + contador de un check-in. Tocar el corazón da o quita el like al instante (con vibración);
 * tocar el número abre "Les gustó".
 */
@Composable
fun LikeButton(session: Session, checkin: Checkin, onLikes: (Int) -> Unit, idle: Color = Brand.Muted, reserveCount: Boolean = false) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    val state = session.likeState(checkin)
    val likeLabel = stringResource(R.string.likes_like)
    val stateLabel = stringResource(if (state.liked) R.string.likes_liked else R.string.likes_not_liked)
    val countLabel = stringResource(R.string.likes_count_label, pluralStringResource(R.plurals.likes_count, state.count, state.count))
    val pop by animateFloatAsState(if (state.liked) 1f else 0.88f, spring(dampingRatio = 0.4f), label = "like")
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(
            Modifier
                .size(40.dp)
                .clip(CircleShape)
                .clickable {
                    haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                    scope.launch {
                        runCatching { session.toggleLike(checkin) }
                            .onFailure { Toast.makeText(context, it.message, Toast.LENGTH_SHORT).show() }
                    }
                }
                .semantics {
                    role = Role.Switch
                    contentDescription = likeLabel
                    stateDescription = stateLabel
                },
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                if (state.liked) AppIcons.HeartFilled else AppIcons.Heart, null,
                tint = if (state.liked) Brand.Accent else idle,
                modifier = Modifier.size(22.dp).scale(if (state.liked) pop else 1f),
            )
        }
        if (state.count == 0 && reserveCount) Spacer(Modifier.width(28.dp))
        if (state.count > 0) {
            Text(
                "${state.count}",
                fontSize = 14.sp, fontWeight = FontWeight.Bold, color = if (state.liked) Brand.Accent else idle,
                modifier = Modifier
                    .heightIn(min = 40.dp)
                    .then(if (reserveCount) Modifier.widthIn(min = 28.dp) else Modifier)
                    .clip(RoundedCornerShape(8.dp))
                    .clickable(onClickLabel = stringResource(R.string.likes_see_who)) { onLikes(checkin.id) }
                    .semantics { contentDescription = countLabel }
                    .padding(start = 2.dp, end = 8.dp, top = 10.dp),
            )
        }
    }
}
