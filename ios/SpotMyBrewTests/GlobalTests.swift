import CoreLocation
import XCTest
@testable import SpotMyBrew

final class GlobalTests: XCTestCase {
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .iso8601
        return d
    }()
    private let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")

    private func query(_ call: APIClient.Call) throws -> [String: String] {
        let req = try client.makeRequest(call)
        let items = URLComponents(url: try XCTUnwrap(req.url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    func testAreaCopy() {
        XCTAssertEqual(Area.bestTitle("Phoenix"), "Lo mejor de Phoenix")
        XCTAssertEqual(Area.bestTitle(nil), "Lo mejor cerca de ti")
        XCTAssertEqual(Area.bestTitle("  "), "Lo mejor cerca de ti")
        XCTAssertEqual(Area.bestTitle("otra"), "Lo mejor cerca de ti")
        XCTAssertEqual(Area.bestEyebrow("Phoenix"), "LO MEJOR DE PHOENIX")
        XCTAssertEqual(Area.bestEyebrow(nil), "LO MEJOR CERCA DE TI")
    }

    func testRankLabelUsesCity() throws {
        let json = #"{"id":2,"kind":"coffee","name":"Press Coffee","address":null,"lat":33.4,"lng":-112.0,"rating_avg":4.6,"checkins_count":39,"rank":2,"photo_url":null,"city_name":"Phoenix","country_code":"US"}"#
        let cafe = try decoder.decode(Cafe.self, from: Data(json.utf8))
        XCTAssertEqual(cafe.cityName, "Phoenix")
        XCTAssertEqual(cafe.countryCode, "US")
        XCTAssertEqual(cafe.rankLabel, "#2 EN PHOENIX")
        let old = #"{"id":2,"kind":"coffee","name":"X","address":null,"lat":1,"lng":2,"rating_avg":4.6,"checkins_count":3,"rank":5,"photo_url":null}"#
        XCTAssertEqual(try decoder.decode(Cafe.self, from: Data(old.utf8)).rankLabel, "#5 EN LA ZONA")
    }

    func testDecodesRankingAndFeedArea() throws {
        let ranking = try decoder.decode(Ranking.self, from: Data(#"{"items":[],"area_name":"Phoenix"}"#.utf8))
        XCTAssertEqual(ranking.areaName, "Phoenix")
        XCTAssertNil(try decoder.decode(Ranking.self, from: Data(#"{"items":[]}"#.utf8)).areaName)
        let feed = try decoder.decode(Page<Checkin>.self, from: Data(#"{"items":[],"next_before":null,"area_name":"Phoenix"}"#.utf8))
        XCTAssertEqual(feed.areaName, "Phoenix")
    }

    func testFeedScopes() throws {
        let near = try query(APIClient.feedCall(friends: false, near: (33.4484, -112.074), before: 9))
        XCTAssertEqual(near["scope"], "nearby")
        XCTAssertEqual(near["lat"], "33.448400")
        XCTAssertEqual(near["radius_km"], "50")
        XCTAssertEqual(near["before"], "9")
        XCTAssertEqual(try query(APIClient.feedCall(friends: false, near: nil, before: nil)), ["scope": "city"])
        XCTAssertEqual(try query(APIClient.feedCall(friends: true, near: (1, 2), before: nil)), ["scope": "friends"])
    }

    func testTopPassesRadiusOnlyWithLocation() throws {
        let located = try query(APIClient.topCall(kind: .beer, lat: 33.4, lng: -112.0))
        XCTAssertEqual(located["radius_km"], "25")
        XCTAssertEqual(located["kind"], "beer")
        XCTAssertNotNil(located["lat"])
        XCTAssertEqual(try query(APIClient.topCall(kind: .coffee, lat: 1, lng: 2, radiusKm: 500))["radius_km"], "100")
        XCTAssertEqual(try query(APIClient.topCall(kind: .coffee, lat: nil, lng: nil)), ["kind": "coffee"])
    }
}

final class LocationActionTests: XCTestCase {
    func testAsksBeforeSendingToSettings() {
        XCTAssertEqual(LocationAction.for(.notDetermined), .request)
        XCTAssertEqual(LocationAction.for(.denied), .openSettings)
        XCTAssertEqual(LocationAction.for(.restricted), .openSettings)
        XCTAssertEqual(LocationAction.for(.authorizedWhenInUse), .none)
        XCTAssertEqual(LocationAction.for(.authorizedAlways), .none)
    }
}
