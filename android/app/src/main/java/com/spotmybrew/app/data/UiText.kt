package com.spotmybrew.app.data

import android.content.res.Resources
import androidx.annotation.PluralsRes
import androidx.annotation.StringRes
import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalContext

/**
 * Texto traducible sin Context: la capa de datos (y sus pruebas) regresa ids de recursos y la UI los
 * resuelve en el idioma activo. Los argumentos pueden ser otros [UiText].
 */
sealed interface UiText {
    data class Res(@StringRes val id: Int, val args: List<Any> = emptyList()) : UiText
    data class Plural(@PluralsRes val id: Int, val count: Int, val args: List<Any> = listOf(count)) : UiText
    /** Texto que no se traduce (nombres, contenido de usuarios, mensajes del API). */
    data class Raw(val text: String) : UiText

    companion object {
        fun res(@StringRes id: Int, vararg args: Any): UiText = Res(id, args.toList())
        fun plural(@PluralsRes id: Int, count: Int, vararg args: Any): UiText =
            Plural(id, count, if (args.isEmpty()) listOf(count) else args.toList())
    }
}

/** Resuelve el texto con estos recursos (ya en el idioma activo). */
fun UiText.resolve(res: Resources): String = when (this) {
    is UiText.Raw -> text
    is UiText.Res -> if (args.isEmpty()) res.getString(id) else res.getString(id, *args.map { it.resolveArg(res) }.toTypedArray())
    is UiText.Plural -> res.getQuantityString(id, count, *args.map { it.resolveArg(res) }.toTypedArray())
}

private fun Any.resolveArg(res: Resources): Any = if (this is UiText) resolve(res) else this

/** En Compose: el texto en el idioma de la pantalla. */
@Composable
fun UiText.text(): String = resolve(LocalContext.current.resources)
