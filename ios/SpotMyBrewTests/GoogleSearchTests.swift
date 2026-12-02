import XCTest
@testable import SpotMyBrew

final class GoogleSearchTests: XCTestCase {
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()
    private let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")

    func testDecodesMixedResults() throws {
        let json = """
        {"items":[
          {"id":4,"kind":"coffee","place_id":"abc","name":"Café La Mesa","address":null,"lat":32.5,"lng":-117,"rating_avg":4.8,"checkins_count":21,"distance_m":220,"source_item":"spotmybrew","favorited":false},
          {"id":null,"kind":"coffee","place_id":"gp-1","name":"Calendula","address":"Av. Revolución 1102","lat":32.53,"lng":-117.02,"rating_avg":null,"checkins_count":0,"distance_m":500,"source_item":"google"}
        ],"source":"google"}
        """
        let items = try decoder.decode(Items<Place>.self, from: Data(json.utf8)).items
        XCTAssertFalse(items[0].isGoogle)
        XCTAssertTrue(items[1].isGoogle)
        XCTAssertEqual(items[1].address, "Av. Revolución 1102")
    }

    func testOldResponsesWithoutSourceItem() throws {
        // Antes de §7 los de Google venían con id null y sin source_item.
        let json = #"{"id":null,"kind":"coffee","place_id":"gp","name":"X","address":null,"lat":1,"lng":2,"rating_avg":null,"checkins_count":0,"distance_m":null}"#
        XCTAssertTrue(try decoder.decode(Place.self, from: Data(json.utf8)).isGoogle)
    }

    func testMinimumQuery() {
        XCTAssertFalse(GoogleSearch.shouldQuery("ca"))
        XCTAssertFalse(GoogleSearch.shouldQuery("  ca "))
        XCTAssertTrue(GoogleSearch.shouldQuery("cal"))
    }

    func testCalls() throws {
        let search = try client.makeRequest(APIClient.placesSearchCall(" calendula ", lat: 32.5, lng: -117, kind: .coffee))
        let q = Dictionary(uniqueKeysWithValues: URLComponents(url: search.url!, resolvingAgainstBaseURL: false)!.queryItems!.map { ($0.name, $0.value!) })
        XCTAssertEqual(q["q"], "calendula")
        XCTAssertEqual(q["kind"], "coffee")

        let add = try client.makeRequest(APIClient.fromPlaceCall("gp-1"))
        XCTAssertEqual(add.httpMethod, "POST")
        XCTAssertEqual(add.url?.path, "/v1/cafes/from_place")
        let body = try JSONSerialization.jsonObject(with: XCTUnwrap(add.httpBody)) as? [String: String]
        XCTAssertEqual(body, ["place_id": "gp-1"])
    }

    func testToast() {
        XCTAssertEqual(GoogleSearch.toast("Calendula"), "Agregamos Calendula a SpotMyBrew")
    }
}
