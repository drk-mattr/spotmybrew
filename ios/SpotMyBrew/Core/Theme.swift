import SwiftUI
import UIKit

/// Tokens de V2 "Night Roast" (design/README.md).
enum Theme {
    static let bg = Color(hex: 0x120E0B)
    static let card = Color(hex: 0x1E1814)
    static let photo = Color(hex: 0x2B1C12)
    static let line = Color(hex: 0x3A2F27)
    static let ink = Color(hex: 0xF6EBDD)
    static let body = Color(hex: 0xE4D6C6)
    static let muted = Color(hex: 0xB5A595)
    static let faint = Color(hex: 0x8C7B6B)
    static let accent = Color(hex: 0xFF6A2B)
    /// Pin y acento de cada tipo de lugar.
    static let coffee = Color(hex: 0xFF6A2B)
    static let beer = Color(hex: 0xF2A93B)
    static let onAccent = Color(hex: 0x120E0B)
    static let star = Color(hex: 0xFFC53D)
    static let starOff = Color(hex: 0x4A3D33)
    static let starBoxOn = Color(hex: 0x3A2A12)
    static let starBoxOff = Color(hex: 0x2A221C)
    static let map = Color(hex: 0x1A1511)
    static let mapRoad = Color(hex: 0x2C241E)
    static let avatarBg = Color(hex: 0xF3D9C6)
    static let avatarInk = Color(hex: 0x5A2F17)
    /// Corazón de los likes.
    static let like = Color(hex: 0xFF4D6D)
    /// Repost activo.
    static let repost = Color(hex: 0x5FD39A)
    /// Acciones destructivas (eliminar cuenta, bloquear).
    static let danger = Color(hex: 0xFF5A4A)

    /// Los mockups miden desde el borde de una pantalla de 844 pt con 47 pt de status bar.
    /// `top(60)` es el espacio que queda debajo del área segura.
    static func top(_ mockup: CGFloat) -> CGFloat { max(0, mockup - 47) }

    /// Espacio al final del scroll para que la barra flotante no tape nada.
    static let navClearance: CGFloat = 120
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

// MARK: - Tipografía

enum AppFont {
    /// Bricolage Grotesque 800. A partir de 32 pt usa el corte óptico de display.
    static func display(_ size: CGFloat) -> Font {
        .custom(size >= 32 ? "BricolageGrotesque-ExtraBold" : "BricolageGrotesque24pt-ExtraBold", fixedSize: size)
    }

    /// Bricolage 800 que sí crece con el tamaño de texto del sistema (tarjetas del feed).
    static func displayScaled(_ size: CGFloat, relativeTo style: Font.TextStyle = .title3) -> Font {
        .custom(size >= 32 ? "BricolageGrotesque-ExtraBold" : "BricolageGrotesque24pt-ExtraBold", size: size, relativeTo: style)
    }

    /// Bricolage Grotesque 600 (el "/ 5" de la pantalla de estrellas).
    static func displaySemibold(_ size: CGFloat) -> Font {
        .custom("BricolageGrotesque24pt-SemiBold", fixedSize: size)
    }

    /// Inter 400–800.
    static func text(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .custom(interName(weight), size: size)
    }

    static func interName(_ weight: Font.Weight) -> String {
        switch weight {
        case .medium: "Inter-Medium"
        case .semibold: "Inter-SemiBold"
        case .bold: "Inter-Bold"
        case .heavy, .black: "Inter-ExtraBold"
        default: "Inter-Regular"
        }
    }

    static func uiDisplay(_ size: CGFloat) -> UIFont {
        UIFont(name: size >= 32 ? "BricolageGrotesque-ExtraBold" : "BricolageGrotesque24pt-ExtraBold", size: size)
            ?? .systemFont(ofSize: size, weight: .heavy)
    }
}

extension View {
    /// Título en Bricolage 800 con tracking en em y caja de línea de una sola línea (`line-height`).
    func display(_ size: CGFloat, tracking em: CGFloat = 0, lineHeight: CGFloat? = nil) -> some View {
        font(AppFont.display(size))
            .tracking(size * em)
            .modifier(LineBox(height: lineHeight.map { $0 * size }, natural: size * 1.2))
    }

