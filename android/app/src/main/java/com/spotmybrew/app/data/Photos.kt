// ExifInterface del sistema: con minSdk 26 ya lee de un InputStream; no hace falta androidx.exifinterface.
@file:SuppressLint("ExifInterface")

package com.spotmybrew.app.data

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import androidx.core.content.FileProvider
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.math.roundToInt

/** Fotos antes de subirlas: máx. 2000 px por lado, JPEG calidad 80, ya derechas (EXIF). */
object Photos {
    const val MAX_SIDE = 2000
    const val JPEG_QUALITY = 80

    /** Tamaño final que respeta la proporción y no pasa de `max` por lado (nunca agranda). */
    fun targetSize(width: Int, height: Int, max: Int = MAX_SIDE): Pair<Int, Int> {
        val longest = maxOf(width, height)
        if (longest <= max) return width to height
        val scale = max.toDouble() / longest
        return maxOf(1, (width * scale).roundToInt()) to maxOf(1, (height * scale).roundToInt())
    }

    /** inSampleSize (potencia de 2) más grande que todavía deja el lado mayor ≥ `max`: decodifica sin gastar memoria de más. */
    fun sampleSize(width: Int, height: Int, max: Int = MAX_SIDE): Int {
        var sample = 1
        while (maxOf(width, height) / (sample * 2) >= max) sample *= 2
        return sample
    }

    /** Lado de la foto de perfil (el server la deja en 400×400; mandamos un poco más). */
    const val AVATAR_SIDE = 800

    /** Cuadrado centrado más grande que cabe: (x, y, lado). */
    fun centerSquare(width: Int, height: Int): Triple<Int, Int, Int> {
        val side = minOf(width, height)
        return Triple((width - side) / 2, (height - side) / 2, side)
    }

    /**
     * Lee, endereza, reduce y comprime. Regresa null si no es una imagen legible.
     * Con `square` recorta al centro y deja [AVATAR_SIDE] por lado (foto de perfil).
     */
    suspend fun prepare(context: Context, uri: Uri, square: Boolean = false): ByteArray? = withContext(Dispatchers.Default) {
        runCatching {
            val resolver = context.contentResolver
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) }
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return@runCatching null
            val options = BitmapFactory.Options().apply { inSampleSize = sampleSize(bounds.outWidth, bounds.outHeight) }
            val decoded = resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, options) } ?: return@runCatching null
            val rotation = resolver.openInputStream(uri)?.use { exifRotation(ExifInterface(it)) } ?: 0
            val (w, h) = targetSize(decoded.width, decoded.height)
            val matrix = Matrix().apply {
                postScale(w.toFloat() / decoded.width, h.toFloat() / decoded.height)
                if (rotation != 0) postRotate(rotation.toFloat())
            }
            val upright = Bitmap.createBitmap(decoded, 0, 0, decoded.width, decoded.height, matrix, true)
            val bitmap = if (!square) upright else {
                val (x, y, side) = centerSquare(upright.width, upright.height)
                val cropped = Bitmap.createBitmap(upright, x, y, side, side)
                if (side > AVATAR_SIDE) Bitmap.createScaledBitmap(cropped, AVATAR_SIDE, AVATAR_SIDE, true) else cropped
            }
            ByteArrayOutputStream().use { out ->
                bitmap.compress(Bitmap.CompressFormat.JPEG, JPEG_QUALITY, out)
                out.toByteArray()
            }
        }.getOrNull()
    }

    private fun exifRotation(exif: ExifInterface): Int = when (exif.getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)) {
        ExifInterface.ORIENTATION_ROTATE_90 -> 90
        ExifInterface.ORIENTATION_ROTATE_180 -> 180
        ExifInterface.ORIENTATION_ROTATE_270 -> 270
        else -> 0
    }

    /** Archivo temporal para la cámara (FileProvider `<applicationId>.photos`, carpeta cache/photos). */
    fun cameraUri(context: Context): Uri {
        val dir = File(context.cacheDir, "photos").apply { mkdirs() }
        val file = File(dir, "camara.jpg")
        return FileProvider.getUriForFile(context, "${context.packageName}.photos", file)
    }
}
