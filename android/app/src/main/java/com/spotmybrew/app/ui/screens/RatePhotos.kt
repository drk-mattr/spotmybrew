package com.spotmybrew.app.ui.screens

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.CheckinPhoto
import com.spotmybrew.app.data.PhotoEdit
import com.spotmybrew.app.data.Photos
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.FilterSession
import com.spotmybrew.app.ui.components.PhotoFilterEditor
import com.spotmybrew.app.ui.components.dashedBorder
import com.spotmybrew.app.ui.components.rememberCameraGate
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Una foto de la calificación: nueva ([jpeg], con el original para volver a abrir los filtros) o de las que ya tenía
 * ([remote], que no se vuelve a subir). [signedId]: ya subida; si falla publicar no se repite.
 */
class PhotoSlot(remote: CheckinPhoto? = null) {
    var remote by mutableStateOf(remote)
        private set
    var jpeg by mutableStateOf<ByteArray?>(null)
        private set
    var original by mutableStateOf<FilterSession?>(null)
        private set
    var signedId: String? = null

    val model: Any? get() = jpeg ?: remote?.url
    /** Lo que se manda al API si ya no falta subirla. */
    val readyId: String? get() = remote?.id ?: signedId

    fun set(jpeg: ByteArray, original: FilterSession) {
        this.jpeg = jpeg
        this.original = original
        remote = null
        signedId = null
    }
}

/** Contrato v12: las fotos de una calificación, hasta [MAX]; la primera es la portada. */
class PhotoSet(initial: List<CheckinPhoto> = emptyList()) {
    val items = mutableStateListOf<PhotoSlot>().apply { addAll(initial.map { PhotoSlot(it) }) }
    private var chosen by mutableStateOf<PhotoSlot?>(null)
    var preparing by mutableStateOf(false)
    var error by mutableStateOf<String?>(null)
    var uploadFailed by mutableStateOf(false)
        private set
    /** Avance de todas juntas, de 0 a 1; null si no se está subiendo. */
    var progress by mutableStateOf<Float?>(null)
        private set

    /** Lo que está abierto en el editor de filtros; [editingSlot] null = foto nueva. */
    var editing by mutableStateOf<FilterSession?>(null)
        private set
    private var editingSlot: PhotoSlot? = null

    val room: Int get() = (MAX - items.size).coerceAtLeast(0)
    val selected: PhotoSlot? get() = chosen?.takeIf { it in items } ?: items.firstOrNull()
    /** Los ids de las que ya tenía, o null si hay alguna nueva. */
    val remoteIds: List<String>? get() = items.map { it.remote?.id ?: return null }

    fun select(slot: PhotoSlot) { chosen = slot }

    fun edit(slot: PhotoSlot?, session: FilterSession) {
        editingSlot = slot
        editing = session
    }

    fun cancelEdit() {
        editing = null
        editingSlot = null
    }

    fun finishEdit(jpeg: ByteArray, edit: PhotoEdit) {
        val open = editing ?: return
        val slot = editingSlot
        if (slot != null) slot.set(jpeg, open.copy(edit = edit)) else add(jpeg, open.copy(edit = edit))
        clearError()
        cancelEdit()
    }

    fun add(jpeg: ByteArray, original: FilterSession) {
        if (room == 0) return
        chosen = PhotoSlot().also { it.set(jpeg, original); items += it }
    }

    fun remove(slot: PhotoSlot) {
        val i = items.indexOf(slot)
        if (i < 0) return
        items.removeAt(i)
        chosen = items.getOrNull(i.coerceAtMost(items.lastIndex))
        clearError()
    }

    /** La pasa al principio: es la que sale en el mapa, la lista y el chat. */
    fun makeCover(slot: PhotoSlot) {
        if (items.remove(slot)) items.add(0, slot)
        chosen = slot
    }

    fun clearError() {
        error = null
        uploadFailed = false
    }

