import CoreLocation
import MapKit
import XCTest
@testable import SpotMyBrew

final class MapTests: XCTestCase {
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    func testRadiusOptions() {
        XCTAssertEqual(MapRadius.allCases.map(\.label), ["500 m", "1 km", "2 km", "5 km", "10 km"])
        XCTAssertEqual(MapRadius.default, .km2)
        XCTAssertEqual(MapRadius.km5.meters, 5000)
    }

    func testCountLabel() {
        XCTAssertEqual(MapRadius.km2.countLabel(12), "12 lugares en 2 km")
        XCTAssertEqual(MapRadius.m500.countLabel(1), "1 lugar en 500 m")
        XCTAssertEqual(MapRadius.km10.countLabel(0), "0 lugares en 10 km")
    }

    func testMovedEnough() {
        let center = MapRadius.tijuana
        let near = CLLocationCoordinate2D(latitude: center.latitude + 0.001, longitude: center.longitude) // ~111 m
        let far = CLLocationCoordinate2D(latitude: center.latitude + 0.01, longitude: center.longitude) // ~1.1 km
        XCTAssertFalse(MapRadius.km2.movedEnough(from: center, to: near))
        XCTAssertTrue(MapRadius.km2.movedEnough(from: center, to: far))
        // Con 10 km hace falta moverse más de 2.5 km.
        XCTAssertFalse(MapRadius.km10.movedEnough(from: center, to: far))
        // Con 500 m el mínimo es 150 m.
        XCTAssertFalse(MapRadius.m500.movedEnough(from: center, to: near))
    }

    func testRegionShowsWholeCircleAndRoundTrips() {
        for r in MapRadius.allCases {
            let region = r.region(center: MapRadius.tijuana)
            let focus = MapRadius.focus(of: region)
            XCTAssertEqual(focus.latitude, MapRadius.tijuana.latitude, accuracy: 1e-9)
            XCTAssertEqual(focus.longitude, MapRadius.tijuana.longitude, accuracy: 1e-9)
            // El ancho visible es más que el diámetro.
            let widthMeters = region.span.longitudeDelta * 111_000 * cos(region.center.latitude * .pi / 180)
            XCTAssertGreaterThan(widthMeters, Double(r.meters) * 2)
            // Sin moverse no se ofrece "Buscar en esta zona".
            XCTAssertFalse(r.movedEnough(from: MapRadius.tijuana, to: focus))
        }
    }

    func testMapCall() throws {
        let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: nil)
        let req = try client.makeRequest(APIClient.mapCall(lat: 32.5, lng: -117.03, radius: 50_000, kind: .beer))
        let items = URLComponents(url: req.url!, resolvingAgainstBaseURL: false)!.queryItems!
        let q = Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value!) })
        XCTAssertEqual(req.url?.path, "/v1/cafes/map")
        XCTAssertEqual(q["radius_m"], "20000")
        XCTAssertEqual(q["kind"], "beer")
        XCTAssertEqual(q["lat"], "32.500000")
        let all = try client.makeRequest(APIClient.mapCall(lat: 32.5, lng: -117.03, radius: 2000, kind: nil))
        XCTAssertFalse(all.url!.absoluteString.contains("kind"))
    }

    func testDecodesMapResult() throws {
        let json = """
        {"items":[
          {"id":3,"kind":"beer","name":"Mamut","address":null,"lat":32.53,"lng":-117.02,"rating_avg":4.5,"checkins_count":25,"rank":2,"photo_url":null,"distance_m":150},
          {"id":9,"kind":"coffee","name":"Nuevo","address":"Zona Río","lat":32.54,"lng":-117.03,"rating_avg":null,"checkins_count":0,"rank":null,"photo_url":null,"distance_m":1200}
        ],"center":{"lat":32.53,"lng":-117.02},"radius_m":2000}
        """
        let res = try decoder.decode(MapResult.self, from: Data(json.utf8))
        XCTAssertEqual(res.items.count, 2)
        XCTAssertEqual(res.items[0].kind, .beer)
        XCTAssertEqual(res.items[0].distanceM, 150)
        XCTAssertNil(res.items[1].ratingAvg)
        XCTAssertNil(res.items[1].rank)
        XCTAssertEqual(res.radiusM, 2000)
        XCTAssertEqual(res.center?.lat, 32.53)
    }

    func testDecodesOldMapResponseWithoutCenter() throws {
        let res = try decoder.decode(MapResult.self, from: Data(#"{"items":[]}"#.utf8))
        XCTAssertNil(res.center)
        XCTAssertNil(res.radiusM)
    }
}
