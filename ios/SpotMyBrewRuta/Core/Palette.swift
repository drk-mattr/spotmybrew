import UIKit

/// Los tonos "Night Roast" de la app principal.
enum Palette {
    static let coffee = UIColor(red: 0xFF / 255, green: 0x6A / 255, blue: 0x2B / 255, alpha: 1)
    static let beer = UIColor(red: 0xF2 / 255, green: 0xA9 / 255, blue: 0x3B / 255, alpha: 1)
    static let guidance = UIColor(red: 0x1C / 255, green: 0x4F / 255, blue: 0xA8 / 255, alpha: 1)
    static let route = UIColor(red: 0x2F / 255, green: 0x7B / 255, blue: 0xF6 / 255, alpha: 1)

    static func color(_ kind: Spot.Kind) -> UIColor { kind == .coffee ? coffee : beer }
}
