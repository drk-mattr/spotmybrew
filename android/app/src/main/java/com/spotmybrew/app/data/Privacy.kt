package com.spotmybrew.app.data

import androidx.annotation.StringRes
import com.spotmybrew.app.R
import kotlinx.serialization.Serializable

// Contrato v10: cuenta privada, solicitudes para seguir, cuentas bloqueadas y "volver arriba".

/** De ti hacia esa persona. */
enum class FollowStatus(val api: String) {
    None("none"), Requested("requested"), Following("following");

    companion object {
        fun of(value: String?): FollowStatus? = entries.firstOrNull { it.api == value }

        /** `follow_status` si viene; si no (API viejo), `following`. */
        fun of(user: User): FollowStatus = of(user.followStatus) ?: if (user.following == true) Following else None

        /**
         * Respuesta de POST/DELETE …/follow: `status` manda; si no viene, `follow_status` o `following`; y si
         * tampoco, lo que se pidió (`on` = seguir).
         */
        fun result(user: User?, on: Boolean): FollowStatus =
            of(user?.status) ?: of(user?.followStatus) ?: user?.following?.let { if (it) Following else None } ?: if (on) Following else None

        /** Lo que se pinta antes de que conteste el API: a una cuenta privada, "Solicitado". */
        fun optimistic(user: User, on: Boolean): FollowStatus = when {
            !on -> None
            user.privateAccount -> Requested
            else -> Following
        }
    }
}

/** Lo que dice el botón de seguir en cada estado. */
enum class FollowButtonState(@StringRes val label: Int, val filled: Boolean) {
    Follow(R.string.people_follow, true),
    FollowBack(R.string.notif_follow_back, true),
    Requested(R.string.privacy_requested, false),
    Following(R.string.people_following, false);

    companion object {
        fun of(status: FollowStatus, followBack: Boolean): FollowButtonState = when (status) {
            FollowStatus.Following -> Following
            FollowStatus.Requested -> Requested
            FollowStatus.None -> if (followBack) FollowBack else Follow
        }
    }
}

/** Qué hace tocar el botón: seguir directo, cancelar la solicitud directo, o confirmar dejar de seguir. */
enum class FollowTap { Follow, CancelRequest, ConfirmUnfollow }

fun FollowButtonState.tap(): FollowTap = when (this) {
    FollowButtonState.Following -> FollowTap.ConfirmUnfollow
    FollowButtonState.Requested -> FollowTap.CancelRequest
    else -> FollowTap.Follow
}

/** Una solicitud para seguir tu cuenta privada (GET /v1/me/follow_requests). */
@Serializable
data class FollowRequest(val id: Int, val user: User, val createdAt: String? = null)

/** Una cuenta que bloqueaste (GET /v1/me/blocks). */
@Serializable
data class BlockedAccount(val user: User, val blockedAt: String? = null)

/** Páginas con `next_before` (solicitudes y bloqueados). */
@Serializable
data class FollowRequestsPage(val items: List<FollowRequest> = emptyList(), val nextBefore: Int? = null)

@Serializable
data class BlocksPage(val items: List<BlockedAccount> = emptyList(), val nextBefore: Int? = null)

/** POST /v1/me/follow_requests/:id/approve → `{ ok, user }`. */
@Serializable
data class ApproveResult(val ok: Boolean = true, val user: User? = null)

object PrivacyRules {
    const val PRIVATE_ACCOUNT_CODE = "private_account"

    /**
     * ¿Se ve el candado en lugar de las pestañas? Nunca en tu perfil. Si el API dijo `locked` o contestó 403
     * `private_account` a sus posts. En listas (sin `locked`): privada y no la sigues.
     */
    fun isLocked(user: User, isMe: Boolean, lockedByServer: Boolean = false): Boolean {
        if (isMe) return false
        if (lockedByServer) return true
        user.locked?.let { return it }
        return user.privateAccount && FollowStatus.of(user) != FollowStatus.Following
    }

    /** ¿Las listas de seguidores/siguiendo se pueden abrir? (con candado no). */
    fun canOpenFollows(user: User, isMe: Boolean, lockedByServer: Boolean = false): Boolean =
        user.blocked != true && !isLocked(user, isMe, lockedByServer)

    /** Al apagar "Cuenta privada": confirmar solo si hay solicitudes pendientes (se aprobarán todas). */
    fun confirmMakingPublic(turningOn: Boolean, pending: Int): Boolean = !turningOn && pending > 0

    /** "Solicitudes (N)" arriba de los avisos y en Configuración: solo si hay pendientes. */
    fun showRequestsEntry(pending: Int): Boolean = pending > 0

    /** Error del API con `code: "private_account"` (403). */
    fun isPrivateAccountError(code: Int, body: String?): Boolean =
        code == 403 && body != null && body.contains("\"$PRIVATE_ACCOUNT_CODE\"")
}

/** Tocar otra vez la pestaña activa (como en iOS). */
enum class TabReselect {
    /** Hay pantallas empujadas: regresar a la raíz de la pestaña. */
    PopToRoot,
    /** Ya en la raíz: subir hasta arriba (Inicio y Perfil además recargan). */
    ScrollToTop,
    /** Otra pestaña: solo cambiar. */
    Switch;

    companion object {
        /** `pushed` = la pantalla actual no es la raíz de esa pestaña. */
        fun of(tab: String, active: String, pushed: Boolean): TabReselect = when {
            tab != active -> Switch
            pushed -> PopToRoot
            else -> ScrollToTop
        }

        /** Al subir: Inicio y Perfil recargan; las demás solo suben. */
        fun refreshes(tab: String): Boolean = tab == "inicio" || tab == "perfil"
    }
}
