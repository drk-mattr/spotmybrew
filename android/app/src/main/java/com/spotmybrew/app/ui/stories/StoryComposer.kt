package com.spotmybrew.app.ui.stories

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.net.Uri
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.annotation.OptIn
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.video.FileOutputOptions
import androidx.camera.video.Quality
import androidx.camera.video.QualitySelector
import androidx.camera.video.Recorder
import androidx.camera.video.Recording
import androidx.camera.video.VideoCapture
import androidx.camera.video.VideoRecordEvent
import androidx.camera.view.PreviewView
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.FlashOff
import androidx.compose.material.icons.filled.FlashOn
import androidx.compose.material.icons.outlined.Cameraswitch
import androidx.compose.material.icons.outlined.FilterVintage
import androidx.compose.material.icons.outlined.LocalCafe
import androidx.compose.material.icons.outlined.PhotoLibrary
import androidx.compose.material.icons.outlined.Place
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import androidx.media3.common.MediaItem
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.ui.AspectRatioFrameLayout
import androidx.media3.ui.PlayerView
import com.spotmybrew.app.R
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.PhotoEdit
import com.spotmybrew.app.data.Photos
import com.spotmybrew.app.data.Place
import com.spotmybrew.app.data.Story
import com.spotmybrew.app.data.StoryBodies
import com.spotmybrew.app.data.StoryCafe
import com.spotmybrew.app.data.StoryUpload
import com.spotmybrew.app.data.VideoLimits
import com.spotmybrew.app.data.VideoPrep
import com.spotmybrew.app.data.currentPosition
import com.spotmybrew.app.data.hasLocationPermission
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Format
import com.spotmybrew.app.ui.Inter
import com.spotmybrew.app.ui.PrimaryButton
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.CafeRow
import com.spotmybrew.app.ui.components.FilterSession
import com.spotmybrew.app.ui.components.PhotoFilterEditor
import com.spotmybrew.app.ui.components.RoundIconButton
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.util.UUID

/** Lo que se va a publicar: la foto (ya con filtro, más el original para volver a editar) o el video. */
private sealed interface StoryDraft {
    class Photo(val jpeg: ByteArray, val original: Bitmap, val edit: PhotoEdit) : StoryDraft {
        val preview: Bitmap by lazy { BitmapFactory.decodeByteArray(jpeg, 0, jpeg.size) }
    }
    class Video(val uri: Uri) : StoryDraft
}

/**
 * Publicar una story: cámara (tocar = foto, mantener = video ≤ 30 s; frontal/trasera y flash) o galería →
 * filtros (fotos) → texto, lugar y bebida → publicar. Dura 24 h y luego queda en el Archivo.
 */
@Composable
fun StoryComposerScreen(session: Session, onClose: () -> Unit) {
    val context = LocalContext.current
    var draft by remember { mutableStateOf<StoryDraft?>(null) }
    var editing by remember { mutableStateOf<FilterSession?>(null) }

    // Solo en el modo de ejemplo: abre directo el paso de texto con una foto de ejemplo.
    LaunchedEffect(Unit) {
        val mock = session.debugStoryPhoto
        if (session.debugStoryFlag == "storyEditor" && mock != null) {
            draft = StoryDraft.Photo(withContext(Dispatchers.Default) { Photos.jpeg(mock) }, mock, PhotoEdit())
        }
    }

    BackHandler { if (draft != null) draft = null else onClose() }

    Box(Modifier.fillMaxSize().background(Color.Black)) {
        when (val d = draft) {
            null -> StoryCamera(
                session,
                onClose = onClose,
                onPhoto = { editing = FilterSession(it) },
                onVideo = { draft = StoryDraft.Video(it) },
                onUnreadable = { context.say(context.getString(R.string.story_photo_unreadable)) },
            )
            else -> StoryCompose(
                session, d,
                onBack = { draft = null },
                onFilters = { if (d is StoryDraft.Photo) editing = FilterSession(d.original, d.edit) },
                onPublished = onClose,
            )
        }
    }
    editing?.let { open ->
        PhotoFilterEditor(open, onCancel = { editing = null }) { jpeg, edit ->
            editing = null
            draft = StoryDraft.Photo(jpeg, open.image, edit)
        }
    }
}

// MARK: - Cámara

