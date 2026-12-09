package com.spotmybrew.app.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.ui.Brand

/** Espacio libre debajo del contenido para que la barra flotante no lo tape. */
val NavClearance = 120.dp

/** Lista con el padding de todas las pantallas (respeta la barra de estado y la navegación flotante). */
@Composable
fun ScreenList(
    modifier: Modifier = Modifier,
    top: Dp = 20.dp,
    bottom: Dp = NavClearance,
    spacing: Dp = 16.dp,
    state: androidx.compose.foundation.lazy.LazyListState = androidx.compose.foundation.lazy.rememberLazyListState(),
    /** false: la lista empieza debajo de la barra de estado (para encabezados fijos, como las pestañas del perfil). */
    underStatusBar: Boolean = true,
    content: LazyListScope.() -> Unit,
) {
    val status = if (underStatusBar) WindowInsets.statusBars.asPaddingValues().calculateTopPadding() else 0.dp
    LazyColumn(
        modifier = if (underStatusBar) modifier else modifier.windowInsetsPadding(WindowInsets.statusBars),
        state = state,
        contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = status + top, bottom = bottom),
        verticalArrangement = Arrangement.spacedBy(spacing),
        content = content,
    )
}

/** Título de pantalla: Bricolage 800. */
@Composable
fun ScreenTitle(text: String, size: Int = 40, tracking: Double = -0.035) =
    Text(text, style = Brand.display(size, tracking = tracking, lineHeight = 1.0))

@Composable
fun ErrorText(text: String?) {
    if (text != null) Text(text, color = Brand.Error, fontSize = 14.sp)
}

@Composable
fun MutedText(text: String) = Text(text, color = Brand.Muted, fontSize = 15.sp)

/** Se sale del padding de 20 dp de [ScreenList] (barras y cuadrículas a todo lo ancho). */
fun Modifier.bleed(horizontal: Dp = 20.dp): Modifier = this.then(
    Modifier.layout { measurable, constraints ->
        val extra = horizontal.roundToPx() * 2
        val width = if (constraints.hasBoundedWidth) constraints.maxWidth + extra else constraints.maxWidth
        val placeable = measurable.measure(constraints.copy(minWidth = width, maxWidth = width))
        layout(constraints.maxWidth, placeable.height) { placeable.place(-horizontal.roundToPx(), 0) }
    },
)

/**
 * Contrato v10: al volver a tocar la pestaña `tab` estando en su raíz, sube hasta arriba (animado) y, si hay,
 * recarga. `tab` null = esta pantalla no es la raíz de una pestaña.
 */
@Composable
fun ScrollTopOnReselect(session: com.spotmybrew.app.Session, tab: String?, state: androidx.compose.foundation.lazy.LazyListState, refresh: (suspend () -> Unit)? = null) {
    if (tab == null) return
    val ticks = session.scrollTop[tab] ?: 0
    val seen = androidx.compose.runtime.saveable.rememberSaveable(tab) { androidx.compose.runtime.mutableIntStateOf(ticks) }
    androidx.compose.runtime.LaunchedEffect(ticks) {
        if (ticks == seen.intValue) return@LaunchedEffect
        seen.intValue = ticks
        state.animateScrollToItem(0)
        refresh?.invoke()
    }
}
