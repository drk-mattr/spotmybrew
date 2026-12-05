import XCTest
@testable import SpotMyBrew

/// Contrato v7: stories (rail, expiración, progreso del visor y llamadas).
final class StoryTests: XCTestCase {
    private let decoder = APIDate.decoder()
    private let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")
    private let now = APIDate.parse("2026-12-05T20:00:00Z")!

    private func u(_ id: Int) -> CheckinUser { CheckinUser(id: id, username: "u\(id)", displayName: nil, avatarUrl: nil) }

    private func story(_ id: Int, user: Int, hoursAgo: Double, viewed: Bool = false, video: Int? = nil) -> Story {
        let created = now.addingTimeInterval(-hoursAgo * 3600)
        return Story(id: id, user: u(user), mediaType: video == nil ? .photo : .video, mediaUrl: nil, durationMs: video,
                     createdAt: created, viewed: viewed)
    }

    func testDecodesRail() throws {
        let json = """
        {"items":[{"user":{"id":1,"username":"rafa","display_name":null,"avatar_url":null},"stories":[
          {"id":5,"user":{"id":1,"username":"rafa","display_name":null,"avatar_url":null},"media_type":"video","media_url":"https://x/v.mp4",
           "poster_url":"https://x/p.jpg","duration_ms":12000,"caption":"hola","cafe":{"id":2,"name":"Café","kind":"coffee"},"drink":"Latte",
           "created_at":"2026-12-05T10:00:00.123Z","expires_at":"2026-12-06T10:00:00.123Z","viewed":false,"views_count":4}],"has_unseen":false}]}
        """
        let rail = try decoder.decode(StoryRail.self, from: Data(json.utf8))
        let s = try XCTUnwrap(rail.items.first?.stories.first)
        XCTAssertEqual(s.mediaType, .video)
        XCTAssertEqual(s.durationMs, 12000)
        XCTAssertEqual(s.cafe?.kind, .coffee)
        XCTAssertEqual(s.viewsCount, 4)
        XCTAssertEqual(StoryLogic.seconds(s), 12)
        XCTAssertFalse(rail.items[0].hasUnseen)
    }

    func testExpiryAndLiveGroups() {
        let fresh = story(1, user: 2, hoursAgo: 1)
        let old = story(2, user: 2, hoursAgo: 25)
        XCTAssertFalse(fresh.isExpired(now: now))
        XCTAssertTrue(old.isExpired(now: now))
        XCTAssertEqual(fresh.expiresAt.timeIntervalSince(fresh.createdAt), 24 * 3600)

        let groups = [
            StoryGroup(user: u(3), stories: [story(3, user: 3, hoursAgo: 30)], hasUnseen: true),     // todo expiró
            StoryGroup(user: u(2), stories: [old, fresh], hasUnseen: true),
            StoryGroup(user: u(1), stories: [story(4, user: 1, hoursAgo: 2)], hasUnseen: true),       // yo
        ]
        let live = StoryLogic.live(groups, now: now, me: 1)
        XCTAssertEqual(live.map(\.id), [1, 2])
        XCTAssertEqual(live[1].stories.map(\.id), [1])
        XCTAssertFalse(live[0].hasUnseen) // lo tuyo nunca sale "sin ver"
        XCTAssertTrue(live[1].hasUnseen)
        XCTAssertEqual(StoryLogic.remaining(fresh, now: now), "quedan 23 h")
        XCTAssertEqual(StoryLogic.remaining(story(9, user: 2, hoursAgo: 23.9), now: now), "quedan 6 min")
    }

    func testProgressBarsAndDurations() {
        XCTAssertEqual(StoryLogic.bars(count: 3, current: 1, fraction: 0.5), [1, 0.5, 0])
        XCTAssertEqual(StoryLogic.bars(count: 2, current: 0, fraction: 1.4), [1, 0])
        XCTAssertEqual(StoryLogic.bars(count: 0, current: 0, fraction: 0), [])
        XCTAssertEqual(StoryLogic.seconds(story(1, user: 2, hoursAgo: 1)), 5)
        XCTAssertEqual(StoryLogic.seconds(story(1, user: 2, hoursAgo: 1, video: 45_000)), 30)
        XCTAssertTrue(StoryLogic.tapGoesBack(x: 50, width: 390))
        XCTAssertFalse(StoryLogic.tapGoesBack(x: 200, width: 390))
    }

