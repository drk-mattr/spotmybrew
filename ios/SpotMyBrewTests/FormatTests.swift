import XCTest
@testable import SpotMyBrew

final class FormatTests: XCTestCase {
    func testRating() {
        XCTAssertEqual(Format.rating(4.5), "4.5")
        XCTAssertEqual(Format.rating(nil), "—")
    }

    func testDistance() {
        XCTAssertEqual(Format.distance(40), "40 m")
        XCTAssertEqual(Format.distance(1500), "1.5 km")
        XCTAssertEqual(Format.distance(nil), "")
    }

    func testDecodesCheckinFromAPI() throws {
        let json = """
        {"id":1,"rating":4.5,"drink":"Latte","note":null,"created_at":"2026-12-01T10:00:00Z",
         "user":{"id":2,"username":"ana","display_name":null},
         "cafe":{"id":7,"name":"Tostador Norte","rating_avg":4.6}}
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
        let checkin = try decoder.decode(Checkin.self, from: Data(json.utf8))
        XCTAssertEqual(checkin.cafe.name, "Tostador Norte")
        XCTAssertEqual(checkin.rating, 4.5)
    }
}
