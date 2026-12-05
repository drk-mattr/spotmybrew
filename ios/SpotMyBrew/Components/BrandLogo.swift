import SwiftUI

/// Logo oficial de SpotMyBrew (sello redondo negro con letras amarillas; Assets › BrandLogo, @2x/@3x).
/// `decorative`: cuando el nombre ya va escrito al lado y VoiceOver lo lee ahí.
struct BrandLogo: View {
    var size: CGFloat = 44
    var decorative = false

    var body: some View {
        let image = Image("BrandLogo").resizable().interpolation(.high).scaledToFit()
            .frame(width: size, height: size)
            .overlay(Circle().strokeBorder(Theme.ink.opacity(0.14), lineWidth: 1))
        if decorative {
            image.accessibilityHidden(true)
        } else {
            image.accessibilityLabel(Text(verbatim: "SpotMyBrew"))
        }
    }
}

/// Encabezado de las pantallas de entrada (idioma, correo/código, Face ID): logo + nombre.
struct BrandHeader: View {
    var body: some View {
        HStack(spacing: 12) {
            BrandLogo(size: 44, decorative: true)
            Text(verbatim: "SpotMyBrew").display(20, tracking: -0.02)
        }
        .accessibilityElement(children: .combine)
    }
}
