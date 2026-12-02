import XCTest
@testable import SpotMyBrew

final class NotificationTests: XCTestCase {
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private let actor = #"{"id":7,"username":"ana","display_name":"Ana","avatar_url":null,"checkins_count":12,"cafes_count":9,"following_count":4,"followers_count":10,"following":false}"#

    private func page(_ items: [String]) throws -> NotificationsPage {
        let json = #"{"items":[\#(items.joined(separator: ","))],"next_before":12,"unread_count":3}"#
        return try decoder.decode(NotificationsPage.self, from: Data(json.utf8))
    }

    func testDecodesFollowAndLike() throws {
        let p = try page([
            #"{"id":41,"kind":"follow","created_at":"2026-12-01T10:32:00-08:00","read":false,"actor":\#(actor),"subject":null}"#,
            #"{"id":40,"kind":"like","created_at":"2026-12-01T10:30:00-08:00","read":true,"actor":\#(actor),"subject":{"type":"checkin","id":5,"cafe":{"id":2,"name":"Café La Mesa","kind":"coffee"},"drink":"Latte","rating":4.5,"photo_url":"https://x.test/p.jpg"}}"#,
        ])
        XCTAssertEqual(p.nextBefore, 12)
        XCTAssertEqual(p.unreadCount, 3)
        XCTAssertEqual(p.items[0].kind, .follow)
        XCTAssertFalse(p.items[0].read)
        XCTAssertEqual(p.items[0].actor?.following, false)
        XCTAssertEqual(p.items[0].text, "@ana te empezó a seguir")
        XCTAssertEqual(p.items[1].kind, .like)
        XCTAssertEqual(p.items[1].subject?.cafe?.name, "Café La Mesa")
        XCTAssertEqual(p.items[1].subject?.photoUrl?.absoluteString, "https://x.test/p.jpg")
        XCTAssertEqual(p.items[1].text, "@ana le dio like a tu calificación de Latte en Café La Mesa")
        XCTAssertTrue(p.items.allSatisfy(\.isDisplayable))
    }

    func testLikeWithoutDrink() throws {
        let p = try page([#"{"id":40,"kind":"like","created_at":"2026-12-01T10:30:00-08:00","read":true,"actor":\#(actor),"subject":{"type":"checkin","id":5,"cafe":{"id":2,"name":"Café La Mesa","kind":"coffee"},"drink":null,"rating":4.5,"photo_url":null}}"#])
        XCTAssertEqual(p.items[0].text, "@ana le dio like a tu calificación en Café La Mesa")
    }

    func testUnknownKindsAreIgnoredWithoutBreakingThePage() throws {
        let p = try page([
            #"{"id":42,"kind":"checkin_at_your_place","created_at":"2026-12-01T10:40:00-08:00","read":false,"actor":\#(actor),"subject":{"type":"cafe","something":[1,2]}}"#,
            #"{"id":41,"kind":"follow","created_at":"2026-12-01T10:32:00-08:00","read":false,"actor":\#(actor),"subject":null}"#,
        ])
        XCTAssertEqual(p.items.count, 2)
        XCTAssertNil(p.items[0].kind)
        XCTAssertEqual(p.items.filter(\.isDisplayable).map(\.id), [41])
    }

    func testBadge() {
        XCTAssertNil(Badge.text(0))
        XCTAssertEqual(Badge.text(3), "3")
        XCTAssertEqual(Badge.text(9), "9")
        XCTAssertEqual(Badge.text(10), "9+")
    }

    func testShortAgo() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertEqual(Format.shortAgo(now.addingTimeInterval(-20), now: now), "ahora")
        XCTAssertEqual(Format.shortAgo(now.addingTimeInterval(-5 * 60), now: now), "hace 5 min")
        XCTAssertEqual(Format.shortAgo(now.addingTimeInterval(-2 * 3600), now: now), "hace 2 h")
        XCTAssertEqual(Format.shortAgo(now.addingTimeInterval(-3 * 86_400), now: now), "hace 3 d")
    }

    func testMarkReadCall() throws {
        let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")
        let some = try client.makeRequest(APIClient.markReadCall([41, 40]))
        XCTAssertEqual(some.httpMethod, "POST")
        XCTAssertEqual(some.url?.path, "/v1/notifications/read")
        let body = try JSONSerialization.jsonObject(with: XCTUnwrap(some.httpBody)) as? [String: Any]
        XCTAssertEqual(body?["ids"] as? [Int], [41, 40])
        // Sin ids marca todas: sin cuerpo.
        XCTAssertNil(try client.makeRequest(APIClient.markReadCall(nil)).httpBody)
    }

    func testMeUnreadNotifications() throws {
        let json = #"{"id":1,"email":"a@b.c","username":"rafa","display_name":null,"needs_username":false,"following_count":2,"unread_notifications":4}"#
        XCTAssertEqual(try decoder.decode(Me.self, from: Data(json.utf8)).unreadNotifications, 4)
        let old = #"{"id":1,"email":"a@b.c","username":"rafa","display_name":null,"needs_username":false,"following_count":2}"#
        XCTAssertNil(try decoder.decode(Me.self, from: Data(old.utf8)).unreadNotifications)
    }
}
