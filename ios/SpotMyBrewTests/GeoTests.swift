import CoreLocation
import XCTest
@testable import SpotMyBrew

final class GeoTests: XCTestCase {
    private let me = CLLocationCoordinate2D(latitude: 32.5300, longitude: -117.0200)

    func testDistance() {
        // 0.001° de latitud ≈ 111 m.
        let north = CLLocationCoordinate2D(latitude: me.latitude + 0.001, longitude: me.longitude)
        XCTAssertEqual(Geo.distance(me, north), 111.2, accuracy: 0.5)
        XCTAssertEqual(Geo.distance(me, me), 0)
    }

    func testClampLeavesPointsInsideAlone() {
        let near = CLLocationCoordinate2D(latitude: me.latitude + 0.0005, longitude: me.longitude + 0.0005)
        let result = Geo.clamp(near, around: me)
        XCTAssertEqual(result.latitude, near.latitude)
        XCTAssertEqual(result.longitude, near.longitude)
    }

    func testClampPullsFarPointsTo150mInSameDirection() {
        for (dLat, dLng) in [(0.01, 0.0), (0.0, -0.02), (-0.003, 0.004), (0.0015, 0.0015)] {
            let far = CLLocationCoordinate2D(latitude: me.latitude + dLat, longitude: me.longitude + dLng)
            let result = Geo.clamp(far, around: me)
            let d = Geo.distance(me, result)
            XCTAssertLessThanOrEqual(d, Geo.addRadius)
            XCTAssertGreaterThan(d, Geo.addRadius - 1)
            // Misma dirección: el signo de cada eje no cambia.
            XCTAssertEqual((result.latitude - me.latitude).sign, dLat == 0 ? (result.latitude - me.latitude).sign : (dLat < 0 ? .minus : .plus))
            XCTAssertEqual((result.longitude - me.longitude).sign, dLng == 0 ? (result.longitude - me.longitude).sign : (dLng < 0 ? .minus : .plus))
        }
        XCTAssertEqual(Geo.addRadius, 150)
    }

    func testClampHonorsCustomRadius() {
        let far = CLLocationCoordinate2D(latitude: me.latitude + 0.01, longitude: me.longitude)
        XCTAssertLessThanOrEqual(Geo.distance(me, Geo.clamp(far, around: me, maxMeters: 300)), 300)
    }
}
