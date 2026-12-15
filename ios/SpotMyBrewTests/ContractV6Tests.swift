import XCTest
@testable import SpotMyBrew

/// Contrato v6: idiomas, configuración, push, comentarios, repost y feed "Para ti".
final class ContractV6Tests: XCTestCase {
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")

    private func checkinJSON(_ id: Int = 5, _ extra: String = "") -> String {
        """
        {"id":\(id),"rating":4.5,"drink":"Latte","drink_id":null,"note":null,"photo_url":null,"created_at":"2026-12-01T10:32:00-08:00",
         "user":{"id":1,"username":"ana","display_name":null,"avatar_url":null},
         "cafe":{"id":2,"kind":"coffee","name":"Café La Mesa","rating_avg":4.6}\(extra)}
        """
    }

    private func body(_ request: URLRequest) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
    }

    private func query(_ request: URLRequest) -> [String: String] {
        let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
    }

    // MARK: Decodificación

    func testDecodesV6CheckinFields() throws {
        let c = try decoder.decode(Checkin.self, from: Data(checkinJSON(5, #"""
        ,"comments_count":3,"comments_enabled":true,"reposts_count":2,"reposted":true,
         "reposted_by":{"id":9,"username":"beto","display_name":null,"avatar_url":null},"feed_id":"r77","feed_reason":"repost"
        """#).utf8))
        XCTAssertEqual(c.commentsCount, 3)
        XCTAssertEqual(c.commentsEnabled, true)
        XCTAssertEqual(c.repostsCount, 2)
        XCTAssertEqual(c.reposted, true)
        XCTAssertEqual(c.repostedBy?.username, "beto")
        XCTAssertEqual(c.feedReason, "repost")
        XCTAssertEqual(c.listId, "r77")
        XCTAssertTrue(c.showsComments)
    }

    func testOldCheckinStillDecodes() throws {
        // Respuestas del API 1.2 (sin campos v6): todo opcional, sin botón de comentar.
        let c = try decoder.decode(Checkin.self, from: Data(checkinJSON().utf8))
        XCTAssertNil(c.commentsCount)
        XCTAssertNil(c.repostsCount)
        XCTAssertNil(c.repostedBy)
        XCTAssertFalse(c.showsComments)
        XCTAssertEqual(c.listId, "c5")
        // Con comentarios apagados pero con comentarios viejos, el botón sigue (para leerlos).
        let old = try decoder.decode(Checkin.self, from: Data(checkinJSON(5, #","comments_count":2,"comments_enabled":false"#).utf8))
        XCTAssertTrue(old.showsComments)
    }

    func testFeedIdAcceptsNumbers() throws {
        let c = try decoder.decode(Checkin.self, from: Data(checkinJSON(5, #","feed_id":123"#).utf8))
        XCTAssertEqual(c.listId, "123")
    }

    func testDecodesComment() throws {
        let json = #"{"id":7,"body":"¡Qué rico!","created_at":"2026-12-04T10:00:00Z","user":{"id":3,"username":"caro","display_name":null,"avatar_url":null},"can_delete":true}"#
        let comment = try decoder.decode(Comment.self, from: Data(json.utf8))
        XCTAssertEqual(comment.body, "¡Qué rico!")
        XCTAssertEqual(comment.canDelete, true)
        // Sin sesión no viene `can_delete`.
        let anon = try decoder.decode(Comment.self, from: Data(json.replacingOccurrences(of: #","can_delete":true"#, with: "").utf8))
        XCTAssertNil(anon.canDelete)
        let page = try decoder.decode(Page<Comment>.self, from: Data(#"{"items":[\#(json)],"next_before":6}"#.utf8))
        XCTAssertEqual(page.nextBefore, 6)
    }

    func testDecodesRepostResultAndMe() throws {
        let res = try decoder.decode(RepostResult.self, from: Data(#"{"reposted":true,"reposts_count":4}"#.utf8))
        XCTAssertEqual(res, RepostResult(reposted: true, repostsCount: 4))
        let me = try decoder.decode(Me.self, from: Data(#"{"id":1,"email":"a@b.c","username":"rafa","display_name":null,"needs_username":false,"following_count":2,"locale":"en","comments_enabled":true,"superadmin":false}"#.utf8))
        XCTAssertEqual(me.locale, "en")
        XCTAssertEqual(me.commentsEnabled, true)
    }

    // MARK: Configuración

    func testDecodesSettings() throws {
        let full = try decoder.decode(UserSettings.self, from: Data(#"{"locale":"en","comments_enabled":true,"push":{"follow":false,"like":true,"comment":true,"repost":false,"friend_post":false,"claim":true}}"#.utf8))
        XCTAssertEqual(full.locale, "en")
        XCTAssertTrue(full.commentsEnabled)
        XCTAssertFalse(full.push.follow)
        XCTAssertFalse(full.push.friendPost)
        XCTAssertFalse(full.push.repost)
        XCTAssertTrue(full.push.claim)
        // Llaves que no vienen: comentarios apagados y todos los push prendidos.
        let empty = try decoder.decode(UserSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(empty, UserSettings.defaults)
        let partial = try decoder.decode(UserSettings.self, from: Data(#"{"push":{"like":false}}"#.utf8))
        XCTAssertFalse(partial.push.like)
        XCTAssertTrue(partial.push.comment)
    }

    func testSettingsPatchIsPartial() throws {
        let locale = try client.makeRequest(APIClient.settingsCall(.locale(.en)))
        XCTAssertEqual(locale.httpMethod, "PATCH")
        XCTAssertEqual(locale.url?.path, "/v1/me/settings")
        XCTAssertEqual(try body(locale) as? [String: String], ["locale": "en"])
        let comments = try body(client.makeRequest(APIClient.settingsCall(.commentsEnabled(true))))
        XCTAssertEqual(comments.count, 1)
        XCTAssertEqual(comments["comments_enabled"] as? Bool, true)
        let push = try body(client.makeRequest(APIClient.settingsCall(.push(.friendPost, false))))
        XCTAssertEqual(push["push"] as? [String: Bool], ["friend_post": false])
    }

    func testPushKindsCoverContract() {
        XCTAssertEqual(PushPrefs.Kind.allCases.map(\.rawValue), ["follow", "invite_joined", "follow_request", "like", "comment", "mention", "repost", "friend_post", "claim", "message"]) // v7 agrega "message"; v8 "invite_joined"; v10 "follow_request"; v11 "mention"
        var prefs = PushPrefs()
        prefs[keyPath: PushPrefs.Kind.repost.keyPath] = false
        XCTAssertFalse(prefs.repost)
        XCTAssertEqual(PushPrefs.Kind.friendPost.title, "Publicaciones de amigos")
    }

    // MARK: Idioma

    func testPreferredLanguage() {
        XCTAssertEqual(AppLanguage.preferred(from: ["en-US", "es-MX"]), .en)
        XCTAssertEqual(AppLanguage.preferred(from: ["es-419"]), .es)
        XCTAssertEqual(AppLanguage.preferred(from: ["fr-FR", "en-GB"]), .en)
        // Ninguno soportado: español (el idioma fuente).
        XCTAssertEqual(AppLanguage.preferred(from: ["fr-FR", "de"]), .es)
        XCTAssertEqual(AppLanguage.preferred(from: []), .es)
        XCTAssertEqual(AppLanguage(code: "en-US"), .en)
        XCTAssertNil(AppLanguage(code: "pt"))
        XCTAssertNil(AppLanguage(code: nil))
    }

    func testLanguageStorePersistsChoice() {
        let defaults = UserDefaults(suiteName: "v6-lang-\(UUID().uuidString)")!
        let store = LanguageStore(defaults: defaults, system: ["en-US"])
        // Sin elegir: el del sistema, y todavía hay que mostrar el selector del primer arranque.
        XCTAssertEqual(store.current, .en)
        XCTAssertFalse(store.chosen)
        var changes: [AppLanguage] = []
        store.onChange = { changes.append($0) }
        store.set(.es)
        XCTAssertEqual(store.current, .es)
        XCTAssertTrue(store.chosen)
        XCTAssertEqual(changes, [.es])
        // Elegir el mismo no vuelve a avisar.
        store.set(.es)
        XCTAssertEqual(changes, [.es])
        // Al volver a abrir gana lo guardado sobre el sistema.
        XCTAssertEqual(LanguageStore(defaults: defaults, system: ["en-US"]).current, .es)
    }

    func testLocalizedLookupFollowsAppLanguage() {
        XCTAssertEqual(L("Inicio", language: .es), "Inicio")
        XCTAssertEqual(L("Inicio", language: .en), "Home")
        XCTAssertEqual(L("hace \(5) min", language: .en), "5 min ago")
        XCTAssertEqual(L("hace \(5) min", language: .es), "hace 5 min")
        XCTAssertEqual(L("le dio like a tu calificación de \("Latte") en \("Café X")", language: .en), "liked your rating of Latte at Café X")
    }

    func testEveryLanguageHasTranslations() throws {
        // Agregar un idioma = traducir el catálogo + un caso en AppLanguage: cada uno necesita su .lproj.
        for lang in AppLanguage.allCases {
            XCTAssertNotNil(Bundle.main.path(forResource: lang.rawValue, ofType: "lproj"), "Falta \(lang.rawValue).lproj")
            XCTAssertFalse(lang.nativeName.isEmpty)
        }
    }

    func testAcceptLanguageHeader() throws {
        let api = APIClient(baseURL: URL(string: "https://api.example.com")!, token: nil)
        api.languageOverride = .en
        XCTAssertEqual(try api.makeRequest(APIClient.forYouCall(near: nil, cursor: nil)).value(forHTTPHeaderField: "Accept-Language"), "en")
        api.languageOverride = .es
        XCTAssertEqual(try api.makeRequest(APIClient.forYouCall(near: nil, cursor: nil)).value(forHTTPHeaderField: "Accept-Language"), "es")
    }

    // MARK: Push

    func testDeviceRegistrationRequest() throws {
        let device = DeviceRegistration(token: DeviceRegistration.hex(Data([0x0a, 0xff, 0x01])), environment: "sandbox", appVersion: "1.3.0 (10)", locale: "en")
        XCTAssertEqual(device.token, "0aff01")
        let req = try client.makeRequest(APIClient.registerDeviceCall(device))
        XCTAssertEqual(req.httpMethod, "POST")
        XCTAssertEqual(req.url?.path, "/v1/devices")
        XCTAssertEqual(req.value(forHTTPHeaderField: "Authorization"), "Bearer tok")
        XCTAssertEqual(try body(req) as? [String: String], [
            "token": "0aff01", "platform": "ios", "environment": "sandbox", "app_version": "1.3.0 (10)", "locale": "en",
        ])
        let delete = try client.makeRequest(APIClient.unregisterDeviceCall(token: "0aff01"))
        XCTAssertEqual(delete.httpMethod, "DELETE")
        XCTAssertEqual(delete.url?.path, "/v1/devices/0aff01")
    }

    func testDebugBuildsRegisterAsSandbox() {
        // Las pruebas corren en Debug: APNs de desarrollo.
        XCTAssertEqual(DeviceRegistration.currentEnvironment, "sandbox")
        XCTAssertTrue(DeviceRegistration.currentAppVersion.hasPrefix("1.5.1"))
    }

    func testPushTargetFromPayload() {
        // APNs: target al nivel de aps.
        XCTAssertEqual(PushTarget(userInfo: ["aps": ["badge": 2], "kind": "comment", "target": ["type": "checkin", "id": 42, "comment_id": 9]]), .checkin(42, comments: true))
        XCTAssertEqual(PushTarget(userInfo: ["target": ["type": "user", "id": 3, "username": "ana"]]), .user("ana"))
        XCTAssertEqual(PushTarget(userInfo: ["target": ["type": "cafe", "id": "7"]]), .cafe(7))
        // También dentro de `data`.
        XCTAssertEqual(PushTarget(userInfo: ["data": ["target": ["type": "checkin", "id": 5]]]), .checkin(5))
        XCTAssertNil(PushTarget(userInfo: ["target": ["type": "mystery", "id": 1]]))
        XCTAssertNil(PushTarget(userInfo: ["aps": ["alert": "hola"]]))
    }

    // MARK: Feed "Para ti"

    func testForYouCallUsesCursor() throws {
        let first = try client.makeRequest(APIClient.forYouCall(near: (32.53, -117.02), cursor: nil))
        XCTAssertEqual(first.url?.path, "/v1/feed")
        XCTAssertEqual(query(first), ["scope": "for_you", "lat": "32.530000", "lng": "-117.020000"])
        let next = try client.makeRequest(APIClient.forYouCall(near: nil, cursor: "eyJ0IjoxfQ"))
        XCTAssertEqual(query(next), ["scope": "for_you", "cursor": "eyJ0IjoxfQ"])
        // Cursor vacío = primera página.
        XCTAssertEqual(query(try client.makeRequest(APIClient.forYouCall(near: nil, cursor: ""))), ["scope": "for_you"])
    }

    func testDecodesFeedPage() throws {
        let page = try decoder.decode(FeedPage.self, from: Data(#"{"items":[\#(checkinJSON(1, #","feed_id":"c1","feed_reason":"friend","reposted_by":null"#))],"next_cursor":"abc","area_name":"Tijuana"}"#.utf8))
        XCTAssertEqual(page.items.count, 1)
        XCTAssertEqual(page.nextCursor, "abc")
        XCTAssertEqual(page.areaName, "Tijuana")
        XCTAssertNil(page.items[0].repostedBy)
        // Última página: null, vacío o ausente = no hay más.
        XCTAssertNil(try decoder.decode(FeedPage.self, from: Data(#"{"items":[],"next_cursor":null}"#.utf8)).nextCursor)
        XCTAssertNil(try decoder.decode(FeedPage.self, from: Data(#"{"items":[],"next_cursor":""}"#.utf8)).nextCursor)
        XCTAssertNil(try decoder.decode(FeedPage.self, from: Data(#"{"items":[]}"#.utf8)).nextCursor)
    }

    func testProfilePagesWithCursorOrBefore() throws {
        let cursor = try client.makeRequest(APIClient.userCheckinsCall("ana", before: 9, cursor: "x1"))
        XCTAssertEqual(query(cursor), ["cursor": "x1"])
        let before = try client.makeRequest(APIClient.userCheckinsCall("ana", before: 9, cursor: nil))
        XCTAssertEqual(query(before), ["before": "9"])
    }

    // MARK: Comentarios y repost

    func testCommentCalls() throws {
        let list = try client.makeRequest(APIClient.commentsCall(5, before: 30))
        XCTAssertEqual(list.url?.path, "/v1/checkins/5/comments")
        XCTAssertEqual(query(list), ["before": "30"])
        let post = try client.makeRequest(APIClient.addCommentCall(5, body: "  ¡Qué rico!  \n"))
        XCTAssertEqual(post.httpMethod, "POST")
        XCTAssertEqual(try body(post) as? [String: String], ["body": "¡Qué rico!"])
        let long = try body(client.makeRequest(APIClient.addCommentCall(5, body: String(repeating: "a", count: 600))))
        XCTAssertEqual((long["body"] as? String)?.count, 500)
        XCTAssertEqual(try client.makeRequest(APIClient.repostCall(5, true)).httpMethod, "POST")
        XCTAssertEqual(try client.makeRequest(APIClient.repostCall(5, false)).url?.path, "/v1/checkins/5/repost")
        XCTAssertEqual(APIClient.reportCall(.init(kind: .comment, targetId: "7", label: ""), reason: .spam, details: nil).json?["target_type"] as? String, "comment")
    }

    @MainActor
    func testOptimisticRepost() throws {
        let store = SocialStore()
        let c = try decoder.decode(Checkin.self, from: Data(checkinJSON(5, #","reposts_count":2,"reposted":false"#).utf8))
        XCTAssertEqual(store.repost(c), SocialStore.Repost(reposted: false, count: 2))
        XCTAssertEqual(store.repost(c).toggled(), SocialStore.Repost(reposted: true, count: 3))
        store.commentCounts[c.id] = 4
        XCTAssertEqual(store.commentCount(c), 4)
        store.reset()
        XCTAssertEqual(store.commentCount(c), 0)
    }

    // MARK: Avisos nuevos

    func testNewNotificationKinds() throws {
        func note(_ kind: String, _ extra: String = "") throws -> AppNotification {
            let json = """
            {"id":1,"kind":"\(kind)","created_at":"2026-12-04T10:00:00Z","read":false,
             "actor":{"id":3,"username":"ana","display_name":null,"avatar_url":null,"checkins_count":1,"cafes_count":1,"following_count":1,"followers_count":1},
             "subject":{"type":"checkin","id":42,"cafe":{"id":2,"kind":"coffee","name":"Café X","rating_avg":4.5},"drink":"Latte","rating":4.5\(extra)}}
            """
            return try decoder.decode(AppNotification.self, from: Data(json.utf8))
        }
        let comment = try note("comment", #","comment":{"id":9,"body":"Se ve buenísimo, mañana voy a ir sin falta con todos mis amigos del trabajo"}"#)
        XCTAssertTrue(comment.isDisplayable)
        XCTAssertEqual(comment.kind, .comment)
        XCTAssertTrue(comment.message.hasPrefix("comentó tu calificación en Café X: “Se ve buenísimo"))
        XCTAssertTrue(comment.message.hasSuffix("…”"))
        XCTAssertEqual(comment.target, .checkin(42, comments: true, cafe: 2))
        let repost = try note("repost")
        XCTAssertEqual(repost.text, "@ana reposteó tu calificación en Café X")
        XCTAssertEqual(repost.target, .checkin(42, cafe: 2))
        let friend = try note("friend_post")
        XCTAssertEqual(friend.kind, .friendPost)
        XCTAssertEqual(friend.message, "calificó Latte en Café X ★ 4.5")
        // Kinds desconocidos se siguen ignorando.
        XCTAssertFalse(try note("something_new").isDisplayable)
    }
}
