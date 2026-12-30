package com.spotmybrew.app.data

import androidx.annotation.StringRes
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import com.spotmybrew.app.R
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

// El API responde en snake_case; el Json del ApiClient convierte a camelCase.

/**
 * Tipo de lugar (`kind` del API). Un valor desconocido o ausente cuenta como café
 * (el Json del ApiClient usa coerceInputValues para caer en el default).
 */
@Serializable
enum class Kind(val api: String, @StringRes val labelRes: Int, @StringRes val nounRes: Int, val drinks: List<String>) {
    // `drinks`: nombres que se mandan al API tal cual; "Otro" es el marcador de "escribir otra" (la UI lo traduce).
    @SerialName("coffee") Coffee("coffee", R.string.kind_coffee, R.string.kind_coffee_noun, listOf("Americano", "Latte", "Cappuccino", "Cold brew", "Otro")),
    @SerialName("beer") Beer("beer", R.string.kind_beer, R.string.kind_beer_noun, listOf("IPA", "Lager", "Stout", "Pale Ale", "Sour", "Otro"));

    /** "Café" / "Coffee" en el idioma de la pantalla. */
    val label: String @Composable get() = stringResource(labelRes)

    companion object {
        fun of(value: String?): Kind = if (value == "beer") Beer else Coffee
    }
}

@Serializable
data class User(
    val id: Int,
    val username: String? = null,
    val displayName: String? = null,
    val avatarUrl: String? = null,
    /** Contrato v12: la foto de perfil en grande. */
    val avatarFullUrl: String? = null,
    val checkinsCount: Int = 0,
    val cafesCount: Int = 0,
    val followingCount: Int = 0,
    val followersCount: Int = 0,
    val following: Boolean? = null,
    /** Si lo bloqueaste (solo viene con sesión y si no eres tú). */
    val blocked: Boolean? = null,
    /** Si esa persona te sigue (con sesión, en listas y búsquedas). */
    val followsYou: Boolean? = null,
    /** Id del follow en las listas de seguidores/siguiendo (cursor de `before`). */
    val followId: Int? = null,
    /** Contrato v10: cuenta privada (en todo user json). */
    @SerialName("private") val isPrivate: Boolean? = null,
    /** Contrato v10: "none" | "requested" | "following" (de ti hacia esa persona; con sesión y si no eres tú). */
    val followStatus: String? = null,
    /** Contrato v10: solo en GET /v1/users/:username, true si no puedes ver su contenido. */
    val locked: Boolean? = null,
    /** Contrato v10: solo en la respuesta de POST/DELETE …/follow ("following" | "requested" | "none"). */
    val status: String? = null,
) {
    val handle: String get() = username?.let { "@$it" } ?: "—"
    val privateAccount: Boolean get() = isPrivate == true
}

@Serializable
data class Me(
    val id: Int,
    val email: String,
    val username: String? = null,
    val displayName: String? = null,
    val needsUsername: Boolean = false,
    val followingCount: Int = 0,
    /** Avisos sin leer, para pintar la campana sin otra llamada. */
    val unreadNotifications: Int = 0,
    val avatarUrl: String? = null,
    /** Solo viene en GET /v1/me (contrato v5). Sin el campo, no eres admin. */
    val admin: Boolean = false,
    /** Contrato v6: idioma guardado en el API ("es", "en") y si aceptas comentarios en tus posts. */
    val locale: String? = null,
    val commentsEnabled: Boolean = false,
    val superadmin: Boolean = false,
    /** Contrato v7: conversaciones de la bandeja con mensajes sin leer (badge de Mensajes). */
    val unreadMessages: Int = 0,
    /** Contrato v8: tu link de invitación (null sin username) y cuántos se unieron con él. */
    val inviteUrl: String? = null,
    val invitedCount: Int? = null,
    /** Contrato v10: cuenta privada y solicitudes pendientes para seguirte. */
    @SerialName("private") val isPrivate: Boolean? = null,
    val pendingFollowRequests: Int? = null,
)

