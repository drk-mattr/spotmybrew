import CoreLocation
import MapKit

/// Radio del mapa: "500 m · 1 km · 2 km · 5 km · 10 km". Default 2 km.
enum MapRadius: Int, CaseIterable, Identifiable, Hashable {
    case m500 = 500, km1 = 1000, km2 = 2000, km5 = 5000, km10 = 10000

    static let `default`: MapRadius = .km2
    /// Sin permiso de ubicación el mapa (y lo demás) usa el centro de Tijuana por defecto.
    static let tijuana = CLLocationCoordinate2D(latitude: 32.5149, longitude: -117.0382)

    var id: Int { rawValue }
    var meters: Int { rawValue }

    /// "500 m", "2 km".
    var label: String { rawValue < 1000 ? "\(rawValue) m" : "\(rawValue / 1000) km" }

    /// Región que deja ver todo el círculo con un poco de aire (y lugar para la hoja de abajo).
    func region(center: CLLocationCoordinate2D) -> MKCoordinateRegion {
        let span = Double(meters) * 2 * 1.35
        var region = MKCoordinateRegion(center: center, latitudinalMeters: span * 1.25, longitudinalMeters: span)
        // La hoja de abajo tapa más que los chips de arriba: la cámara mira un poco más al sur
        // para que el círculo quede en la parte visible.
        region.center.latitude -= region.span.latitudeDelta * Self.focusShift
        return region
    }

    static let focusShift = 0.1

    /// El punto que el usuario "está viendo" (centro del círculo) para una región de la cámara.
    static func focus(of region: MKCoordinateRegion) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: region.center.latitude + region.span.latitudeDelta * focusShift, longitude: region.center.longitude)
    }

    /// "12 lugares en 2 km" / "1 lugar en 500 m".
    func countLabel(_ count: Int) -> String { L("\(Format.places(count)) en \(label)") }

    /// ¿Se movió el mapa lo suficiente para ofrecer "Buscar en esta zona"?
    /// Más de un cuarto del radio desde donde buscamos (mínimo 150 m).
    func movedEnough(from searched: CLLocationCoordinate2D, to center: CLLocationCoordinate2D) -> Bool {
        Geo.distance(searched, center) > max(150, Double(meters) * 0.25)
    }
}
