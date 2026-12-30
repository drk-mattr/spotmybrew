import CoreLocation
import MapKit
import Observation

/// Textos de la ruta y de CarPlay: van en el idioma con el que corre la app, no en el elegido en Configuración,
/// porque en ese llegan las indicaciones de MapKit ("En 300 metros, turn right…" no se entiende).
func routeText(_ key: String.LocalizationValue) -> String { L(key, language: routeLanguage) }

let routeLanguage = AppLanguage.preferred(from: Bundle.main.preferredLocalizations)

/// El estado de la navegación, uno solo para el iPhone y CarPlay: dónde vas, qué lugares hay cerca y la ruta.
@MainActor
@Observable
final class Navigator: NSObject {
    static let shared = Navigator()

    enum Phase: Equatable {
        case browsing
        /// Calculando la ruta antes de enseñarla.
        case loading
        case preview
        case guiding
        case arrived
    }

    enum Event {
        case location, spots
        /// Cambió `phase`.
        case phase
        case progress
        case rerouting
        /// Hay otra ruta al mismo lugar.
        case rerouted
        case failed(String)
    }

    private(set) var phase: Phase = .browsing
    private(set) var here: CLLocation?
    private(set) var authorization: CLAuthorizationStatus = .notDetermined
    private(set) var spots: [Spot] = []
    private(set) var destination: Spot?
    private(set) var plan: RoutePlan?
    private(set) var progress: RoutePlan.Progress?
    var errorMessage: String?

    /// "Antes de manejar": sin aceptarlo, en el iPhone o en el coche, no se inicia ninguna ruta.
    static let noticeKey = "routeNoticeAccepted"
    var acceptedNotice: Bool {
        get { UserDefaults.standard.bool(forKey: Self.noticeKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.noticeKey) }
    }

    /// CarPlay escucha aquí; el iPhone observa las propiedades.
    @ObservationIgnored var onEvent: ((Event) -> Void)?
    var inCar: Bool { onEvent != nil }
    /// El mapa de la ruta está abierto en el iPhone.
    @ObservationIgnored var onPhone = false

    @ObservationIgnored let voice = Voice()
    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private let api = SpotAPI()
    /// Destino elegido antes de tener la primera ubicación.
    @ObservationIgnored private var waiting: Spot?
    @ObservationIgnored private var spotsCenter: CLLocationCoordinate2D?
    @ObservationIgnored private var spotsTask: Task<Void, Never>?
    @ObservationIgnored private var spotsRetryAt = Date.distantPast
    @ObservationIgnored private var routeTask: Task<Void, Never>?
    @ObservationIgnored private var lastReroute = Date.distantPast
    /// Se salió de la ruta y todavía no hay otra.
    @ObservationIgnored private var rerouting = false
    @ObservationIgnored private var announcer = Announcer()
    @ObservationIgnored private var offRoute = OffRouteDetector()

    override init() {
        super.init()
        manager.delegate = self
        manager.activityType = .automotiveNavigation
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = 5
        authorization = manager.authorizationStatus
    }

    func start() {
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        manager.startUpdatingLocation()
    }

    /// Sin ruta y sin nadie viendo el mapa (ni en el iPhone ni en el coche) no se gasta batería.
    func pauseIfIdle() {
        guard phase != .guiding, !inCar else { return }
        manager.stopUpdatingLocation()
        // Al regresar puedes estar en otro lado: se espera una ubicación nueva.
        here = nil
    }

    /// Cerraron el mapa del iPhone. Una ruta en curso sigue, con voz, hasta llegar o tocar "Terminar".
    func closed() {
        guard phase != .guiding, !inCar else { return }
        end()
        pauseIfIdle()
    }

    /// "Ir" desde la pantalla de un lugar: la ruta sale en cuanto se sabe dónde estás.
    func go(to spot: Spot) {
        guard phase != .guiding else { return }
        if here == nil { waiting = spot } else { preview(spot) }
        start()
    }

    var nearest: [Spot] {
        guard let here else { return [] }
        return SpotArea.nearest(spots, to: here.coordinate, limit: SpotArea.maxList)
    }

    // MARK: Ruta

    func preview(_ spot: Spot) {
        guard phase != .guiding else { return }
        guard let here else { return fail(routeText("Todavía no sabemos dónde estás")) }
        destination = spot
        plan = nil
        progress = nil
        set(.loading)
        routeTask?.cancel()
        routeTask = Task {
            do {
                let plan = try await route(from: here, to: spot)
                guard !Task.isCancelled else { return }
                self.plan = plan
                progress = plan.progress(at: here.coordinate)
                set(.preview)
            } catch {
                guard !Task.isCancelled else { return }
                end()
                fail(routeText("No encontramos una ruta a este lugar"))
            }
        }
    }

    func begin() {
        guard acceptedNotice, phase == .preview, plan != nil else { return }
        announcer = Announcer()
        offRoute.reset()
        rerouting = false
        // Solo durante la ruta, para seguir dando indicaciones con el iPhone bloqueado.
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
        set(.guiding)
        advance()
    }

    /// Cancela la ruta (o la vista previa) y regresa al mapa.
    func end() {
        routeTask?.cancel()
        waiting = nil
        voice.stop()
        manager.allowsBackgroundLocationUpdates = false
        destination = nil
        plan = nil
        progress = nil
        set(.browsing)
    }

