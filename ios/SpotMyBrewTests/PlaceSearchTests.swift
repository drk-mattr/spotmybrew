import XCTest
@testable import SpotMyBrew

final class PlaceSearchTests: XCTestCase {
    private func cafe(_ id: Int, _ name: String, kind: PlaceKind = .coffee, distance: Int? = nil) -> Cafe {
        Cafe(id: id, kind: kind, placeId: nil, name: name, address: nil, lat: 0, lng: 0,
             ratingAvg: nil, checkinsCount: 0, distanceM: distance, rank: nil, photoUrl: nil)
    }

    func testOursFromApiAnywhereBecomeCafes() throws {
        // Tyne está a 34 km de Tijuana: fuera del radio local, pero el API la regresa.
        let json = """
        {"items":[
          {"id":7,"kind":"coffee","place_id":"ChIJ","name":"Tyne Coffee Co.","address":"El Cajon","lat":32.81,"lng":-116.96,"rating_avg":5.0,"checkins_count":1,"distance_m":34006,"rank":1,"photo_url":null,"source_item":"spotmybrew"},
          {"id":null,"kind":"coffee","place_id":"gp","name":"Tyne Two","address":null,"lat":1,"lng":2,"rating_avg":null,"checkins_count":0,"distance_m":10,"source_item":"google"}
        ],"source":"google"}
        """
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        let items = try d.decode(Items<Place>.self, from: Data(json.utf8)).items
        let ours = items.compactMap(\.cafe)
        XCTAssertEqual(ours.map(\.id), [7])
        XCTAssertEqual(ours.first?.distanceM, 34006)
        XCTAssertEqual(PlaceSearch.merge(remote: ours, local: []).map(\.name), ["Tyne Coffee Co."])
    }

    func testMergeDedupesAndApiWins() {
        let remote = [cafe(2, "Tyne", distance: 900), cafe(9, "Tyne Lejos", distance: 34000)]
        let local = [cafe(2, "Tyne", distance: nil), cafe(3, "Tyne Cerca")]
        let merged = PlaceSearch.merge(remote: remote, local: local)
        XCTAssertEqual(merged.map(\.id), [2, 9, 3])
        XCTAssertEqual(merged.first?.distanceM, 900)
        XCTAssertEqual(PlaceSearch.merge(remote: [], local: (1...9).map { cafe($0, "x") }).count, PlaceSearch.limit)
    }

    func testLocalMatchingIgnoresAccentsAndKind() {
        let all = [cafe(1, "Café Tyne"), cafe(2, "Cervecería Tyne", kind: .beer), cafe(3, "Otro")]
        XCTAssertEqual(PlaceSearch.matching("cafe tyne", in: all, kind: nil).map(\.id), [1])
        XCTAssertEqual(PlaceSearch.matching("tyne", in: all, kind: .beer).map(\.id), [2])
    }
}