    func testNavigationAcrossGroups() {
        let groups = [
            StoryGroup(user: u(2), stories: [story(1, user: 2, hoursAgo: 3, viewed: true), story(2, user: 2, hoursAgo: 2)], hasUnseen: true),
            StoryGroup(user: u(3), stories: [story(3, user: 3, hoursAgo: 3, viewed: true), story(4, user: 3, hoursAgo: 1)], hasUnseen: true),
        ]
        XCTAssertEqual(StoryLogic.startIndex(groups[0]), 1) // la primera sin ver
        var p = StoryLogic.Position(group: 0, story: 1)
        p = StoryLogic.next(p, groups: groups)!
        XCTAssertEqual(p, .init(group: 1, story: 1))
        XCTAssertNil(StoryLogic.next(.init(group: 1, story: 1), groups: groups)) // se cierra
        XCTAssertEqual(StoryLogic.previous(.init(group: 1, story: 0), groups: groups), .init(group: 0, story: 1))
        XCTAssertEqual(StoryLogic.previous(.init(group: 0, story: 0), groups: groups), .init(group: 0, story: 0))

        let marked = StoryLogic.markViewed(2, in: groups, me: 1)
        XCTAssertFalse(marked[0].hasUnseen)
        XCTAssertTrue(marked[1].hasUnseen)
    }

    func testStoryCalls() throws {
        func json(_ call: APIClient.Call) throws -> [String: Any] {
            try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(client.makeRequest(call).httpBody)) as? [String: Any])
        }
        let video = try json(APIClient.createStoryCall(StoryUpload(media: "m", mediaType: .video, poster: "p", durationMs: 45_000, caption: "  ", cafeId: 2, drink: " IPA ")))
        XCTAssertEqual(video["media_type"] as? String, "video")
        XCTAssertEqual(video["duration_ms"] as? Int, 30_000)
        XCTAssertEqual(video["poster"] as? String, "p")
        XCTAssertNil(video["caption"])
        XCTAssertEqual(video["cafe_id"] as? Int, 2)
        XCTAssertEqual(video["drink"] as? String, "IPA")
        let photo = try json(APIClient.createStoryCall(StoryUpload(media: "m", mediaType: .photo, caption: String(repeating: "a", count: 250))))
        XCTAssertNil(photo["duration_ms"])
        XCTAssertEqual((photo["caption"] as? String)?.count, 200)
        XCTAssertEqual(try json(APIClient.storyReplyCall(5, body: " ¡qué rico! "))["body"] as? String, "¡qué rico!")
        let rail = try client.makeRequest(APIClient.storyRailCall(near: (32.53, -117.02))).url!.query ?? ""
        XCTAssertTrue(rail.contains("lat=32.530000"))
        XCTAssertNil(try client.makeRequest(APIClient.storyRailCall(near: nil)).url!.query)
    }

    func testArchive() throws {
        let json = """
        {"items":[{"id":9,"user":{"id":1,"username":"rafa","display_name":null,"avatar_url":null},"media_type":"photo","media_url":"https://x/p.jpg",
          "created_at":"2026-12-01T10:00:00.000Z","expires_at":"2026-12-02T10:00:00.000Z","viewed":false,"views_count":7,"expired":true}],"next_before":9}
        """
        let page = try decoder.decode(StoryArchivePage.self, from: Data(json.utf8))
        let s = try XCTUnwrap(page.items.first)
        XCTAssertEqual(s.expired, true)
        XCTAssertTrue(s.isExpired(now: now))
        XCTAssertEqual(StoryLogic.remaining(s, now: now), "Archivada")
        XCTAssertEqual(page.nextBefore, 9)
        // Archivadas nunca entran al rail.
        XCTAssertTrue(StoryLogic.live([StoryGroup(user: u(1), stories: [s], hasUnseen: false)], now: now, me: 1).isEmpty)

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let days = StoryLogic.archiveDays([story(1, user: 1, hoursAgo: 50), story(2, user: 1, hoursAgo: 30), story(3, user: 1, hoursAgo: 29)], calendar: cal)
        XCTAssertEqual(days.map { $0.stories.map(\.id) }, [[3, 2], [1]])
        XCTAssertEqual(APIClient.storyArchiveCall(before: 9).path, "/v1/me/stories/archive")
        XCTAssertEqual(APIClient.storyArchiveCall(before: 9).query["before"], "9")
    }
}
