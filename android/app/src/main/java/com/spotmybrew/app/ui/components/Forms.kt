package com.spotmybrew.app.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.ui.Brand
import com.spotmybrew.app.ui.Inter

/** Campo de formulario con etiqueta arriba y contador opcional (hojas de reclamar y editar lugar). */
@Composable
fun FormField(
    label: String,
    value: String,
    onChange: (String) -> Unit,
    placeholder: String = "",
    max: Int? = null,
    minLines: Int = 1,
    keyboardType: KeyboardType = KeyboardType.Text,
    enabled: Boolean = true,
) {
    val single = minLines <= 1
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(label, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Brand.Muted, modifier = Modifier.weight(1f))
            if (max != null && !single) Text("${value.length}/$max", fontSize = 12.sp, color = Brand.Faint)
        }
        BasicTextField(
            value = value,
            onValueChange = { onChange(if (max != null) it.take(max) else it) },
            singleLine = single,
            minLines = minLines,
            enabled = enabled,
            textStyle = TextStyle(fontFamily = Inter, fontSize = 16.sp, color = Brand.Ink),
            cursorBrush = SolidColor(Brand.Accent),
            keyboardOptions = KeyboardOptions(keyboardType = keyboardType),
            modifier = Modifier.fillMaxWidth().semantics { contentDescription = label },
            decorationBox = { inner ->
                Box(
                    Modifier
                        .fillMaxWidth()
                        .then(if (single) Modifier.height(52.dp) else Modifier)
                        .background(Brand.Bg, RoundedCornerShape(16.dp))
                        .border(1.dp, Brand.Line, RoundedCornerShape(16.dp))
                        .padding(horizontal = 16.dp, vertical = if (single) 0.dp else 14.dp),
                    contentAlignment = if (single) Alignment.CenterStart else Alignment.TopStart,
                ) {
                    if (value.isEmpty()) Text(placeholder, fontSize = 16.sp, color = Brand.Faint)
                    inner()
                }
            },
        )
    }
}

/** Fila de opciones en píldora (una sola elegida): rol del reclamo, tipo de lugar. */
@Composable
fun <T> ChoiceChips(options: List<T>, selected: T?, label: @Composable (T) -> String, onSelect: (T) -> Unit) {
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        options.forEach { option ->
            val on = option == selected
            val shape = RoundedCornerShape(20.dp)
            Box(
                Modifier
                    .height(40.dp)
                    .clip(shape)
                    .background(if (on) Brand.Tint else Brand.Bg)
                    .border(1.dp, if (on) Brand.Accent else Brand.Line, shape)
                    .clickable { onSelect(option) }
                    .semantics { role = Role.RadioButton; this.selected = on }
                    .padding(horizontal = 16.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(label(option), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = if (on) Brand.Accent else Brand.Ink)
            }
        }
    }
}

/** Etiqueta chica en píldora ("Dueño", "Admin", "Suspendido"). */
@Composable
fun TagPill(text: String, color: androidx.compose.ui.graphics.Color = Brand.Accent, modifier: Modifier = Modifier) {
    Box(
        modifier
            .clip(RoundedCornerShape(10.dp))
            .background(color.copy(alpha = 0.16f))
            .padding(horizontal = 8.dp, vertical = 2.dp),
    ) {
        Text(text, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = color)
    }
}
