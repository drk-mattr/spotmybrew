import SwiftUI

/// Colores del mapa y de CarPlay, en UIKit.
enum Palette {
    static let coffee = UIColor(Theme.coffee)
    static let beer = UIColor(Theme.beer)
    static let guidance = UIColor(red: 0x1C / 255, green: 0x4F / 255, blue: 0xA8 / 255, alpha: 1)
    static let route = UIColor(red: 0x2F / 255, green: 0x7B / 255, blue: 0xF6 / 255, alpha: 1)

    static func color(_ kind: Spot.Kind) -> UIColor { kind == .coffee ? coffee : beer }
}
