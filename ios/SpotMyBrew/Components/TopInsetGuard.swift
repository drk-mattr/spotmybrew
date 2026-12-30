import SwiftUI
import UIKit

/// A veces SwiftUI presenta una pantalla completa sin área segura (pasa si se abre mientras se cierra el selector
/// de fotos): el encabezado queda debajo del notch y sus botones no se pueden tocar. Esto mide dónde quedó el
/// contenido y lo baja lo que falte. Si el área segura está bien, no hace nada.
struct TopInsetGuard: ViewModifier {
    @State private var missing: CGFloat = 0

    /// Cuánto bajar el contenido: lo que le falta para librar el área segura de la ventana.
    static func missing(top: CGFloat, windowInset: CGFloat) -> CGFloat { max(0, windowInset - max(0, top)) }

    func body(content: Content) -> some View {
        content
            .padding(.top, missing)
            .background(GeometryReader { geo in
                Color.clear
                    .onAppear { measure(geo.frame(in: .global).minY) }
                    .onChange(of: geo.frame(in: .global).minY) { _, top in measure(top) }
            })
    }

    private func measure(_ top: CGFloat) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first
        let value = Self.missing(top: top, windowInset: window?.safeAreaInsets.top ?? 0)
        if value != missing { missing = value }
    }
}

extension View {
    func topInsetGuard() -> some View { modifier(TopInsetGuard()) }
}