@OptIn(UnstableApi::class)
@Composable
private fun StoryCamera(session: Session, onClose: () -> Unit, onPhoto: (Bitmap) -> Unit, onVideo: (Uri) -> Unit, onUnreadable: () -> Unit) {
    val context = LocalContext.current
    val lifecycle = LocalLifecycleOwner.current
    val scope = rememberCoroutineScope()
    val mock = session.debugCameraImage
    // null = todavía no se sabe; false = sin permiso o sin cámara.
    var available by remember { mutableStateOf<Boolean?>(if (mock != null) true else null) }
    var front by remember { mutableStateOf(false) }
    var flash by remember { mutableStateOf(false) }
    var recording by remember { mutableStateOf<Recording?>(null) }
    var recordStart by remember { mutableLongStateOf(0L) }
    var now by remember { mutableLongStateOf(0L) }
    var loading by remember { mutableStateOf(false) }
    val previewView = remember { PreviewView(context).apply { scaleType = PreviewView.ScaleType.FILL_CENTER } }
    val imageCapture = remember { ImageCapture.Builder().setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY).build() }
    val videoCapture = remember { VideoCapture.withOutput(Recorder.Builder().setQualitySelector(QualitySelector.from(Quality.HD)).build()) }
    var camera by remember { mutableStateOf<androidx.camera.core.Camera?>(null) }

    val permissions = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { result ->
        available = result[Manifest.permission.CAMERA] == true || granted(context, Manifest.permission.CAMERA)
    }
    LaunchedEffect(Unit) {
        if (mock != null) return@LaunchedEffect
        if (!context.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY)) { available = false; return@LaunchedEffect }
        if (granted(context, Manifest.permission.CAMERA)) available = true
        // El micrófono es opcional: sin él el video sale sin sonido.
        val missing = listOf(Manifest.permission.CAMERA, Manifest.permission.RECORD_AUDIO).filterNot { granted(context, it) }
        if (missing.isNotEmpty()) permissions.launch(missing.toTypedArray())
    }

    // Conecta la cámara (y la vuelve a conectar al voltearla).
    DisposableEffect(available, front) {
        var provider: ProcessCameraProvider? = null
        if (available == true && mock == null) {
            val future = ProcessCameraProvider.getInstance(context)
            future.addListener({
                provider = runCatching { future.get() }.getOrNull() ?: return@addListener
                val preview = Preview.Builder().build().also { it.surfaceProvider = previewView.surfaceProvider }
                val selector = if (front) CameraSelector.DEFAULT_FRONT_CAMERA else CameraSelector.DEFAULT_BACK_CAMERA
                runCatching {
                    provider?.unbindAll()
                    camera = provider?.bindToLifecycle(lifecycle, selector, preview, imageCapture, videoCapture)
                }.onFailure { available = false }
            }, ContextCompat.getMainExecutor(context))
        }
        onDispose { recording?.stop(); provider?.unbindAll() }
    }
    LaunchedEffect(flash, front, camera) {
        imageCapture.flashMode = if (flash) ImageCapture.FLASH_MODE_ON else ImageCapture.FLASH_MODE_OFF
    }
    LaunchedEffect(recording) {
        while (recording != null) { now = System.currentTimeMillis(); delay(100) }
    }

    fun takePhoto() {
        if (mock != null) { onPhoto(mock); return }
        if (available != true) return
        loading = true
        imageCapture.takePicture(ContextCompat.getMainExecutor(context), object : ImageCapture.OnImageCapturedCallback() {
            override fun onCaptureSuccess(image: ImageProxy) {
                scope.launch {
                    val bitmap = withContext(Dispatchers.Default) { upright(image, mirror = front) }
                    loading = false
                    if (bitmap != null) onPhoto(bitmap) else onUnreadable()
                }
            }

            override fun onError(exception: ImageCaptureException) { loading = false; onUnreadable() }
        })
    }

    @SuppressLint("MissingPermission")
    fun startRecording() {
        if (available != true || mock != null || recording != null) return
        val dir = File(context.cacheDir, "videos").apply { mkdirs() }
        val file = File(dir, "story-${UUID.randomUUID()}.mp4")
        val options = FileOutputOptions.Builder(file).setDurationLimitMillis(VideoLimits.STORY_MAX_MS.toLong()).build()
        if (flash && !front) camera?.cameraControl?.enableTorch(true)
        val pending = videoCapture.output.prepareRecording(context, options)
            .let { if (granted(context, Manifest.permission.RECORD_AUDIO)) it.withAudioEnabled() else it }
        recordStart = System.currentTimeMillis()
        now = recordStart
        recording = pending.start(ContextCompat.getMainExecutor(context)) { event ->
            if (event is VideoRecordEvent.Finalize) {
                recording = null
                camera?.cameraControl?.enableTorch(false)
                // Al llegar a los 30 s también "falla", pero el archivo sirve.
                val ok = !event.hasError() || event.error == VideoRecordEvent.Finalize.ERROR_DURATION_LIMIT_REACHED
                if (ok && file.length() > 0) onVideo(Uri.fromFile(file)) else file.delete()
            }
        }
    }

    fun stopRecording() { recording?.stop() }

    val gallery = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        val type = context.contentResolver.getType(uri).orEmpty()
        if (type.startsWith("video/")) onVideo(uri)
        else scope.launch {
            loading = true
            val bitmap = Photos.decode(context, uri, maxSide = 1920)
            loading = false
            if (bitmap != null) onPhoto(bitmap) else onUnreadable()
        }
    }

    Box(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing)) {
        Box(Modifier.fillMaxSize().clip(RoundedCornerShape(22.dp)).background(Brand.Card)) {
            when {
                mock != null -> Image(mock.asImageBitmap(), null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
                available == true -> AndroidView({ previewView }, Modifier.fillMaxSize())
                available == false -> Column(Modifier.align(Alignment.Center), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Icon(AppIcons.Camera, null, tint = Brand.Faint, modifier = Modifier.size(40.dp))
                    Text(stringResource(R.string.story_camera_unavailable), fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted)
                }
            }
        }
        Column(Modifier.fillMaxSize()) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp).padding(top = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                RoundIconButton(AppIcons.Close, stringResource(R.string.common_close), background = Color.Black.copy(alpha = 0.45f), onClick = onClose)
                Box(Modifier.weight(1f), contentAlignment = Alignment.Center) {
                    if (recording != null) {
                        val s = ((now - recordStart) / 1000).coerceIn(0, VideoLimits.STORY_MAX_MS / 1000L)
                        Text(
                            String.format(java.util.Locale.US, "0:%02d", s), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Color.White,
                            modifier = Modifier.clip(CircleShape).background(Brand.Error.copy(alpha = 0.9f)).padding(horizontal = 12.dp, vertical = 5.dp),
                        )
                    }
                }
                val flashLabel = stringResource(if (flash) R.string.story_flash_on else R.string.story_flash_off)
                Box(
                    Modifier.size(44.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.45f))
                        .clickable(enabled = available == true) { flash = !flash }
                        .semantics { contentDescription = flashLabel; role = Role.Switch },
                    contentAlignment = Alignment.Center,
                ) { Icon(if (flash) Icons.Filled.FlashOn else Icons.Filled.FlashOff, null, tint = if (flash) Brand.Star else Color.White, modifier = Modifier.size(20.dp)) }
            }
            Spacer(Modifier.weight(1f))
            Text(
                stringResource(if (available == false) R.string.story_camera_gallery_hint else R.string.story_camera_hint),
                fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Color.White.copy(alpha = 0.85f), textAlign = TextAlign.Center,
                style = TextStyle(shadow = androidx.compose.ui.graphics.Shadow(Color.Black.copy(alpha = 0.6f), blurRadius = 6f)),
                modifier = Modifier.fillMaxWidth().padding(bottom = 14.dp),
            )
            Row(Modifier.fillMaxWidth().padding(horizontal = 28.dp).padding(bottom = 24.dp), verticalAlignment = Alignment.CenterVertically) {
                val galleryLabel = stringResource(R.string.story_gallery)
                Box(
                    Modifier.size(52.dp).clip(RoundedCornerShape(14.dp)).background(Color.Black.copy(alpha = 0.45f))
                        .clickable { gallery.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageAndVideo)) }
                        .semantics { contentDescription = galleryLabel; role = Role.Button },
                    contentAlignment = Alignment.Center,
                ) { Icon(Icons.Outlined.PhotoLibrary, null, tint = Color.White, modifier = Modifier.size(22.dp)) }
                Box(Modifier.weight(1f), contentAlignment = Alignment.Center) {
                    Shutter(
                        enabled = available == true,
                        recording = recording != null,
                        fraction = if (recording != null) ((now - recordStart) / VideoLimits.STORY_MAX_MS.toFloat()).coerceIn(0f, 1f) else 0f,
                        onTap = ::takePhoto,
                        onHoldStart = ::startRecording,
                        onHoldEnd = ::stopRecording,
                    )
                }
                val flipLabel = stringResource(R.string.story_flip)
                Box(
                    Modifier.size(52.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.45f))
                        .clickable(enabled = available == true && recording == null && mock == null) { front = !front }
                        .semantics { contentDescription = flipLabel; role = Role.Button },
                    contentAlignment = Alignment.Center,
                ) { Icon(Icons.Outlined.Cameraswitch, null, tint = Color.White, modifier = Modifier.size(22.dp)) }
            }
        }
        if (loading) CircularProgressIndicator(color = Color.White, strokeWidth = 3.dp, modifier = Modifier.size(36.dp).align(Alignment.Center))
    }
}

