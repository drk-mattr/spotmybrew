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
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

object Brand {
    val Bg = Color(0xFF120E0B)
    val Card = Color(0xFF1E1814)
    val Ink = Color(0xFFF6EBDD)
    val Muted = Color(0xFFB5A595)
    val Line = Color(0xFF3A2F27)
    val Field = Color(0xFF3A2F27)
    val Accent = Color(0xFFFF6A2B)
    val Star = Color(0xFFFFC53D)
    val StarOff = Color(0xFF4A3D33)
    val Tint = Color(0xFF2B1C12)
    val OnAccent = Color(0xFF120E0B)

    fun display(size: Int) = TextStyle(fontSize = size.sp, fontWeight = FontWeight.ExtraBold, color = Ink, letterSpacing = (-0.03 * size).sp)
}

@Composable
fun SpotMyBrewTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = darkColorScheme(
            primary = Brand.Accent,
            onPrimary = Brand.OnAccent,
            surfaceVariant = Brand.Card,
            onSurfaceVariant = Brand.Muted,
            outline = Brand.Line,
            background = Brand.Bg,
            surface = Brand.Bg,
            onSurface = Brand.Ink,
            secondaryContainer = Brand.Accent,
            onSecondaryContainer = Brand.OnAccent,
        ),
        content = content,
    )
}

@Composable
fun PrimaryButton(text: String, enabled: Boolean = true, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        enabled = enabled,
        shape = RoundedCornerShape(30.dp),
        colors = ButtonDefaults.buttonColors(containerColor = Brand.Accent, contentColor = Brand.OnAccent),
        modifier = modifier.fillMaxWidth().heightIn(min = 60.dp),
    ) { Text(text, fontSize = 17.sp, fontWeight = FontWeight.Bold) }
}

@Composable
fun SecondaryButton(text: String, modifier: Modifier = Modifier, onClick: () -> Unit) {
    OutlinedButton(
        onClick = onClick,
        shape = RoundedCornerShape(30.dp),
        border = BorderStroke(1.dp, Brand.Line),
        colors = ButtonDefaults.outlinedButtonColors(containerColor = Brand.Card, contentColor = Brand.Ink),
        modifier = modifier.fillMaxWidth().heightIn(min = 56.dp),
    ) { Text(text, fontSize = 17.sp, fontWeight = FontWeight.SemiBold) }
}
