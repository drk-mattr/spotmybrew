package com.spotmybrew.app.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

object Brand {
    val Bg = Color(0xFFFBF7F2)
    val Card = Color.White
    val Ink = Color(0xFF1F1A17)
    val Muted = Color(0xFF6B5E55)
    val Line = Color(0xFFEDE4DB)
    val Field = Color(0xFFD9CFC6)
    val Accent = Color(0xFFB4501A)
    val Star = Color(0xFFE0A021)
    val StarOff = Color(0xFFDDD2C7)
    val Tint = Color(0xFFE9DCCF)

    fun display(size: Int) = TextStyle(fontSize = size.sp, fontWeight = FontWeight.Bold, color = Ink)
}

@Composable
fun SpotMyBrewTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = lightColorScheme(
            primary = Brand.Accent,
            onPrimary = Color.White,
            background = Brand.Bg,
            surface = Brand.Bg,
            onSurface = Brand.Ink,
            secondaryContainer = Color(0xFFF3D9C6),
        ),
        content = content,
    )
}

@Composable
fun PrimaryButton(text: String, enabled: Boolean = true, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        enabled = enabled,
        shape = RoundedCornerShape(16.dp),
        colors = ButtonDefaults.buttonColors(containerColor = Brand.Accent),
        modifier = modifier.fillMaxWidth().heightIn(min = 56.dp),
    ) { Text(text, fontSize = 17.sp, fontWeight = FontWeight.SemiBold) }
}

@Composable
fun SecondaryButton(text: String, modifier: Modifier = Modifier, onClick: () -> Unit) {
    OutlinedButton(
        onClick = onClick,
        shape = RoundedCornerShape(16.dp),
        border = BorderStroke(1.5.dp, Brand.Field),
        colors = ButtonDefaults.outlinedButtonColors(containerColor = Brand.Card, contentColor = Brand.Ink),
        modifier = modifier.fillMaxWidth().heightIn(min = 56.dp),
    ) { Text(text, fontSize = 17.sp, fontWeight = FontWeight.SemiBold) }
}
