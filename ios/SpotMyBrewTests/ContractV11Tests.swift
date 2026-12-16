import XCTest
@testable import SpotMyBrew

/// Contrato v11: @menciones a personas y lugares.
final class ContractV11Tests: XCTestCase {
    private let decoder = APIDate.decoder()

    private let mentions = [
        Mention(handle: "ana", type: "user", username: "ana_r", displayName: "Ana"),
        Mention(handle: "cafe-imelda", type: "cafe", id: 12, slug: "cafe-imelda-tijuana", name: "Cafe Imelda"),
    ]

    func testCommentDecodesMentions() throws {
        let json = #"{"id":1,"body":"Vamos @ana a @cafe-imelda","created_at":"2026-12-15T10:00:00Z","user":{"id":2,"username":"rafa","display_name":null,"avatar_url":null},"mentions":[{"handle":"ana","type":"user","username":"ana_r","display_name":"Ana"},{"handle":"cafe-imelda","type":"cafe","id":12,"slug":"cafe-imelda-tijuana","name":"Cafe Imelda","kind":"coffee"}]}"#
        let comment = try decoder.decode(Comment.self, from: Data(json.utf8))
        XCTAssertEqual(comment.mentions?.count, 2)
        XCTAssertEqual(comment.mentions?.first?.route, .user("ana_r"))
        XCTAssertEqual(comment.mentions?.last?.route, .cafe(12))
        // Respuestas viejas sin `mentions`.
        let old = try decoder.decode(Comment.self, from: Data(#"{"id":1,"body":"x","created_at":"2026-12-15T10:00:00Z","user":{"id":2,"username":"rafa","display_name":null,"avatar_url":null}}"#.utf8))
        XCTAssertNil(old.mentions)
    }

    func testAttributedLinksOnlyKnownMentions() {
        let text = Mentions.attributed("Hola @Ana, vamos a @cafe-imelda con @nadie. rafa@example.com", mentions: mentions)
        let links = text.runs.compactMap { run in run.link.map { (String(text[run.range].characters), $0) } }
        XCTAssertEqual(links.map(\.0), ["@Ana", "@cafe-imelda"])
        XCTAssertEqual(links.compactMap { Mentions.route(from: $0.1) }, [.user("ana_r"), .cafe(12)])
    }

    func testTrailingQueryAndComplete() {
        XCTAssertEqual(Mentions.trailingQuery("Vamos a @caf"), "caf")
        XCTAssertEqual(Mentions.trailingQuery("@a"), "a")
        XCTAssertNil(Mentions.trailingQuery("Vamos a @caf "))
        XCTAssertNil(Mentions.trailingQuery("rafa@exam"))
        XCTAssertNil(Mentions.trailingQuery("@"))
        XCTAssertEqual(Mentions.complete("Vamos a @caf", with: "cafe-imelda"), "Vamos a @cafe-imelda ")
    }

    func testMentionNotificationText() throws {
        let json = #"{"id":9,"kind":"mention","created_at":"2026-12-15T10:00:00Z","read":false,"actor":{"id":2,"username":"rafa","display_name":null,"avatar_url":null,"checkins_count":0,"cafes_count":0,"following_count":0,"followers_count":0},"subject":{"type":"checkin","id":5,"public_id":"abc","cafe":{"id":12,"slug":"cafe-imelda-tijuana","handle":"cafe-imelda","name":"Cafe Imelda","kind":"coffee"},"drink":null,"rating":4.5,"photo_url":null,"note":"Con @ana","mentioned_place":null}}"#
        let n = try decoder.decode(AppNotification.self, from: Data(json.utf8))
        XCTAssertEqual(n.kind, .mention)
        XCTAssertTrue(n.isDisplayable)
        XCTAssertTrue(n.message.contains("Con @ana"))
    }

    func testPushPrefsMentionDefaultsOn() throws {
        let prefs = try decoder.decode(PushPrefs.self, from: Data(#"{"like":false}"#.utf8))
        XCTAssertTrue(prefs.mention)
        XCTAssertTrue(PushPrefs.Kind.allCases.contains(.mention))
    }
}
