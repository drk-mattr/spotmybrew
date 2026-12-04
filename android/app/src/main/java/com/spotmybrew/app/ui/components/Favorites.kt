package com.spotmybrew.app.ui.components

import com.spotmybrew.app.R
import androidx.compose.ui.res.stringResource
import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.FavoriteKey
import com.spotmybrew.app.data.FavoriteRules
import com.spotmybrew.app.ui.Brand
import kotlinx.coroutines.launch

/**
 * Marcador (no corazón: los corazones son likes) para guardar un lugar o una bebida en favoritos.
 * Cambio optimista con vibración; si el API falla, regresa y avisa.
 */
@Composable
fun BookmarkButton(
    session: Session,
    key: FavoriteKey,
    fromApi: Boolean?,
    size: Dp = 40.dp,
    iconSize: Dp = 22.dp,
    background: Color = Color.Transparent,
    idle: Color = Brand.Muted,
    what: String? = null,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    val saved = session.isFavorite(key, fromApi)
    val saveLabel = stringResource(R.string.fav_save)
    val stateLabel = stringResource(FavoriteRules.label(saved))
    Box(
        Modifier
            .size(size)
            .clip(CircleShape)
            .background(background)
            .clickable {
                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                scope.launch {
                    runCatching { session.toggleFavorite(key, fromApi) }
                        .onFailure { Toast.makeText(context, it.message, Toast.LENGTH_SHORT).show() }
                }
            }
            .semantics {
                role = Role.Switch
                contentDescription = listOfNotNull(saveLabel, what).joinToString(": ")
                stateDescription = stateLabel
            },
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            if (saved) AppIcons.BookmarkFilled else AppIcons.Bookmark, null,
            tint = if (saved) Brand.Star else idle,
            modifier = Modifier.size(iconSize),
        )
    }
}