private fun granted(context: Context, permission: String) = ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED

/** La foto de CameraX ya derecha (y en espejo con la frontal, como se veía en pantalla), ≤ 2000 px. */
private fun upright(image: ImageProxy, mirror: Boolean): Bitmap? = try {
    val raw = image.toBitmap()
    val matrix = Matrix().apply {
        postRotate(image.imageInfo.rotationDegrees.toFloat())
        if (mirror) postScale(-1f, 1f)
    }
    val rotated = Bitmap.createBitmap(raw, 0, 0, raw.width, raw.height, matrix, true)
    Photos.scaled(rotated, Photos.MAX_SIDE)
} catch (e: Exception) {
    null
} finally {
    image.close()
}

/** Tocar = foto; mantener (≥ 0.3 s) = grabar hasta soltar o llegar a 30 s. */
@Composable
private fun Shutter(enabled: Boolean, recording: Boolean, fraction: Float, onTap: () -> Unit, onHoldStart: () -> Unit, onHoldEnd: () -> Unit) {
    val scope = rememberCoroutineScope()
    val label = stringResource(R.string.story_shutter)
    val hint = stringResource(R.string.story_shutter_hint)
    Box(
        Modifier
            .size(82.dp)
            .alpha(if (enabled) 1f else 0.4f)
            .semantics { contentDescription = "$label. $hint"; role = Role.Button; onClick { onTap(); true } }
            .pointerInput(enabled) {
                if (!enabled) return@pointerInput
                awaitEachGesture {
                    awaitFirstDown()
                    var held = false
                    val job = scope.launch { delay(300); held = true; onHoldStart() }
                    waitForUpOrCancellation()
                    job.cancel()
                    if (held) onHoldEnd() else onTap()
                }
            },
        contentAlignment = Alignment.Center,
    ) {
        Canvas(Modifier.fillMaxSize()) {
            val stroke = 5.dp.toPx()
            val inset = stroke / 2
            drawCircle(Color.White, radius = size.minDimension / 2 - inset, style = Stroke(stroke))
            if (fraction > 0f) drawArc(
                Brand.Error, -90f, 360f * fraction, useCenter = false,
                topLeft = Offset(inset, inset), size = Size(size.width - stroke, size.height - stroke), style = Stroke(stroke, cap = StrokeCap.Round),
            )
        }
        Box(Modifier.size(if (recording) 40.dp else 66.dp).clip(if (recording) RoundedCornerShape(10.dp) else CircleShape).background(if (recording) Brand.Error else Color.White))
    }
}

