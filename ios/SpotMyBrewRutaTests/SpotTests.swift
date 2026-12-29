import CoreLocation
import XCTest
@testable import SpotMyBrewRuta

final class SpotTests: XCTestCase {
    private let here = CLLocationCoordinate2D(latitude: 32.5149, longitude: -117.0382)

    func testDecodesCoffeeAndBeer() throws {
        let spots = try SpotAPI.decode(Data("""
        {"items":[
          {"id":1,"slug":"uno","kind":"coffee","name":"Uno","address":null,"lat":32.5,"lng":-117.0,"rating_avg":4.6,"checkins_count":8,"rank":1,"photo_url":null,"distance_m":900},
          {"id":2,"slug":"dos","kind":"beer","name":"Dos","address":"Calle 2","lat":32.5,"lng":-117.0,"rating_avg":null,"checkins_count":0,"rank":null,"photo_url":null,"distance_m":120}
        ],"center":{"lat":1,"lng":1},"radius_m":5000}
        """.utf8))
        XCTAssertEqual(spots.map(\.kind), [.coffee, .beer])
        XCTAssertEqual(spots[0].ratingLabel, "★ 4.6")
        XCTAssertFalse(spots[1].ratingLabel.contains("★"))
    }

    func testRequestAsksForBothKinds() {
        let api = SpotAPI(base: URL(string: "https://api.spotmybrew.com"))
        XCTAssertEqual(api.url(lat: 32.5, lng: -117, radius: 5000)?.absoluteString,
                       "https://api.spotmybrew.com/v1/cafes/map?lat=32.5&lng=-117.0&radius_m=5000")
    }

    func testReloadsAsTheCarMoves() {
        XCTAssertTrue(SpotArea.shouldReload(last: nil, here: here))
        let near = CLLocationCoordinate2D(latitude: here.latitude + 0.005, longitude: here.longitude) // ~550 m
        let far = CLLocationCoordinate2D(latitude: here.latitude + 0.01, longitude: here.longitude) // ~1.1 km
        XCTAssertFalse(SpotArea.shouldReload(last: here, here: near))
        XCTAssertTrue(SpotArea.shouldReload(last: here, here: far))
    }

    func testNearestIsSortedAndLimited() {
        let spots = [3, 1, 2].map { Spot(id: $0, name: "\($0)", lat: here.latitude + Double($0) / 1000, lng: here.longitude, kind: .coffee) }
        XCTAssertEqual(SpotArea.nearest(spots, to: here, limit: 2).map(\.id), [1, 2])
    }
}
