package com.spotmybrew.app.data

import androidx.annotation.StringRes
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import com.spotmybrew.app.R
import kotlinx.serialization.Serializable

/** Motivo de un reporte (`reason` de POST /v1/reports; `api` no se traduce). */
enum class ReportReason(val api: String, @StringRes val labelRes: Int) {
    Spam("spam", R.string.mod_reason_spam),
    Offensive("ofensivo", R.string.mod_reason_offensive),
    Inappropriate("inapropiado", R.string.mod_reason_inappropriate),
    Other("otro", R.string.mod_reason_other);

    val label: String @Composable get() = stringResource(labelRes)

    companion object {
        fun of(value: String?): ReportReason? = entries.firstOrNull { it.api == value }
    }
}

/** Qué se reporta (`target_type` + `target_id`). Para un tipo nuevo (p. ej. "comment") se agrega otra subclase. */
sealed class ReportTarget(val type: String, val id: Int) {
    class CheckinTarget(id: Int) : ReportTarget("checkin", id)
    class UserTarget(id: Int) : ReportTarget("user", id)
    /** Contrato v7: un mensaje del chat (solo si eres miembro de esa conversación). */
    class MessageTarget(id: Int) : ReportTarget("message", id)
    /** Contrato v7: una story (solo si la puedes ver: viva). */
    class StoryTarget(id: Int) : ReportTarget("story", id)
}

/** Máximo de caracteres en los detalles de un reporte (igual que el API). */
const val REPORT_DETAILS_MAX = 500

@Serializable
data class ReportResult(val id: Int, val reason: String, val createdAt: String? = null)

/** Palabra que manda el API en DELETE /v1/me (no se traduce). */
const val DELETE_CONFIRM_WORD = "ELIMINAR"

/**
 * Habilita "Eliminar" solo si escribiste la palabra tal cual (se ignoran espacios a los lados).
 * `word` es la que se le pide al usuario en su idioma (por defecto ELIMINAR); al API siempre va [DELETE_CONFIRM_WORD].
 */
fun deleteConfirmed(typed: String, word: String = DELETE_CONFIRM_WORD): Boolean = typed.trim() == word
