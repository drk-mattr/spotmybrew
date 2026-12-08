package com.spotmybrew.app.ui.components

import androidx.compose.foundation.Image
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.spotmybrew.app.R
import com.spotmybrew.app.ui.Brand

/**
 * Logo oficial de SpotMyBrew (sello redondo negro con letras amarillas, `web/public/brand/logo-circle-512.png`).
 * `decorative`: cuando el nombre ya va escrito al lado y TalkBack lo lee ahí. Igual que `BrandLogo` de iOS.
 */
@Composable
fun BrandLogo(size: Dp = 44.dp, decorative: Boolean = false, modifier: Modifier = Modifier) {
    Image(
        painterResource(R.drawable.brand_logo),
        contentDescription = if (decorative) null else "SpotMyBrew",
        modifier = modifier.size(size).clip(CircleShape).border(1.dp, Brand.Ink.copy(alpha = 0.14f), CircleShape),
    )
}

/** Encabezado de las pantallas de entrada (idioma, correo/código, huella): logo + nombre. */
@Composable
fun BrandHeader(modifier: Modifier = Modifier) {
    Row(
        modifier.semantics(mergeDescendants = true) { contentDescription = "SpotMyBrew" },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        BrandLogo(44.dp, decorative = true)
        Text("SpotMyBrew", style = Brand.display(20, tracking = -0.02, lineHeight = 1.0), modifier = Modifier.clearAndSetSemantics {})
    }
}
