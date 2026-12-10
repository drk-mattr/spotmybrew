import XCTest
@testable import SpotMyBrew

/// Contrato v8: destacadas, sugerencias, invitaciones y universal links.
final class ContractV8Tests: XCTestCase {
    private let decoder = APIDate.decoder()
    private let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")

    private func body(_ request: URLRequest) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
    }

    private func query(_ request: URLRequest) -> [String: String] {
        let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
    }

    private func story(_ id: Int, hoursAgo: Double) -> Story {
        Story(id: id, user: CheckinUser(id: 1, username: "rafa", displayName: nil, avatarUrl: nil), mediaType: .photo, mediaUrl: nil,
              createdAt: Date(timeIntervalSince1970: 1_800_000_000 - hoursAgo * 3600))
    }

    private let short = #"{"id":7,"username":"ana","display_name":"Ana","avatar_url":null}"#

    // MARK: Destacadas

    func testDecodesHighlightsAndDetail() throws {
        let list = try decoder.decode(Items<Highlight>.self, from: Data("""
        {"items":[{"id":3,"title":"Cafés","cover_url":"https://x/c.jpg","stories_count":4,"updated_at":"2026-12-07T10:00:00.123Z"},
                  {"id":4,"title":"Vacía","cover_url":null,"stories_count":0,"updated_at":"2026-12-07T10:00:00Z"}]}
        """.utf8))
        XCTAssertEqual(list.items.map(\.id), [3, 4])
        XCTAssertEqual(list.items[0].coverUrl?.absoluteString, "https://x/c.jpg")
        XCTAssertEqual(list.items[0].storiesCount, 4)
        XCTAssertNotNil(list.items[0].updatedAt)
        XCTAssertNil(list.items[1].coverUrl)

        let detail = try decoder.decode(HighlightDetail.self, from: Data("""
        {"highlight":{"id":3,"title":"Cafés","cover_url":null,"stories_count":1,"updated_at":"2026-12-07T10:00:00Z"},
         "stories":[{"id":9,"user":\(short),"media_type":"photo","media_url":"https://x/s.jpg","created_at":"2026-12-01T10:00:00Z",
                     "expires_at":"2026-12-02T10:00:00Z","viewed":true,"expired":true,"highlight_ids":[3,5]}]}
        """.utf8))
        XCTAssertEqual(detail.highlight.title, "Cafés")
        XCTAssertEqual(detail.stories.first?.expired, true)
        XCTAssertEqual(detail.stories.first?.highlightIds, [3, 5])
    }

    func testHighlightEnvelopeAcceptsBothShapes() throws {
        let bare = try decoder.decode(HighlightEnvelope.self, from: Data(#"{"id":3,"title":"A","cover_url":null,"stories_count":2}"#.utf8))
        let wrapped = try decoder.decode(HighlightEnvelope.self, from: Data(#"{"highlight":{"id":4,"title":"B","stories_count":1}}"#.utf8))
        XCTAssertEqual(bare.highlight.id, 3)
        XCTAssertEqual(wrapped.highlight.id, 4)
        XCTAssertEqual(wrapped.highlight.storiesCount, 1)
    }

    func testHighlightCalls() throws {
        let list = try client.makeRequest(APIClient.highlightsCall("ana"))
        XCTAssertEqual(list.url?.path, "/v1/users/ana/highlights")
        XCTAssertEqual(list.httpMethod, "GET")

        let create = try client.makeRequest(APIClient.createHighlightCall(title: "  Cafés de Tijuana y alrededores muy buenos  ", storyIds: [3, 1], cover: 1))
        XCTAssertEqual(create.httpMethod, "POST")
        XCTAssertEqual(create.url?.path, "/v1/highlights")
        let b = try body(create)
        XCTAssertEqual(b["title"] as? String, "Cafés de Tijuana y alrededores")
        XCTAssertEqual(b["story_ids"] as? [Int], [3, 1])
        XCTAssertEqual(b["cover_story_id"] as? Int, 1)

        let noCover = try body(client.makeRequest(APIClient.createHighlightCall(title: "A", storyIds: [3], cover: nil)))
        XCTAssertNil(noCover["cover_story_id"])

        let patch = try client.makeRequest(APIClient.updateHighlightCall(7, HighlightChange(title: "Nuevo", removeStoryIds: [4])))
        XCTAssertEqual(patch.httpMethod, "PATCH")
        XCTAssertEqual(patch.url?.path, "/v1/highlights/7")
        let pb = try body(patch)
        XCTAssertEqual(pb["title"] as? String, "Nuevo")
        XCTAssertEqual(pb["remove_story_ids"] as? [Int], [4])
        XCTAssertNil(pb["add_story_ids"])
        XCTAssertNil(pb["cover_story_id"])
        XCTAssertNil(pb["story_ids"])
    }

    func testHighlightSelectionAndCover() {
        XCTAssertEqual(HighlightLogic.toggle(3, in: [1, 2]), [1, 2, 3])
        XCTAssertEqual(HighlightLogic.toggle(2, in: [1, 2, 3]), [1, 3])
        XCTAssertEqual(HighlightLogic.toggle(999, in: Array(1...100)).count, 100) // máx. 100
        XCTAssertEqual(HighlightLogic.cover(nil, selection: [5, 6]), 5)
        XCTAssertEqual(HighlightLogic.cover(6, selection: [5, 6]), 6)
        XCTAssertEqual(HighlightLogic.cover(9, selection: [5, 6]), 5) // ya no está
        XCTAssertNil(HighlightLogic.cover(nil, selection: []))
        XCTAssertFalse(HighlightLogic.canSave(title: "   "))
        XCTAssertTrue(HighlightLogic.canSave(title: " A "))
        XCTAssertEqual(HighlightLogic.clean(String(repeating: "x", count: 40)).count, 30)
        XCTAssertEqual(HighlightLogic.move([1, 2, 3], from: 0, to: 2), [2, 3, 1])
        XCTAssertEqual(HighlightLogic.move([1, 2, 3], from: 0, to: 5), [1, 2, 3])
    }

    func testPickableMergesLiveAndArchive() {
        let live = [story(10, hoursAgo: 1)]
        let archive = [story(4, hoursAgo: 50), story(10, hoursAgo: 1), story(6, hoursAgo: 30)]
        XCTAssertEqual(HighlightLogic.pickable(live: live, archive: archive).map(\.id), [10, 6, 4])
    }

    func testEditChangeOnlySendsWhatChanged() {
        let original = Highlight(id: 1, title: "Cafés", storiesCount: 3, coverStoryId: 2)
        let stories = [story(2, hoursAgo: 30), story(3, hoursAgo: 40), story(4, hoursAgo: 50)]
        XCTAssertTrue(HighlightLogic.change(original: original, stories: stories, title: "Cafés ", cover: 2, removed: []).isEmpty)

        let renamed = HighlightLogic.change(original: original, stories: stories, title: "Cervezas", cover: 4, removed: [3])
        XCTAssertEqual(renamed.title, "Cervezas")
        XCTAssertEqual(renamed.coverStoryId, 4)
        XCTAssertEqual(renamed.removeStoryIds, [3])

        // Quitar la portada: pasa a la primera que queda.
        let noCover = HighlightLogic.change(original: original, stories: stories, title: "Cafés", cover: 2, removed: [2])
        XCTAssertEqual(noCover.coverStoryId, 3)
        XCTAssertEqual(noCover.removeStoryIds, [2])
        XCTAssertNil(noCover.title)
    }

    // MARK: Sugerencias

    func testDecodesSuggestionsWithShortOrFullUser() throws {
        let full = #"{"id":8,"username":"beto","display_name":"Beto","avatar_url":null,"checkins_count":3,"cafes_count":2,"following_count":1,"followers_count":9,"following":false,"follows_you":true}"#
        let json = """
        {"items":[{"user":\(short),"reason":"friends_of_friends","mutuals_count":4,"mutuals":[\(short),\(full)]},
                  {"user":\(full),"reason":"same_places","mutuals_count":0,"mutuals":[]},
                  {"user":\(short),"reason":"something_new"}]}
        """
        struct Page: Decodable { let items: [Suggestion] }
        let page = try decoder.decode(Page.self, from: Data(json.utf8))
        XCTAssertEqual(page.items.count, 3)
        XCTAssertEqual(page.items[0].user.username, "ana")
        XCTAssertEqual(page.items[0].user.checkinsCount, 0)
        XCTAssertEqual(page.items[0].reason, .friendsOfFriends)
        XCTAssertEqual(page.items[0].reasonText, "Lo siguen @ana y 3 más")
        XCTAssertEqual(page.items[1].user.followsYou, true)
        XCTAssertEqual(page.items[1].reasonText, "Calificó en lugares donde tú has estado")
        XCTAssertNil(page.items[2].reason)
        XCTAssertEqual(page.items[2].reasonText, "Popular en SpotMyBrew")
    }

    func testReasonTexts() {
        let ana = CheckinUser(id: 1, username: "ana", displayName: nil, avatarUrl: nil)
        let beto = CheckinUser(id: 2, username: "beto", displayName: nil, avatarUrl: nil)
        let user = User(id: 9, username: "x", displayName: nil, avatarUrl: nil, checkinsCount: 0, cafesCount: 0, followingCount: 0, followersCount: 0, following: false, blocked: nil)
        XCTAssertEqual(Suggestion(user: user, reason: "friends_of_friends", mutualsCount: 1, mutuals: [ana]).reasonText, "Lo sigue @ana")
        XCTAssertEqual(Suggestion(user: user, reason: "friends_of_friends", mutualsCount: 2, mutuals: [ana, beto]).reasonText, "Lo siguen @ana y @beto")
        XCTAssertEqual(Suggestion(user: user, reason: "friends_of_friends", mutualsCount: 2, mutuals: [ana]).reasonText, "Lo siguen @ana y 1 más")
        XCTAssertEqual(Suggestion(user: user, reason: "friends_of_friends").reasonText, "Lo siguen personas que sigues")
        XCTAssertEqual(Suggestion(user: user, reason: "nearby").reasonText, "Cerca de ti")
        XCTAssertEqual(Suggestion(user: user, reason: "popular").reasonText, "Popular en SpotMyBrew")
    }

    func testSuggestionCallsAndCarouselPosition() throws {
        let get = try client.makeRequest(APIClient.suggestionsCall(limit: 20, near: (32.53, -117.02)))
        XCTAssertEqual(get.url?.path, "/v1/suggestions")
        XCTAssertEqual(query(get), ["limit": "20", "lat": "32.530000", "lng": "-117.020000"])
        XCTAssertEqual(query(try client.makeRequest(APIClient.suggestionsCall(limit: 5, near: nil))), ["limit": "5"])

        let dismiss = try client.makeRequest(APIClient.dismissSuggestionCall("ana"))
        XCTAssertEqual(dismiss.httpMethod, "POST")
        XCTAssertEqual(dismiss.url?.path, "/v1/suggestions/ana/dismiss")

        XCTAssertEqual(SuggestionLogic.carouselIndex(following: 10, items: 20), 3)
        XCTAssertEqual(SuggestionLogic.carouselIndex(following: 2, items: 20), 0)
        XCTAssertEqual(SuggestionLogic.carouselIndex(following: nil, items: 1), 1)
        XCTAssertEqual(SuggestionLogic.carouselIndex(following: 0, items: 0), 0)
    }

    func testVisibleSuggestionsSkipDismissedAndMe() {
        func s(_ name: String) -> Suggestion {
            Suggestion(user: User(id: name.count, username: name, displayName: nil, avatarUrl: nil, checkinsCount: 0, cafesCount: 0,
                                  followingCount: 0, followersCount: 0, following: false, blocked: nil), reason: "popular")
        }
        let shown = SuggestionLogic.visible([s("ana"), s("rafa"), s("beto")], dismissed: ["beto"], me: "rafa")
        XCTAssertEqual(shown.map(\.user.username), ["ana"])
    }

    // MARK: Invitaciones

    func testMeDecodesInviteFields() throws {
        let me = try decoder.decode(Me.self, from: Data("""
        {"id":1,"email":"a@b.c","username":"rafa","display_name":null,"needs_username":false,"following_count":2,
         "invite_url":"https://spotmybrew.com/i/rafa","invited_count":3}
        """.utf8))
        XCTAssertEqual(me.inviteUrl?.absoluteString, "https://spotmybrew.com/i/rafa")
        XCTAssertEqual(me.invitedCount, 3)
        let old = try decoder.decode(Me.self, from: Data(#"{"id":1,"email":"a@b.c","username":"rafa","display_name":null,"needs_username":false,"following_count":2}"#.utf8))
        XCTAssertNil(old.inviteUrl)
        XCTAssertNil(old.invitedCount)
    }

    func testInviteLinkAndText() {
        XCTAssertEqual(Invite.url(nil, username: "rafa")?.absoluteString, "https://spotmybrew.com/i/rafa")
        XCTAssertEqual(Invite.url(URL(string: "https://spotmybrew.com/i/otro"), username: "rafa")?.absoluteString, "https://spotmybrew.com/i/otro")
        XCTAssertNil(Invite.url(nil, username: nil))
        XCTAssertEqual(Invite.text(URL(string: "https://spotmybrew.com/i/rafa")!),
                       "Únete a SpotMyBrew, yo ahí califico mi café y mi cerveza: https://spotmybrew.com/i/rafa")
    }

    func testVerifySendsRefOnlyWhenPresent() throws {
        let with = try body(client.makeRequest(APIClient.verifyCall(email: "a@b.c", code: "123456", ref: "ana")))
        XCTAssertEqual(with["ref"] as? String, "ana")
        XCTAssertEqual(with["code"] as? String, "123456")
        let without = try body(client.makeRequest(APIClient.verifyCall(email: "a@b.c", code: "123456", ref: nil)))
        XCTAssertNil(without["ref"])
    }

    func testInviteRefExpiresAfter30Days() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "ContractV8Tests"))
        defaults.removePersistentDomain(forName: "ContractV8Tests")
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        InviteRef.save("ana", now: now, defaults: defaults)
        XCTAssertEqual(InviteRef.current(now: now.addingTimeInterval(29 * 86400), defaults: defaults), "ana")
        XCTAssertNil(InviteRef.current(now: now.addingTimeInterval(31 * 86400), defaults: defaults))
        XCTAssertNil(InviteRef.current(now: now, defaults: defaults)) // se borró al expirar
        InviteRef.save("beto", now: now, defaults: defaults)
        InviteRef.clear(defaults: defaults)
        XCTAssertNil(InviteRef.current(now: now, defaults: defaults))
    }

    func testDeepLinks() {
        func link(_ s: String) -> DeepLink? { DeepLink(url: URL(string: s)!) }
        XCTAssertEqual(link("https://spotmybrew.com/u/ana"), .user("ana"))
        XCTAssertEqual(link("https://www.spotmybrew.com/u/ana/seguidores"), .user("ana"))
        XCTAssertEqual(link("https://spotmybrew.com/i/beto_1?utm=x"), .invite("beto_1"))
        // Links públicos con slug y public_id (sin ids numéricos).
        XCTAssertEqual(link("https://spotmybrew.com/cafeterias/praga-cafe-tijuana"), .cafe("praga-cafe-tijuana"))
        XCTAssertEqual(link("https://spotmybrew.com/cafeterias/praga-cafe-tijuana?checkin=a1B2c3D4e5"), .checkin("a1B2c3D4e5"))
        // Links viejos con número: el API también los acepta.
        XCTAssertEqual(link("https://spotmybrew.com/checkins/42"), .checkin("42"))
        XCTAssertEqual(link("https://spotmybrew.com/cafeterias/7"), .cafe("7"))
        XCTAssertNil(link("https://spotmybrew.com/"))
        XCTAssertNil(link("https://spotmybrew.com/u/"))
        XCTAssertNil(link("https://spotmybrew.com/privacidad"))
        XCTAssertNil(link("https://evil.com/u/ana"))
        XCTAssertNil(link("https://spotmybrew.com/u/a%20b"))
        XCTAssertNil(link("https://spotmybrew.com/cafeterias/a%2Fb"))
    }

    func testDeepLinkResolveWithoutNetwork() async {
        let api = APIClient.shared
        let invite = await DeepLink.invite("ana").resolve(api: api)
        XCTAssertEqual(invite, .user("ana"))
        let oldCafe = await DeepLink.cafe("7").resolve(api: api)
        XCTAssertEqual(oldCafe, .cafe(7))
    }

    // MARK: Avisos y push

    func testInviteJoinedNotification() throws {
        let actor = #"{"id":7,"username":"beto","display_name":"Beto","avatar_url":null,"checkins_count":0,"cafes_count":0,"following_count":1,"followers_count":0,"following":false}"#
        let page = try decoder.decode(NotificationsPage.self, from: Data("""
        {"items":[{"id":1,"kind":"invite_joined","created_at":"2026-12-07T10:00:00Z","read":false,"actor":\(actor),"subject":{"type":"user","id":7}}],
         "next_before":null,"unread_count":1}
        """.utf8))
        let n = try XCTUnwrap(page.items.first)
        XCTAssertEqual(n.kind, .inviteJoined)
        XCTAssertTrue(n.isDisplayable)
        XCTAssertEqual(n.text, "@beto se unió a SpotMyBrew con tu invitación")
        XCTAssertEqual(n.target, .user("beto"))
    }

    func testPushPrefsInviteJoined() throws {
        let prefs = try decoder.decode(PushPrefs.self, from: Data(#"{"follow":true,"invite_joined":false}"#.utf8))
        XCTAssertFalse(prefs.inviteJoined)
        let old = try decoder.decode(PushPrefs.self, from: Data(#"{"follow":true}"#.utf8))
        XCTAssertTrue(old.inviteJoined) // lo que no viene cuenta como prendido
        // Va justo después de "Nuevos seguidores".
        XCTAssertEqual(PushPrefs.Kind.allCases.prefix(2).map(\.rawValue), ["follow", "invite_joined"])
        let call = try client.makeRequest(APIClient.settingsCall(.push(.inviteJoined, false)))
        XCTAssertEqual(try body(call)["push"] as? [String: Bool], ["invite_joined": false])
    }

    func testPushTargetForInviteJoined() {
        let target = PushTarget(userInfo: ["data": ["kind": "invite_joined", "target": ["type": "user", "username": "beto"]]])
        XCTAssertEqual(target, .user("beto"))
    }
}