@Serializable
data class Cafe(
    val id: Int,
    /** Para la URL pública (`/cafeterias/<slug>`); null en respuestas viejas. */
    val slug: String? = null,
    val kind: Kind = Kind.Coffee,
    val placeId: String? = null,
    val name: String,
    val address: String? = null,
    val lat: Double,
    val lng: Double,
    val ratingAvg: Double? = null,
    val checkinsCount: Int = 0,
    val distanceM: Int? = null,
    /** Lugar en el ranking de su zona (null si todavía no entra). */
    val rank: Int? = null,
    val photoUrl: String? = null,
    val score: Double? = null,
    /** Si está en mis favoritos (solo con sesión). */
    val favorited: Boolean? = null,
    /** Ciudad para mostrar ("Phoenix") y país ("US"/"MX"). */
    val cityName: String? = null,
    val countryCode: String? = null,
    /** Contrato v5: el lugar tiene dueño aprobado. */
    val claimed: Boolean = false,
    val owner: User? = null,
    /** Mi solicitud para este lugar: "pending" | "approved" | "rejected" (solo con sesión). */
    val myClaim: String? = null,
    /** Soy el dueño o admin: puedo editar la ficha. */
    val canEdit: Boolean = false,
    val description: String? = null,
    val website: String? = null,
    val instagram: String? = null,
    val phone: String? = null,
    /** Contrato v11: @handle para mencionarlo ("cafe-imelda"). */
    val handle: String? = null,
)

/** Resultado de /v1/places. `id` es null si la cafetería todavía no está en nuestra base. */
@Serializable
data class Place(
    val id: Int? = null,
    val kind: Kind = Kind.Coffee,
    val placeId: String? = null,
    val name: String,
    val address: String? = null,
    val lat: Double,
    val lng: Double,
    val ratingAvg: Double? = null,
    val checkinsCount: Int = 0,
    val distanceM: Int? = null,
    /** "spotmybrew" (ya está en nuestra base) o "google" (resultado de Google Maps que no tenemos). */
    val sourceItem: String? = null,
    val favorited: Boolean? = null,
) {
    val key: String get() = placeId ?: "cafe-$id"

    /** De Google Maps y todavía no está en SpotMyBrew: se agrega con POST /v1/cafes/from_place. */
    val fromGoogle: Boolean get() = sourceItem == "google" || (id == null && placeId != null)
}

@Serializable
data class CheckinUser(val id: Int, val username: String? = null, val displayName: String? = null, val avatarUrl: String? = null)

@Serializable
data class CheckinCafe(val id: Int, val name: String, val ratingAvg: Double? = null, val kind: Kind = Kind.Coffee, val slug: String? = null, val handle: String? = null)

@Serializable
data class Checkin(
    val id: Int,
    /** Id opaco para links públicos (`?checkin=<publicId>`); null en respuestas viejas. */
    val publicId: String? = null,
    val rating: Double,
    val drink: String? = null,
    val drinkId: Int? = null,
    val note: String? = null,
    val photoUrl: String? = null,
    /** Contrato v12: todas sus fotos (la primera es la portada, `photo_url`) y cuándo se editó. */
    val photos: List<CheckinPhoto> = emptyList(),
    val editedAt: String? = null,
    val createdAt: String,
    val user: CheckinUser,
    val cafe: CheckinCafe,
    val likesCount: Int = 0,
    /** Si yo le di like (solo con sesión). */
    val liked: Boolean? = null,
    /** Contrato v5: el autor es el dueño del lugar (badge "Dueño"). */
    val byOwner: Boolean? = null,
    /** Contrato v6: comentarios (y si el autor los acepta) y reposts. */
    val commentsCount: Int = 0,
    val commentsEnabled: Boolean = false,
    val repostsCount: Int = 0,
    /** Si yo lo reposteé (solo con sesión). */
    val reposted: Boolean? = null,
    /** Feed "Para ti": id único del renglón, por qué sale y quién lo reposteó. */
    val feedId: String? = null,
    val feedReason: String? = null,
    val repostedBy: CheckinUser? = null,
    /** Contrato v11: @menciones de la nota. */
    val mentions: List<Mention> = emptyList(),
) {
    /** Llave estable para listas: el mismo check-in puede llegar como post y como repost en otras listas. */
    val rowKey: String get() = feedId ?: repostedBy?.let { "r${it.id}-$id" } ?: "c$id"

    /** Todas las fotos; con un API anterior, solo la portada. */
    val allPhotoUrls: List<String> get() = photos.map { it.url }.ifEmpty { listOfNotNull(photoUrl) }
}

