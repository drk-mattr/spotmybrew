package com.spotmybrew.app.ui.components

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.unit.dp
import com.spotmybrew.app.data.Kind

/**
 * Íconos de trazo copiados de los SVG de los mockups (viewBox 24×24).
 * Se pintan con el tint del `Icon` (el color del trazo es un placeholder).
 */
object AppIcons {
    private fun circle(cx: Float, cy: Float, r: Float) =
        "M${cx - r} ${cy}a$r $r 0 1 0 ${2 * r} 0a$r $r 0 1 0 ${-2 * r} 0z"

    private fun icon(name: String, stroke: Float, vararg paths: String) =
        ImageVector.Builder(name, 24.dp, 24.dp, 24f, 24f).apply {
            paths.forEach {
                addPath(
                    pathData = addPathNodes(it),
                    stroke = SolidColor(Color.Black),
                    strokeLineWidth = stroke,
                    strokeLineCap = StrokeCap.Round,
                    strokeLineJoin = StrokeJoin.Round,
                )
            }
        }.build()

    val Home = icon("home", 2f, "M3 10.5 12 3l9 7.5V20a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z")
    val Explore = icon("explore", 2f, circle(12f, 12f, 9f), "m15.5 8.5-2 5-5 2 2-5z")
    val Plus = icon("plus", 2.6f, "M12 5v14M5 12h14")
    val PlusThin = icon("plus-thin", 2.2f, "M12 5v14M5 12h14")
    val Person = icon("person", 2f, circle(12f, 8f, 4f), "M4 21c0-4 4-6 8-6s8 2 8 6")
    val Close = icon("close", 2.2f, "M6 6l12 12M18 6 6 18")
    val Back = icon("back", 2.2f, "m15 6-6 6 6 6")
    val Arrow = icon("arrow", 2.4f, "M5 12h14M13 6l6 6-6 6")
    val Search = icon("search", 2f, circle(11f, 11f, 7f), "m20 20-4-4")
    val Camera = icon("camera", 2f, "M4 8h3l2-3h6l2 3h3v11H4z", circle(12f, 13f, 3.5f))
    val Image = icon("image", 2f, "M4 5h16v14H4z", circle(9f, 10f, 1.6f), "m20 15-5-5-8 9")
    val Check = icon("check", 2.4f, "m5 12.5 4.5 4.5L19 7.5")
    val Pencil = icon("pencil", 2f, "M4 20h4L19 9l-4-4L4 16z")
    val Pin = icon("pin", 2f, "M12 21s-7-6.5-7-12a7 7 0 0 1 14 0c0 5.5-7 12-7 12z", circle(12f, 9f, 2.5f))
    val Glass = icon("glass", 1.8f, "M6 4h12l-1.5 16h-9z", "M6.5 9h11", "M10 13l1 3M14 12l-1 4")
    /** Taza (café) y tarro (cerveza): los mismos trazos que KindIcon de la web. */
    val Coffee = icon(
        "coffee", 2.2f,
        "M4 9h12v6a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5z", "M16 11h1.5a2.5 2.5 0 0 1 0 5H16", "M8 3c-.6.8-.6 1.7 0 2.5M12 3c-.6.8-.6 1.7 0 2.5",
    )
    val Beer = icon(
        "beer", 2.2f,
        "M6 8h9v11a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2z", "M15 11h2a2 2 0 0 1 2 2v2a2 2 0 0 1-2 2h-2",
        "M6 8a2.5 2.5 0 0 1 1.5-4.5A3 3 0 0 1 12 3a2.8 2.8 0 0 1 3 3v2", "M9.5 12v5M12 12v5",
    )
    val Cup = icon("cup", 1.8f, "M5 8h11v6a5 5 0 0 1-5 5h-1a5 5 0 0 1-5-5z", "M16 10h1.5a2.5 2.5 0 0 1 0 5H16", "M9 3v2M12 3v2")

    val Map = icon("map", 2f, "M9 4 3 6.5v13.5l6-2.5 6 2.5 6-2.5V4l-6 2.5z", "M9 4v13.5M15 6.5V20")
    val Locate = icon("locate", 2f, circle(12f, 12f, 7f), circle(12f, 12f, 2.5f), "M12 2v3M12 19v3M2 12h3M19 12h3")
    val Bell = icon("bell", 2f, "M6 16.5V11a6 6 0 0 1 12 0v5.5l1.5 1.5h-15z", "M10 20.5a2 2 0 0 0 4 0")
    val People = icon(
        "people", 2f, circle(9f, 8f, 3.5f), "M3 20c0-3.5 2.7-5.5 6-5.5s6 2 6 5.5", "M15.5 4.6a3.5 3.5 0 0 1 0 6.8", "M17.5 14.7c2 .6 3.5 2.3 3.5 5.3",
    )
    private const val HEART = "M12 20s-7.5-4.6-7.5-10.2A4.3 4.3 0 0 1 12 7.2a4.3 4.3 0 0 1 7.5 2.6C19.5 15.4 12 20 12 20z"
    private const val BOOKMARK = "M6.5 4h11v16.5L12 16.5l-5.5 4z"
    val Heart = icon("heart", 2f, HEART)
    val HeartFilled = filled("heart-filled", HEART)
    val Bookmark = icon("bookmark", 2f, BOOKMARK)
    val BookmarkFilled = filled("bookmark-filled", BOOKMARK)

    /** Versión rellena (mismo trazo + relleno) para el estado activo. */
    private fun filled(name: String, path: String) =
        ImageVector.Builder(name, 24.dp, 24.dp, 24f, 24f).apply {
            addPath(
                pathData = addPathNodes(path),
                fill = SolidColor(Color.Black),
                stroke = SolidColor(Color.Black),
                strokeLineWidth = 2f,
                strokeLineCap = StrokeCap.Round,
                strokeLineJoin = StrokeJoin.Round,
            )
        }.build()

    fun kind(kind: Kind): ImageVector = if (kind == Kind.Beer) Beer else Coffee
}
