package com.spotmybrew.app.data

import kotlinx.serialization.json.JsonArray
import android.util.Base64
import com.spotmybrew.app.BuildConfig
import com.spotmybrew.app.R
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonNamingStrategy
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import okhttp3.MediaType
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.RequestBody
import okio.BufferedSink
import java.util.concurrent.TimeUnit
import okhttp3.OkHttpClient
import okhttp3.Request
import retrofit2.HttpException
import retrofit2.Retrofit
import retrofit2.converter.kotlinx.serialization.asConverterFactory
import retrofit2.http.Body
import retrofit2.http.DELETE
import retrofit2.http.GET
import retrofit2.http.HTTP
import retrofit2.http.PATCH
import retrofit2.http.POST
import retrofit2.http.Path
import retrofit2.http.Query
import java.security.MessageDigest

interface SpotMyBrewApi {
    @POST("v1/auth/code") suspend fun requestCode(@Body body: JsonObject): retrofit2.Response<Unit>
    @POST("v1/auth/verify") suspend fun verify(@Body body: JsonObject): AuthResponse
    @DELETE("v1/auth/session") suspend fun logout(): retrofit2.Response<Unit>
    @GET("v1/me") suspend fun me(): Me
    @PATCH("v1/me") suspend fun updateMe(@Body body: JsonObject): Me
    /** scope = for_you (con `cursor`) | friends | nearby (con lat/lng) | city (sin ubicación, como antes). */
    @GET("v1/feed") suspend fun feed(
        @Query("scope") scope: String,
        @Query("before") before: Int?,
        @Query("lat") lat: Double? = null,
        @Query("lng") lng: Double? = null,
        @Query("cursor") cursor: String? = null,
    ): FeedPage
    @GET("v1/places/nearby") suspend fun nearby(@Query("lat") lat: Double, @Query("lng") lng: Double, @Query("kind") kind: String? = null): Items<Place>
    @GET("v1/places/search") suspend fun search(@Query("q") q: String, @Query("lat") lat: Double?, @Query("lng") lng: Double?, @Query("kind") kind: String? = null): Items<Place>
    @POST("v1/cafes") suspend fun addCafe(@Body body: JsonObject): Cafe
    /** Crea el lugar desde Google Maps (o regresa el existente). No pide ubicación. */
    @POST("v1/cafes/from_place") suspend fun cafeFromPlace(@Body body: JsonObject): Cafe
    @GET("v1/cafes/{id}") suspend fun cafe(@Path("id") id: Int, @Query("lat") lat: Double? = null, @Query("lng") lng: Double? = null): Cafe
    @GET("v1/cafes/{id}/checkins") suspend fun cafeCheckins(@Path("id") id: Int): Page<Checkin>
    /** Ranking por tipo dentro de `radius_km` de lat/lng (sin ubicación: Tijuana); sin `kind` el API regresa café. */
    @GET("v1/cafes/top") suspend fun top(
        @Query("kind") kind: String,
        @Query("lat") lat: Double? = null,
        @Query("lng") lng: Double? = null,
        @Query("radius_km") radiusKm: Int? = null,
    ): TopResponse
    /** Mapa con radio: todos los lugares a `radiusM` del centro, ordenados por distancia (máx. 500). */
    @GET("v1/cafes/map") suspend fun map(
        @Query("lat") lat: Double,
        @Query("lng") lng: Double,
        @Query("radius_m") radiusM: Int,
        @Query("kind") kind: String? = null,
    ): MapResponse
    @GET("v1/cafes/{id}/drinks") suspend fun cafeDrinks(@Path("id") id: Int): Items<Drink>
    @GET("v1/drinks/suggest") suspend fun drinkSuggest(@Query("q") q: String?, @Query("kind") kind: String? = null): Items<DrinkSuggestion>
    @GET("v1/drinks/search") suspend fun drinkSearch(
        @Query("q") q: String,
        @Query("kind") kind: String? = null,
        @Query("lat") lat: Double? = null,
        @Query("lng") lng: Double? = null,
    ): Items<DrinkHit>
    @GET("v1/users/{username}") suspend fun user(@Path("username") username: String): User
    /** Contrato v6: sin `before` mezcla check-ins y reposts y pagina con `cursor`/`next_cursor` (también trae `next_before`). */
    @GET("v1/users/{username}/checkins") suspend fun userCheckins(
        @Path("username") username: String,
        @Query("before") before: Int? = null,
        @Query("cursor") cursor: String? = null,
    ): FeedPage
    @POST("v1/users/{username}/follow") suspend fun follow(@Path("username") username: String): User
    @DELETE("v1/users/{username}/follow") suspend fun unfollow(@Path("username") username: String): User
    @POST("v1/users/{username}/block") suspend fun block(@Path("username") username: String): User
    @DELETE("v1/users/{username}/block") suspend fun unblock(@Path("username") username: String): User
    /** Contrato v11: autocompletado de @menciones (personas y lugares). */
    @GET("v1/mentions/suggestions") suspend fun mentionSuggestions(@Query("q") q: String): Items<MentionSuggestion>
    @GET("v1/users/search") suspend fun searchUsers(@Query("q") q: String, @Query("limit") limit: Int = 20): Items<User>
    @GET("v1/users/{username}/followers") suspend fun followers(@Path("username") username: String, @Query("q") q: String?, @Query("before") before: Int?): Page<User>
    @GET("v1/users/{username}/following") suspend fun followingList(@Path("username") username: String, @Query("q") q: String?, @Query("before") before: Int?): Page<User>
    /** Quita a esa persona de MIS seguidores. */
    @DELETE("v1/users/{username}/follower") suspend fun removeFollower(@Path("username") username: String): retrofit2.Response<Unit>
    @POST("v1/checkins/{id}/like") suspend fun like(@Path("id") id: Int): LikeResult
    @DELETE("v1/checkins/{id}/like") suspend fun unlike(@Path("id") id: Int): LikeResult
    @GET("v1/checkins/{id}/likes") suspend fun likes(@Path("id") id: Int, @Query("before") before: Int?): Page<User>
    @POST("v1/cafes/{id}/favorite") suspend fun favoriteCafe(@Path("id") id: Int): FavoriteResult
    @DELETE("v1/cafes/{id}/favorite") suspend fun unfavoriteCafe(@Path("id") id: Int): FavoriteResult
    @POST("v1/drinks/{id}/favorite") suspend fun favoriteDrink(@Path("id") id: Int): FavoriteResult
    @DELETE("v1/drinks/{id}/favorite") suspend fun unfavoriteDrink(@Path("id") id: Int): FavoriteResult
    /** Sin `type`: { cafes, drinks } con los primeros 30 de cada uno. */
    @GET("v1/me/favorites") suspend fun favorites(@Query("lat") lat: Double? = null, @Query("lng") lng: Double? = null): Favorites
    @GET("v1/notifications") suspend fun notifications(@Query("before") before: Int?): NotificationsPage
    @GET("v1/notifications/unread_count") suspend fun unreadCount(): UnreadCount
    /** Sin `ids` marca todas. */
    @POST("v1/notifications/read") suspend fun markRead(@Body body: JsonObject): UnreadCount
    /** Contrato v12: borrar un aviso, o todos hasta `up_to` (los que lleguen mientras tanto se quedan). */
    @DELETE("v1/notifications/{id}") suspend fun deleteNotification(@Path("id") id: Int): UnreadCount
    @DELETE("v1/notifications") suspend fun deleteNotifications(@Query("up_to") upTo: Int): UnreadCount
    @POST("v1/reports") suspend fun report(@Body body: JsonObject): ReportResult
    /** Elimina la cuenta; el API pide {"confirm":"ELIMINAR"} en el cuerpo del DELETE. */
    @HTTP(method = "DELETE", path = "v1/me", hasBody = true) suspend fun deleteMe(@Body body: JsonObject): retrofit2.Response<Unit>
    @POST("v1/uploads") suspend fun upload(@Body body: JsonObject): UploadResponse
    @POST("v1/checkins") suspend fun createCheckin(@Body body: JsonObject): CheckinResult
    @PATCH("v1/checkins/{id}") suspend fun updateCheckin(@Path("id") id: Int, @Body body: JsonObject): CheckinEnvelope

