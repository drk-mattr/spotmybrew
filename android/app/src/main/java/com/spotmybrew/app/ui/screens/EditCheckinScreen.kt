package com.spotmybrew.app.ui.screens

import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.systemBars
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Inter
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.MentionSuggestionsBar
import com.spotmybrew.app.ui.components.RoundIconButton
import com.spotmybrew.app.ui.components.SectionLabel
import com.spotmybrew.app.ui.components.StarPicker
import kotlinx.coroutines.launch
import kotlin.math.roundToInt

/** Contrato v12: editar una calificación tuya: estrellas, fotos, bebida y nota. El lugar no cambia. */
@Composable
fun EditCheckinScreen(session: Session, checkin: Checkin, onClose: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var value by remember { mutableDoubleStateOf(checkin.rating) }
    var note by remember { mutableStateOf(checkin.note.orEmpty()) }
    val drinks = rememberDrinkState(session, checkin.cafe.kind, checkin.cafe.id, initial = checkin.drink)
    val photos = remember { PhotoSet(checkin.photos) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    val photosChanged = photos.remoteIds != checkin.photos.map { it.id }
    val changed = value != checkin.rating || drinks.value.orEmpty() != checkin.drink.orEmpty() || note.trim() != checkin.note.orEmpty() || photosChanged

    fun save() {
        if (busy) return
        scope.launch {
            busy = true
            error = null
            val ids = if (photosChanged) photos.upload(session, context.getString(R.string.rate_photo_upload_failed)) else null
            if (photosChanged && ids == null) {
                busy = false
                return@launch
            }
            runCatching { session.client.updateCheckin(checkin.id, value, drinks.value.orEmpty(), note, ids) }
                .onSuccess {
                    session.publishes++
                    Toast.makeText(context, context.getString(R.string.edit_checkin_saved), Toast.LENGTH_SHORT).show()
                    onClose()
                }
                .onFailure { error = it.message }
            busy = false
        }
    }

    BackHandler { if (!busy) onClose() }
    Column(
        Modifier
            .fillMaxSize()
            .background(Brand.Bg)
            .pointerInput(Unit) { detectTapGestures { } } // no deja pasar toques a la pantalla de abajo
            .windowInsetsPadding(WindowInsets.systemBars)
            .imePadding(),
    ) {
        Column(
            Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(horizontal = 20.dp, vertical = 12.dp),
            verticalArrangement = Arrangement.spacedBy(22.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    ScreenTitle(stringResource(R.string.edit_checkin_title), size = 30)
                    Text(checkin.cafe.name, fontSize = 15.sp, color = Brand.Muted)
                }
                RoundIconButton(AppIcons.Close, stringResource(R.string.common_close)) { if (!busy) onClose() }
            }
            Column(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp)).background(Brand.Card).padding(horizontal = 16.dp, vertical = 20.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(Format.rating(value), style = Brand.display(56, tracking = -0.04, lineHeight = 0.9, color = Brand.Star))
                StarPicker(value) { value = it }
            }
            RatePhotos(photos, busy)
            DrinkSection(drinks, checkin.cafe.kind)
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                val label = stringResource(R.string.rate_note)
                SectionLabel(label)
                BasicTextField(
                    value = note,
                    onValueChange = { note = it.take(500) },
                    textStyle = TextStyle(fontFamily = Inter, fontSize = 15.sp, color = Brand.Ink),
                    cursorBrush = SolidColor(Brand.Accent),
                    minLines = 3,
                    modifier = Modifier.fillMaxWidth().semantics { contentDescription = label },
                    decorationBox = { inner ->
                        Box(
                            Modifier
                                .fillMaxWidth()
                                .background(Brand.Card, RoundedCornerShape(20.dp))
                                .border(1.dp, Brand.Line, RoundedCornerShape(20.dp))
                                .padding(16.dp),
                        ) {
                            if (note.isEmpty()) Text(stringResource(R.string.rate_note_hint), fontSize = 15.sp, color = Brand.Muted)
                            inner()
                        }
                    },
                )
                MentionSuggestionsBar(session, note, onPick = { note = it.take(500) })
            }
        }
        Column(Modifier.padding(horizontal = 20.dp, vertical = 12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            ErrorText(photos.error ?: error)
            val uploading = photos.progress
            PrimaryButton(
                if (uploading != null) stringResource(R.string.rate_uploading, (uploading * 100).roundToInt()) else stringResource(R.string.common_save),
                enabled = changed && value > 0 && !busy && !photos.preparing,
            ) { save() }
        }
    }
}
