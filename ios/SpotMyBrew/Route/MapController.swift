import MapKit
import UIKit

final class SpotAnnotation: NSObject, MKAnnotation {
    let spot: Spot
    var coordinate: CLLocationCoordinate2D { spot.coordinate }
    var title: String? { spot.name }
    init(_ spot: Spot) { self.spot = spot }
}

/// El mapa con pines y ruta. El mismo para el iPhone y para CarPlay, donde solo puede dibujar mapa (nada de botones).
final class MapController: UIViewController, MKMapViewDelegate {
    let map = MKMapView()
    /// Solo iPhone: tocaron un pin.
    var onSelect: ((Spot) -> Void)?
    /// La cámara va con el coche; se apaga al mover el mapa.
    private(set) var following = true
    var onFollowingChange: ((Bool) -> Void)?
    private var routeLine: MKPolyline?
    private var routeStart: CLLocationCoordinate2D?
    private var zoom = 1.0

    override func loadView() { view = map }

    override func viewDidLoad() {
        super.viewDidLoad()
        map.delegate = self
        map.showsUserLocation = true
        map.pointOfInterestFilter = .excludingAll
        map.showsCompass = false
        map.register(MKMarkerAnnotationView.self, forAnnotationViewWithReuseIdentifier: "spot")
    }

    func update(_ nav: Navigator) {
        syncPins(nav)
        syncRoute(nav.plan)
        guard following else { return }
        if nav.phase == .preview { showWholeRoute() } else { follow(nav) }
    }

    func recenter(_ nav: Navigator) {
        zoom = 1
        setFollowing(true)
        update(nav)
    }

    func zoom(by factor: Double, _ nav: Navigator) {
        if following {
            zoom = min(8, max(0.25, zoom * factor))
            follow(nav)
        } else {
            let camera = map.camera.copy() as! MKMapCamera
            camera.centerCoordinateDistance *= factor
            map.setCamera(camera, animated: true)
        }
    }

    /// CarPlay mueve el mapa con flechas o arrastrando: puntos de pantalla.
    func pan(x: Double, y: Double) {
        setFollowing(false)
        let center = map.convert(map.centerCoordinate, toPointTo: map)
        map.setCenter(map.convert(CGPoint(x: center.x + x, y: center.y + y), toCoordinateFrom: map), animated: false)
    }

    private func setFollowing(_ on: Bool) {
        guard following != on else { return }
        following = on
        onFollowingChange?(on)
    }

    private func follow(_ nav: Navigator) {
        guard let here = nav.here else { return }
        let guiding = nav.phase == .guiding
        let heading = guiding && here.course >= 0 ? here.course : (guiding ? map.camera.heading : 0)
        map.setCamera(
            MKMapCamera(lookingAtCenter: here.coordinate, fromDistance: (guiding ? 900 : 5_000) * zoom, pitch: guiding ? 45 : 0, heading: heading),
            animated: true
        )
    }

    private func showWholeRoute() {
        guard let routeLine else { return }
        map.setVisibleMapRect(routeLine.boundingMapRect, edgePadding: UIEdgeInsets(top: 60, left: 60, bottom: 60, right: 60), animated: true)
    }

    private func syncPins(_ nav: Navigator) {
        var wanted = Dictionary(nav.spots.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        // El destino no desaparece aunque quede lejos.
        if let d = nav.destination { wanted[d.id] = d }
        let current = map.annotations.compactMap { $0 as? SpotAnnotation }
        map.removeAnnotations(current.filter { wanted[$0.spot.id] != $0.spot })
        let kept = Set(current.filter { wanted[$0.spot.id] == $0.spot }.map(\.spot.id))
        map.addAnnotations(wanted.values.filter { !kept.contains($0.id) }.map(SpotAnnotation.init))
    }

    private func syncRoute(_ plan: RoutePlan?) {
        // Una ruta nueva siempre empieza en otro punto o mide distinto.
        let same = routeLine?.pointCount == plan?.coordinates.count
            && routeStart?.latitude == plan?.coordinates.first?.latitude
            && routeStart?.longitude == plan?.coordinates.first?.longitude
        guard !same else { return }
        if let routeLine { map.removeOverlay(routeLine) }
        routeLine = plan.map { MKPolyline(coordinates: $0.coordinates, count: $0.coordinates.count) }
        routeStart = plan?.coordinates.first
        if let routeLine { map.addOverlay(routeLine, level: .aboveRoads) }
    }

    // MARK: MKMapViewDelegate

    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        guard let spot = (annotation as? SpotAnnotation)?.spot else { return nil }
        let view = mapView.dequeueReusableAnnotationView(withIdentifier: "spot", for: annotation) as! MKMarkerAnnotationView
        view.markerTintColor = Palette.color(spot.kind)
        view.glyphImage = UIImage(systemName: spot.kind.symbol)
        view.displayPriority = .defaultHigh
        view.animatesWhenAdded = true
        return view
    }

    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        let renderer = MKPolylineRenderer(overlay: overlay)
        renderer.strokeColor = Palette.route
        renderer.lineWidth = 8
        renderer.lineCap = .round
        renderer.lineJoin = .round
        return renderer
    }

    func mapView(_ mapView: MKMapView, didSelect annotation: MKAnnotation) {
        guard let spot = (annotation as? SpotAnnotation)?.spot else { return }
        mapView.deselectAnnotation(annotation, animated: false)
        onSelect?(spot)
    }

    func mapView(_ mapView: MKMapView, regionWillChangeAnimated animated: Bool) {
        // Solo cuenta si lo movió un dedo, no nuestra cámara.
        let touched = mapView.subviews.first?.gestureRecognizers?.contains { $0.state == .began || $0.state == .changed } ?? false
        if touched { setFollowing(false) }
    }
}