    // Contrato v6: configuración, dispositivos para push, comentarios y reposts.
    @GET("v1/me/settings") suspend fun settings(): UserSettings
    @PATCH("v1/me/settings") suspend fun updateSettings(@Body body: JsonObject): UserSettings
    @POST("v1/devices") suspend fun registerDevice(@Body body: JsonObject): retrofit2.Response<Unit>
    @DELETE("v1/devices/{token}") suspend fun unregisterDevice(@Path("token") token: String): retrofit2.Response<Unit>
    /** Una calificación (público; mismo JSON que los feeds). 404 si se borró, está bloqueada o el autor baneado. */
    @GET("v1/checkins/{id}") suspend fun checkin(@Path("id") id: Int): Checkin
    /** Links públicos: el API acepta el slug del lugar o el public_id de la calificación (o el id numérico). */
    @GET("v1/cafes/{id}") suspend fun cafeByRef(@Path("id") ref: String): Cafe
    @GET("v1/checkins/{id}") suspend fun checkinByRef(@Path("id") ref: String): Checkin
    /** Links cortos (spotmybrew.com/s/<code>): crear uno al compartir y abrirlo (cuenta el clic). */
    @POST("v1/links") suspend fun createShortLink(@Body body: JsonObject): ShortLink
    @POST("v1/links/{code}/open") suspend fun openShortLink(@Path("code") code: String, @Body body: JsonObject): ShortLink
    @GET("v1/checkins/{id}/comments") suspend fun comments(@Path("id") id: Int, @Query("before") before: Int?): CommentsPage
    @POST("v1/checkins/{id}/comments") suspend fun addComment(@Path("id") id: Int, @Body body: JsonObject): Comment
    @PATCH("v1/comments/{id}") suspend fun editComment(@Path("id") id: Int, @Body body: JsonObject): Comment
    @DELETE("v1/comments/{id}") suspend fun deleteComment(@Path("id") id: Int): retrofit2.Response<Unit>
    @POST("v1/checkins/{id}/repost") suspend fun repost(@Path("id") id: Int): RepostResult
    @DELETE("v1/checkins/{id}/repost") suspend fun unrepost(@Path("id") id: Int): RepostResult

