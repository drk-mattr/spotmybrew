package com.spotmybrew.app.ui.components

import com.spotmybrew.app.R
import androidx.compose.ui.res.stringResource
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.ColorMatrix
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import coil.request.ImageRequest
import com.spotmybrew.app.BuildConfig
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalContext
import com.spotmybrew.app.data.Geo
import com.spotmybrew.app.data.LatLng
import com.spotmybrew.app.data.Mercator
import com.spotmybrew.app.ui.Brand
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.ln
import kotlin.math.pow
import kotlin.math.roundToInt

/**
 * Mapa chico para dar de alta un lugar: tiles raster de OpenStreetMap (sin API key; los raster de CARTO
 * ya piden una) invertidos y tostados para que se vean Night Roast, tu ubicación al centro, el círculo de [Geo.ADD_RADIUS_M] y un pin
 * que se arrastra (o se pone con un toque) sin salir del círculo. Si los tiles no cargan, queda el
 * fondo liso con el círculo y el pin: sigue sirviendo.
 */
@Composable
fun PinMap(me: LatLng, spot: LatLng, pinColor: Color, onChange: (LatLng) -> Unit, modifier: Modifier = Modifier, height: Dp = 240.dp) {
    val current by rememberUpdatedState(spot)
    val change by rememberUpdatedState(onChange)
    val density = LocalDensity.current
    val context = LocalContext.current
    val description = stringResource(R.string.place_pin_map)

    BoxWithConstraints(
        modifier
            .fillMaxWidth()
            .height(height)
            .clip(RoundedCornerShape(24.dp))
            .background(Brand.Map)
            .semantics { contentDescription = description },
    ) {
        val w = constraints.maxWidth.toFloat()
        val h = constraints.maxHeight.toFloat()
        // Escala: el radio ocupa ~40 % del lado corto.
        val radiusPx = minOf(w, h) * 0.40f
        val worldPx = radiusPx / Geo.ADD_RADIUS_M * Mercator.EARTH_CIRCUMFERENCE_M * cos(Math.toRadians(me.lat))
        val cx = Mercator.x(me.lng) * worldPx
        val cy = Mercator.y(me.lat) * worldPx

        fun toScreen(p: LatLng) = Offset((Mercator.x(p.lng) * worldPx - cx + w / 2).toFloat(), (Mercator.y(p.lat) * worldPx - cy + h / 2).toFloat())
        fun toLatLng(o: Offset) = LatLng(Mercator.lat((cy + o.y - h / 2) / worldPx), Mercator.lng((cx + o.x - w / 2) / worldPx))

        // Tiles de 256 px mostrados a ~400 px: nítidos sin pedir demasiados.
        val z = (ln(worldPx / 400.0) / ln(2.0)).roundToInt().coerceIn(1, 19)
        val tilePx = worldPx / 2.0.pow(z)
        val left = cx - w / 2
        val top = cy - h / 2
        val tileDp = with(density) { tilePx.toFloat().toDp() }
        val max = 1 shl z
        for (tx in floor(left / tilePx).toInt()..floor((left + w) / tilePx).toInt()) {
            for (ty in floor(top / tilePx).toInt()..floor((top + h) / tilePx).toInt()) {
                if (ty !in 0 until max) continue
                val x = ((tx % max) + max) % max
                AsyncImage(
                    model = remember(z, x, ty) {
                        ImageRequest.Builder(context)
                            .data("https://tile.openstreetmap.org/$z/$x/$ty.png")
                            // La política de tiles de OSM pide identificar la app.
                            .addHeader("User-Agent", TILE_USER_AGENT)
                            .build()
                    },
                    contentDescription = null,
                    contentScale = ContentScale.FillBounds,
                    colorFilter = RoastTiles,
                    modifier = Modifier
                        .offset { IntOffset((tx * tilePx - left).roundToInt(), (ty * tilePx - top).roundToInt()) }
                        .size(tileDp),
                )
            }
        }

        fun move(to: Offset) {
            val next = Geo.clamp(me, toLatLng(to))
            if (next != current) change(next)
        }

        Canvas(
            Modifier
                .fillMaxSize()
                .pointerInput(me, worldPx) { detectTapGestures { move(it) } }
                .pointerInput(me, worldPx) {
                    // Posición propia durante el arrastre: los eventos llegan más rápido que las recomposiciones.
                    var dragged = Offset.Zero
                    detectDragGestures(onDragStart = { dragged = toScreen(current) }) { pointer, delta ->
                        pointer.consume()
                        dragged += delta
                        move(dragged)
                    }
                },
        ) {
            val center = Offset(w / 2, h / 2)
            drawCircle(Brand.Accent.copy(alpha = 0.08f), radiusPx, center)
            drawCircle(
                Brand.Accent.copy(alpha = 0.55f), radiusPx, center,
                style = Stroke(1.5.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(6.dp.toPx(), 5.dp.toPx()))),
            )
            // Tú.
            drawCircle(Brand.Accent.copy(alpha = 0.18f), 16.dp.toPx(), center)
            drawCircle(Brand.Accent, 7.dp.toPx(), center)
            drawCircle(Brand.Bg, 7.dp.toPx(), center, style = Stroke(2.5.dp.toPx()))

            // Pin: gota con la punta en el lugar.
            val tip = toScreen(current)
            val r = 13.dp.toPx()
            val head = Offset(tip.x, tip.y - r * 2.1f)
            val drop = Path().apply {
                moveTo(tip.x, tip.y)
                lineTo(head.x - r * 0.82f, head.y + r * 0.58f)
                lineTo(head.x + r * 0.82f, head.y + r * 0.58f)
                close()
            }
            drawCircle(Color.Black.copy(alpha = 0.35f), 4.dp.toPx(), tip)
            drawPath(drop, pinColor)
            drawCircle(pinColor, r, head)
            drawCircle(Brand.Bg, r, head, style = Stroke(2.dp.toPx()))
            drawCircle(Brand.Bg, r * 0.38f, head)
        }

        Text(
            "© OpenStreetMap",
            fontSize = 10.sp,
            color = Brand.Muted,
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .padding(6.dp)
                .clip(RoundedCornerShape(6.dp))
                .background(Brand.Bg.copy(alpha = 0.7f))
                .padding(horizontal = 6.dp, vertical = 2.dp),
        )
    }
}

private val TILE_USER_AGENT = "SpotMyBrew-Android/${BuildConfig.VERSION_NAME} (+https://spotmybrew.com)"

/** Invierte el mapa claro de OSM y lo lleva a los cafés de Night Roast (canal × factor sobre 255 − valor). */
private val RoastTiles = ColorFilter.colorMatrix(
    ColorMatrix(
        floatArrayOf(
            -0.62f, 0f, 0f, 0f, 0.62f * 255,
            0f, -0.52f, 0f, 0f, 0.52f * 255,
            0f, 0f, -0.44f, 0f, 0.44f * 255,
            0f, 0f, 0f, 1f, 0f,
        ),
    ),
)