/** Contrato v12: una foto de una calificación. El `id` se manda al editar para conservarla. */
@Serializable
data class CheckinPhoto(val id: String, val url: String)

/** PATCH /v1/checkins/:id */
@Serializable
data class CheckinEnvelope(val checkin: Checkin)

@Serializable
data class MapCenter(val lat: Double, val lng: Double)

/** GET /v1/cafes/map con lat/lng/radius_m: lugares dentro del radio (con o sin calificaciones) y `distance_m`. */
@Serializable
data class MapResponse(val items: List<Cafe>, val center: MapCenter? = null, val radiusM: Int? = null)

@Serializable
data class Page<T>(val items: List<T>, val nextBefore: Int? = null)

/** Feed con el nombre de la zona (scope=nearby): "Phoenix". "Para ti" pagina con `next_cursor` (opaco). */
@Serializable
data class FeedPage(val items: List<Checkin>, val nextBefore: Int? = null, val areaName: String? = null, val nextCursor: String? = null)

/** Ranking de la zona: lugares dentro de radius_km y el nombre de la zona más común. */
@Serializable
data class TopResponse(val items: List<Cafe>, val areaName: String? = null)

@Serializable
data class Items<T>(val items: List<T>)

@Serializable
data class AuthResponse(val token: String, val user: Me)

@Serializable
data class CheckinResult(val checkin: Checkin, val cafesCount: Int)

@Serializable
data class DirectUpload(val url: String, val headers: Map<String, String>)

@Serializable
data class UploadResponse(val signedId: String, val directUpload: DirectUpload)

@Serializable
data class ApiErrorBody(val error: String? = null, val code: String? = null)

/** Bebida del menú de un lugar. `category` es el `kind` del lugar. */
@Serializable
data class Drink(
    val id: Int,
    val name: String,
    val category: Kind = Kind.Coffee,
    val ratingAvg: Double? = null,
    val checkinsCount: Int = 0,
    /** Si esta bebida de este lugar está en mis favoritos (solo con sesión). */
    val favorited: Boolean? = null,
)

/** Resultado de /v1/drinks/search: la bebida y el lugar donde la sirven. */
@Serializable
data class DrinkHit(val drink: Drink, val cafe: Cafe)

/** Nombre de bebida comparable: minúsculas, sin acentos ni espacios de más (como el API). */
fun normalizeDrink(name: String): String =
    java.text.Normalizer.normalize(name.trim().lowercase(), java.text.Normalizer.Form.NFD)
        .replace(Regex("\\p{M}+"), "")
        .replace(Regex("\\s+"), " ")

/** Resultado de /v1/drinks/suggest (autocompletar). */
@Serializable
data class DrinkSuggestion(val name: String, val placesCount: Int = 0)

/** Lo que necesita la pantalla de estrellas: un lugar nuestro o uno de Google. */
data class RateTarget(val name: String, val address: String?, val cafeId: Int?, val placeId: String?, val kind: Kind = Kind.Coffee)

fun Place.toTarget() = RateTarget(name, address, id, placeId, kind)
fun Cafe.toTarget() = RateTarget(name, address, id, placeId, kind)

/** Respuesta de POST/DELETE /v1/checkins/:id/like. */
@Serializable
data class LikeResult(val liked: Boolean, val likesCount: Int)