    // Contrato v5: reclamar un lugar y editarlo (dueño).
    @POST("v1/cafes/{id}/claim") suspend fun claimCafe(@Path("id") id: Int, @Body body: JsonObject): Claim
    @PATCH("v1/cafes/{id}") suspend fun updateCafe(@Path("id") id: Int, @Body body: JsonObject): Cafe

    // Contrato v5: admin (403 si no eres admin).
    @GET("v1/admin/summary") suspend fun adminSummary(): AdminSummary
    @GET("v1/admin/reports") suspend fun adminReports(@Query("status") status: String, @Query("before") before: Int?): Page<AdminReport>
    @POST("v1/admin/reports/{id}/review") suspend fun adminReview(@Path("id") id: Int, @Body body: JsonObject): OkResult
    @DELETE("v1/admin/checkins/{id}") suspend fun adminDeleteCheckin(@Path("id") id: Int): retrofit2.Response<Unit>
    @DELETE("v1/admin/cafes/{id}") suspend fun adminDeleteCafe(@Path("id") id: Int): retrofit2.Response<Unit>
    @PATCH("v1/admin/cafes/{id}") suspend fun adminUpdateCafe(@Path("id") id: Int, @Body body: JsonObject): Cafe
    @GET("v1/admin/users") suspend fun adminUsers(@Query("q") q: String?, @Query("before") before: Int?): Page<AdminUser>
    @POST("v1/admin/users/{username}/ban") suspend fun adminBan(@Path("username") username: String): OkResult
    @DELETE("v1/admin/users/{username}/ban") suspend fun adminUnban(@Path("username") username: String): OkResult
    @DELETE("v1/admin/users/{username}") suspend fun adminDeleteUser(@Path("username") username: String): retrofit2.Response<Unit>
    @GET("v1/admin/claims") suspend fun adminClaims(@Query("status") status: String, @Query("before") before: Int?): Page<Claim>
    @POST("v1/admin/claims/{id}/approve") suspend fun adminApproveClaim(@Path("id") id: Int): Claim
    @POST("v1/admin/claims/{id}/reject") suspend fun adminRejectClaim(@Path("id") id: Int, @Body body: JsonObject): Claim

