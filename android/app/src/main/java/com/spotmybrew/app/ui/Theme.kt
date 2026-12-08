package com.spotmybrew.app.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.R
import com.spotmybrew.app.data.Kind

/** Bricolage Grotesque: títulos y números (800). Instancias estáticas del variable de Google Fonts (OFL). */
val Bricolage = FontFamily(
    Font(R.font.bricolage_grotesque_semibold, FontWeight.SemiBold),
    Font(R.font.bricolage_grotesque_extrabold, FontWeight.ExtraBold),
)

/** Inter: cuerpo de texto (400–700). */
val Inter = FontFamily(
    Font(R.font.inter_regular, FontWeight.Normal),
    Font(R.font.inter_medium, FontWeight.Medium),
    Font(R.font.inter_semibold, FontWeight.SemiBold),
    Font(R.font.inter_bold, FontWeight.Bold),
)

/** Tokens del diseño V2 "Night Roast" (design/README.md). */
object Brand {
    val Bg = Color(0xFF120E0B)
    val Card = Color(0xFF1E1814)
    val Ink = Color(0xFFF6EBDD)
    val InkSoft = Color(0xFFE4D6C6)
    val Muted = Color(0xFFB5A595)
    val Faint = Color(0xFF8C7B6B)
    val Line = Color(0xFF3A2F27)
    val Dashed = Color(0xFF4A3D33)
    val Accent = Color(0xFFFF6A2B)
    val Star = Color(0xFFFFC53D)
    val StarOff = Color(0xFF4A3D33)
    val StarBoxOn = Color(0xFF3A2A12)
    val StarBoxOff = Color(0xFF2A221C)
    val Tint = Color(0xFF2B1C12)
    val Map = Color(0xFF1A1511)
    val MapStreet = Color(0xFF2C241E)
    val OnAccent = Color(0xFF120E0B)
    val AvatarBg = Color(0xFFF3D9C6)
    val AvatarInk = Color(0xFF5A2F17)

    /** Color de cada tipo de lugar (pin, badge, ícono). */
    val Coffee = Color(0xFFFF6A2B)
    val Beer = Color(0xFFF2A93B)

    /** Rojo claro con contraste AA (≈7:1) sobre el fondo #120E0B. */
    val Error = Color(0xFFFF8A75)
    /** Verde del repost (como iOS). */
    val Repost = Color(0xFF5FD39A)

    /** Títulos y números: Bricolage 800, interlineado ~0.95 y tracking negativo (em). */
    fun display(size: Int, tracking: Double = -0.03, lineHeight: Double = 0.95, color: Color = Ink) = TextStyle(
        fontFamily = Bricolage,
        fontSize = size.sp,
        fontWeight = FontWeight.ExtraBold,
        color = color,
        letterSpacing = tracking.em,
        lineHeight = lineHeight.em,
    )
}

val Kind.color: Color get() = if (this == Kind.Beer) Brand.Beer else Brand.Coffee

private val BaseType = Typography()

private fun TextStyle.inter() = copy(fontFamily = Inter)

val AppTypography = Typography(
    displayLarge = BaseType.displayLarge.copy(fontFamily = Bricolage, fontWeight = FontWeight.ExtraBold),
    displayMedium = BaseType.displayMedium.copy(fontFamily = Bricolage, fontWeight = FontWeight.ExtraBold),
    displaySmall = BaseType.displaySmall.copy(fontFamily = Bricolage, fontWeight = FontWeight.ExtraBold),
    headlineLarge = BaseType.headlineLarge.copy(fontFamily = Bricolage, fontWeight = FontWeight.ExtraBold),
    headlineMedium = BaseType.headlineMedium.copy(fontFamily = Bricolage, fontWeight = FontWeight.ExtraBold),
    headlineSmall = BaseType.headlineSmall.copy(fontFamily = Bricolage, fontWeight = FontWeight.ExtraBold),
    titleLarge = BaseType.titleLarge.inter(),
    titleMedium = BaseType.titleMedium.inter(),
    titleSmall = BaseType.titleSmall.inter(),
    bodyLarge = TextStyle(fontFamily = Inter, fontSize = 16.sp, lineHeight = 1.45.em),
    bodyMedium = BaseType.bodyMedium.inter(),
    bodySmall = BaseType.bodySmall.inter(),
    labelLarge = BaseType.labelLarge.inter(),
    labelMedium = BaseType.labelMedium.inter(),
    labelSmall = BaseType.labelSmall.inter(),
)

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
            onBackground = Brand.Ink,
            surface = Brand.Bg,
            onSurface = Brand.Ink,
            surfaceContainerLow = Brand.Card,
            surfaceContainer = Brand.Card,
            surfaceContainerHigh = Brand.Card,
            secondaryContainer = Brand.Accent,
            onSecondaryContainer = Brand.OnAccent,
            error = Brand.Error,
        ),
        typography = AppTypography,
    ) {
        Surface(color = Brand.Bg, contentColor = Brand.Ink, content = content)
    }
}

/** Botón principal: píldora naranja de 60 dp con texto oscuro. */
@Composable
fun PrimaryButton(
    text: String,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    height: Dp = 60.dp,
    fontSize: Int = 17,
    trailingIcon: ImageVector? = null,
    onClick: () -> Unit,
) {
    Button(
        onClick = onClick,
        enabled = enabled,
        shape = RoundedCornerShape(height / 2),
        colors = ButtonDefaults.buttonColors(
            containerColor = Brand.Accent,
            contentColor = Brand.OnAccent,
            disabledContainerColor = Brand.Accent.copy(alpha = 0.35f),
            disabledContentColor = Brand.OnAccent.copy(alpha = 0.7f),
        ),
        modifier = modifier.fillMaxWidth().height(height),
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(text, fontFamily = Inter, fontSize = fontSize.sp, fontWeight = FontWeight.Bold)
            trailingIcon?.let { Icon(it, null, modifier = Modifier.size(20.dp)) }
        }
    }
}

/** Botón secundario: píldora de tarjeta con borde de línea. */
@Composable
fun SecondaryButton(
    text: String,
    modifier: Modifier = Modifier,
    height: Dp = 56.dp,
    leadingIcon: ImageVector? = null,
    bordered: Boolean = true,
    onClick: () -> Unit,
) {
    OutlinedButton(
        onClick = onClick,
        shape = RoundedCornerShape(height / 2),
        border = if (bordered) BorderStroke(1.dp, Brand.Line) else null,
        colors = ButtonDefaults.outlinedButtonColors(containerColor = Brand.Card, contentColor = Brand.Ink),
        modifier = modifier.fillMaxWidth().height(height),
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
            leadingIcon?.let { Icon(it, null, modifier = Modifier.size(18.dp)) }
            Text(text, fontFamily = Inter, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
        }
    }
}
