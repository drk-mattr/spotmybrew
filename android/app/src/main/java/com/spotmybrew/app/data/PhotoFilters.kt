package com.spotmybrew.app.data

/**
 * Un filtro de foto descrito como datos (contrato v7 §1). Mismos números que iOS (`PhotoFilters.swift`):
 * los pasos son los de Core Image (efecto → sepia → saturación → contraste/brillo/calidez → desvanecido),
 * aquí todos como una sola matriz de color 4×5 que Android pinta en la GPU (`ColorFilter.colorMatrix` en la
 * vista previa, `ColorMatrixColorFilter` al exportar): lo que ves es lo que se sube.
 * Los nombres son iguales en todos los idiomas, por eso no van a strings.xml.
 */
data class PhotoFilter(
    val id: String,
    val name: String,
    /** Blanco y negro (iOS: `CIPhotoEffectNoir`). */
    val noir: Boolean = false,
    /** 0…1: mezcla del tono sepia. */
    val sepia: Double = 0.0,
    /** Multiplicadores (1 = igual). */
    val saturation: Double = 1.0,
    val contrast: Double = 1.0,
    /** Suma (−1…1; 0 = igual). */
    val brightness: Double = 0.0,
    /** −1 (frío/azul) … 1 (cálido/naranja). */
    val warmth: Double = 0.0,
    /** Ganancia por canal (r, g, b) después de la calidez. */
    val gains: List<Double> = listOf(1.0, 1.0, 1.0),
    /** 0…0.3: levanta las sombras y baja los blancos (look desvanecido). */
    val fade: Double = 0.0,
) {
    val isOriginal: Boolean get() = id == PhotoFilters.ORIGINAL
}

/** Los "Ajustes" encima del filtro. Todos van de −1 a 1 (0 = sin cambio). */
data class PhotoAdjustments(
    val brightness: Double = 0.0,
    val contrast: Double = 0.0,
    val warmth: Double = 0.0,
    val saturation: Double = 0.0,
) {
    val isZero: Boolean get() = this == ZERO

    companion object {
        val ZERO = PhotoAdjustments()

        /** Cuánto mueve cada slider en las unidades del filtro (iguales a iOS). */
        const val BRIGHTNESS_RANGE = 0.15
        const val CONTRAST_RANGE = 0.3
        const val WARMTH_RANGE = 0.6
        const val SATURATION_RANGE = 0.6

        fun clamp(value: Double): Double = value.coerceIn(-1.0, 1.0)

        /** El número junto a cada slider (−100…+100). */
        fun label(value: Double): String {
            val n = Math.round(value * 100).toInt()
            return if (n > 0) "+$n" else "$n"
        }
    }
}

/** Lo que se eligió en el editor: filtro + ajustes (se guarda junto al original para volver a editar). */
data class PhotoEdit(val filterId: String = PhotoFilters.ORIGINAL, val adjustments: PhotoAdjustments = PhotoAdjustments.ZERO) {
    val filter: PhotoFilter get() = PhotoFilters.named(filterId)

    /** Sin filtro ni ajustes: la foto sale igual. */
    val isIdentity: Boolean get() = filter.isOriginal && adjustments.isZero
}

object PhotoFilters {
    const val ORIGINAL = "original"

    val original = PhotoFilter(ORIGINAL, "Original")

    /** El orden es el de la tira. Agregar un filtro = agregar una línea aquí. */
    val all: List<PhotoFilter> = listOf(
        original,
        PhotoFilter("espresso", "Espresso", saturation = 1.1, contrast = 1.22, brightness = -0.02, warmth = 0.45),
        PhotoFilter("latte", "Latte", saturation = 0.82, contrast = 0.9, brightness = 0.05, warmth = 0.2, gains = listOf(1.02, 1.0, 0.96), fade = 0.06),
        PhotoFilter("coldbrew", "Cold Brew", saturation = 0.92, contrast = 1.06, warmth = -0.6, gains = listOf(0.96, 1.0, 1.06)),
        PhotoFilter("lager", "Lager", saturation = 1.18, contrast = 1.04, brightness = 0.07, warmth = 0.35, gains = listOf(1.05, 1.02, 0.9)),
        PhotoFilter("stout", "Stout", noir = true, contrast = 1.18, brightness = -0.02),
        PhotoFilter("hazy", "Hazy", saturation = 0.85, contrast = 0.86, brightness = 0.03, warmth = 0.1, fade = 0.16),
        PhotoFilter("roast", "Roast", sepia = 0.85, saturation = 1.1, contrast = 1.12, brightness = -0.04, warmth = 0.25),
    )

    fun named(id: String?): PhotoFilter = all.firstOrNull { it.id == id } ?: original

    /** Calidez como ganancias de canal: cálido sube rojo y baja azul; frío al revés (igual que iOS). */
    fun channelGains(warmth: Double, base: List<Double> = listOf(1.0, 1.0, 1.0)): List<Double> {
        val w = warmth.coerceIn(-1.5, 1.5)
        val warm = listOf(1 + 0.12 * w, 1 + 0.02 * w, 1 - 0.16 * w)
        return base.zip(warm) { a, b -> a * b }
    }