    // Contrato v7 §2: chat (los cuerpos los arma ChatBodies) y compartir posts.
    @GET("v1/conversations") suspend fun conversations(@Query("folder") folder: String, @Query("cursor") cursor: String? = null): ConversationsPage
    @GET("v1/conversations/unread_count") suspend fun chatUnread(): UnreadFolders
    @GET("v1/conversations/{id}") suspend fun conversation(@Path("id") id: Int): Conversation
    /** 1 id = direct (find-or-create, 200 si ya existía); 2+ = grupo nuevo (201). */
    @POST("v1/conversations") suspend fun createConversation(@Body body: JsonObject): Conversation
    @PATCH("v1/conversations/{id}") suspend fun updateConversation(@Path("id") id: Int, @Body body: JsonObject): Conversation
    @POST("v1/conversations/{id}/members") suspend fun addMembers(@Path("id") id: Int, @Body body: JsonObject): Conversation
    /** Un admin saca a alguien, o tú te sales (con tu @usuario). */
    @DELETE("v1/conversations/{id}/members/{username}") suspend fun removeMember(@Path("id") id: Int, @Path("username") username: String): retrofit2.Response<Unit>
    @GET("v1/conversations/{id}/messages") suspend fun messages(@Path("id") id: Int, @Query("before") before: Int? = null): MessagesPage
    @POST("v1/conversations/{id}/messages") suspend fun sendMessage(@Path("id") id: Int, @Body body: JsonObject): ChatMessage
    @DELETE("v1/messages/{id}") suspend fun deleteMessage(@Path("id") id: Int): retrofit2.Response<Unit>
    @POST("v1/conversations/{id}/read") suspend fun markConversationRead(@Path("id") id: Int, @Body body: JsonObject): ReadResult
    @POST("v1/checkins/{id}/share") suspend fun shareCheckin(@Path("id") id: Int, @Body body: JsonObject): ShareResult

    // Contrato v7 §3: stories (todo con sesión; el Archivo es de las Notas del API).
    /** Rail de Inicio: tú, gente que sigues y (con lat/lng) gente de cerca. */
    @GET("v1/stories") suspend fun storyRail(@Query("lat") lat: Double? = null, @Query("lng") lng: Double? = null): StoryRail
    @GET("v1/users/{username}/stories") suspend fun userStories(@Path("username") username: String): Items<Story>
    @GET("v1/stories/{id}") suspend fun story(@Path("id") id: Int): Story
    @POST("v1/stories") suspend fun createStory(@Body body: JsonObject): Story
    @DELETE("v1/stories/{id}") suspend fun deleteStory(@Path("id") id: Int): retrofit2.Response<Unit>
    @POST("v1/stories/{id}/view") suspend fun markStoryViewed(@Path("id") id: Int): retrofit2.Response<Unit>
    @GET("v1/stories/{id}/viewers") suspend fun storyViewers(@Path("id") id: Int, @Query("before") before: Int? = null): StoryViewersPage
    @POST("v1/stories/{id}/reply") suspend fun replyToStory(@Path("id") id: Int, @Body body: JsonObject): ChatMessage
    @GET("v1/me/stories/archive") suspend fun storyArchive(@Query("before") before: Int? = null): StoryArchivePage

    // Contrato v8 §1: destacadas.
    @GET("v1/users/{username}/highlights") suspend fun highlights(@Path("username") username: String): Items<Highlight>
    @GET("v1/highlights/{id}") suspend fun highlight(@Path("id") id: Int): HighlightDetail
    /** Regresa la destacada (sola o en `{ highlight }`: ver [HighlightBodies.decode]). */
    @POST("v1/highlights") suspend fun createHighlight(@Body body: JsonObject): JsonObject
    @PATCH("v1/highlights/{id}") suspend fun updateHighlight(@Path("id") id: Int, @Body body: JsonObject): JsonObject
    @PATCH("v1/me/highlights/order") suspend fun reorderHighlights(@Body body: JsonObject): retrofit2.Response<Unit>
    @DELETE("v1/highlights/{id}") suspend fun deleteHighlight(@Path("id") id: Int): retrofit2.Response<Unit>

    // Contrato v8 §2: sugerencias de gente a seguir.
    @GET("v1/suggestions") suspend fun suggestions(
        @Query("limit") limit: Int = 20,
        @Query("lat") lat: Double? = null,
        @Query("lng") lng: Double? = null,
    ): SuggestionsPage
    @POST("v1/suggestions/{username}/dismiss") suspend fun dismissSuggestion(@Path("username") username: String): retrofit2.Response<Unit>

    // Contrato v9: lugares a vigilar (lat/lng con 2 decimales: ~1 km).
    @GET("v1/nearby/watchlist") suspend fun nearbyWatchlist(@Query("lat") lat: String, @Query("lng") lng: String): NearbyWatchlist

