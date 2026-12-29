import CoreLocation

/// Cuentas de distancia para listas y el alta de lugares (precisión de metros, suficiente a escala de ciudad).
enum Geo {
    static let earthRadius = 6_371_000.0

    /// Distancia en metros (haversine).
    static func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let dLat = (b.latitude - a.latitude) * .pi / 180
        let dLng = (b.longitude - a.longitude) * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2)
            + cos(a.latitude * .pi / 180) * cos(b.latitude * .pi / 180) * sin(dLng / 2) * sin(dLng / 2)
        return 2 * earthRadius * asin(min(1, h.squareRoot()))
    }
}

extension Geo {
    /// Hasta dónde puedes mover el pin al dar de alta un lugar (el API acepta hasta 300 m).
    static let addRadius = 150.0

    /// Si `point` queda a más de `maxMeters` de `center`, lo regresa al borde del círculo en la misma dirección.
    static func clamp(_ point: CLLocationCoordinate2D, around center: CLLocationCoordinate2D, maxMeters: Double = addRadius) -> CLLocationCoordinate2D {
        let d = distance(center, point)
        guard d > maxMeters, d > 0 else { return point }
        // A esta escala lat/lng son casi lineales; el margen asegura quedar dentro aunque redondee.
        let f = maxMeters * 0.999 / d
        return CLLocationCoordinate2D(
            latitude: center.latitude + (point.latitude - center.latitude) * f,
            longitude: center.longitude + (point.longitude - center.longitude) * f
        )
    }
}

/// Navegación: cuentas en metros con aproximación plana alrededor de un punto (sobra para tramos de calle).
extension Geo {
    static func offset(_ origin: CLLocationCoordinate2D, _ p: CLLocationCoordinate2D) -> (x: Double, y: Double) {
        // El mismo radio que `distance`, para que las dos cuentas coincidan.
        let degree = earthRadius * .pi / 180
        return ((p.longitude - origin.longitude) * degree * cos(origin.latitude * .pi / 180),
                (p.latitude - origin.latitude) * degree)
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
