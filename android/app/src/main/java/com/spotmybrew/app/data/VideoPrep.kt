package com.spotmybrew.app.data

import android.content.Context
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.annotation.StringRes
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.Presentation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import com.spotmybrew.app.R
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import java.io.File
import java.util.UUID
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/**
 * Video corto para stories (≤ 30 s) y chat (≤ 60 s), como VideoPrep de iOS: se recorta, se comprime con Media3
 * Transformer a H.264 720p MP4 (AAC) y se saca un póster JPEG. Los límites están en [VideoLimits].
 */
@OptIn(UnstableApi::class)
object VideoPrep {
    class PrepError(@StringRes val messageRes: Int) : Exception()

    class Prepared(val file: File, val poster: ByteArray?, val durationMs: Int) {
        val size: Long get() = file.length()
    }

    /** Lo que se ve del video: ancho y alto ya derechos y duración (null si no se puede leer). */
    data class Info(val width: Int, val height: Int, val durationMs: Long?)

    fun info(context: Context, uri: Uri): Info? {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(context, uri)
            val w = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toIntOrNull() ?: return null
            val h = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toIntOrNull() ?: return null
            val rotation = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull() ?: 0
            val duration = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull()
            if (rotation == 90 || rotation == 270) Info(h, w, duration) else Info(w, h, duration)
        } catch (e: Exception) {
            null
        } finally {
            runCatching { retriever.release() }
        }
    }

    /** Recorta a `maxMs`, comprime a 720p MP4 y genera el póster. Lanza [PrepError] con el texto para el usuario. */
    suspend fun prepare(context: Context, source: Uri, maxMs: Int): Prepared {
        val app = context.applicationContext
        val info = withContext(Dispatchers.IO) { info(app, source) } ?: throw PrepError(R.string.chat_video_unreadable)
        val folder = File(app.cacheDir, "videos").apply { mkdirs() }
        val out = File(folder, "smb-${UUID.randomUUID()}.mp4")

        val item = MediaItem.Builder()
            .setUri(source)
            .setClippingConfiguration(MediaItem.ClippingConfiguration.Builder().setEndPositionMs(VideoLimits.clipEndMs(info.durationMs, maxMs)).build())
            .build()
        val effects = VideoLimits.scaledSize(info.width, info.height)?.let { (w, h) ->
            Effects(emptyList(), listOf(Presentation.createForWidthAndHeight(w, h, Presentation.LAYOUT_SCALE_TO_FIT)))
        } ?: Effects.EMPTY
        val edited = EditedMediaItem.Builder(item).setEffects(effects).build()

        try {
            export(app, edited, out)
        } catch (e: kotlinx.coroutines.CancellationException) {
            out.delete()
            throw e
        } catch (e: Exception) {
            out.delete()
            throw PrepError(R.string.video_export_failed)
        }

        val size = out.length()
        if (!VideoLimits.fits(size)) {
            out.delete()
            throw PrepError(if (size > VideoLimits.MAX_BYTES) R.string.chat_video_too_big else R.string.video_export_failed)
        }
        return withContext(Dispatchers.IO) {
            val result = info(app, Uri.fromFile(out))
            val seconds = (result?.durationMs ?: VideoLimits.clipEndMs(info.durationMs, maxMs)) / 1000.0
            Prepared(out, poster(app, Uri.fromFile(out)), VideoLimits.durationMs(seconds, maxMs))
        }
    }

    /** Transformer corre en el hilo principal (necesita un Looper); se cancela si se cancela la corrutina. */
    private suspend fun export(context: Context, edited: EditedMediaItem, out: File) = withContext(Dispatchers.Main) {
        suspendCancellableCoroutine { cont ->
            val transformer = Transformer.Builder(context)
                .setVideoMimeType(MimeTypes.VIDEO_H264)
                .setAudioMimeType(MimeTypes.AUDIO_AAC)
                .setEncoderFactory(
                    DefaultEncoderFactory.Builder(context)
                        .setRequestedVideoEncoderSettings(VideoEncoderSettings.Builder().setBitrate(VideoLimits.VIDEO_BITRATE).build())
                        .build(),
                )
                .addListener(object : Transformer.Listener {
                    override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                        if (cont.isActive) cont.resume(Unit)
                    }

                    override fun onError(composition: Composition, exportResult: ExportResult, exportException: ExportException) {
                        if (cont.isActive) cont.resumeWithException(exportException)
                    }
                })
                .build()
            transformer.start(edited, out.absolutePath)
            cont.invokeOnCancellation { Handler(Looper.getMainLooper()).post { transformer.cancel() } }
        }
    }

    /** Archivo temporal para grabar con la cámara del sistema (FileProvider, carpeta cache/videos). */
    fun cameraUri(context: Context): Uri {
        val dir = File(context.cacheDir, "videos").apply { mkdirs() }
        return androidx.core.content.FileProvider.getUriForFile(context, "${context.packageName}.photos", File(dir, "camara.mp4"))
    }

    /** Un cuadro del principio (ya derecho), ≤ 1280 px, JPEG. */
    fun poster(context: Context, uri: Uri): ByteArray? {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(context, uri)
            val frame = retriever.getFrameAtTime(100_000, MediaMetadataRetriever.OPTION_CLOSEST_SYNC) ?: retriever.getFrameAtTime(0) ?: return null
            Photos.jpeg(Photos.scaled(frame, VideoLimits.POSTER_MAX_SIDE), VideoLimits.POSTER_QUALITY)
        } catch (e: Exception) {
            null
        } finally {
            runCatching { retriever.release() }
        }
    }
}
