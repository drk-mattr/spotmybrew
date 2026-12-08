package com.spotmybrew.app.ui.components

import android.graphics.Bitmap
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.ColorMatrix
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.spotmybrew.app.R
import com.spotmybrew.app.data.PhotoAdjustments
import com.spotmybrew.app.data.PhotoEdit
import com.spotmybrew.app.data.PhotoFilter
import com.spotmybrew.app.data.PhotoFilters
import com.spotmybrew.app.data.Photos
import com.spotmybrew.app.ui.Brand
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Una foto abierta en el editor: el original (derecho, ≤ 2000 px) y lo que ya se había elegido. */
data class FilterSession(val image: Bitmap, val edit: PhotoEdit = PhotoEdit())

/** El filtro como `ColorFilter` de Compose: la vista previa se pinta en la GPU, sin volver a procesar la foto. */
fun PhotoEdit.colorFilter(): ColorFilter? = if (isIdentity) null else ColorFilter.colorMatrix(ColorMatrix(PhotoFilters.matrix(this)))

/**
 * Editor de filtros (calificar y chat): vista previa en vivo, tira de filtros con miniaturas y "Ajustes"
 * (brillo, contraste, calidez, saturación). Mantener presionada la foto enseña el original.
 * Al confirmar entrega el JPEG final (filtro aplicado) y la edición para poder volver a abrirla.
 */
