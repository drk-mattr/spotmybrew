import CoreLocation

/// Pide una sola ubicación con async/await.
@MainActor
final class LocationProvider: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocationCoordinate2D, Error>?

    struct Denied: LocalizedError {
        var errorDescription: String? { L("Activa la ubicación en Ajustes para ver lugares cerca.") }
    }

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
    }

    /// Permiso actual. En el modo de ejemplo se puede forzar con `-location denied|undetermined`.
    var status: CLAuthorizationStatus {
        #if DEBUG
        if let forced = DebugLaunch.locationStatus { return forced }
        #endif
        return manager.authorizationStatus
    }

    var authorized: Bool { status == .authorizedWhenInUse || status == .authorizedAlways }

    /// Pide permiso (si no se ha decidido) y espera la respuesta. Regresa si quedó autorizado.
    func requestAuthorization() async -> Bool {
        guard status == .notDetermined else { return authorized }
        return (try? await current()) != nil
    }

    func current() async throws -> CLLocationCoordinate2D {
        #if DEBUG
        if DebugLaunch.enabled {
            guard authorized else { throw Denied() }
            return CLLocationCoordinate2D(latitude: MockData.base.lat, longitude: MockData.base.lng)
        }
        #endif
        if let cached = manager.location, cached.timestamp.timeIntervalSinceNow > -60 {
            return cached.coordinate
        }
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            switch manager.authorizationStatus {
            case .notDetermined: manager.requestWhenInUseAuthorization()
            case .denied, .restricted: finish(.failure(Denied()))
            default: manager.requestLocation()
            }
        }
    }

    /// Ubicación sin pedir permiso: nil si el usuario no la ha autorizado o falla.
    func currentIfAuthorized() async -> CLLocationCoordinate2D? {
        switch status {
        case .authorizedWhenInUse, .authorizedAlways: return try? await current()
        default: return nil
        }
    }

    private func finish(_ result: Result<CLLocationCoordinate2D, Error>) {
        continuation?.resume(with: result)
        continuation = nil
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard continuation != nil else { return }
            switch manager.authorizationStatus {
            case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
            case .denied, .restricted: finish(.failure(Denied()))
            default: break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let coordinate = locations.last?.coordinate else { return }
        Task { @MainActor in finish(.success(coordinate)) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in finish(.failure(error)) }
    }
}
