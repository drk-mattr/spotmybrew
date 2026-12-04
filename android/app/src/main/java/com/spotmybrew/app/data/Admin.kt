package com.spotmybrew.app.data

import androidx.annotation.StringRes
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import com.spotmybrew.app.R
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

// Contrato v5: reclamar un lugar (dueños) y panel de admin.

/** Rol de quien reclama el lugar (`role` de POST /v1/cafes/:id/claim). */
enum class ClaimRole(val api: String, @StringRes val labelRes: Int) {
    Owner("dueño", R.string.claim_role_owner),
    Manager("gerente", R.string.claim_role_manager),
    Employee("empleado", R.string.claim_role_employee);

    /** "Dueño" / "Owner" en el idioma de la pantalla. */
    val label: String @Composable get() = stringResource(labelRes)

    companion object {
        fun of(value: String?): ClaimRole? = entries.firstOrNull { it.api == value }
    }
}

/** Estados de una solicitud. */
object ClaimStatus {
    const val PENDING = "pending"
    const val APPROVED = "approved"
    const val REJECTED = "rejected"

    fun label(status: String?): UiText = when (status) {
        PENDING -> UiText.res(R.string.claim_status_pending)
        APPROVED -> UiText.res(R.string.claim_status_approved)
        REJECTED -> UiText.res(R.string.claim_status_rejected)
        else -> UiText.Raw(status.orEmpty())
    }
}

const val CLAIM_PHONE_MAX = 30
const val CLAIM_MESSAGE_MAX = 500
const val CAFE_DESCRIPTION_MAX = 300
const val CAFE_WEBSITE_MAX = 200
const val CAFE_INSTAGRAM_MAX = 60

@Serializable
data class ClaimCafe(val id: Int, val name: String, val kind: Kind = Kind.Coffee, val address: String? = null, val cityName: String? = null)

/** Usuario en el panel de admin: el de siempre + email, admin, banned_at y created_at. */
@Serializable
data class AdminUser(
    val id: Int,
    val username: String? = null,
    val displayName: String? = null,
    val avatarUrl: String? = null,
    val email: String? = null,
    val admin: Boolean = false,
    val bannedAt: String? = null,
    val createdAt: String? = null,
    val checkinsCount: Int = 0,
    val cafesCount: Int = 0,
) {
    val handle: String get() = username?.let { "@$it" } ?: (email ?: "—")
    val banned: Boolean get() = bannedAt != null
}

@Serializable
data class Claim(
    val id: Int,
    val status: String = ClaimStatus.PENDING,
    val role: String? = null,
    val contactPhone: String? = null,
    val message: String? = null,
    val createdAt: String? = null,
    val reviewedAt: String? = null,
    val rejectReason: String? = null,
    val cafe: ClaimCafe? = null,
    /** Solo para admin. */
    val user: AdminUser? = null,
) {
    /** Rol traducible; null si no viene. Un rol desconocido se muestra tal cual. */
    val roleLabel: UiText? get() = ClaimRole.of(role)?.let { UiText.res(it.labelRes) } ?: role?.takeIf { it.isNotBlank() }?.let { UiText.Raw(it) }
}

@Serializable
data class AdminSummary(
    val openReports: Int = 0,
    val pendingClaims: Int = 0,
    val users: Int = 0,
    val cafes: Int = 0,
    val checkins: Int = 0,
    val checkinsToday: Int = 0,
)

@Serializable
data class AdminReport(
    val id: Int,
    val reason: String? = null,
    val details: String? = null,
    val createdAt: String? = null,
    val reviewedAt: String? = null,
    val reporter: User? = null,
    val reportsCount: Int = 1,
    val targetType: String? = null,
    /** check-in o usuario (+email) según `target_type`; null si ya no existe. */
    val target: JsonElement? = null,
) {
    /** Motivo traducible; null si no viene. Un motivo desconocido se muestra tal cual. */
    val reasonLabel: UiText? get() = ReportReason.of(reason)?.let { UiText.res(it.labelRes) } ?: reason?.takeIf { it.isNotBlank() }?.let { UiText.Raw(it) }

    /** El check-in reportado (null si el target es un usuario, ya no existe o no se pudo leer). */
    val checkin: Checkin? get() = decodeTarget(TARGET_CHECKIN) { apiJson.decodeFromJsonElement(Checkin.serializer(), it) }

    /** La persona reportada. */
    val user: AdminUser? get() = decodeTarget(TARGET_USER) { apiJson.decodeFromJsonElement(AdminUser.serializer(), it) }

    /** Autor del contenido: el dueño del check-in o la persona reportada (para "Banear"). */
    val authorUsername: String? get() = checkin?.user?.username ?: user?.username

    private fun <T> decodeTarget(type: String, decode: (JsonElement) -> T): T? {
        val t = target
        if (targetType != type || t == null || t is JsonNull || t !is JsonObject) return null
        return runCatching { decode(t) }.getOrNull()
    }

    companion object {
        const val TARGET_CHECKIN = "checkin"
        const val TARGET_USER = "user"
    }
}