    // Contrato v10: solicitudes para seguirte y cuentas bloqueadas.
    @GET("v1/me/follow_requests") suspend fun followRequests(@Query("before") before: Int? = null): FollowRequestsPage
    @POST("v1/me/follow_requests/{id}/approve") suspend fun approveFollowRequest(@Path("id") id: Int): ApproveResult
    @POST("v1/me/follow_requests/{id}/decline") suspend fun declineFollowRequest(@Path("id") id: Int): retrofit2.Response<Unit>
    @GET("v1/me/blocks") suspend fun blocks(@Query("before") before: Int? = null): BlocksPage
}

@OptIn(ExperimentalSerializationApi::class)
val apiJson = Json {
    ignoreUnknownKeys = true
    explicitNulls = false
    // `kind` desconocido (o null) cae en el default: café.
    coerceInputValues = true
    namingStrategy = JsonNamingStrategy.SnakeCase
}

/**
 * Cliente del API /v1 con bearer token y errores en el idioma de la app. `language` da el código para
 * Accept-Language (el API responde errores en ese idioma) y `strings` los textos propios (sin conexión…).
 */
class ApiClient(
    private val tokens: TokenStore,
    private val language: () -> String = { Languages.DEFAULT },
    private val strings: (Int, Array<Any>) -> String = { _, _ -> "" },
    private val onUnauthorized: () -> Unit,
) {
    private val http = OkHttpClient.Builder()
        // Solo en debug y con el modo de ejemplo: respuestas de mentira (ver DebugHooks).
        .apply { com.spotmybrew.app.DebugHooks.interceptor()?.let { addInterceptor(it) } }
        .addInterceptor { chain ->
            val request = chain.request().newBuilder()
                .header("Accept", "application/json")
                .header("Accept-Language", language())
            tokens.token?.let { request.header("Authorization", "Bearer $it") }
            val response = chain.proceed(request.build())
            if (response.code == 401 && tokens.token != null && !chain.request().url.encodedPath.contains("/auth/")) {
                tokens.token = null
                onUnauthorized()
            }
            response
        }
        .build()

    val api: SpotMyBrewApi = Retrofit.Builder()
        .baseUrl(BuildConfig.API_BASE_URL)
        .client(http)
        .addConverterFactory(apiJson.asConverterFactory("application/json".toMediaType()))
        .build()
        .create(SpotMyBrewApi::class.java)

    val signedIn: Boolean get() = tokens.token != null

    suspend fun requestCode(email: String) = call {
        val res = api.requestCode(buildJsonObject { put("email", email) })
        if (!res.isSuccessful) throw HttpException(res)
    }

    /** Contrato v8: `ref` = @usuario de quien te invitó (solo cuenta si la cuenta se crea aquí). */
    suspend fun verify(email: String, code: String, ref: String? = null): Me = call {
        val res = api.verify(verifyBody(email, code, ref))
        tokens.token = res.token
        res.user
    }

    suspend fun logout() {
        runCatching { api.logout() }
        tokens.token = null
    }

    /** Agrega a SpotMyBrew un resultado de Google Maps. */
    suspend fun addFromGoogle(placeId: String): Cafe = call { api.cafeFromPlace(buildJsonObject { put("place_id", placeId) }) }

    /** Borra la cuenta y todos sus datos (DELETE /v1/me) y olvida el token. */
    suspend fun deleteAccount() = call {
        val res = api.deleteMe(buildJsonObject { put("confirm", DELETE_CONFIRM_WORD) })
        if (!res.isSuccessful) throw HttpException(res)
        tokens.token = null
    }

    suspend fun report(target: ReportTarget, reason: ReportReason, details: String?): ReportResult = call {
        api.report(reportBody(target, reason, details))
    }

    /** Publica el check-in. `photos`: los signed_id de [uploadPhoto] (se suben antes para poder reintentar); la primera es la portada. */
    suspend fun createCheckin(target: RateTarget, rating: Double, drink: String?, note: String?, photos: List<String>): CheckinResult = call {
        api.createCheckin(buildJsonObject {
            if (target.cafeId != null) put("cafe_id", target.cafeId) else put("place_id", target.placeId)
            put("rating", rating)
            drink?.let { put("drink", it) }
            note?.takeIf { it.isNotBlank() }?.let { put("note", it) }
            // `photo` es para un API que todavía no conoce `photos`.
            photos.firstOrNull()?.let { put("photo", it); put("photos", JsonArray(photos.map(::JsonPrimitive))) }
        })
    }

    /** Contrato v12: edita una calificación tuya. */
    suspend fun updateCheckin(id: Int, rating: Double, drink: String, note: String, photos: List<String>?): Checkin =
        call { api.updateCheckin(id, checkinEditBody(rating, drink, note, photos)).checkin }

    /** Cambia la foto de perfil (signed_id de [uploadPhoto]) o la quita con null. */
    suspend fun setAvatar(signedId: String?): Me = call { api.updateMe(avatarBody(signedId)) }

    /** GET /v1/checkins/:id → [CheckinLoad.Ready], [CheckinLoad.Gone] (404/410) o [CheckinLoad.Failed] con el mensaje. */
    suspend fun loadCheckin(id: Int): CheckinLoad = try {
        CheckinDetail.outcome(api.checkin(id), null, null)
    } catch (e: HttpException) {
        if (CheckinDetail.isGone(e.code())) CheckinLoad.Gone
        else CheckinLoad.Failed(runCatching { call<Unit> { throw e } }.exceptionOrNull()?.message)
    } catch (e: java.io.IOException) {
        CheckinLoad.Failed(strings(R.string.error_offline, emptyArray()))
    } catch (e: kotlinx.serialization.SerializationException) {
        CheckinLoad.Failed(strings(R.string.error_generic, arrayOf(0)))
    }

    /** Respuestas 204 / {ok}: lanza si el API no respondió 2xx. */
    suspend fun expectOk(block: suspend SpotMyBrewApi.() -> retrofit2.Response<Unit>) = call {
        val res = api.block()
        if (!res.isSuccessful) throw HttpException(res)
    }

    /** Igual que [expectOk] pero sin traducir el error (el llamador decide). */
    suspend fun expectOkRaw(block: suspend SpotMyBrewApi.() -> retrofit2.Response<Unit>) {
        val res = api.block()
        if (!res.isSuccessful) throw HttpException(res)
    }

    /** Sube la foto directo a R2 (POST /v1/uploads + PUT firmado) y regresa el signed_id. `onProgress` va de 0 a 1. */
    suspend fun uploadPhoto(jpeg: ByteArray, onProgress: (Float) -> Unit = {}): String =
        uploadFile(jpeg, "foto.jpg", "image/jpeg", onProgress)

    /** Cualquier archivo permitido por el API (fotos; videos MP4/MOV ≤ 50 MB solo para chat y stories). */
    suspend fun uploadFile(bytes: ByteArray, filename: String, contentType: String, onProgress: (Float) -> Unit = {}): String = call {
        val checksum = Base64.encodeToString(MessageDigest.getInstance("MD5").digest(bytes), Base64.NO_WRAP)
        val res = api.upload(buildJsonObject {
            put("blob", JsonObject(mapOf(
                "filename" to JsonPrimitive(filename),
                "byte_size" to JsonPrimitive(bytes.size),
                "checksum" to JsonPrimitive(checksum),
                "content_type" to JsonPrimitive(contentType),
            )))
        })
        withContext(Dispatchers.IO) {
            val body = ProgressBody(bytes, contentType.toMediaType(), onProgress)
            val put = Request.Builder().url(res.directUpload.url)
                .put(body)
                .apply { res.directUpload.headers.forEach { (k, v) -> header(k, v) } }
                .build()
            uploads.newCall(put).execute().use { if (!it.isSuccessful) throw ApiException(strings(R.string.error_upload, arrayOf(it.code))) }
        }
        onProgress(1f)
        res.signedId
    }

    /** WebSocket del chat (`wss://…/cable?token=…`); null sin sesión. */
    fun cableUrl(): String? = tokens.token?.let { CableUrl.make(BuildConfig.API_BASE_URL, it) }

    /** Cliente para el WebSocket (sin el interceptor del API: el token va en la URL). */
    val sockets: OkHttpClient by lazy { OkHttpClient.Builder().readTimeout(0, TimeUnit.MILLISECONDS).build() }

    // Sin el interceptor del API: el PUT firmado a R2 no lleva bearer token.
    private val uploads = OkHttpClient.Builder()
        // Solo en debug y con el modo de ejemplo: el PUT a R2 también es de mentira.
        .apply { com.spotmybrew.app.DebugHooks.interceptor()?.let { addInterceptor(it) } }
        .writeTimeout(60, TimeUnit.SECONDS)
        .readTimeout(60, TimeUnit.SECONDS)
        .build()

    /** Convierte errores HTTP en mensajes legibles. */
    suspend fun <T> call(block: suspend () -> T): T = try {
        block()
    } catch (e: HttpException) {
        val body = e.response()?.errorBody()?.string()
        val parsed = body?.let { runCatching { apiJson.decodeFromString(ApiErrorBody.serializer(), it) }.getOrNull() }
        throw ApiException(parsed?.error ?: strings(R.string.error_generic, arrayOf(e.code())), e.code(), parsed?.code)
    } catch (e: java.io.IOException) {
        throw ApiException(strings(R.string.error_offline, emptyArray()))
    }
}

