import CoreLocation

/// Una sola ubicación para el widget. Nunca pide permiso: usa el que ya se le dio a la app.
@MainActor
final class WidgetLocation: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocationCoordinate2D?, Never>?

    var authorized: Bool { manager.isAuthorizedForWidgetUpdates }

    /// nil si falla o si tarda más de 8 s (el sistema le da poco tiempo al widget).
    func current() async -> CLLocationCoordinate2D? {
        if let cached = manager.location, cached.timestamp.timeIntervalSinceNow > -60 { return cached.coordinate }
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            manager.requestLocation()
            Task {
                try? await Task.sleep(for: .seconds(8))
                finish(nil)
            }
        }
    }

    private func finish(_ coordinate: CLLocationCoordinate2D?) {
        continuation?.resume(returning: coordinate)
        continuation = nil
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let coordinate = locations.last?.coordinate
        Task { @MainActor in finish(coordinate) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in finish(nil) }
    }
}