/** Lo que originó un aviso de like: el check-in, su lugar y bebida. */
@Serializable
data class NotificationSubject(
    val type: String? = null,
    val id: Int? = null,
    val cafe: CheckinCafe? = null,
    val drink: String? = null,
    val rating: Double? = null,
    val photoUrl: String? = null,
    /** Aviso "claim": nombre, tipo y estado ("approved" | "rejected") del lugar reclamado. */
    val name: String? = null,
    val kind: Kind? = null,
    val status: String? = null,
    /** Aviso "comment" (contrato v6): el comentario. */
    val comment: NotificationComment? = null,
    /** Aviso "mention" (contrato v11): la nota de la calificación y, si mencionaron un lugar tuyo, cuál. */
    val note: String? = null,
    val mentionedPlace: MentionedPlace? = null,
)

@Serializable
data class MentionedPlace(val slug: String? = null, val handle: String? = null, val name: String? = null)

@Serializable
data class NotificationComment(val id: Int? = null, val body: String? = null)

/** Aviso dentro de la app. `kind` queda como texto: los que no conocemos se ignoran. */
@Serializable
data class AppNotification(
    val id: Int,
    val kind: String,
    val createdAt: String,
    val read: Boolean = false,
    val actor: User? = null,
    val subject: NotificationSubject? = null,
    /** Contrato v10, en `follow_request`: la solicitud que contestan Aceptar / Rechazar (null = ya resuelta). */
    val followRequestId: Int? = null,
)

@Serializable
data class NotificationsPage(val items: List<AppNotification>, val nextBefore: Int? = null, val unreadCount: Int = 0)

@Serializable
data class UnreadCount(val unreadCount: Int = 0)

/** POST/DELETE de favoritos. */
@Serializable
data class FavoriteResult(val favorited: Boolean)

/** Bebida favorita: la bebida de un lugar específico. */
@Serializable
data class FavoriteDrink(val drink: Drink, val cafe: Cafe, val favoritedAt: String? = null)

/** GET /v1/me/favorites sin type: los primeros 30 de cada uno. */
@Serializable
data class Favorites(val cafes: List<Cafe> = emptyList(), val drinks: List<FavoriteDrink> = emptyList())

/** Respuesta de POST/DELETE /v1/checkins/:id/repost. */
@Serializable
data class RepostResult(val reposted: Boolean, val repostsCount: Int)

/** Comentario de un check-in. `can_delete` solo viene con sesión. */
@Serializable
data class Comment(
    val id: Int,
    val body: String,
    val createdAt: String,
    val user: CheckinUser? = null,
    val canDelete: Boolean = false,
    /** Contrato v12: es tuyo y se puede corregir; cuándo se editó. */
    val canEdit: Boolean = false,
    val editedAt: String? = null,
    /** Contrato v11: @menciones del texto. */
    val mentions: List<Mention> = emptyList(),
)

@Serializable
data class CommentsPage(val items: List<Comment> = emptyList(), val nextBefore: Int? = null)

/** Qué avisos push quiere recibir (todo prendido si el API no manda la llave). */
@Serializable
data class PushPrefs(
    val follow: Boolean = true,
    val like: Boolean = true,
    val comment: Boolean = true,
    val repost: Boolean = true,
    val friendPost: Boolean = true,
    val claim: Boolean = true,
    /** Contrato v7: mensajes del chat. */
    val message: Boolean = true,
    /** Contrato v8: alguien se unió con tu invitación (grupo de "follow"). */
    val inviteJoined: Boolean = true,
    /** Contrato v9: "Lugares cerca de ti". Apagado por defecto: si no viene, cuenta como apagado. */
    val nearby: Boolean = false,
    /** Contrato v10: solicitudes para seguirte y solicitudes aceptadas. */
    val followRequest: Boolean = true,
    /** Contrato v11: te mencionaron (o a tu lugar). */
    val mention: Boolean = true,
)

/** GET/PATCH /v1/me/settings. */
@Serializable
data class UserSettings(
    val locale: String? = null,
    val commentsEnabled: Boolean = false,
    val push: PushPrefs = PushPrefs(),
)
