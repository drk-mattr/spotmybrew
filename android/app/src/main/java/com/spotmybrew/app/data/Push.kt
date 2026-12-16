package com.spotmybrew.app.data

import androidx.annotation.StringRes
import com.spotmybrew.app.R
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonObject

/** A qué pantalla lleva un push (o un aviso): `target` del payload. */
sealed interface PushTarget {
    /** Check-in: abre su pantalla (si es un comentario, baja a los comentarios). `cafeId`: "Ver el lugar" si ya no está. */
    data class Checkin(val id: Int, val openComments: Boolean = false, val cafeId: Int? = null) : PushTarget
    data class User(val username: String) : PushTarget
    data class Cafe(val id: Int) : PushTarget
    /** Contrato v7: un mensaje del chat abre la conversación. */
    data class Conversation(val id: Int) : PushTarget
    /** Contrato v9: "¿Sigues en…?" abre Calificar con el lugar ya puesto. */
    data class Rate(val cafeId: Int, val name: String, val kind: Kind) : PushTarget
    /** Contrato v10: "@x quiere seguirte" abre tus solicitudes. */
    data object FollowRequests : PushTarget
}

object Push {
    /** Extras del intent al tocar la notificación (los mismos que manda FCM en `data`). */
    const val EXTRA_PREFIX = "smb_"

    /** Canales: uno por tipo para que el usuario los apague desde Android si quiere. */
    data class Channel(val id: String, @StringRes val name: Int)

    val channels = listOf(
        Channel("social", R.string.push_channel_social),
        Channel("friends", R.string.push_channel_friends),
        Channel("places", R.string.push_channel_places),
        Channel("messages", R.string.push_channel_messages),
        // Contrato v9: avisos locales de "Lugares cerca de ti".
        Channel(NEARBY_CHANNEL, R.string.push_channel_nearby),
    )

    const val NEARBY_CHANNEL = "nearby"

    /** `kind` del push de un mensaje del chat. */
    const val MESSAGE = "message"

    fun channelFor(kind: String?): String = when (kind) {
        Notifications.FRIEND_POST -> "friends"
        Notifications.CLAIM -> "places"
        MESSAGE -> "messages"
        else -> "social"
    }

    /** Switches de Configuración → Notificaciones, en orden. `key` es la llave de `push` en /v1/me/settings. */
    data class Pref(val key: String, @StringRes val label: Int)

    val prefs = listOf(
        Pref("follow", R.string.settings_push_follow),
        Pref("invite_joined", R.string.settings_push_invite_joined),
        Pref("follow_request", R.string.settings_push_follow_request),
        Pref("like", R.string.settings_push_like),
        Pref("comment", R.string.settings_push_comment),
        Pref("mention", R.string.settings_push_mention),
        Pref("repost", R.string.settings_push_repost),
        Pref("friend_post", R.string.settings_push_friend_post),
        Pref("claim", R.string.settings_push_claim),
        Pref("message", R.string.settings_push_message),
    )

    fun isOn(prefs: PushPrefs, key: String): Boolean = when (key) {
        "follow" -> prefs.follow
        "like" -> prefs.like
        "comment" -> prefs.comment
        "mention" -> prefs.mention
        "repost" -> prefs.repost
        "friend_post" -> prefs.friendPost
        "claim" -> prefs.claim
        "message" -> prefs.message
        "invite_joined" -> prefs.inviteJoined
        "follow_request" -> prefs.followRequest
        "nearby" -> prefs.nearby
        else -> false
    }

    fun with(prefs: PushPrefs, key: String, on: Boolean): PushPrefs = when (key) {
        "follow" -> prefs.copy(follow = on)
        "like" -> prefs.copy(like = on)
        "comment" -> prefs.copy(comment = on)
        "mention" -> prefs.copy(mention = on)
        "repost" -> prefs.copy(repost = on)
        "friend_post" -> prefs.copy(friendPost = on)
        "claim" -> prefs.copy(claim = on)
        "message" -> prefs.copy(message = on)
        "invite_joined" -> prefs.copy(inviteJoined = on)
        "follow_request" -> prefs.copy(followRequest = on)
        "nearby" -> prefs.copy(nearby = on)
        else -> prefs
    }

