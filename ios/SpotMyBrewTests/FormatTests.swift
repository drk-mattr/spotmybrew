import UIKit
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

    func testRatingWordFloorsHalfStars() {
        XCTAssertEqual(Format.ratingWord(0.5), "Nel")
        XCTAssertEqual(Format.ratingWord(1), "Nel")
        XCTAssertEqual(Format.ratingWord(2.5), "Meh")
        XCTAssertEqual(Format.ratingWord(3), "Está bien")
        XCTAssertEqual(Format.ratingWord(4.5), "Muy bueno")
        XCTAssertEqual(Format.ratingWord(5), "¡Brutal!")
    }

    func testLitStarsFloors() {
        XCTAssertEqual(Format.litStars(4.6), 4)
        XCTAssertEqual(Format.litStars(5), 5)
        XCTAssertEqual(Format.litStars(nil), 0)
    }

    func testDayLevelDates() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Tijuana")!
        let now = ISO8601DateFormatter().date(from: "2026-12-01T20:00:00Z")!
        XCTAssertEqual(Format.day(now.addingTimeInterval(-3600), now: now, calendar: calendar), "Hoy")
        XCTAssertEqual(Format.day(now.addingTimeInterval(-86_400), now: now, calendar: calendar), "Ayer")
        XCTAssertEqual(Format.day(now.addingTimeInterval(-3 * 86_400), now: now, calendar: calendar), "Hace 3 días")
    }

    func testPlurals() {
        XCTAssertEqual(Format.ratings(1), "1 calificación")
        XCTAssertEqual(Format.ratings(39), "39 calificaciones")
        XCTAssertEqual(Format.places(12), "12 lugares")
        XCTAssertEqual(Format.places(1), "1 lugar")
        XCTAssertEqual(Format.dot("Hoy", nil, "", "Latte"), "Hoy · Latte")
    }

    func testDecodesCafeWithOptionalRankAndPhoto() throws {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let full = """
        {"id":2,"place_id":null,"name":"Tostador Norte","address":null,"lat":32.5,"lng":-117.0,
         "rating_avg":4.6,"checkins_count":39,"distance_m":40,"rank":2,"photo_url":"https://example.com/a.jpg"}
        """
        let cafe = try decoder.decode(Cafe.self, from: Data(full.utf8))
        XCTAssertEqual(cafe.rank, 2)
        XCTAssertEqual(cafe.photoUrl?.absoluteString, "https://example.com/a.jpg")

        let bare = #"{"id":2,"name":"X","lat":32.5,"lng":-117.0,"checkins_count":0}"#
        let old = try decoder.decode(Cafe.self, from: Data(bare.utf8))
        XCTAssertNil(old.rank)
        XCTAssertNil(old.photoUrl)
        XCTAssertNil(old.distanceM)
    }

    func testBundlesFonts() {
        for name in ["BricolageGrotesque-ExtraBold", "BricolageGrotesque24pt-ExtraBold", "Inter-Regular", "Inter-Bold"] {
            XCTAssertNotNil(UIFont(name: name, size: 12), name)
        }
    }
}
