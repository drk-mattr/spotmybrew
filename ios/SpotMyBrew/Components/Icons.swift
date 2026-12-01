import SwiftUI

/// Íconos de línea de los mockups (viewBox 24×24, stroke-linecap round).
enum IconName {
    case home, compass, plus, person, search, close, back, arrow, camera, pencil, pin, glass, cup
}

struct Icon: View {
    let name: IconName
    var size: CGFloat = 24
    var lineWidth: CGFloat = 2

    var body: some View {
        IconShape(name: name)
            .stroke(style: StrokeStyle(lineWidth: lineWidth * size / 24, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct IconShape: Shape {
    let name: IconName

    func path(in rect: CGRect) -> Path {
        let s = rect.width / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
        func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGRect {
            CGRect(x: rect.minX + (x - r) * s, y: rect.minY + (y - r) * s, width: 2 * r * s, height: 2 * r * s)
        }
        func lines(_ path: inout Path, _ pts: [(CGFloat, CGFloat)], close: Bool = false) {
            path.move(to: p(pts[0].0, pts[0].1))
            pts.dropFirst().forEach { path.addLine(to: p($0.0, $0.1)) }
            if close { path.closeSubpath() }
        }

        var path = Path()
        switch name {
        case .home:
            path.move(to: p(3, 10.5))
            path.addLine(to: p(12, 3))
            path.addLine(to: p(21, 10.5))
            path.addLine(to: p(21, 20))
            path.addQuadCurve(to: p(20, 21), control: p(21, 21))
            path.addLine(to: p(15, 21))
            path.addLine(to: p(15, 15))
            path.addLine(to: p(9, 15))
            path.addLine(to: p(9, 21))
            path.addLine(to: p(4, 21))
            path.addQuadCurve(to: p(3, 20), control: p(3, 21))
            path.closeSubpath()
        case .compass:
            path.addEllipse(in: circle(12, 12, 9))
            lines(&path, [(15.5, 8.5), (13.5, 13.5), (8.5, 15.5), (10.5, 10.5)], close: true)
        case .plus:
            lines(&path, [(12, 5), (12, 19)])
            lines(&path, [(5, 12), (19, 12)])
        case .person:
            path.addEllipse(in: circle(12, 8, 4))
            path.move(to: p(4, 21))
            path.addCurve(to: p(12, 15), control1: p(4, 17), control2: p(8, 15))
            path.addCurve(to: p(20, 21), control1: p(16, 15), control2: p(20, 17))
        case .search:
            path.addEllipse(in: circle(11, 11, 7))
            lines(&path, [(20, 20), (16, 16)])
        case .close:
            lines(&path, [(6, 6), (18, 18)])
            lines(&path, [(18, 6), (6, 18)])
        case .back:
            lines(&path, [(15, 6), (9, 12), (15, 18)])
        case .arrow:
            lines(&path, [(5, 12), (19, 12)])
            lines(&path, [(13, 6), (19, 12), (13, 18)])
        case .camera:
            lines(&path, [(4, 8), (7, 8), (9, 5), (15, 5), (17, 8), (20, 8), (20, 19), (4, 19)], close: true)
            path.addEllipse(in: circle(12, 13, 3.5))
        case .pencil:
            lines(&path, [(4, 20), (8, 20), (19, 9), (15, 5), (4, 16)], close: true)
        case .pin:
            path.move(to: p(12, 21))
            path.addCurve(to: p(5, 9), control1: p(12, 21), control2: p(5, 14.5))
            path.addArc(center: p(12, 9), radius: 7 * s, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            path.addCurve(to: p(12, 21), control1: p(19, 14.5), control2: p(12, 21))
            path.closeSubpath()
            path.addEllipse(in: circle(12, 9, 2.5))
        case .glass:
            lines(&path, [(6, 4), (18, 4), (16.5, 20), (7.5, 20)], close: true)
            lines(&path, [(6.5, 9), (17.5, 9)])
            lines(&path, [(10, 13), (11, 16)])
            lines(&path, [(14, 12), (13, 16)])
        case .cup:
            lines(&path, [(5, 8), (17, 8), (16, 19), (6, 19)], close: true)
            path.move(to: p(17, 10))
            path.addCurve(to: p(17, 15), control1: p(20.5, 10), control2: p(20.5, 15))
            lines(&path, [(9, 3), (9, 5)])
            lines(&path, [(13, 3), (13, 5)])
        }
        return path
    }
}

/// Estrella rellena de 5 puntas.
struct StarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY + rect.height * 0.04)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * 0.45
        var path = Path()
        for i in 0..<10 {
            let r = i.isMultiple(of: 2) ? outer : inner
            let angle = Double(i) * .pi / 5 - .pi / 2
            let point = CGPoint(x: center.x + CGFloat(cos(angle)) * r, y: center.y + CGFloat(sin(angle)) * r)
            i == 0 ? path.move(to: point) : path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }
}

/// El latte con corazón del mockup de entrar (viewBox 200×200).
struct LatteArt: View {
    var cup = Color(hex: 0x2A211B)
    var rim = Color(hex: 0xE9DCCB)
    var crema = Color(hex: 0x5A2F17)
    var coffee = Color(hex: 0x9A5A2B)
    var foam = Color(hex: 0xF3E3CC)
    var radii: (CGFloat, CGFloat, CGFloat, CGFloat) = (98, 86, 72, 66)

    var body: some View {
        GeometryReader { geo in
            let k = geo.size.width / 200
            ZStack {
                Circle().fill(cup).frame(width: 2 * radii.0 * k)
                Circle().fill(rim).frame(width: 2 * radii.1 * k)
                Circle().fill(crema).frame(width: 2 * radii.2 * k)
                Circle().fill(coffee).frame(width: 2 * radii.3 * k)
                HeartShape(outer: true).fill(foam)
                HeartShape(outer: false).fill(coffee)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

private struct HeartShape: Shape {
    let outer: Bool

    func path(in rect: CGRect) -> Path {
        let k = rect.width / 200
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * k, y: rect.minY + y * k) }
        var path = Path()
        if outer {
            path.move(to: p(100, 146))
            path.addCurve(to: p(82, 73), control1: p(56, 116), control2: p(58, 76))
            path.addCurve(to: p(100, 88), control1: p(93, 72), control2: p(100, 81))
            path.addCurve(to: p(118, 73), control1: p(100, 81), control2: p(107, 72))
            path.addCurve(to: p(100, 146), control1: p(142, 76), control2: p(144, 116))
        } else {
            path.move(to: p(100, 128))
            path.addCurve(to: p(90, 88), control1: p(76, 111), control2: p(77, 90))
            path.addCurve(to: p(100, 97), control1: p(96, 88), control2: p(100, 93))
            path.addCurve(to: p(110, 88), control1: p(100, 93), control2: p(104, 88))
            path.addCurve(to: p(100, 128), control1: p(123, 90), control2: p(124, 111))
        }
        path.closeSubpath()
        return path
    }
}
