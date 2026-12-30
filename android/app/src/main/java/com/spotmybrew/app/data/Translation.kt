package com.spotmybrew.app.data

import com.google.mlkit.common.model.DownloadConditions
import com.google.mlkit.nl.languageid.LanguageIdentification
import com.google.mlkit.nl.languageid.LanguageIdentificationOptions
import com.google.mlkit.nl.translate.TranslateLanguage
import com.google.mlkit.nl.translate.Translation as MlTranslation
import com.google.mlkit.nl.translate.TranslatorOptions
import kotlinx.coroutines.tasks.await
import java.util.concurrent.ConcurrentHashMap

/**
 * Contrato v12: "Traducir" en comentarios y notas. Todo pasa en el teléfono (ML Kit): el texto no sale de él.
 * La primera vez de cada idioma se descarga su modelo (unos 30 MB).
 */
object Translation {
    /** Menos letras que esto no alcanzan para adivinar el idioma ("Brutal.", "Top"). */
    const val MIN_LETTERS = 8
    const val MIN_CONFIDENCE = 0.6f
    private val NOISE = Regex("(https?://\\S+)|(@[A-Za-z0-9_-]+)")
    private val known = ConcurrentHashMap<String, String>()

    /** El texto sin @menciones ni links, que confunden al detector; null si no queda suficiente para adivinar. */
    fun detectable(text: String): String? = NOISE.replace(text, " ").trim().takeIf { t -> t.count(Char::isLetter) >= MIN_LETTERS }

    /** Solo si está en otro idioma que el de la app. `und` = no se supo. */
    fun offers(language: String?, app: String): Boolean =
        !language.isNullOrEmpty() && language != "und" && language.substringBefore('-') != app.substringBefore('-')

    /** Idioma del texto si se puede traducir ("en", "es", "pt"…); null si no se sabe. */
    suspend fun language(text: String): String? {
        val clean = detectable(text) ?: return null
        val found = known[text] ?: runCatching {
            val client = LanguageIdentification.getClient(LanguageIdentificationOptions.Builder().setConfidenceThreshold(MIN_CONFIDENCE).build())
            try { client.identifyLanguage(clean).await() } finally { client.close() }
        }.getOrNull()?.also { known[text] = it }
        return found?.let(TranslateLanguage::fromLanguageTag)
    }

    suspend fun translate(text: String, from: String, to: String): String {
        val target = requireNotNull(TranslateLanguage.fromLanguageTag(to))
        val translator = MlTranslation.getClient(TranslatorOptions.Builder().setSourceLanguage(from).setTargetLanguage(target).build())
        return try {
            translator.downloadModelIfNeeded(DownloadConditions.Builder().build()).await()
            translator.translate(text).await()
        } finally {
            translator.close()
        }
    }
}