    /** Sube las que falten, una por una. Null (y [error]) si alguna falla; las que sí subieron no se repiten. */
    suspend fun upload(session: Session, fallback: String): List<String>? {
        clearError()
        val ids = mutableListOf<String>()
        items.toList().forEachIndexed { i, slot ->
            val id = slot.readyId ?: run {
                progress = i.toFloat() / items.size
                runCatching { session.client.uploadPhoto(slot.jpeg!!) { progress = (i + it) / items.size } }.getOrElse {
                    progress = null
                    error = it.message ?: fallback
                    uploadFailed = true
                    chosen = slot
                    return null
                }.also { slot.signedId = it }
            }
            ids += id
        }
        progress = null
        return ids
    }

    companion object { const val MAX = 6 }
}

/**
 * Fotos al calificar y al editar: la elegida en grande, todas en tira y "+" hasta llegar al máximo. Una foto sola pasa
 * por el editor de filtros; si eliges varias entran directo y cada una se edita con su botón "Filtros".
 */
@Composable
internal fun RatePhotos(photos: PhotoSet, busy: Boolean) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    // "Cambiar": la foto elegida toma el lugar de esta.
    var replacing by remember { mutableStateOf<PhotoSlot?>(null) }

    fun use(uris: List<Uri>) {
        if (uris.isEmpty()) return
        scope.launch {
            photos.preparing = true
            photos.clearError()
            val opened = uris.take(photos.room).mapNotNull { Photos.decode(context, it) }
            if (opened.size < minOf(uris.size, photos.room)) photos.error = context.getString(R.string.rate_photo_unreadable)
            if (uris.size == 1) opened.firstOrNull()?.let { photos.edit(null, FilterSession(it)) }
            else opened.forEach { bitmap -> photos.add(withContext(Dispatchers.Default) { Photos.jpeg(bitmap) }, FilterSession(bitmap)) }
            photos.preparing = false
        }
    }

    val room = photos.room
    // El selector múltiple del sistema pide mínimo 2: para el último lugar se usa el de una foto.
    val several = remember(room) { ActivityResultContracts.PickMultipleVisualMedia(room.coerceAtLeast(2)) }
    val multiple = rememberLauncherForActivityResult(several) { use(it) }
    val single = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { use(listOfNotNull(it)) }
    val change = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        val slot = replacing
        replacing = null
        if (uri != null && slot != null) scope.launch {
            photos.preparing = true
            photos.clearError()
            val bitmap = Photos.decode(context, uri)
            if (bitmap == null) photos.error = context.getString(R.string.rate_photo_unreadable) else photos.edit(slot, FilterSession(bitmap))
            photos.preparing = false
        }
    }
    var cameraUri by remember { mutableStateOf<Uri?>(null) }
    val camera = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { ok -> if (ok) use(listOfNotNull(cameraUri)) }
    val cameraGate = rememberCameraGate()
    fun openCamera() = cameraGate({
        val uri = Photos.cameraUri(context).also { cameraUri = it }
        runCatching { camera.launch(uri) }.onFailure { photos.error = context.getString(R.string.rate_no_camera) }
    }, { photos.error = context.getString(R.string.rate_no_camera) })
    fun openGallery() {
        val request = PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)
        if (room >= 2) multiple.launch(request) else single.launch(request)
    }

    val slot = photos.selected
    if (slot == null) {
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            ExtraButton(stringResource(if (photos.preparing) R.string.rate_preparing else R.string.rate_take_photo), AppIcons.Camera, active = false, modifier = Modifier.weight(1f)) {
                if (!photos.preparing) openCamera()
            }
            ExtraButton(stringResource(R.string.rate_choose_photos), AppIcons.Image, active = false, modifier = Modifier.weight(1f)) {
                if (!photos.preparing) openGallery()
            }
        }
    } else {
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Preview(photos, slot, busy) {
                if (!photos.preparing) {
                    replacing = slot
                    change.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                }
            }
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                photos.items.forEachIndexed { i, item ->
                    val on = item === slot
                    val label = stringResource(R.string.rate_photo_number, i + 1)
                    AsyncImage(
                        model = item.model, contentDescription = null, contentScale = ContentScale.Crop,
                        modifier = Modifier
                            .size(64.dp)
                            .clip(RoundedCornerShape(14.dp))
                            .background(Brand.Tint)
                            .border(if (on) 3.dp else 1.dp, if (on) Brand.Accent else Brand.Line, RoundedCornerShape(14.dp))
                            .clickable { photos.select(item) }
                            .semantics { contentDescription = label; role = Role.Button; selected = on },
                    )
                }
                if (room > 0 && !busy) {
                    AddTile(AppIcons.Camera, stringResource(R.string.rate_take_photo)) { if (!photos.preparing) openCamera() }
                    AddTile(AppIcons.PlusThin, stringResource(R.string.rate_more_photos)) { if (!photos.preparing) openGallery() }
                }
            }
            if (photos.preparing) Text(stringResource(R.string.rate_preparing), fontSize = 13.sp, color = Brand.Muted)
        }
    }

    photos.editing?.let { open ->
        PhotoFilterEditor(open, onCancel = photos::cancelEdit) { jpeg, edit -> photos.finishEdit(jpeg, edit) }
    }
}

