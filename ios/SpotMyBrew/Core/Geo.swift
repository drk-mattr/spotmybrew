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