    /**
     * `data` del push → pantalla. Acepta `target` como JSON (`{"type":"checkin","id":5}`) o plano
     * (`target_type`, `target_id`, `target_username`), porque FCM solo manda strings en `data`.
     */
    fun target(data: Map<String, String?>): PushTarget? {
        val kind = data["kind"]
        // Contrato v10: una solicitud para seguirte abre la lista de solicitudes.
        if (kind == Notifications.FOLLOW_REQUEST) return PushTarget.FollowRequests
        val json = data["target"]?.let { runCatching { apiJson.parseToJsonElement(it).jsonObject }.getOrNull() }
        val type = json.str("type") ?: data["target_type"]
        val id = json.int("id") ?: data["target_id"]?.trim()?.toIntOrNull()
        val username = json.str("username") ?: data["target_username"]
        val cafeId = json.int("cafe_id") ?: data["cafe_id"]?.trim()?.toIntOrNull()
        return when (type) {
            "checkin" -> id?.let {
                val commentId = json.int("comment_id")
                PushTarget.Checkin(it, openComments = kind == Notifications.COMMENT || (kind == Notifications.MENTION && commentId != null), cafeId = cafeId)
            }
            "user" -> username?.takeIf { it.isNotBlank() }?.let { PushTarget.User(it) }
            "cafe" -> id?.let { PushTarget.Cafe(it) }
            "conversation" -> (id ?: data["conversation_id"]?.trim()?.toIntOrNull())?.let { PushTarget.Conversation(it) }
            "rate" -> {
                val name = json.str("name") ?: data["target_name"]
                if (id != null && !name.isNullOrBlank()) PushTarget.Rate(id, name, Kind.of(json.str("kind") ?: data["target_kind"])) else null
            }
            else -> if (kind == MESSAGE) data["conversation_id"]?.trim()?.toIntOrNull()?.let { PushTarget.Conversation(it) } else null
        }
    }

    /** Lo mismo desde un aviso in-app (tocar la fila). */
    fun target(n: AppNotification): PushTarget? = when (n.kind) {
        Notifications.FOLLOW, Notifications.INVITE_JOINED, Notifications.FOLLOW_REQUEST, Notifications.FOLLOW_ACCEPTED ->
            n.actor?.username?.let { PushTarget.User(it) }
        Notifications.CLAIM -> n.subject?.id?.let { PushTarget.Cafe(it) }
        Notifications.COMMENT -> n.subject?.id?.let { PushTarget.Checkin(it, openComments = true, cafeId = n.subject.cafe?.id) }
        Notifications.MENTION -> n.subject?.id?.let { PushTarget.Checkin(it, openComments = n.subject.comment != null, cafeId = n.subject.cafe?.id) }
        Notifications.LIKE, Notifications.REPOST, Notifications.FRIEND_POST ->
            n.subject?.id?.let { PushTarget.Checkin(it, cafeId = n.subject.cafe?.id) } ?: n.subject?.cafe?.id?.let { PushTarget.Cafe(it) }
        else -> null
    }

    /**
     * Pantalla previa al permiso de notificaciones: una sola vez, ya dentro de la app (también para quien ya
     * tenía sesión desde 1.2), si hay Firebase, Android pide el permiso (13+), no está concedido y no lo negó
     * para siempre.
     */
    fun shouldOfferPermission(
        available: Boolean,
        alreadyShown: Boolean,
        needsPermission: Boolean,
        granted: Boolean,
        deniedPermanently: Boolean,
    ): Boolean = available && !alreadyShown && needsPermission && !granted && !deniedPermanently

    /**
     * Android no dice directo si se negó "para siempre": si ya se pidió alguna vez, sigue sin concederse y
     * no toca explicar (shouldShowRequestPermissionRationale = false), el sistema ya no muestra el diálogo.
     */
    fun deniedPermanently(requestedBefore: Boolean, granted: Boolean, showRationale: Boolean): Boolean =
        requestedBefore && !granted && !showRationale

    private fun JsonObject?.str(key: String): String? = (this?.get(key) as? JsonPrimitive)?.contentOrNull
    private fun JsonObject?.int(key: String): Int? = (this?.get(key) as? JsonPrimitive)?.let { it.intOrNull ?: it.contentOrNull?.toIntOrNull() }
}