/** Acción al revisar un reporte. */
enum class ReviewAction(val api: String, @StringRes val labelRes: Int) {
    Dismiss("dismiss", R.string.admin_action_dismiss),
    Remove("remove", R.string.admin_action_remove),
    Ban("ban", R.string.admin_action_ban);

    val label: String @Composable get() = stringResource(labelRes)
}

@Serializable
data class OkResult(val ok: Boolean = true)

/** Lo que se puede mostrar de contacto de un lugar, con su enlace. */
data class CafeLink(val label: String, val url: String)

object Claims {
    /** Mostrar "¿Es tu lugar? Reclámalo": sin dueño y sin solicitud pendiente ni aprobada. */
    fun canClaim(cafe: Cafe): Boolean =
        !cafe.claimed && cafe.owner == null && cafe.myClaim != ClaimStatus.PENDING && cafe.myClaim != ClaimStatus.APPROVED

    fun pending(cafe: Cafe): Boolean = cafe.myClaim == ClaimStatus.PENDING

    /** Teléfono con al menos 7 dígitos. */
    fun validPhone(phone: String): Boolean = phone.count { it.isDigit() } >= 7 && phone.trim().length <= CLAIM_PHONE_MAX

    /** El rol es obligatorio; el teléfono es opcional, pero si lo escribes debe parecer teléfono. */
    fun formValid(role: ClaimRole?, phone: String): Boolean = role != null && (phone.isBlank() || validPhone(phone))

    fun claimBody(role: ClaimRole, phone: String, message: String): JsonObject = buildJsonObject {
        put("role", role.api)
        phone.trim().takeIf { it.isNotEmpty() }?.let { put("contact_phone", it.take(CLAIM_PHONE_MAX)) }
        message.trim().takeIf { it.isNotEmpty() }?.let { put("message", it.take(CLAIM_MESSAGE_MAX)) }
    }

    /**
     * PATCH /v1/cafes/:id (dueño): manda todos los campos; los vacíos van como null para borrarlos.
     * El nombre no se puede vaciar.
     */
    fun editBody(name: String, address: String, description: String, website: String, instagram: String, phone: String): JsonObject = buildJsonObject {
        put("name", name.trim())
        put("address", address.trim().ifEmpty { null })
        put("description", description.trim().take(CAFE_DESCRIPTION_MAX).ifEmpty { null })
        put("website", website.trim().ifEmpty { null })
        put("instagram", instagram.trim().ifEmpty { null })
        put("phone", phone.trim().ifEmpty { null })
    }

    /** PATCH /v1/admin/cafes/:id. */
    fun adminEditBody(name: String, address: String, kind: Kind): JsonObject = buildJsonObject {
        put("name", name.trim())
        put("address", address.trim().ifEmpty { null })
        put("kind", kind.api)
    }

    /** "cafe.com" → "https://cafe.com". */
    fun websiteUrl(value: String?): String? {
        val v = value?.trim()?.takeIf { it.isNotEmpty() } ?: return null
        return if (v.startsWith("http://", true) || v.startsWith("https://", true)) v else "https://$v"
    }

    /** "@cafe", "cafe" o la URL → ("@cafe", "https://instagram.com/cafe"). */
    fun instagram(value: String?): CafeLink? {
        val v = value?.trim()?.takeIf { it.isNotEmpty() } ?: return null
        val handle = v.substringAfter("instagram.com/", v).trim('/', '@', ' ').substringBefore('/').substringBefore('?')
        if (handle.isEmpty()) return null
        return CafeLink("@$handle", "https://instagram.com/$handle")
    }

    /** Website sin el esquema para mostrar: "https://www.cafe.com/" → "www.cafe.com". */
    fun websiteLabel(value: String?): String? =
        websiteUrl(value)?.substringAfter("://")?.trimEnd('/')

    fun phoneUri(phone: String?): String? {
        val p = phone?.filter { it.isDigit() || it == '+' }?.takeIf { it.count(Char::isDigit) >= 3 } ?: return null
        return "tel:$p"
    }

    /** Enlaces de contacto que existen, en orden: web, Instagram, teléfono. */
    fun links(cafe: Cafe): List<CafeLink> = listOfNotNull(
        websiteUrl(cafe.website)?.let { CafeLink(websiteLabel(cafe.website)!!, it) },
        instagram(cafe.instagram),
        cafe.phone?.trim()?.takeIf { it.isNotEmpty() }?.let { p -> phoneUri(p)?.let { CafeLink(p, it) } },
    )

    /** "Lugar verificado · administrado por @x". */
    fun ownerLine(cafe: Cafe): UiText? {
        if (!cafe.claimed && cafe.owner == null) return null
        val who = cafe.owner?.username ?: return UiText.res(R.string.cafe_verified)
        return UiText.res(R.string.cafe_verified_by, who)
    }

    /** ¿Este check-in es del dueño del lugar? (badge "Dueño"). */
    fun isOwner(cafe: Cafe?, userId: Int): Boolean = cafe?.owner?.id == userId

    /** Badge "Dueño" en un check-in: `by_owner` del API o, si no viene, comparando con el dueño del lugar. */
    fun byOwner(checkin: Checkin, cafe: Cafe? = null): Boolean = checkin.byOwner == true || isOwner(cafe, checkin.user.id)
}
