package com.spotmybrew.app.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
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
    content: LazyListScope.() -> Unit,
) {
    val status = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    LazyColumn(
        modifier = modifier,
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
