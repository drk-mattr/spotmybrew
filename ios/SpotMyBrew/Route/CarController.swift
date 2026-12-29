import CarPlay
import MapKit

/// CarPlay: el mapa de fondo y, encima, las plantillas del sistema (botones, lista, vista previa e indicaciones).
/// Solo navegación: ni feed, ni perfiles, ni chat (Apple prohíbe lo social en el coche). No pide sesión.
@MainActor
final class CarController: NSObject {
    private let nav = Navigator.shared
    private let interface: CPInterfaceController
    private let mapController = MapController()
    private let template = CPMapTemplate()
    private var trip: CPTrip?
    private var session: CPNavigationSession?
    private var maneuvers: [CPManeuver] = []
    /// Qué maniobra enseña el coche ahora.
    private var shownNext: Int?
    private var lastPan = CGPoint.zero

    init(interface: CPInterfaceController, window: CPWindow) {
        self.interface = interface
        super.init()
        window.rootViewController = mapController
        template.mapDelegate = self
        // Siempre a la vista: nadie debe buscar "Cerca" o "Terminar" mientras maneja.
        template.automaticallyHidesNavigationBar = false
        // Sin color propio, iOS 26.4 pinta de rojo el panel de indicaciones.
        template.guidanceBackgroundColor = Palette.guidance
        interface.setRootTemplate(template, animated: false) { _, _ in }
        nav.onEvent = { [weak self] in self?.handle($0) }
        nav.start()
        refreshButtons()
        mapController.update(nav)
        // La ruta pudo empezar en el iPhone antes de conectar el coche.
        syncPhase()
        if !nav.acceptedNotice { showNotice {} }
    }

    func disconnect() {
        nav.onEvent = nil
        // La ruta sigue en el iPhone.
        session?.cancelTrip()
        session = nil
        if UIApplication.shared.applicationState == .background { nav.pauseIfIdle() }
    }

    private func handle(_ event: Navigator.Event) {
        switch event {
        case .location, .spots:
            break
        case .phase:
            syncPhase()
        case .progress:
            syncProgress()
        case .rerouting:
            session?.pauseTrip(for: .rerouting, description: nil)
        case .rerouted:
            startSession()
        case .failed(let message):
            nav.errorMessage = nil
            alert(message)
        }
        mapController.update(nav)
    }

    // MARK: Botones

    private func refreshButtons() {
        let guiding = nav.phase == .guiding
        if guiding {
            template.leadingNavigationBarButtons = [
                CPBarButton(title: routeText("Terminar")) { [weak self] _ in self?.nav.end() },
            ]
        } else if nav.phase == .preview || nav.phase == .loading {
            template.leadingNavigationBarButtons = [
                CPBarButton(title: routeText("Cancelar")) { [weak self] _ in self?.nav.end() },
            ]
        } else {
            template.leadingNavigationBarButtons = [
                CPBarButton(title: routeText("Cerca")) { [weak self] _ in self?.showList() },
            ]
        }
        template.trailingNavigationBarButtons = guiding ? [muteButton()] : []
        template.mapButtons = [
            mapButton("location.fill") { [weak self] in self.map { $0.mapController.recenter($0.nav) } },
            // La guía lo pide: hay coches sin pantalla táctil.
            mapButton("arrow.up.and.down.and.arrow.left.and.right") { [weak self] in self?.showPanning() },
            mapButton("plus") { [weak self] in self.map { $0.mapController.zoom(by: 0.5, $0.nav) } },
            mapButton("minus") { [weak self] in self.map { $0.mapController.zoom(by: 2, $0.nav) } },
        ]
    }

    private func mapButton(_ symbol: String, action: @escaping () -> Void) -> CPMapButton {
        let button = CPMapButton { _ in action() }
        button.image = UIImage(systemName: symbol)
        return button
    }

    private func muteButton() -> CPBarButton {
        let symbol = nav.voice.muted ? "speaker.slash.fill" : "speaker.wave.2.fill"
        return CPBarButton(image: UIImage(systemName: symbol) ?? UIImage()) { [weak self] _ in
            guard let self else { return }
            nav.voice.muted.toggle()
            refreshButtons()
        }
    }