// MARK: - Texto, lugar y publicar

@OptIn(UnstableApi::class)
@Composable
private fun StoryCompose(session: Session, draft: StoryDraft, onBack: () -> Unit, onFilters: () -> Unit, onPublished: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val focus = LocalFocusManager.current
    var caption by remember { mutableStateOf("") }
    var cafe by remember { mutableStateOf<StoryCafe?>(null) }
    var drink by remember { mutableStateOf("") }
    var pickingPlace by remember { mutableStateOf(false) }
    var editingDrink by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    fun publish() {
        busy = true
        error = null
        scope.launch {
            var prepared: VideoPrep.Prepared? = null
            try {
                val upload = when (draft) {
                    is StoryDraft.Photo -> StoryUpload(session.client.uploadPhoto(draft.jpeg), Story.TYPE_PHOTO)
                    is StoryDraft.Video -> {
                        val p = VideoPrep.prepare(context, draft.uri, VideoLimits.STORY_MAX_MS).also { prepared = it }
                        val bytes = withContext(Dispatchers.IO) { p.file.readBytes() }
                        val media = session.client.uploadFile(bytes, "video.mp4", "video/mp4")
                        val poster = p.poster?.let { runCatching { session.client.uploadPhoto(it) }.getOrNull() }
                        StoryUpload(media, Story.TYPE_VIDEO, poster = poster, durationMs = p.durationMs)
                    }
                }.copy(caption = caption, cafeId = cafe?.id, drink = drink)
                session.client.call { session.client.api.createStory(StoryBodies.create(upload)) }
                session.storiesVersion += 1
                context.say(context.getString(R.string.story_published))
                onPublished()
            } catch (e: VideoPrep.PrepError) {
                error = context.getString(e.messageRes)
            } catch (e: kotlinx.coroutines.CancellationException) {
                throw e
            } catch (e: Exception) {
                error = e.message ?: context.getString(R.string.story_publish_failed)
            } finally {
                prepared?.file?.delete()
                busy = false
            }
        }
    }

    Box(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing)) {
        Box(Modifier.fillMaxSize().clip(RoundedCornerShape(22.dp)).background(Brand.Card).clickable(interactionSource = null, indication = null) { focus.clearFocus() }) {
            when (draft) {
                is StoryDraft.Photo -> Image(draft.preview.asImageBitmap(), null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
                is StoryDraft.Video -> LoopingVideo(draft.uri)
            }
        }
        Column(Modifier.fillMaxSize().imePadding(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp).padding(top = 8.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                RoundIconButton(AppIcons.Back, stringResource(R.string.common_back), background = Color.Black.copy(alpha = 0.45f), onClick = onBack)
                Spacer(Modifier.weight(1f))
                if (draft is StoryDraft.Photo) Chip(Icons.Outlined.FilterVintage, stringResource(R.string.filter_tab_filters), onFilters)
                Chip(Icons.Outlined.Place, cafe?.name ?: stringResource(R.string.story_place)) { pickingPlace = true }
                Chip(Icons.Outlined.LocalCafe, drink.ifBlank { stringResource(R.string.story_drink) }) { editingDrink = true }
            }
            Spacer(Modifier.weight(1f))
            if (cafe != null || drink.isNotBlank()) StoryTag(cafe, drink.ifBlank { null }, Modifier.padding(horizontal = 16.dp))
            val hint = stringResource(R.string.story_caption_hint)
            BasicTextField(
                value = caption,
                onValueChange = { caption = it.take(StoryBodies.CAPTION_MAX) },
                maxLines = 4,
                textStyle = TextStyle(fontFamily = Inter, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = Color.White),
                cursorBrush = SolidColor(Brand.Accent),
                modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp).semantics { contentDescription = hint },
                decorationBox = { inner ->
                    Box(Modifier.fillMaxWidth().heightIn(min = 50.dp).clip(RoundedCornerShape(18.dp)).background(Color.Black.copy(alpha = 0.4f)).padding(horizontal = 16.dp, vertical = 12.dp)) {
                        if (caption.isEmpty()) Text(hint, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = Color.White.copy(alpha = 0.7f))
                        inner()
                    }
                },
            )
            error?.let {
                Text(it, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Color.White, modifier = Modifier.padding(horizontal = 16.dp).clip(RoundedCornerShape(12.dp)).background(Brand.Error.copy(alpha = 0.9f)).padding(10.dp))
            }
            Box(Modifier.padding(horizontal = 16.dp)) {
                PrimaryButton(if (busy) "" else stringResource(R.string.story_share), enabled = !busy, height = 54.dp) { publish() }
                if (busy) Row(Modifier.align(Alignment.Center), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    CircularProgressIndicator(color = Brand.OnAccent, strokeWidth = 2.dp, modifier = Modifier.size(20.dp))
                    if (draft is StoryDraft.Video) Text(stringResource(R.string.story_preparing_video), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Brand.OnAccent)
                }
            }
            Text(stringResource(R.string.story_footer), fontSize = 12.sp, color = Color.White.copy(alpha = 0.7f), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp).padding(bottom = 10.dp))
        }
    }
    if (pickingPlace) StoryPlacePicker(session, cafe, onPick = { cafe = it; pickingPlace = false }) { pickingPlace = false }
    if (editingDrink) DrinkDialog(drink, onDone = { drink = it.trim().take(StoryBodies.DRINK_MAX); editingDrink = false }, onRemove = { drink = ""; editingDrink = false }) { editingDrink = false }
}