/** Cuerpo de POST /v1/reports (detalles opcionales, recortados a 500). */
fun reportBody(target: ReportTarget, reason: ReportReason, details: String?): JsonObject = buildJsonObject {
    put("target_type", target.type)
    put("target_id", target.id)
    put("reason", reason.api)
    details?.trim()?.takeIf { it.isNotEmpty() }?.let { put("details", it.take(REPORT_DETAILS_MAX)) }
}

/** POST /v1/auth/verify: `ref` solo si hay. */
fun verifyBody(email: String, code: String, ref: String?): JsonObject = buildJsonObject {
    put("email", email)
    put("code", code)
    ref?.trim()?.takeIf { it.isNotEmpty() }?.let { put("ref", it) }
}

/** PATCH /v1/me { private }. */
fun privateBody(on: Boolean): JsonObject = buildJsonObject { put("private", on) }

/** PATCH /v1/me: `avatar` con el signed_id, o null + `remove_avatar` para quitarla. */
fun avatarBody(signedId: String?): JsonObject = buildJsonObject {
    if (signedId != null) {
        put("avatar", signedId)
    } else {
        put("avatar", kotlinx.serialization.json.JsonNull)
        put("remove_avatar", true)
    }
}

/** `status` y `code` (p. ej. 403 "private_account", contrato v10) cuando vienen del API. */
class ApiException(message: String, val status: Int = 0, val code: String? = null) : Exception(message) {
    val isPrivateAccount: Boolean get() = status == 403 && code == PrivacyRules.PRIVATE_ACCOUNT_CODE
}