    private func showPanning() {
        template.showPanningInterface(animated: true)
        template.leadingNavigationBarButtons = [
            CPBarButton(title: routeText("Listo")) { [weak self] _ in
                self?.template.dismissPanningInterface(animated: true)
                self?.refreshButtons()
            },
        ]
        template.trailingNavigationBarButtons = []
    }

    // MARK: Lista de lugares

    private func showList() {
        let here = nav.here?.coordinate
        let items = nav.nearest.map { spot in
            let detail = [here.map { distanceLabel(spot.distance(from: $0)) }, spot.ratingLabel].compactMap { $0 }.joined(separator: " · ")
            let item = CPListItem(
                text: spot.name, detailText: detail,
                image: icon(spot.kind)
            )
            item.handler = { [weak self] _, done in
                self?.interface.popToRootTemplate(animated: true) { _, _ in self?.nav.preview(spot) }
                done()
            }
            return item
        }
        let list = CPListTemplate(title: routeText("Cerca de ti"), sections: [CPListSection(items: items)])
        let denied = nav.authorization == .denied || nav.authorization == .restricted
        list.emptyViewTitleVariants = [denied
            ? routeText("Activa tu ubicación")
            : routeText("No hay lugares cerca")]
        if denied { list.emptyViewSubtitleVariants = [routeText("Activa tu ubicación para ver lugares cerca y calcular la ruta.")] }
        // Sin bloque de respuesta, CarPlay cierra la app si no la puede mostrar.
        interface.pushTemplate(list, animated: true) { _, _ in }
    }