@Composable
private fun AddTile(icon: ImageVector, label: String, onClick: () -> Unit) {
    Box(
        Modifier
            .size(64.dp)
            .clip(RoundedCornerShape(14.dp))
            .background(Brand.Card)
            .dashedBorder(Brand.Dashed, 14.dp)
            .clickable(onClick = onClick)
            .semantics { contentDescription = label; role = Role.Button },
        contentAlignment = Alignment.Center,
    ) { Icon(icon, null, tint = Brand.Accent, modifier = Modifier.size(22.dp)) }
}

/** La foto elegida en grande, con "Cambiar", "Quitar", "Hacer portada", el filtro y la barra mientras sube. */
@Composable
private fun Preview(photos: PhotoSet, slot: PhotoSlot, busy: Boolean, onChange: () -> Unit) {
    val progress = photos.progress
    Box(Modifier.fillMaxWidth().height(210.dp).clip(RoundedCornerShape(24.dp)).background(Brand.Tint)) {
        AsyncImage(model = slot.model, contentDescription = stringResource(R.string.rate_your_photo), contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
        if (!busy) {
            Row(Modifier.align(Alignment.TopEnd).padding(12.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OverlayPill(stringResource(R.string.rate_change), onChange)
                OverlayPill(stringResource(R.string.rate_remove)) { photos.remove(slot) }
            }
            if (progress == null && photos.items.firstOrNull() !== slot) {
                Box(Modifier.align(Alignment.BottomEnd).padding(12.dp)) { OverlayPill(stringResource(R.string.rate_make_cover)) { photos.makeCover(slot) } }
            }
            // Volver a abrir el editor con el filtro que ya tenía (las que ya estaban publicadas no traen original).
            slot.original?.let { open ->
                val label = when {
                    open.edit.isIdentity -> stringResource(R.string.filter_tab_filters)
                    open.edit.filter.isOriginal -> stringResource(R.string.filter_tab_adjust)
                    else -> open.edit.filter.name
                }
                Box(Modifier.align(Alignment.BottomStart).padding(12.dp)) { OverlayPill(label) { photos.edit(slot, open) } }
            }
        }
        if (progress != null) {
            Box(
                Modifier
                    .align(Alignment.BottomCenter)
                    .padding(14.dp)
                    .fillMaxWidth()
                    .height(8.dp)
                    .clip(RoundedCornerShape(4.dp))
                    .background(Brand.Bg.copy(alpha = 0.7f))
                    .semantics { progressBarRangeInfo = ProgressBarRangeInfo(progress, 0f..1f) },
            ) {
                Box(Modifier.fillMaxWidth(progress.coerceIn(0.04f, 1f)).height(8.dp).background(Brand.Accent))
            }
        }
    }
}

@Composable
private fun OverlayPill(text: String, onClick: () -> Unit) {
    Text(
        text, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Brand.Ink,
        modifier = Modifier
            .clip(RoundedCornerShape(18.dp))
            .background(Brand.Bg.copy(alpha = 0.8f))
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 8.dp),
    )
}
