package com.spotmybrew.app.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.ui.Brand

/** Lista con el padding y espaciado de todas las pantallas. */
@Composable
fun ScreenList(modifier: Modifier = Modifier, content: LazyListScope.() -> Unit) {
    LazyColumn(
        modifier = modifier,
        contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 24.dp, bottom = 32.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
        content = content,
    )
}

@Composable
fun ScreenTitle(text: String) = Text(text, style = Brand.display(30))

@Composable
fun ErrorText(text: String?) {
    if (text != null) Text(text, color = Color(0xFFA8261B), fontSize = 14.sp)
}

@Composable
fun MutedText(text: String) = Text(text, color = Brand.Muted, fontSize = 15.sp)
