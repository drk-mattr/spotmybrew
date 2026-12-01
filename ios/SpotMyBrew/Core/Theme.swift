import SwiftUI

enum Theme {
    static let bg = Color(red: 0.984, green: 0.969, blue: 0.949)
    static let card = Color.white
    static let ink = Color(red: 0.122, green: 0.102, blue: 0.090)
    static let muted = Color(red: 0.420, green: 0.369, blue: 0.333)
    static let line = Color(red: 0.929, green: 0.894, blue: 0.859)
    static let field = Color(red: 0.851, green: 0.812, blue: 0.776)
    static let accent = Color(red: 0.706, green: 0.314, blue: 0.102)
    static let star = Color(red: 0.878, green: 0.627, blue: 0.129)
    static let starOff = Color(red: 0.867, green: 0.824, blue: 0.780)
    static let tint = Color(red: 0.914, green: 0.863, blue: 0.812)

    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded) }
}

struct PrimaryButtonStyle: ButtonStyle {
    var secondary = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 56)
            .foregroundStyle(secondary ? Theme.ink : .white)
            .background(secondary ? Theme.card : Theme.accent)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(secondary ? Theme.field : .clear, lineWidth: 1.5))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

extension View {
    func cardStyle() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.line))
    }

    func fieldStyle() -> some View {
        padding(.horizontal, 16)
            .frame(minHeight: 52)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.field, lineWidth: 1.5))
    }
}
