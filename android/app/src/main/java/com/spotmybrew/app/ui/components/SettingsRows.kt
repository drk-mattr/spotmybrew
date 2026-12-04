package com.spotmybrew.app.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.spotmybrew.app.data.Languages
import com.spotmybrew.app.ui.Brand

/** Tarjeta de Configuración con renglones separados por una línea. */
@Composable
fun SettingsCard(background: Color = Brand.Card, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(background), content = content)
}

@Composable
fun SettingsDivider() = HorizontalDivider(color = Brand.Line, thickness = 1.dp, modifier = Modifier.padding(horizontal = 16.dp))

/** Renglón con switch: título, explicación opcional y todo el renglón se puede tocar. */
@Composable
fun SwitchRow(title: String, subtitle: String? = null, checked: Boolean, enabled: Boolean = true, onChange: (Boolean) -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 56.dp)
            .toggleable(value = checked, enabled = enabled, role = Role.Switch, onValueChange = onChange)
            .padding(horizontal = 16.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = if (enabled) Brand.Ink else Brand.Faint)
            subtitle?.let { Text(it, fontSize = 13.sp, color = Brand.Muted) }
        }
        Switch(
            checked = checked, onCheckedChange = null, enabled = enabled,
            colors = SwitchDefaults.colors(
                checkedThumbColor = Brand.OnAccent, checkedTrackColor = Brand.Accent,
                uncheckedThumbColor = Brand.Muted, uncheckedTrackColor = Brand.Bg, uncheckedBorderColor = Brand.Line,
            ),
        )
    }
}

/** Renglón que abre algo (texto + flecha). */
@Composable
fun LinkRow(title: String, subtitle: String? = null, color: Color = Brand.Ink, onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 56.dp)
            .clickable(role = Role.Button, onClick = onClick)
            .padding(horizontal = 16.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = color)
            subtitle?.let { Text(it, fontSize = 13.sp, color = Brand.Muted) }
        }
        Icon(AppIcons.Arrow, null, tint = Brand.Muted, modifier = Modifier.size(18.dp))
    }
}

/**
 * Lista de idiomas (de [Languages.all], cada uno en su propio idioma) con el activo marcado.
 * Se usa en el primer arranque y en Configuración → Idioma.
 */
@Composable
fun LanguageOptions(selected: String, background: Color = Brand.Card, onSelect: (String) -> Unit) {
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(background).selectableGroup()) {
        Languages.all.forEachIndexed { i, lang ->
            if (i > 0) SettingsDivider()
            val on = lang.code == selected
            Row(
                Modifier
                    .fillMaxWidth()
                    .heightIn(min = 56.dp)
                    .selectable(selected = on, role = Role.RadioButton) { if (!on) onSelect(lang.code) }
                    .padding(horizontal = 16.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Icon(SocialIcons.Globe, null, tint = if (on) Brand.Accent else Brand.Muted, modifier = Modifier.size(20.dp))
                Text(lang.name, fontSize = 16.sp, fontWeight = if (on) FontWeight.Bold else FontWeight.SemiBold, modifier = Modifier.weight(1f))
                Box(
                    Modifier.size(24.dp).clip(CircleShape).background(if (on) Brand.Accent else Brand.Bg),
                    contentAlignment = Alignment.Center,
                ) {
                    if (on) Icon(AppIcons.Check, null, tint = Brand.OnAccent, modifier = Modifier.size(16.dp))
                }
            }
        }
    }
}
