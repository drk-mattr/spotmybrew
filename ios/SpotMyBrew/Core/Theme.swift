import SwiftUI

enum Theme {
    static let bg = Color(red: 0.071, green: 0.055, blue: 0.043)
    static let card = Color(red: 0.118, green: 0.094, blue: 0.078)
    static let ink = Color(red: 0.965, green: 0.922, blue: 0.867)
    static let muted = Color(red: 0.710, green: 0.647, blue: 0.584)
    static let line = Color(red: 0.227, green: 0.184, blue: 0.153)
    static let field = Color(red: 0.227, green: 0.184, blue: 0.153)
    static let accent = Color(red: 1.0, green: 0.416, blue: 0.169)
    static let star = Color(red: 1.0, green: 0.773, blue: 0.239)
    static let starOff = Color(red: 0.290, green: 0.239, blue: 0.200)
    static let tint = Color(red: 0.169, green: 0.110, blue: 0.071)

    static let onAccent = Color(red: 0.071, green: 0.055, blue: 0.043)

    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .default) }
}

struct PrimaryButtonStyle: ButtonStyle {
    var secondary = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 60)
            .foregroundStyle(secondary ? Theme.ink : Theme.onAccent)
            .background(secondary ? Theme.card : Theme.accent)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(secondary ? Theme.field : .clear, lineWidth: 1.5))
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
