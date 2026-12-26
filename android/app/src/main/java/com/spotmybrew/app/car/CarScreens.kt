package com.spotmybrew.app.car

import android.Manifest
import android.annotation.SuppressLint
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Looper
import android.text.SpannableString
import android.text.Spanned
import androidx.annotation.StringRes
import androidx.car.app.CarContext
import androidx.car.app.CarToast
import androidx.car.app.HostException
import androidx.car.app.Screen
import androidx.car.app.constraints.ConstraintManager
import androidx.car.app.model.Action
import androidx.car.app.versioning.CarAppApiLevels
import androidx.car.app.model.CarColor
import androidx.car.app.model.CarLocation
import androidx.car.app.model.Distance
import androidx.car.app.model.DistanceSpan
import androidx.car.app.model.ItemList
import androidx.car.app.model.MessageTemplate
import androidx.car.app.model.Metadata
import androidx.car.app.model.Pane
import androidx.car.app.model.PaneTemplate
import androidx.car.app.model.ParkedOnlyOnClickListener
import androidx.car.app.model.Place
import androidx.car.app.model.PlaceListMapTemplate
import androidx.car.app.model.PlaceMarker
import androidx.car.app.model.Row
import androidx.car.app.model.Template
import androidx.core.content.ContextCompat
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.lifecycleScope
import com.google.android.gms.location.LocationCallback
import com.google.android.gms.location.LocationRequest
import com.google.android.gms.location.LocationResult
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority
import com.spotmybrew.app.R
import com.spotmybrew.app.SpotMyBrewApp
import com.spotmybrew.app.data.ApiException
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.LatLng
import com.spotmybrew.app.data.currentPosition
import com.spotmybrew.app.data.hasLocationPermission
import com.spotmybrew.app.ui.Format
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

private val CarContext.app get() = applicationContext as SpotMyBrewApp

/** Texto en el idioma elegido en la app, no en el del coche. */
private fun CarContext.text(@StringRes id: Int): String = app.language.resources().getString(id)

/**
 * Mapa con la lista de cafeterías cercanas, que se actualiza conforme avanza el coche. El mapa y los pines los dibuja
 * Android Auto, que espacia los cambios para no distraer.
 */
class NearbyCarScreen(carContext: CarContext) : Screen(carContext), DefaultLifecycleObserver {
    private var places: List<Cafe>? = null
    private var error: String? = null
    private var loading: Job? = null
    /** Actualización mientras manejas: no pasa por "cargando", la lista anterior se queda hasta tener la nueva. */
    private var following: Job? = null

    private val constraints get() = carContext.getCarService(ConstraintManager::class.java)
    private val locations = LocationServices.getFusedLocationProviderClient(carContext)
    private val onMove = object : LocationCallback() {
        override fun onLocationResult(result: LocationResult) {
            result.lastLocation?.let { follow(LatLng(it.latitude, it.longitude)) }
        }
    }
    private var watching = false

    init { lifecycle.addObserver(this) }

    override fun onStart(owner: LifecycleOwner) = watch()

    override fun onStop(owner: LifecycleOwner) {
        locations.removeLocationUpdates(onMove)
        watching = false
    }

    /**
     * Si el coche no permite que la app cambie la lista sola, cada cambio gastaría uno de los 5 pasos y Android Auto
     * cerraría la app: ahí queda el botón de actualizar.
     */
    @SuppressLint("MissingPermission")
    private fun watch() {
        if (watching || !hasLocationPermission(carContext)) return
        if (carContext.carAppApiLevel < CarAppApiLevels.LEVEL_6 || !constraints.isAppDrivenRefreshEnabled) return
        watching = true
        val request = LocationRequest.Builder(Priority.PRIORITY_HIGH_ACCURACY, FOLLOW_EVERY_MS)
            .setMinUpdateIntervalMillis(FOLLOW_EVERY_MS)
            .setMinUpdateDistanceMeters(FOLLOW_EVERY_M)
            .build()
        locations.requestLocationUpdates(request, onMove, Looper.getMainLooper())
    }

    private fun follow(here: LatLng) {
        if (loading != null || following?.isActive == true) return
        following = lifecycleScope.launch {
            // Sin señal un rato no borra lo que ya se ve.
            val fresh = try { fetch(here) } catch (_: ApiException) { return@launch }
            if (loading != null) return@launch
            places = fresh
            error = null
            invalidate()
        }
    }

