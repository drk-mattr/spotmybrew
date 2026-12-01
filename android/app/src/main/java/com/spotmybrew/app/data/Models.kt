package com.spotmybrew.app.data

import kotlinx.serialization.Serializable

// El API responde en snake_case; el Json del ApiClient convierte a camelCase.

@Serializable
data class User(
    val id: Int,
    val username: String? = null,
    val displayName: String? = null,
    val avatarUrl: String? = null,
    val checkinsCount: Int = 0,
    val cafesCount: Int = 0,
    val followingCount: Int = 0,
    val followersCount: Int = 0,
    val following: Boolean? = null,
) {
    val handle: String get() = username?.let { "@$it" } ?: "Alguien"
}

@Serializable
data class Me(
    val id: Int,
    val email: String,
    val username: String? = null,
    val displayName: String? = null,
    val needsUsername: Boolean = false,
    val followingCount: Int = 0,
)

@Serializable
data class Cafe(
    val id: Int,
    val placeId: String? = null,
    val name: String,
    val address: String? = null,
    val lat: Double,
    val lng: Double,
    val ratingAvg: Double? = null,
    val checkinsCount: Int = 0,
    val distanceM: Int? = null,
    /** Lugar en el ranking de Tijuana (null si todavía no entra). */
    val rank: Int? = null,
    val photoUrl: String? = null,
)

/** Resultado de /v1/places. `id` es null si la cafetería todavía no está en nuestra base. */
@Serializable
data class Place(
    val id: Int? = null,
    val placeId: String? = null,
    val name: String,
    val address: String? = null,
    val lat: Double,
    val lng: Double,
    val ratingAvg: Double? = null,
    val checkinsCount: Int = 0,
    val distanceM: Int? = null,
) {
    val key: String get() = placeId ?: "cafe-$id"
}

@Serializable
data class CheckinUser(val id: Int, val username: String? = null, val displayName: String? = null, val avatarUrl: String? = null)

@Serializable
data class CheckinCafe(val id: Int, val name: String, val ratingAvg: Double? = null)

@Serializable
data class Checkin(
    val id: Int,
    val rating: Double,
    val drink: String? = null,
    val note: String? = null,
    val photoUrl: String? = null,
    val createdAt: String,
    val user: CheckinUser,
    val cafe: CheckinCafe,
)

@Serializable
data class Page<T>(val items: List<T>, val nextBefore: Int? = null)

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
data class ApiErrorBody(val error: String? = null)

/** Lo que necesita la pantalla de estrellas: una cafetería nuestra o un lugar de Google. */
data class RateTarget(val name: String, val address: String?, val cafeId: Int?, val placeId: String?)

fun Place.toTarget() = RateTarget(name, address, id, placeId)
fun Cafe.toTarget() = RateTarget(name, address, id, placeId)