    /// Dibujado: CarPlay ignora el color de un símbolo del sistema y lo pinta de negro.
    private func icon(_ kind: Spot.Kind) -> UIImage? {
        guard let symbol = UIImage(systemName: kind.symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 28))?
            .withTintColor(Palette.color(kind), renderingMode: .alwaysOriginal) else { return nil }
        return UIGraphicsImageRenderer(size: symbol.size).image { _ in symbol.draw(at: .zero) }
    }

    private func alert(_ message: String) {
        let ok = CPAlertAction(title: routeText("Cerrar"), style: .cancel) { [weak self] _ in
            self?.interface.dismissTemplate(animated: true) { _, _ in }
        }
        interface.presentTemplate(CPAlertTemplate(titleVariants: [message], actions: [ok]), animated: true) { _, _ in }
    }

    /// El mismo aviso del iPhone, para quien abre la app por primera vez en el coche.
    private func showNotice(then accepted: @escaping () -> Void) {
        let accept = CPAlertAction(title: routeText("Entendido"), style: .default) { [weak self] _ in
            self?.nav.acceptedNotice = true
            self?.interface.dismissTemplate(animated: true) { _, _ in accepted() }
        }
        let cancel = CPAlertAction(title: routeText("Cancelar"), style: .cancel) { [weak self] _ in
            self?.interface.dismissTemplate(animated: true) { _, _ in }
        }
        let sheet = CPActionSheetTemplate(
            title: routeText("Antes de manejar"),
            message: [
                routeText("Respeta las señales y no uses el teléfono mientras manejas. Si vas a tomar alcohol, no manejes."),
                routeText("El uso de esta app de ruta en tiempo real es bajo tu propio riesgo. Los datos de ubicación pueden no ser exactos.")
            ].joined(separator: " "),
            actions: [accept, cancel]
        )
        interface.presentTemplate(sheet, animated: true) { _, _ in }
    }

    // MARK: Ruta

    private func syncPhase() {
        refreshButtons()
        switch nav.phase {
        case .browsing:
            template.hideTripPreviews()
            session?.cancelTrip()
            clearSession()
        case .loading:
            break
        case .preview:
            guard let trip = makeTrip() else { return }
            self.trip = trip
            template.showTripPreviews([trip], textConfiguration: CPTripPreviewTextConfiguration(
                startButtonTitle: routeText("Ir"), additionalRoutesButtonTitle: nil, overviewButtonTitle: nil
            ))
            if let estimates = tripEstimates() { template.updateEstimates(estimates, for: trip) }
        case .guiding:
            template.hideTripPreviews()
            startSession()
        case .arrived:
            session?.finishTrip()
            clearSession()
            let name = nav.destination?.name ?? ""
            nav.finishArrival()
            alert(routeText("Llegaste a \(name)"))
        }
    }

    private func clearSession() {
        session = nil
        trip = nil
        maneuvers = []
        shownNext = nil
    }

    private func makeTrip() -> CPTrip? {
        guard let here = nav.here, let destination = nav.destination, let plan = nav.plan else { return nil }
        let origin = MKMapItem(placemark: MKPlacemark(coordinate: here.coordinate))
        let choice = CPRouteChoice(
            summaryVariants: [distanceLabel(plan.length)],
            additionalInformationVariants: [destination.ratingLabel],
            selectionSummaryVariants: [distanceLabel(plan.length)]
        )
        return CPTrip(origin: origin, destination: destination.mapItem, routeChoices: [choice])
    }

    /// Empieza la sesión del coche, o le cambia las maniobras si hay ruta nueva.
    private func startSession() {
        guard let plan = nav.plan else { return }
        if session == nil {
            guard let trip = trip ?? makeTrip() else { return }
            self.trip = trip
            session = template.startNavigationSession(for: trip)
        }
        maneuvers = plan.maneuvers.map { m in
            let maneuver = CPManeuver()
            // De la más larga a la más corta: en pantallas chicas solo cabe el nombre de la calle.
            maneuver.instructionVariants = [m.instruction] + (m.road.map { [$0] } ?? [])
            maneuver.symbolImage = UIImage(systemName: m.turn.symbol)
            return maneuver
        }
        shownNext = nil
        syncProgress()
    }

    private func syncProgress() {
        guard let session, let progress = nav.progress, maneuvers.indices.contains(progress.next) else { return }
        let share = progress.remaining > 0 ? progress.toNext / progress.remaining : 0
        let next = estimates(progress.toNext, progress.timeRemaining * share)
        if shownNext != progress.next {
            shownNext = progress.next
            maneuvers[progress.next].initialTravelEstimates = next
            session.upcomingManeuvers = Array(maneuvers[progress.next...])
        }
        session.updateEstimates(next, for: maneuvers[progress.next])
        if let trip, let estimates = tripEstimates() { template.updateEstimates(estimates, for: trip) }
    }

    private func tripEstimates() -> CPTravelEstimates? {
        nav.progress.map { estimates($0.remaining, $0.timeRemaining) }
    }

    private func estimates(_ meters: Double, _ seconds: TimeInterval) -> CPTravelEstimates {
        let distance = meters < 1_000
            ? Measurement(value: (meters / 10).rounded() * 10, unit: UnitLength.meters)
            : Measurement(value: meters / 1_000, unit: UnitLength.kilometers)
        return CPTravelEstimates(distanceRemaining: distance, timeRemaining: seconds)
    }
}

// MARK: - CPMapTemplateDelegate

extension CarController: CPMapTemplateDelegate {
    func mapTemplate(_ mapTemplate: CPMapTemplate, startedTrip trip: CPTrip, using routeChoice: CPRouteChoice) {
        guard nav.acceptedNotice else { return showNotice { [weak self] in self?.nav.begin() } }
        nav.begin()
    }

    /// El coche empezó su propia navegación: la nuestra termina de inmediato.
    func mapTemplateDidCancelNavigation(_ mapTemplate: CPMapTemplate) {
        nav.end()
    }

    func mapTemplate(_ mapTemplate: CPMapTemplate, panWith direction: CPMapTemplate.PanDirection) {
        let step = 80.0
        var x = 0.0, y = 0.0
        if direction.contains(.left) { x -= step }
        if direction.contains(.right) { x += step }
        if direction.contains(.up) { y -= step }
        if direction.contains(.down) { y += step }
        mapController.pan(x: x, y: y)
    }

    func mapTemplateDidBeginPanGesture(_ mapTemplate: CPMapTemplate) { lastPan = .zero }

    func mapTemplate(_ mapTemplate: CPMapTemplate, didUpdatePanGestureWithTranslation translation: CGPoint, velocity: CGPoint) {
        mapController.pan(x: lastPan.x - translation.x, y: lastPan.y - translation.y)
        lastPan = translation
    }
}
