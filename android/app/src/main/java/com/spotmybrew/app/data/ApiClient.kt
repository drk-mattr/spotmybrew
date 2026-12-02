package com.spotmybrew.app.data

import android.util.Base64
import com.spotmybrew.app.BuildConfig
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonNamingStrategy
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import retrofit2.HttpException
import retrofit2.Retrofit
import retrofit2.converter.kotlinx.serialization.asConverterFactory
import retrofit2.http.Body
import retrofit2.http.DELETE
import retrofit2.http.GET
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
    @GET("v1/feed") suspend fun feed(@Query("scope") scope: String, @Query("before") before: Int?): Page<Checkin>
    @GET("v1/places/nearby") suspend fun nearby(@Query("lat") lat: Double, @Query("lng") lng: Double, @Query("kind") kind: String? = null): Items<Place>
    @GET("v1/places/search") suspend fun search(@Query("q") q: String, @Query("lat") lat: Double?, @Query("lng") lng: Double?, @Query("kind") kind: String? = null): Items<Place>
    @POST("v1/cafes") suspend fun addCafe(@Body body: JsonObject): Cafe
    @GET("v1/cafes/{id}") suspend fun cafe(@Path("id") id: Int, @Query("lat") lat: Double? = null, @Query("lng") lng: Double? = null): Cafe
    @GET("v1/cafes/{id}/checkins") suspend fun cafeCheckins(@Path("id") id: Int): Page<Checkin>
    /** Ranking por tipo; sin `kind` el API regresa café. */
    @GET("v1/cafes/top") suspend fun top(@Query("kind") kind: String, @Query("lat") lat: Double? = null, @Query("lng") lng: Double? = null): Items<Cafe>
    @GET("v1/cafes/{id}/drinks") suspend fun cafeDrinks(@Path("id") id: Int): Items<Drink>
    @GET("v1/drinks/suggest") suspend fun drinkSuggest(@Query("q") q: String?, @Query("kind") kind: String? = null): Items<DrinkSuggestion>
    @GET("v1/drinks/search") suspend fun drinkSearch(
        @Query("q") q: String,
        @Query("kind") kind: String? = null,
        @Query("lat") lat: Double? = null,
        @Query("lng") lng: Double? = null,
    ): Items<DrinkHit>
    @GET("v1/users/{username}") suspend fun user(@Path("username") username: String): User
    @GET("v1/users/{username}/checkins") suspend fun userCheckins(@Path("username") username: String): Page<Checkin>
    @POST("v1/users/{username}/follow") suspend fun follow(@Path("username") username: String): User
    @DELETE("v1/users/{username}/follow") suspend fun unfollow(@Path("username") username: String): User
    @POST("v1/uploads") suspend fun upload(@Body body: JsonObject): UploadResponse
    @POST("v1/checkins") suspend fun createCheckin(@Body body: JsonObject): CheckinResult
}

@OptIn(ExperimentalSerializationApi::class)
val apiJson = Json {
    ignoreUnknownKeys = true
    explicitNulls = false
    // `kind` desconocido (o null) cae en el default: café.
    coerceInputValues = true
    namingStrategy = JsonNamingStrategy.SnakeCase
}

/** Cliente del API /v1 con bearer token y manejo de errores en español. */
class ApiClient(private val tokens: TokenStore, private val onUnauthorized: () -> Unit) {
    private val http = OkHttpClient.Builder()
        .addInterceptor { chain ->
            val request = chain.request().newBuilder().header("Accept", "application/json")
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

    suspend fun verify(email: String, code: String): Me = call {
        val res = api.verify(buildJsonObject { put("email", email); put("code", code) })
        tokens.token = res.token
        res.user
    }

    suspend fun logout() {
        runCatching { api.logout() }
        tokens.token = null
    }

    suspend fun createCheckin(target: RateTarget, rating: Double, drink: String?, note: String?, photoJpeg: ByteArray?): CheckinResult = call {
        val photoId = photoJpeg?.let { upload(it) }
        api.createCheckin(buildJsonObject {
            if (target.cafeId != null) put("cafe_id", target.cafeId) else put("place_id", target.placeId)
            put("rating", rating)
            drink?.let { put("drink", it) }
            note?.takeIf { it.isNotBlank() }?.let { put("note", it) }
            photoId?.let { put("photo", it) }
        })
    }

    /** Sube la foto directo a R2 y regresa el signed_id. */
    private suspend fun upload(jpeg: ByteArray): String {
        val checksum = Base64.encodeToString(MessageDigest.getInstance("MD5").digest(jpeg), Base64.NO_WRAP)
        val res = api.upload(buildJsonObject {
            put("blob", JsonObject(mapOf(
                "filename" to JsonPrimitive("foto.jpg"),
                "byte_size" to JsonPrimitive(jpeg.size),
                "checksum" to JsonPrimitive(checksum),
                "content_type" to JsonPrimitive("image/jpeg"),
            )))
        })
        withContext(Dispatchers.IO) {
            val put = Request.Builder().url(res.directUpload.url)
                .put(jpeg.toRequestBody("image/jpeg".toMediaType()))
                .apply { res.directUpload.headers.forEach { (k, v) -> header(k, v) } }
                .build()
            OkHttpClient().newCall(put).execute().use { if (!it.isSuccessful) throw ApiException("No se pudo subir la foto") }
        }
        return res.signedId
    }

    /** Convierte errores HTTP en mensajes legibles. */
    suspend fun <T> call(block: suspend () -> T): T = try {
        block()
    } catch (e: HttpException) {
        val body = e.response()?.errorBody()?.string()
        val message = body?.let { runCatching { apiJson.decodeFromString(ApiErrorBody.serializer(), it).error }.getOrNull() }
        throw ApiException(message ?: "Algo salió mal (${e.code()})")
    } catch (e: java.io.IOException) {
        throw ApiException("Sin conexión. Intenta de nuevo.")
    }
}

class ApiException(message: String) : Exception(message)