@Composable
private fun Chip(icon: androidx.compose.ui.graphics.vector.ImageVector, title: String, onClick: () -> Unit) {
    Row(
        Modifier.height(36.dp).widthIn(max = 130.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.45f)).clickable(onClick = onClick).padding(horizontal = 12.dp)
            .semantics(mergeDescendants = true) { role = Role.Button },
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(icon, null, tint = Color.White, modifier = Modifier.size(15.dp))
        Text(title, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = Color.White, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

/** El video elegido o grabado, en bucle y sin controles (vista previa antes de publicar). */
@OptIn(UnstableApi::class)
@Composable
private fun LoopingVideo(uri: Uri) {
    val context = LocalContext.current
    val player = remember(uri) {
        ExoPlayer.Builder(context).build().apply {
            setMediaItem(MediaItem.fromUri(uri))
            repeatMode = Player.REPEAT_MODE_ONE
            prepare()
            playWhenReady = true
        }
    }
    DisposableEffect(player) { onDispose { player.release() } }
    // En segundo plano se pausa (y sigue al volver).
    val lifecycle by androidx.lifecycle.compose.LocalLifecycleOwner.current.lifecycle.currentStateFlow.collectAsState()
    LaunchedEffect(lifecycle) { player.playWhenReady = lifecycle.isAtLeast(androidx.lifecycle.Lifecycle.State.RESUMED) }
    AndroidView(
        factory = { PlayerView(it).apply { useController = false; resizeMode = AspectRatioFrameLayout.RESIZE_MODE_ZOOM; this.player = player } },
        modifier = Modifier.fillMaxSize(),
    )
}

@Composable
private fun DrinkDialog(current: String, onDone: (String) -> Unit, onRemove: () -> Unit, onDismiss: () -> Unit) {
    var value by remember { mutableStateOf(current) }
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = Brand.Card,
        shape = RoundedCornerShape(28.dp),
        title = { Text(stringResource(R.string.story_drink_title), style = Brand.display(24, tracking = -0.02, lineHeight = 1.05)) },
        text = {
            SheetField(value, { value = it.take(StoryBodies.DRINK_MAX) }, stringResource(R.string.story_drink_hint), androidx.compose.ui.text.input.ImeAction.Done, background = Brand.Bg) { onDone(value) }
        },
        confirmButton = { TextButton(onClick = { onDone(value) }) { Text(stringResource(R.string.story_drink_done), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Brand.Accent) } },
        dismissButton = { TextButton(onClick = onRemove) { Text(stringResource(R.string.story_drink_remove), fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Brand.Error) } },
    )
}

/** Etiquetar un lugar: los de cerca (con permiso de ubicación) o buscar por nombre. */
@kotlin.OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun StoryPlacePicker(session: Session, selected: StoryCafe?, onPick: (StoryCafe?) -> Unit, onDismiss: () -> Unit) {
    val context = LocalContext.current
    var query by remember { mutableStateOf("") }
    var places by remember { mutableStateOf<List<Place>>(emptyList()) }
    var noLocation by remember { mutableStateOf(false) }

    LaunchedEffect(query) {
        val q = query.trim()
        if (q.isNotEmpty()) delay(250)
        val here = if (hasLocationPermission(context)) runCatching { currentPosition(context) }.getOrNull() else null
        noLocation = here == null && q.isEmpty()
        places = runCatching {
            if (q.isEmpty()) here?.let { session.client.api.nearby(it.lat, it.lng).items }.orEmpty()
            else session.client.api.search(q, here?.lat, here?.lng).items
        }.getOrDefault(places).filter { it.id != null && !it.fromGoogle }
    }

    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = Brand.Bg) {
        Column(Modifier.fillMaxWidth().heightIn(min = 420.dp).navigationBarsPadding().imePadding().padding(horizontal = 20.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(stringResource(R.string.story_tag_place), style = Brand.display(26, lineHeight = 1.0), modifier = Modifier.weight(1f).semantics { heading() })
                RoundIconButton(AppIcons.Close, stringResource(R.string.common_close), onClick = onDismiss)
            }
            SheetField(query, { query = it }, stringResource(R.string.story_search_place), androidx.compose.ui.text.input.ImeAction.Search) {}
            LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp), contentPadding = androidx.compose.foundation.layout.PaddingValues(bottom = 24.dp)) {
                if (selected != null) item {
                    Text(
                        stringResource(R.string.story_remove_place), fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Brand.Error,
                        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(Brand.Card).clickable { onPick(null) }.padding(horizontal = 18.dp, vertical = 16.dp),
                    )
                }
                if (noLocation && places.isEmpty()) item { Text(stringResource(R.string.story_places_need_location), fontSize = 14.sp, color = Brand.Muted) }
                items(places, key = { it.key }) { place ->
                    CafeRow(place.name, Format.distance(place.distanceM), place.ratingAvg, place.kind) { onPick(StoryCafe(place.id!!, place.name, place.kind)) }
                }
            }
        }
    }
}
