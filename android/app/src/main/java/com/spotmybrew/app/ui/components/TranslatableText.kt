package com.spotmybrew.app.ui.components

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.R
import com.spotmybrew.app.data.AppLocale
import com.spotmybrew.app.data.Mention
import com.spotmybrew.app.data.Translation
import com.spotmybrew.app.ui.Brand
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

/** Tu @usuario (lo pone Root): en lo que escribiste tú no sale "Traducir". */
val LocalMyUsername = compositionLocalOf<String?> { null }

/** [MentionText] y, si está en otro idioma que el de la app, "Traducir" abajo (menos en lo tuyo: `author`). */
@Composable
fun TranslatableText(
    text: String,
    mentions: List<Mention>?,
    style: TextStyle,
    modifier: Modifier = Modifier,
    author: String? = null,
    maxLines: Int = Int.MAX_VALUE,
) {
    val app = AppLocale.code
    val enabled = author == null || author != LocalMyUsername.current
    val scope = rememberCoroutineScope()
    var language by remember(text) { mutableStateOf<String?>(null) }
    var translated by remember(text, app) { mutableStateOf<String?>(null) }
    var showing by remember(text, app) { mutableStateOf(false) }
    var working by remember(text, app) { mutableStateOf(false) }
    var failed by remember(text, app) { mutableStateOf(false) }
    if (enabled) LaunchedEffect(text) { language = Translation.language(text) }

    Column(modifier) {
        MentionText(if (showing) translated ?: text else text, mentions, style, maxLines = if (showing) Int.MAX_VALUE else maxLines)
        val from = language
        if (enabled && from != null && Translation.offers(from, app)) {
            Text(
                stringResource(
                    when {
                        working -> R.string.translate_working
                        showing -> R.string.translate_original
                        failed -> R.string.translate_failed
                        else -> R.string.translate_action
                    },
                ),
                fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted,
                modifier = Modifier
                    .clip(RoundedCornerShape(8.dp))
                    .clickable(enabled = !working) {
                        when {
                            showing -> showing = false
                            translated != null -> showing = true
                            else -> {
                                working = true
                                failed = false
                                scope.launch {
                                    try {
                                        translated = Translation.translate(text, from, app)
                                        showing = true
                                    } catch (e: CancellationException) {
                                        throw e
                                    } catch (e: Exception) {
                                        failed = true
                                    }
                                    working = false
                                }
                            }
                        }
                    }
                    .padding(vertical = 7.dp, horizontal = 2.dp),
            )
        }
    }
}

/** "· editado", junto a la hora. */
@Composable
fun EditedLabel(editedAt: String?, size: Int) {
    if (editedAt != null) Text(stringResource(R.string.edited_label), fontSize = size.sp, color = Brand.Muted, maxLines = 1, softWrap = false)
}