    // Matrices 3×4 en colores normalizados (0…1): [r0 r1 r2 r3, g0 …, b0 …]; la columna 3 es el desplazamiento.
    private val IDENTITY = doubleArrayOf(1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0)

    /** Pesos de luma de Core Image (`CIColorControls`). */
    private val LUMA = doubleArrayOf(0.2125, 0.7154, 0.0721)
    private val SEPIA = doubleArrayOf(0.393, 0.769, 0.189, 0.349, 0.686, 0.168, 0.272, 0.534, 0.131)

    /** a ∘ b: primero b, luego a. */
    private fun compose(a: DoubleArray, b: DoubleArray): DoubleArray = DoubleArray(12) { i ->
        val r = i / 4
        val c = i % 4
        var v = a[r * 4] * b[c] + a[r * 4 + 1] * b[4 + c] + a[r * 4 + 2] * b[8 + c]
        if (c == 3) v += a[r * 4 + 3]
        v
    }

    private fun grayscale(weights: DoubleArray, amount: Double): DoubleArray = DoubleArray(12) { i ->
        val r = i / 4
        val c = i % 4
        if (c == 3) 0.0 else weights[c] * (1 - amount) + (if (r == c) amount else 0.0)
    }

    private fun sepia(v: Double): DoubleArray = DoubleArray(12) { i ->
        val r = i / 4
        val c = i % 4
        if (c == 3) 0.0 else IDENTITY[r * 4 + c] * (1 - v) + SEPIA[r * 3 + c] * v
    }

    private fun scaleOffset(scale: List<Double>, offset: List<Double>): DoubleArray = doubleArrayOf(
        scale[0], 0.0, 0.0, offset[0],
        0.0, scale[1], 0.0, offset[1],
        0.0, 0.0, scale[2], offset[2],
    )

    /**
     * La receta en una sola matriz 3×4 normalizada: noir → sepia → saturación → contraste (pivote en gris medio),
     * brillo y calidez → desvanecido. En iOS el desvanecido es una curva de tonos; aquí es su ajuste lineal
     * (mínimos cuadrados sobre los mismos 5 puntos): `x·(1 − 1.32·f) + 0.92·f`.
     */
    fun normalizedMatrix(edit: PhotoEdit): DoubleArray {
        val f = edit.filter
        val a = edit.adjustments
        var m = IDENTITY
        if (f.noir) m = compose(grayscale(doubleArrayOf(0.2126, 0.7152, 0.0722), 0.0), m)
        if (f.sepia > 0) m = compose(sepia(f.sepia), m)
        val saturation = f.saturation * (1 + a.saturation * PhotoAdjustments.SATURATION_RANGE)
        if (saturation != 1.0) m = compose(grayscale(LUMA, maxOf(0.0, saturation)), m)
        val contrast = maxOf(0.25, f.contrast * (1 + a.contrast * PhotoAdjustments.CONTRAST_RANGE))
        val brightness = f.brightness + a.brightness * PhotoAdjustments.BRIGHTNESS_RANGE
        val gains = channelGains(f.warmth + a.warmth * PhotoAdjustments.WARMTH_RANGE, f.gains)
        if (contrast != 1.0 || brightness != 0.0 || gains != listOf(1.0, 1.0, 1.0)) {
            val offset = 0.5 * (1 - contrast) + brightness
            m = compose(scaleOffset(gains.map { it * contrast }, gains.map { it * offset }), m)
        }
        if (f.fade > 0) {
            val s = 1 - 1.32 * f.fade
            val o = 0.92 * f.fade
            m = compose(scaleOffset(listOf(s, s, s), listOf(o, o, o)), m)
        }
        return m
    }

    /**
     * La matriz 4×5 de Android (`android.graphics.ColorMatrix` y la de Compose): mismo orden por filas,
     * desplazamiento en 0…255 y alfa sin tocar.
     */
    fun matrix(edit: PhotoEdit): FloatArray {
        val m = normalizedMatrix(edit)
        return floatArrayOf(
            m[0].toFloat(), m[1].toFloat(), m[2].toFloat(), 0f, (m[3] * 255).toFloat(),
            m[4].toFloat(), m[5].toFloat(), m[6].toFloat(), 0f, (m[7] * 255).toFloat(),
            m[8].toFloat(), m[9].toFloat(), m[10].toFloat(), 0f, (m[11] * 255).toFloat(),
            0f, 0f, 0f, 1f, 0f,
        )
    }

    /** Aplica la matriz normalizada a un color (0…1), con recorte: lo que pasa con cada pixel. Para pruebas. */
    fun apply(matrix: DoubleArray, rgb: DoubleArray): DoubleArray = DoubleArray(3) { r ->
        (matrix[r * 4] * rgb[0] + matrix[r * 4 + 1] * rgb[1] + matrix[r * 4 + 2] * rgb[2] + matrix[r * 4 + 3]).coerceIn(0.0, 1.0)
    }
}