    private func advance() {
        guard phase == .guiding, let here, let plan else { return }
        let now = plan.progress(at: here.coordinate, after: progress?.along ?? 0)
        progress = now
        if now.remaining < RoutePlan.arrivalDistance, now.offset < 60 { return arrive() }
        if offRoute.update(offset: now.offset, accuracy: here.horizontalAccuracy) { return reroute() }
        if rerouting, now.offset < 40 {
            // Regresó solo a la ruta de antes: ya no hace falta otra.
            routeTask?.cancel()
            rerouting = false
            onEvent?(.rerouted)
        }
        onEvent?(.progress)
        // Lejos de la ruta la siguiente vuelta ya no es cierta: mejor callado.
        guard now.offset < 40 else { return }
        switch announcer.prompt(next: now.next, toNext: now.toNext, speed: max(0, here.speed)) {
        case .ahead(let meters, let i):
            let text = plan.maneuvers[i].instruction
            let instruction = text.prefix(1).lowercased() + text.dropFirst()
            voice.say(routeText("En \(Self.spoken(meters)), \(instruction)"))
        case .now(let i):
            // La llegada la dice `arrive()`, no dos veces.
            guard plan.maneuvers[i].turn != .arrive else { break }
            voice.say(plan.maneuvers[i].instruction)
        case nil:
            break
        }
    }

    private func arrive() {
        manager.allowsBackgroundLocationUpdates = false
        voice.say(routeText("Llegaste a \(destination?.name ?? "")"))
        set(.arrived)
    }

    /// Después de avisar que llegaste, el mapa vuelve a lo normal. No corta la voz.
    func finishArrival() {
        guard phase == .arrived else { return }
        destination = nil
        plan = nil
        progress = nil
        set(.browsing)
    }

    private func reroute() {
        // MapKit limita cuántas rutas se piden por minuto.
        guard let here, let destination, lastReroute.timeIntervalSinceNow < -10 else { return }
        lastReroute = .now
        rerouting = true
        onEvent?(.rerouting)
        routeTask?.cancel()
        routeTask = Task {
            guard let fresh = try? await route(from: here, to: destination), !Task.isCancelled, phase == .guiding else { return }
            plan = fresh
            progress = nil
            rerouting = false
            announcer = Announcer()
            offRoute.reset()
            onEvent?(.rerouted)
            advance()
        }
    }

    private func route(from here: CLLocation, to spot: Spot) async throws -> RoutePlan {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: here.coordinate))
        request.destination = spot.mapItem
        request.transportType = .automobile
        guard let route = try await MKDirections(request: request).calculate().routes.first,
              let plan = RoutePlan(
                steps: route.steps.map { ($0.instructions, $0.polyline.coordinates) },
                travelTime: route.expectedTravelTime,
                arrival: routeText("Llega a \(spot.name)")
              )
        else { throw MKError(.directionsNotFound) }
        return plan
    }

    // MARK: Lugares

    private func loadSpotsIfNeeded() {
        guard let here, spotsTask == nil, spotsRetryAt < .now,
              SpotArea.shouldReload(last: spotsCenter, here: here.coordinate) else { return }
        spotsTask = Task {
            defer { spotsTask = nil }
            do {
                let found = try await api.spots(near: here.coordinate)
                spots = SpotArea.nearest(found, to: here.coordinate, limit: SpotArea.maxPins)
                spotsCenter = here.coordinate
                onEvent?(.spots)
            } catch {
                // Sin señal en carretera es normal: se queda lo que había y se intenta de nuevo pronto.
                spotsRetryAt = .now + 15
            }
        }
    }

    // MARK: -

    private func set(_ phase: Phase) {
        self.phase = phase
        onEvent?(.phase)
    }

    private func fail(_ message: String) {
        errorMessage = message
        onEvent?(.failed(message))
    }

    /// "300 metros", "1 kilómetro".
    private static func spoken(_ meters: Int) -> String {
        let formatter = MeasurementFormatter()
        formatter.unitStyle = .long
        formatter.unitOptions = .providedUnit
        formatter.numberFormatter.maximumFractionDigits = 1
        let distance: Measurement<UnitLength> = meters < 1_000
            ? Measurement(value: Double(meters), unit: .meters)
            : Measurement(value: Double(meters) / 1_000, unit: .kilometers)
        return formatter.string(from: distance)
    }

    private func moved(to location: CLLocation) {
        guard location.horizontalAccuracy >= 0, location.horizontalAccuracy < 200 else { return }
        here = location
        onEvent?(.location)
        if let spot = waiting {
            waiting = nil
            preview(spot)
        }
        loadSpotsIfNeeded()
        advance()
    }
}

extension Navigator: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            authorization = status
            onEvent?(.phase)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        Task { @MainActor in moved(to: last) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

extension Spot {
    var mapItem: MKMapItem {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
        item.name = name
        return item
    }
}

extension MKPolyline {
    var coordinates: [CLLocationCoordinate2D] {
        var out = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid, count: pointCount)
        getCoordinates(&out, range: NSRange(location: 0, length: pointCount))
        return out
    }
}

/// Distancias en pantalla: "350 m", "2.4 km".
func distanceLabel(_ meters: Double) -> String {
    meters < 1_000 ? "\(Int((meters / 10).rounded() * 10)) m" : String(format: "%.1f km", meters / 1_000)
}