/** Cuerpo que avisa cuánto lleva escrito (para la barra de progreso de la foto). */
private class ProgressBody(private val bytes: ByteArray, private val type: MediaType, private val onProgress: (Float) -> Unit) : RequestBody() {
    override fun contentType() = type
    override fun contentLength() = bytes.size.toLong()
    override fun writeTo(sink: BufferedSink) {
        var sent = 0
        while (sent < bytes.size) {
            val n = minOf(16 * 1024, bytes.size - sent)
            sink.write(bytes, sent, n)
            sent += n
            onProgress(sent.toFloat() / bytes.size * 0.98f)
        }
    }
}

/** PATCH /v1/me/settings parcial: solo las llaves que cambian. */
fun settingsBody(locale: String? = null, commentsEnabled: Boolean? = null, push: Map<String, Boolean>? = null): JsonObject = buildJsonObject {
    locale?.let { put("locale", it) }
    commentsEnabled?.let { put("comments_enabled", it) }
    push?.takeIf { it.isNotEmpty() }?.let { prefs -> put("push", buildJsonObject { prefs.forEach { (k, v) -> put(k, v) } }) }
}

/** POST /v1/devices para Android (sin `environment`, que es solo de iOS). */
fun deviceBody(token: String, appVersion: String, locale: String): JsonObject = buildJsonObject {
    put("token", token)
    put("platform", "android")
    put("app_version", appVersion)
    put("locale", locale)
}

/** POST /v1/checkins/:id/comments (recortado a [COMMENT_MAX]). */
fun commentBody(body: String): JsonObject = buildJsonObject { put("body", body.trim().take(COMMENT_MAX)) }

/** PATCH /v1/checkins/:id. Vacío borra bebida o nota; `photos`: ids de las que se quedan y signed_id de las nuevas (null = no tocarlas). */
fun checkinEditBody(rating: Double, drink: String, note: String, photos: List<String>?): JsonObject = buildJsonObject {
    put("rating", rating)
    put("drink", drink.trim())
    put("note", note.trim())
    photos?.let { put("photos", JsonArray(it.map(::JsonPrimitive))) }
}

const val COMMENT_MAX = 500
