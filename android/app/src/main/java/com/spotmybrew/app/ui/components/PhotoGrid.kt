package com.spotmybrew.app.ui.components

import com.spotmybrew.app.R
import androidx.compose.ui.res.stringResource
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.activity.compose.BackHandler
import androidx.compose.runtime.Composable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.systemBars
import androidx.compose.foundation.layout.windowInsetsPadding
import coil.compose.AsyncImage
import com.spotmybrew.app.ui.Brand

/** Una foto de la cuadrícula: la imagen, a qué se refiere (lector de pantalla) y el pie del visor. */
data class PhotoItem(val url: String, val description: String, val caption: String, val checkin: com.spotmybrew.app.data.Checkin? = null)

/**
 * "FOTOS" con contador y cuadrícula de 3 columnas (cuadros de 14 dp de radio). Si hay más de `max`,
 * el último cuadro dice "+N". Tocar una abre el visor a pantalla completa.
 */
@Composable
fun PhotoGrid(title: String, photos: List<PhotoItem>, modifier: Modifier = Modifier, max: Int = 6) {
    if (photos.isEmpty()) return
    val openViewer = LocalPhotoViewer.current
    val shown = photos.take(max)
    val extra = photos.size - shown.size

    Column(modifier, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            SectionLabel(title)
            Text("${photos.size}", fontSize = 13.sp, fontWeight = FontWeight.Bold, color = Brand.Faint)
        }
        shown.chunked(3).forEachIndexed { row, items ->
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                items.forEachIndexed { col, photo ->
                    val index = row * 3 + col
                    val description = stringResource(R.string.photo_view, photo.description)
                    Box(
                        Modifier
                            .weight(1f)
                            .aspectRatio(1f)
                            .clip(RoundedCornerShape(14.dp))
                            .background(Brand.Tint)
                            .clickable { openViewer(photos, index) }
                            .semantics { contentDescription = description; role = Role.Button },
                    ) {
                        AsyncImage(model = photo.url, contentDescription = null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
                        if (index == shown.lastIndex && extra > 0) {
                            Box(Modifier.fillMaxSize().background(Brand.Bg.copy(alpha = 0.6f)), contentAlignment = Alignment.Center) {
                                Text("+$extra", style = Brand.display(26, tracking = 0.0, lineHeight = 1.0))
                            }
                        }
                    }
                }
                repeat(3 - items.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

/** Abre el visor a pantalla completa (lo pinta la raíz de la app, encima de todo, barra incluida). */
val LocalPhotoViewer = staticCompositionLocalOf<(List<PhotoItem>, Int) -> Unit> { { _, _ -> } }

/** Visor a pantalla completa: deslizar entre fotos, doble toque para acercar, pie con quién y dónde. */
@Composable
fun PhotoViewer(photos: List<PhotoItem>, start: Int, onClose: () -> Unit, footer: (@Composable (PhotoItem) -> Unit)? = null) {
    BackHandler(onBack = onClose)
    val pager = rememberPagerState(initialPage = start) { photos.size }
    Column(
        Modifier
            .fillMaxSize()
            .background(Color.Black)
            .pointerInput(Unit) { detectTapGestures { } } // no deja pasar toques a la pantalla de abajo
            .windowInsetsPadding(WindowInsets.systemBars),
    ) {
        Row(
            Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(if (photos.size > 1) stringResource(R.string.photo_position, pager.currentPage + 1, photos.size) else "", fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Brand.Ink, modifier = Modifier.weight(1f))
            RoundIconButton(AppIcons.Close, stringResource(R.string.common_close), background = Brand.Card, onClick = onClose)
        }
        HorizontalPager(pager, modifier = Modifier.fillMaxWidth().weight(1f), key = { photos[it].url + it }) { page ->
            ZoomableImage(photos[page])
        }
        Row(
            Modifier.fillMaxWidth().padding(start = 20.dp, end = 12.dp, top = 12.dp, bottom = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                photos[pager.currentPage].caption,
                fontSize = 15.sp, lineHeight = 1.4.em, color = Brand.Ink, maxLines = 2, overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f),
            )
            footer?.invoke(photos[pager.currentPage])
        }
    }
}

@Composable
private fun ZoomableImage(photo: PhotoItem) {
    var scale by remember { mutableFloatStateOf(1f) }
    AsyncImage(
        model = photo.url,
        contentDescription = photo.description,
        contentScale = ContentScale.Fit,
        modifier = Modifier
            .fillMaxSize()
            .pointerInput(Unit) { detectTapGestures(onDoubleTap = { scale = if (scale > 1f) 1f else 2f }) }
            .graphicsLayer { scaleX = scale; scaleY = scale },
    )
}