    /// Eyebrow en mayúsculas: 13 pt, 700, tracking 0.08 em, color secundario.
    func eyebrow(_ size: CGFloat = 13, weight: Font.Weight = .bold, tracking em: CGFloat = 0.08) -> some View {
        font(AppFont.text(size, weight)).tracking(size * em)
    }
}

/// Recorta (o agranda) la caja de una línea como hace `line-height` en CSS, centrando el texto.
private struct LineBox: ViewModifier {
    let height: CGFloat?
    let natural: CGFloat

    func body(content: Content) -> some View {
        if let height {
            content.padding(.vertical, (height - natural) / 2)
        } else {
            content
        }
    }
}

/// Título de varias líneas con line-height menor a 1 (SwiftUI no deja `lineSpacing` negativo en iOS 17).
/// Cada línea mide `size × lineHeight`; los acentos que se salen de la caja se dibujan fuera de ella, como en CSS.
struct TightTitle: View {
    let text: String
    var size: CGFloat
    var lineHeight: CGFloat = 0.95
    var tracking: CGFloat = -0.035
    var color: Color = Theme.ink

    var body: some View {
        let overflow = ceil(size * max(0, 1.2 - lineHeight))
        TightLabel(text: text, size: size, lineHeight: lineHeight, tracking: tracking, color: color, overflow: overflow)
            .padding(.top, -overflow)
            .accessibilityElement()
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct TightLabel: UIViewRepresentable {
    let text: String
    let size: CGFloat
    let lineHeight: CGFloat
    let tracking: CGFloat
    let color: Color
    let overflow: CGFloat

    final class Label: UILabel {
        var topInset: CGFloat = 0
        override func drawText(in rect: CGRect) {
            super.drawText(in: rect.inset(by: UIEdgeInsets(top: topInset, left: 0, bottom: 0, right: 0)))
        }
        override func sizeThatFits(_ size: CGSize) -> CGSize {
            let fit = super.sizeThatFits(CGSize(width: size.width, height: .greatestFiniteMagnitude))
            return CGSize(width: fit.width, height: fit.height + topInset)
        }
    }

    func makeUIView(context: Context) -> Label {
        let label = Label()
        label.numberOfLines = 0
        label.lineBreakMode = .byWordWrapping
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.adjustsFontForContentSizeCategory = false
        return label
    }

    func updateUIView(_ label: Label, context: Context) {
        let font = AppFont.uiDisplay(size)
        let lineBox = size * lineHeight
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = lineBox
        paragraph.maximumLineHeight = lineBox
        paragraph.lineBreakMode = .byWordWrapping
        label.topInset = overflow
        label.attributedText = NSAttributedString(string: text, attributes: [
            .font: font,
            .kern: size * tracking,
            .foregroundColor: UIColor(color),
            .paragraphStyle: paragraph,
        ])
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Label, context: Context) -> CGSize? {
        let width = proposal.width ?? UIScreen.main.bounds.width
        let fit = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: ceil(fit.height))
    }
}

// MARK: - Botones y superficies

/// Botón principal en píldora: 60 de alto, Inter 700.
struct PrimaryButtonStyle: ButtonStyle {
    var height: CGFloat = 60
    var size: CGFloat = 17

    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonBody(configuration: configuration, height: height, size: size)
    }

    private struct PrimaryButtonBody: View {
        @Environment(\.isEnabled) private var enabled
        let configuration: Configuration
        let height: CGFloat
        let size: CGFloat

        var body: some View {
            configuration.label
                .font(AppFont.text(size, .bold))
                .frame(maxWidth: .infinity, minHeight: height)
                .foregroundStyle(Theme.onAccent)
                .background(Theme.accent, in: Capsule())
                .opacity(enabled ? (configuration.isPressed ? 0.85 : 1) : 0.45)
        }
    }
}

/// Píldora oscura (fondo de tarjeta) para acciones secundarias.
struct SecondaryButtonStyle: ButtonStyle {
    var height: CGFloat = 56
    var size: CGFloat = 16

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppFont.text(size, .semibold))
            .frame(maxWidth: .infinity, minHeight: height)
            .foregroundStyle(Theme.ink)
            .background(Theme.card, in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

extension View {
    /// Tarjeta: fondo #1E1814, radio 28, sin borde.
    func cardStyle(radius: CGFloat = 28) -> some View {
        background(Theme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// Fila: padding 14/18, radio 20, sin borde.
    func rowStyle() -> some View {
        padding(.horizontal, 18).padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// Campo: 56 de alto, radio 16, borde 1 px.
    func fieldStyle() -> some View {
        font(AppFont.text(17))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.line, lineWidth: 1))
    }
}