@Composable
fun PhotoFilterEditor(session: FilterSession, onCancel: () -> Unit, onDone: (jpeg: ByteArray, edit: PhotoEdit) -> Unit) {
    var edit by remember(session) { mutableStateOf(session.edit) }
    // Si ya traía ajustes (volver a editar), abre en Ajustes.
    var adjusting by remember(session) { mutableStateOf(!session.edit.adjustments.isZero) }
    var showOriginal by remember { mutableStateOf(false) }
    var exporting by remember { mutableStateOf(false) }
    var preview by remember(session) { mutableStateOf<ImageBitmap?>(null) }
    var thumb by remember(session) { mutableStateOf<ImageBitmap?>(null) }
    val scope = rememberCoroutineScope()

    // Se reduce una vez (pantalla y miniatura); cada filtro es solo otra matriz encima.
    LaunchedEffect(session) {
        withContext(Dispatchers.Default) {
            val shown = Photos.scaled(session.image, PREVIEW_SIDE).asImageBitmap()
            val small = Photos.squareThumb(session.image, THUMB_SIDE).asImageBitmap()
            preview = shown
            thumb = small
        }
    }

    fun confirm() {
        exporting = true
        scope.launch {
            val chosen = edit
            val jpeg = withContext(Dispatchers.Default) { Photos.jpeg(Photos.render(session.image, chosen)) }
            exporting = false
            onDone(jpeg, chosen)
        }
    }

    Dialog(
        onDismissRequest = { if (!exporting) onCancel() },
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
    ) {
        Column(Modifier.fillMaxSize().background(Brand.Bg).windowInsetsPadding(WindowInsets.safeDrawing)) {
            // Cancelar · Edita tu foto · Listo
            Row(Modifier.fillMaxWidth().padding(start = 20.dp, end = 20.dp, top = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(
                    stringResource(R.string.common_cancel), fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted,
                    modifier = Modifier.clip(RoundedCornerShape(12.dp)).clickable(enabled = !exporting, onClick = onCancel).padding(vertical = 12.dp),
                )
                Box(Modifier.weight(1f), contentAlignment = Alignment.Center) {
                    Text(stringResource(R.string.filter_title), style = Brand.display(20, tracking = -0.02, lineHeight = 1.0), modifier = Modifier.semantics { heading() })
                }
                Box(
                    Modifier
                        .height(40.dp)
                        .clip(RoundedCornerShape(20.dp))
                        .background(Brand.Accent)
                        .clickable(enabled = !exporting) { confirm() }
                        .padding(horizontal = 18.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    if (exporting) CircularProgressIndicator(color = Brand.OnAccent, strokeWidth = 2.dp, modifier = Modifier.size(18.dp))
                    else Text(stringResource(R.string.login_done), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = Brand.OnAccent)
                }
            }

            // Vista previa (mantener = original).
            val a11y = stringResource(R.string.filter_photo_a11y, edit.filter.name)
            Box(
                Modifier
                    .weight(1f)
                    .fillMaxWidth()
                    .padding(start = 16.dp, end = 16.dp, top = 8.dp)
                    .clip(RoundedCornerShape(24.dp))
                    .background(Brand.Card)
                    .pointerInput(Unit) {
                        detectTapGestures(onPress = {
                            showOriginal = true
                            tryAwaitRelease()
                            showOriginal = false
                        })
                    }
                    .semantics { contentDescription = a11y },
                contentAlignment = Alignment.Center,
            ) {
                val shown = preview
                if (shown == null) {
                    CircularProgressIndicator(color = Brand.Ink, strokeWidth = 2.dp, modifier = Modifier.size(28.dp))
                } else {
                    Image(
                        shown, null, contentScale = ContentScale.Fit,
                        colorFilter = if (showOriginal) null else edit.colorFilter(),
                        modifier = Modifier.fillMaxSize().clip(RoundedCornerShape(24.dp)),
                    )
                }
                if (!edit.isIdentity) {
                    Text(
                        stringResource(if (showOriginal) R.string.filter_original else R.string.filter_hold_original),
                        fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Brand.Ink,
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .padding(12.dp)
                            .clip(RoundedCornerShape(14.dp))
                            .background(Brand.Bg.copy(alpha = 0.7f))
                            .padding(horizontal = 12.dp, vertical = 6.dp),
                    )
                }
            }

            Box(Modifier.padding(start = 20.dp, end = 20.dp, top = 16.dp)) {
                PillToggle(
                    listOf(stringResource(R.string.filter_tab_filters), stringResource(R.string.filter_tab_adjust)),
                    if (adjusting) 1 else 0,
                ) { adjusting = it == 1 }
            }
            Box(Modifier.fillMaxWidth().height(if (adjusting) 244.dp else 200.dp).padding(top = 14.dp, bottom = 8.dp)) {
                if (adjusting) {
                    Adjustments(edit.adjustments) { edit = edit.copy(adjustments = it) }
                } else {
                    FilterStrip(thumb, edit.filterId) { edit = edit.copy(filterId = it) }
                }
            }
        }
    }
}

private const val PREVIEW_SIDE = 1280
private const val THUMB_SIDE = 200

@Composable
private fun FilterStrip(thumb: ImageBitmap?, selected: String, onSelect: (String) -> Unit) {
    val state = rememberLazyListState()
    LaunchedEffect(Unit) {
        val index = PhotoFilters.all.indexOfFirst { it.id == selected }
        if (index > 2) state.scrollToItem(index - 1)
    }
    LazyRow(state = state, contentPadding = PaddingValues(horizontal = 20.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        itemsIndexed(PhotoFilters.all, key = { _, f -> f.id }) { _, filter ->
            FilterTile(filter, thumb, filter.id == selected) { onSelect(filter.id) }
        }
    }
}

@Composable
private fun FilterTile(filter: PhotoFilter, thumb: ImageBitmap?, selected: Boolean, onClick: () -> Unit) {
    val shape = RoundedCornerShape(18.dp)
    Column(
        Modifier
            .clip(RoundedCornerShape(12.dp))
            .clickable(onClick = onClick)
            .semantics { role = Role.Tab; this.selected = selected; contentDescription = filter.name },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Box(
            Modifier
                .size(76.dp)
                .clip(shape)
                .background(Brand.Tint)
                .border(if (selected) 3.dp else 1.dp, if (selected) Brand.Accent else Brand.Line, shape),
        ) {
            thumb?.let {
                Image(
                    it, null, contentScale = ContentScale.Crop,
                    colorFilter = PhotoEdit(filterId = filter.id).colorFilter(),
                    modifier = Modifier.fillMaxSize().clip(shape),
                )
            }
        }
        Text(
            filter.name, fontSize = 12.sp, maxLines = 1,
            fontWeight = if (selected) FontWeight.Bold else FontWeight.SemiBold,
            color = if (selected) Brand.Accent else Brand.Muted,
        )
    }
}

@Composable
private fun Adjustments(value: PhotoAdjustments, onChange: (PhotoAdjustments) -> Unit) {
    Column(Modifier.padding(horizontal = 20.dp), verticalArrangement = Arrangement.spacedBy(0.dp)) {
        AdjustSlider(stringResource(R.string.filter_brightness), value.brightness) { onChange(value.copy(brightness = it)) }
        AdjustSlider(stringResource(R.string.filter_contrast), value.contrast) { onChange(value.copy(contrast = it)) }
        AdjustSlider(stringResource(R.string.filter_warmth), value.warmth) { onChange(value.copy(warmth = it)) }
        AdjustSlider(stringResource(R.string.filter_saturation), value.saturation) { onChange(value.copy(saturation = it)) }
        Row(Modifier.fillMaxWidth()) {
            Spacer(Modifier.weight(1f))
            Text(
                stringResource(R.string.filter_reset), fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
                color = if (value.isZero) Brand.Faint else Brand.Accent,
                modifier = Modifier.clip(RoundedCornerShape(10.dp)).clickable(enabled = !value.isZero) { onChange(PhotoAdjustments.ZERO) }.padding(6.dp),
            )
        }
    }
}

@Composable
private fun AdjustSlider(title: String, value: Double, onChange: (Double) -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 36.dp)
            // Doble toque regresa a 0.
            .pointerInput(Unit) { detectTapGestures(onDoubleTap = { onChange(0.0) }) },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text(title, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Brand.Ink, maxLines = 1, modifier = Modifier.width(92.dp))
        Slider(
            value = value.toFloat(),
            onValueChange = { onChange(PhotoAdjustments.clamp(it.toDouble())) },
            valueRange = -1f..1f,
            colors = SliderDefaults.colors(thumbColor = Brand.Accent, activeTrackColor = Brand.Accent, inactiveTrackColor = Brand.Line),
            modifier = Modifier.weight(1f).height(36.dp),
        )
        Text(
            PhotoAdjustments.label(value), fontSize = 13.sp, fontWeight = FontWeight.Bold,
            color = if (Math.round(value * 100) == 0L) Brand.Faint else Brand.Ink,
            modifier = Modifier.width(40.dp),
        )
    }
}
