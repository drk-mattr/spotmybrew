import CoreLocation
import XCTest
@testable import SpotMyBrew

final class RouteTests: XCTestCase {
    private let start = CLLocationCoordinate2D(latitude: 32.5149, longitude: -117.0382)

    /// Metros al este y al norte del inicio.
    private func p(_ east: Double, _ north: Double) -> CLLocationCoordinate2D {
        let degree = Geo.earthRadius * .pi / 180
        return CLLocationCoordinate2D(latitude: start.latitude + north / degree,
                                      longitude: start.longitude + east / (degree * cos(start.latitude * .pi / 180)))
    }

    /// 1 km al norte, derecha, 500 m al este, izquierda, 300 m al norte.
    private func plan() throws -> RoutePlan {
        try XCTUnwrap(RoutePlan(steps: [
            ("", [p(0, 0)]),
            ("Gira a la derecha", [p(0, 0), p(0, 1000)]),
            ("Gira a la izquierda", [p(0, 1000), p(500, 1000)]),
            ("Tu destino está a la derecha", [p(500, 1000), p(500, 1300)]),
        ], travelTime: 180, arrival: "Llega a Uno"))
    }

    /// Los pasos van como los entrega MapKit: el primero vacío y cada indicación al final de su tramo.
    func testManeuversComeFromTheShapeOfTheRoute() throws {
        let plan = try plan()
        XCTAssertEqual(plan.length, 1800, accuracy: 2)
        XCTAssertEqual(plan.maneuvers.map(\.turn), [.right, .left, .arrive])
        XCTAssertEqual(plan.maneuvers.map(\.instruction), ["Gira a la derecha", "Gira a la izquierda", "Llega a Uno"])
        XCTAssertEqual(plan.maneuvers[1].at, 1500, accuracy: 2)
        XCTAssertNil(RoutePlan(steps: [("", [p(0, 0)])], travelTime: 1, arrival: ""))
    }

    func testRoadNameForSmallScreens() {
        func road(_ text: String) -> String? { RoutePlan.Maneuver(instruction: text, at: 0, turn: .left).road }
        XCTAssertEqual(road("Gira a la derecha por Avenida Jalisco"), "Avenida Jalisco")
        XCTAssertEqual(road("Turn right onto Avenida Jalisco"), "Avenida Jalisco")
        XCTAssertNil(road("Gira a la izquierda"))
    }

    func testTurnAngles() {
        XCTAssertEqual(Turn(angle: 5), .straight)
        XCTAssertEqual(Turn(angle: -35), .slightLeft)
        XCTAssertEqual(Turn(angle: 90), .right)
        XCTAssertEqual(Turn(angle: 178), .uTurn)
    }

    func testProgressMovesAlongTheRoute() throws {
        let plan = try plan()
        let early = plan.progress(at: p(6, 400))
        XCTAssertEqual(early.along, 400, accuracy: 2)
        XCTAssertEqual(early.offset, 6, accuracy: 1)
        XCTAssertEqual(early.next, 0)
        XCTAssertEqual(early.toNext, 600, accuracy: 2)
        XCTAssertEqual(early.timeRemaining, 140, accuracy: 1)
        let later = plan.progress(at: p(100, 1000), after: early.along)
        XCTAssertEqual(later.next, 1)
        XCTAssertEqual(later.toNext, 400, accuracy: 2)
        let end = plan.progress(at: p(500, 1290), after: 1700)
        XCTAssertEqual(end.next, 2)
        XCTAssertLessThan(end.remaining, RoutePlan.arrivalDistance)
    }

    func testDoesNotJumpToALaterPassOnTheSameStreet() throws {
        // Va 3 km al norte y regresa por la misma calle.
        let plan = try XCTUnwrap(RoutePlan(steps: [("Da vuelta en U", [p(0, 0), p(0, 3000)]), ("Tu destino", [p(0, 3000), p(0, 0)])], travelTime: 600, arrival: "Fin"))
        XCTAssertEqual(plan.progress(at: p(0, 500)).along, 500, accuracy: 2)
        XCTAssertEqual(plan.progress(at: p(0, 500), after: 5400).along, 5500, accuracy: 2)
        XCTAssertEqual(plan.maneuvers[0].turn, .uTurn)
    }

    func testOffRouteNeedsSeveralFixes() {
        var detector = OffRouteDetector()
        XCTAssertFalse(detector.update(offset: 90, accuracy: 5))
        XCTAssertFalse(detector.update(offset: 90, accuracy: 5))
        XCTAssertFalse(detector.update(offset: 10, accuracy: 5))
        XCTAssertFalse(detector.update(offset: 90, accuracy: 5))
        XCTAssertFalse(detector.update(offset: 90, accuracy: 5))
        XCTAssertTrue(detector.update(offset: 90, accuracy: 5))
        // Con mala señal se perdona más.
        detector.reset()
        for _ in 0..<5 { XCTAssertFalse(detector.update(offset: 90, accuracy: 100)) }
    }

    func testAnnouncesEachManeuverOnceAheadAndOnceNow() {
        var announcer = Announcer()
        XCTAssertNil(announcer.prompt(next: 0, toNext: 900, speed: 14))
        XCTAssertEqual(announcer.prompt(next: 0, toNext: 345, speed: 14), .ahead(meters: 300, maneuver: 0))
        XCTAssertNil(announcer.prompt(next: 0, toNext: 200, speed: 14))
        XCTAssertEqual(announcer.prompt(next: 0, toNext: 60, speed: 14), .now(maneuver: 0))
        XCTAssertNil(announcer.prompt(next: 0, toNext: 20, speed: 14))
        // La siguiente está muy cerca: directo al "ahora".
        XCTAssertEqual(announcer.prompt(next: 1, toNext: 30, speed: 5), .now(maneuver: 1))
        XCTAssertNil(announcer.prompt(next: 1, toNext: 30, speed: 5))
    }
}