    override fun onGetTemplate(): Template {
        if (!hasLocationPermission(carContext)) return permissionTemplate()
        if (places == null && error == null && loading == null) load()

        val template = PlaceListMapTemplate.Builder()
            .setTitle(carContext.text(R.string.car_nearby_title))
            .setHeaderAction(Action.APP_ICON)
            // El punto azul exige ubicación precisa; con la aproximada solo no se pinta.
            .setCurrentLocationEnabled(
                ContextCompat.checkSelfPermission(carContext, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED,
            )
        if (loading != null) return template.setLoading(true).build()

        val list = ItemList.Builder().setNoItemsMessage(error ?: carContext.text(R.string.car_nearby_empty))
        places.orEmpty().forEach { list.addItem(row(it)) }
        return template.setItemList(list.build())
            .setOnContentRefreshListener { load(); invalidate() }
            .build()
    }

    private fun load() {
        loading = lifecycleScope.launch {
            try {
                error = null
                places = fetch(currentPosition(carContext) ?: error("sin ubicación"))
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                places = null
                error = (e as? ApiException)?.message ?: carContext.text(R.string.car_no_position)
            }
            loading = null
            invalidate()
        }
    }

    private suspend fun fetch(here: LatLng): List<Cafe> {
        val limit = constraints.getContentLimit(ConstraintManager.CONTENT_LIMIT_TYPE_PLACE_LIST)
        val client = carContext.app.session.client
        for (radius in CarPlaces.RADII_M) {
            val found = CarPlaces.visible(client.call { client.api.map(here.lat, here.lng, radius, Kind.Coffee.api) }.items, limit)
            if (found.isNotEmpty()) return found
        }
        return emptyList()
    }

    private fun row(cafe: Cafe): Row {
        val meters = cafe.distanceM ?: 0
        val distance = if (meters < 1000) Distance.create(meters.toDouble(), Distance.UNIT_METERS)
        else Distance.create(meters / 1000.0, Distance.UNIT_KILOMETERS_P1)
        // El primer carácter lo cambia el coche por la distancia.
        val detail = SpannableString("  · ${ratingText(carContext, cafe)}")
        detail.setSpan(DistanceSpan.create(distance), 0, 1, Spanned.SPAN_INCLUSIVE_INCLUSIVE)
        val marker = PlaceMarker.Builder().setColor(CarColor.createCustom(COFFEE, COFFEE)).build()
        val place = Place.Builder(CarLocation.create(cafe.lat, cafe.lng)).setMarker(marker).build()
        return Row.Builder()
            .setTitle(cafe.name)
            .addText(detail)
            .setMetadata(Metadata.Builder().setPlace(place).build())
            .setBrowsable(true)
            .setOnClickListener { screenManager.push(CafeCarScreen(carContext, cafe)) }
            .build()
    }

    /** Sin permiso de ubicación: se pide en el teléfono y solo con el coche estacionado. */
    private fun permissionTemplate(): Template =
        MessageTemplate.Builder(carContext.text(R.string.car_need_location))
            .setTitle(carContext.text(R.string.car_nearby_title))
            .setHeaderAction(Action.APP_ICON)
            .addAction(
                Action.Builder()
                    .setTitle(carContext.text(R.string.car_allow_location))
                    .setOnClickListener(
                        ParkedOnlyOnClickListener.create {
                            carContext.requestPermissions(
                                listOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION),
                            ) { _, _ -> watch(); invalidate() }
                        },
                    )
                    .build(),
            )
            .build()

    private companion object {
        /** El naranja de los pines de café. */
        const val COFFEE = 0xFFFF6A2B.toInt()
        const val FOLLOW_EVERY_MS = 30_000L
        const val FOLLOW_EVERY_M = 300f
    }
}

/** Una cafetería: calificación, dirección y el botón que abre la ruta en la app de mapas del coche. */
class CafeCarScreen(carContext: CarContext, private val cafe: Cafe) : Screen(carContext) {
    override fun onGetTemplate(): Template {
        val summary = Row.Builder().setTitle("${Format.distance(cafe.distanceM)} · ${ratingText(carContext, cafe)}")
        cafe.address?.takeIf { it.isNotBlank() }?.let { summary.addText(it) }
        val go = Action.Builder()
            .setTitle(carContext.text(R.string.car_directions))
            .setOnClickListener(::navigate)
            .build()
        return PaneTemplate.Builder(Pane.Builder().addRow(summary.build()).addAction(go).build())
            .setTitle(cafe.name)
            .setHeaderAction(Action.BACK)
            .build()
    }

    private fun navigate() {
        try {
            carContext.startCarApp(Intent(CarContext.ACTION_NAVIGATE, Uri.parse(CarPlaces.navigationUri(cafe))))
        } catch (_: HostException) {
            CarToast.makeText(carContext, carContext.text(R.string.car_no_maps), CarToast.LENGTH_LONG).show()
        }
    }
}

/** "★ 4.6" o "Sin calificar". */
private fun ratingText(carContext: CarContext, cafe: Cafe): String =
    CarPlaces.rating(cafe)?.let { "★ ${Format.rating(it)}" } ?: carContext.text(R.string.car_unrated)
