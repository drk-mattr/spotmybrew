import SwiftUI
import XCTest
@testable import SpotMyBrew

/// 1.3.0 (11): la calificación sola (`GET /v1/checkins/:id`) desde push y avisos, y la pantalla previa de push
/// para quien ya tenía sesión.
final class CheckinDetailTests: XCTestCase {
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private let checkinJSON = """
    {"id":42,"rating":4.5,"drink":"Latte","note":null,"photo_url":null,"created_at":"2026-12-01T10:32:00-08:00",
     "user":{"id":1,"username":"ana","display_name":null,"avatar_url":null},
     "cafe":{"id":2,"kind":"coffee","name":"Café La Mesa","rating_avg":4.6},
     "likes_count":3,"comments_count":2,"comments_enabled":true,"reposts_count":1}
    """

    // MARK: Endpoint

    func testCheckinCall() throws {
        let call = APIClient.checkinCall(42)
        XCTAssertEqual(call.method, "GET")
        XCTAssertEqual(call.path, "/v1/checkins/42")
        let request = try APIClient(baseURL: URL(string: "https://api.example.com")!, token: nil).makeRequest(call)
        XCTAssertEqual(request.url?.absoluteString, "https://api.example.com/v1/checkins/42")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"), "Es público: sin sesión no manda token")
    }

    func testCheckinDecodesBareOrWrapped() throws {
        let bare = try decoder.decode(CheckinEnvelope.self, from: Data(checkinJSON.utf8)).checkin
        XCTAssertEqual(bare.id, 42)
        XCTAssertEqual(bare.commentsEnabled, true)
        let wrapped = try decoder.decode(CheckinEnvelope.self, from: Data(#"{"checkin":\#(checkinJSON)}"#.utf8)).checkin
        XCTAssertEqual(wrapped, bare)
    }

    // MARK: 404: ya no existe vs. ruta que todavía no está

    func testNotFoundFromAPIIsGone() {
        let error = APIError.from(status: 404, data: Data(#"{"error":"No encontrado"}"#.utf8))
        XCTAssertEqual(error.message, "No encontrado")
        XCTAssertFalse(error.routeMissing)
        XCTAssertEqual(CheckinDetailView.state(for: .failure(error)), .gone)
    }

    func testRouteNotFoundFallsBack() {
        // Rails sin la ruta (o DO/Cloudflare): HTML, sin `{ error }`.
        let html = APIError.from(status: 404, data: Data("<html><body>Not Found</body></html>".utf8))
        XCTAssertTrue(html.routeMissing)
        XCTAssertEqual(CheckinDetailView.state(for: .failure(html)), .fallback)
        XCTAssertTrue(APIError.from(status: 404, data: Data()).routeMissing)
        XCTAssertFalse(APIError.from(status: 500, data: Data()).routeMissing)
    }

    func testDetailStates() throws {
        let checkin = try decoder.decode(Checkin.self, from: Data(checkinJSON.utf8))
        XCTAssertEqual(CheckinDetailView.state(for: .success(checkin)), .loaded(checkin))
        XCTAssertEqual(CheckinDetailView.state(for: .success(checkin)).checkin, checkin)
        XCTAssertEqual(CheckinDetailView.state(for: .failure(APIError(status: 500, message: "Falló"))), .failed("Falló"))
        if case .failed = CheckinDetailView.state(for: .failure(URLError(.notConnectedToInternet))) {} else { XCTFail("Esperaba error") }
    }

    // MARK: Push y avisos llevan a la calificación

    func testPushTargets() {
        XCTAssertEqual(PushTarget(userInfo: ["kind": "like", "target": ["type": "checkin", "id": 42]]), .checkin(42))
        XCTAssertEqual(PushTarget(userInfo: ["kind": "repost", "target": ["type": "checkin", "id": "42"]]), .checkin(42))
        // comment: con `comment_id` (o kind comment) abre en los comentarios.
        XCTAssertEqual(PushTarget(userInfo: ["kind": "comment", "target": ["type": "checkin", "id": 42]]), .checkin(42, comments: true))
        XCTAssertEqual(PushTarget(userInfo: ["target": ["type": "checkin", "id": 42, "comment_id": "9"]]), .checkin(42, comments: true))
    }

    func testNotificationTargets() throws {
        func note(_ kind: String) throws -> AppNotification {
            let json = """
            {"id":1,"kind":"\(kind)","created_at":"2026-12-04T10:00:00Z","read":false,
             "actor":{"id":3,"username":"ana","display_name":null,"avatar_url":null,"checkins_count":1,"cafes_count":1,"following_count":1,"followers_count":1},
             "subject":{"type":"checkin","id":42,"cafe":{"id":2,"kind":"coffee","name":"Café X","rating_avg":4.5},"drink":"Latte","rating":4.5,"comment":{"id":9,"body":"¡Rico!"}}}
            """
            return try decoder.decode(AppNotification.self, from: Data(json.utf8))
        }
        for kind in ["like", "repost", "friend_post"] {
            XCTAssertEqual(try note(kind).target, .checkin(42, cafe: 2), kind)
        }
        XCTAssertEqual(try note("comment").target, .checkin(42, comments: true, cafe: 2))
    }

    @MainActor
    func testOpenCheckinPushesDetailOnInicio() {
        let app = AppState()
        app.signedIn = true
        app.locked = false
        app.needsUsername = false
        app.tab = .perfil
        app.comments = CommentsTarget(checkinId: 1)
        app.open(.checkin(42, comments: true, cafe: 2))
        XCTAssertEqual(app.tab, .inicio)
        XCTAssertNil(app.comments, "Ya no abre la hoja: abre la pantalla")
        XCTAssertNil(app.pendingTarget)
        XCTAssertEqual(app.inicioPath, NavigationPath([Route.checkin(CheckinLink(id: 42, comments: true, fallbackCafe: 2))]))
    }

    @MainActor
    func testOpenCheckinWaitsForUnlock() {
        let app = AppState()
        app.signedIn = true
        app.locked = true
        app.open(.checkin(7))
        XCTAssertEqual(app.pendingTarget, .checkin(7))
        XCTAssertTrue(app.inicioPath.isEmpty)
    }

    // MARK: Pantalla previa de push para quien ya tenía sesión

    @MainActor
    func testPushPromptInsideOnlyOnce() async {
        let key = "pushPromptShown"
        let before = UserDefaults.standard.object(forKey: key)
        defer { UserDefaults.standard.set(before, forKey: key) }
        UserDefaults.standard.set(true, forKey: key)
        let offered = await PushManager.shared.offerPromptInside()
        XCTAssertFalse(offered, "Ya se mostró una vez: no se repite")
    }

    @MainActor
    func testPushPromptNeverWhileLocked() async {
        let app = AppState()
        app.signedIn = true
        app.locked = true
        await app.offerPushInside()
        XCTAssertFalse(app.pushPrompt, "Nunca en el candado ni en el login")
        app.signedIn = false
        app.locked = false
        await app.offerPushInside()
        XCTAssertFalse(app.pushPrompt)
    }
}
