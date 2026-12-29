import CoreLocation

/// Cuentas en metros con aproximación plana alrededor de un punto (sobra para tramos de calle).
enum Geo {
    static func offset(_ origin: CLLocationCoordinate2D, _ p: CLLocationCoordinate2D) -> (x: Double, y: Double) {
        ((p.longitude - origin.longitude) * 111_320 * cos(origin.latitude * .pi / 180),
         (p.latitude - origin.latitude) * 110_540)
    }

    static func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let d = offset(a, b)
        return hypot(d.x, d.y)
    }

    /// Rumbo de a hacia b en grados: 0 norte, 90 este.
    static func bearing(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let d = offset(a, b)
        let degrees = atan2(d.x, d.y) * 180 / .pi
        return degrees < 0 ? degrees + 360 : degrees
    }

    /// Punto de a–b más cercano a p: qué fracción del tramo es y a cuántos metros queda.
    static func project(_ p: CLLocationCoordinate2D, on a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> (fraction: Double, offset: Double) {
        let ab = offset(a, b), ap = offset(a, p)
        let length2 = ab.x * ab.x + ab.y * ab.y
        let t = length2 == 0 ? 0 : min(1, max(0, (ap.x * ab.x + ap.y * ab.y) / length2))
        return (t, hypot(ap.x - ab.x * t, ap.y - ab.y * t))
    }
}
