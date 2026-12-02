package com.spotmybrew.app.data

import kotlinx.serialization.Serializable

/** Motivo de un reporte (`reason` de POST /v1/reports). */
enum class ReportReason(val api: String, val label: String) {
    Spam("spam", "Spam"),
    Offensive("ofensivo", "Ofensivo"),
    Inappropriate("inapropiado", "Inapropiado"),
    Other("otro", "Otro");

    companion object {
        fun of(value: String?): ReportReason? = entries.firstOrNull { it.api == value }
    }
}

/** Qué se reporta: un check-in o una persona (`target_type` + `target_id`). */
sealed class ReportTarget(val type: String, val id: Int) {
    class CheckinTarget(id: Int) : ReportTarget("checkin", id)
    class UserTarget(id: Int) : ReportTarget("user", id)
}

/** Máximo de caracteres en los detalles de un reporte (igual que el API). */
const val REPORT_DETAILS_MAX = 500

@Serializable
data class ReportResult(val id: Int, val reason: String, val createdAt: String? = null)

/** Palabra que hay que escribir para eliminar la cuenta. */
const val DELETE_CONFIRM_WORD = "ELIMINAR"

/** Habilita "Eliminar" solo si escribiste ELIMINAR tal cual (se ignoran espacios a los lados). */
fun deleteConfirmed(typed: String): Boolean = typed.trim() == DELETE_CONFIRM_WORD
