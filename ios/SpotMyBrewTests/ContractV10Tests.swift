import XCTest
@testable import SpotMyBrew

/// Contrato v10: cuenta privada, solicitudes, bloqueados, chat "Post no disponible" y volver arriba.
final class ContractV10Tests: XCTestCase {
    private let decoder = APIDate.decoder()
    private let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")

    private func user(_ extra: String = "") throws -> User {
        try decoder.decode(User.self, from: Data(#"{"id":7,"username":"sofi","display_name":"Sofía","avatar_url":null,"checkins_count":3,"cafes_count":2,"following_count":4,"followers_count":9\#(extra)}"#.utf8))
    }

    // MARK: Decodificar

    func testUserDecodesPrivateFollowStatusAndLocked() throws {
        let u = try user(#","following":false,"private":true,"follow_status":"requested","locked":true"#)
        XCTAssertTrue(u.isPrivate)
        XCTAssertTrue(u.isLocked)
        XCTAssertEqual(u.resolvedFollowStatus, .requested)
    }

    func testOldUserJSONIsPublicAndUsesFollowing() throws {
        let old = try user(#","following":true"#)
        XCTAssertFalse(old.isPrivate)
        XCTAssertFalse(old.isLocked)
        XCTAssertEqual(old.resolvedFollowStatus, .following)
        XCTAssertEqual(try user().resolvedFollowStatus, .none)
        // Un estado que no conocemos cae a `following`.
        XCTAssertEqual(try user(#","following":false,"follow_status":"weird""#).resolvedFollowStatus, .none)
    }

    func testMeDecodesPrivateAndPendingRequests() throws {
        let me = try decoder.decode(Me.self, from: Data(#"{"id":1,"email":"a@b.c","username":"rafa","display_name":null,"needs_username":false,"following_count":2,"private":true,"pending_follow_requests":3}"#.utf8))
        XCTAssertEqual(me.private, true)
        XCTAssertEqual(me.pendingFollowRequests, 3)
        let old = try decoder.decode(Me.self, from: Data(#"{"id":1,"email":"a@b.c","username":"rafa","display_name":null,"needs_username":false,"following_count":2}"#.utf8))
        XCTAssertNil(old.private)
        XCTAssertNil(old.pendingFollowRequests)
    }

    func testFollowResultStatus() throws {
        let requested = try decoder.decode(FollowResult.self, from: Data(#"{"id":7,"username":"sofi","following":false,"follow_status":"requested","status":"requested"}"#.utf8))
        XCTAssertEqual(requested.resolved(requested: true), .requested)
        let none = try decoder.decode(FollowResult.self, from: Data(#"{"id":7,"following":false,"status":"none"}"#.utf8))
        XCTAssertEqual(none.resolved(requested: false), .none)
        // API viejo: solo `following`.
        let old = try decoder.decode(FollowResult.self, from: Data(#"{"id":7,"following":true}"#.utf8))
        XCTAssertEqual(old.resolved(requested: true), .following)
    }

    func testFollowRequestsAndBlocksPages() throws {
        let u = #"{"id":9,"username":"misa","display_name":null,"avatar_url":null,"checkins_count":1,"cafes_count":1,"following_count":1,"followers_count":1,"private":false,"follow_status":"none"}"#
        let requests = try decoder.decode(Page<FollowRequest>.self, from: Data(#"{"items":[{"id":12,"user":\#(u),"created_at":"2026-12-07T20:00:00Z"}],"next_before":11}"#.utf8))
        XCTAssertEqual(requests.items.first?.id, 12)
        XCTAssertEqual(requests.items.first?.user.username, "misa")
        XCTAssertEqual(requests.nextBefore, 11)
        let blocks = try decoder.decode(Page<BlockedAccount>.self, from: Data(#"{"items":[{"user":\#(u),"blocked_at":"2026-12-07T20:00:00Z"}],"next_before":null}"#.utf8))
        XCTAssertEqual(blocks.items.first?.id, 9)
        XCTAssertNotNil(blocks.items.first?.blockedAt)
        XCTAssertNil(blocks.nextBefore)
    }

    func testPrivateAccountError() {
        let e = APIError.from(status: 403, data: Data(#"{"error":"Esta cuenta es privada","code":"private_account"}"#.utf8))
        XCTAssertTrue(e.isPrivateAccount)
        XCTAssertEqual(e.message, "Esta cuenta es privada")
        XCTAssertFalse(APIError.from(status: 403, data: Data(#"{"error":"No"}"#.utf8)).isPrivateAccount)
        XCTAssertFalse(APIError.from(status: 404, data: Data(#"{"error":"x","code":"private_account"}"#.utf8)).isPrivateAccount)
    }

    func testFollowRequestNotifications() throws {
        let page = try decoder.decode(NotificationsPage.self, from: Data(#"""
        {"items":[
          {"id":1,"kind":"follow_request","created_at":"2026-12-07T20:00:00Z","read":false,"actor":{"id":9,"username":"misa","display_name":null,"avatar_url":null,"checkins_count":0,"cafes_count":0,"following_count":0,"followers_count":0},"subject":null,"follow_request_id":12},
          {"id":2,"kind":"follow_request","created_at":"2026-12-07T20:00:00Z","read":true,"actor":{"id":9,"username":"misa","display_name":null,"avatar_url":null,"checkins_count":0,"cafes_count":0,"following_count":0,"followers_count":0},"subject":null,"follow_request_id":null},
          {"id":3,"kind":"follow_accepted","created_at":"2026-12-07T20:00:00Z","read":false,"actor":{"id":8,"username":"luis","display_name":null,"avatar_url":null,"checkins_count":0,"cafes_count":0,"following_count":0,"followers_count":0},"subject":null}
        ],"next_before":null,"unread_count":2}
        """#.utf8))
        let shown = page.items.filter(\.isDisplayable)
        XCTAssertEqual(shown.count, 3)
        XCTAssertEqual(shown[0].kind, .followRequest)
        XCTAssertEqual(shown[0].followRequestId, 12)
        XCTAssertFalse(shown[0].followRequestResolved)
        XCTAssertTrue(shown[1].followRequestResolved)
        XCTAssertEqual(shown[0].text, "@misa quiere seguirte")
        XCTAssertEqual(shown[2].text, "@luis aceptó tu solicitud")
        XCTAssertEqual(shown[2].target, .user("luis"))
    }

    func testChatCheckinUnavailable() throws {
        let m = try decoder.decode(ChatMessage.self, from: Data(#"{"id":31,"conversation_id":3,"kind":"checkin","body":null,"checkin":null,"checkin_unavailable":true,"created_at":"2026-12-07T20:00:00Z","deleted":false}"#.utf8))
        XCTAssertTrue(m.checkinUnavailable)
        XCTAssertNil(m.checkin)
        let old = try decoder.decode(ChatMessage.self, from: Data(#"{"id":32,"conversation_id":3,"kind":"text","body":"hola","created_at":"2026-12-07T20:00:00Z"}"#.utf8))
        XCTAssertFalse(old.checkinUnavailable)
    }

    func testPushSettingFollowRequest() throws {
        let prefs = try decoder.decode(PushPrefs.self, from: Data(#"{"follow":true,"follow_request":false}"#.utf8))
        XCTAssertFalse(prefs.followRequest)
        XCTAssertTrue(try decoder.decode(PushPrefs.self, from: Data("{}".utf8)).followRequest)
        XCTAssertTrue(PushPrefs.Kind.allCases.contains(.followRequest))
        let call = APIClient.settingsCall(.push(.followRequest, false))
        XCTAssertEqual(call.json?["push"] as? [String: Bool], ["follow_request": false])
    }

    func testPushRoutesFollowRequestToRequests() {
        let request = PushTarget(userInfo: ["kind": "follow_request", "target": ["type": "user", "id": 9, "username": "misa"]])
        XCTAssertEqual(request, .followRequests)
        let accepted = PushTarget(userInfo: ["kind": "follow_accepted", "target": ["type": "user", "id": 8, "username": "luis"]])
        XCTAssertEqual(accepted, .user("luis"))
    }

    // MARK: Llamadas

    func testCalls() throws {
        let priv = try client.makeRequest(APIClient.privateCall(true))
        XCTAssertEqual(priv.httpMethod, "PATCH")
        XCTAssertEqual(priv.url?.path, "/v1/me")
        XCTAssertEqual(try JSONSerialization.jsonObject(with: priv.httpBody!) as? [String: Bool], ["private": true])

        XCTAssertEqual(try client.makeRequest(APIClient.followRequestsCall(before: 11)).url?.absoluteString,
                       "https://api.example.com/v1/me/follow_requests?before=11")
        let approve = try client.makeRequest(APIClient.answerFollowRequestCall(12, approve: true))
        XCTAssertEqual(approve.httpMethod, "POST")
        XCTAssertEqual(approve.url?.path, "/v1/me/follow_requests/12/approve")
        XCTAssertEqual(try client.makeRequest(APIClient.answerFollowRequestCall(12, approve: false)).url?.path, "/v1/me/follow_requests/12/decline")
        XCTAssertEqual(try client.makeRequest(APIClient.blocksCall(before: nil)).url?.absoluteString, "https://api.example.com/v1/me/blocks")
        XCTAssertEqual(try client.makeRequest(APIClient.followCall("sofi", false)).httpMethod, "DELETE")
    }

    // MARK: Estado de seguir

    @MainActor
    func testFollowStatusOverrides() throws {
        let store = SocialStore()
        let sofi = try user(#","following":false,"private":true,"follow_status":"none""#)
        XCTAssertEqual(store.status(sofi), .none)
        store.set("sofi", .requested)
        XCTAssertEqual(store.status(sofi), .requested)
        XCTAssertFalse(store.isFollowing(sofi))
        store.set("sofi", .following)
        XCTAssertTrue(store.isFollowing(sofi))
        store.set("sofi", .none)
        XCTAssertEqual(store.status(sofi), .none)
        // Lo que dice la lista se respeta mientras no cambie aquí.
        let requested = try user(#","following":false,"private":true,"follow_status":"requested""#)
        XCTAssertEqual(SocialStore().status(requested), .requested)
        store.reset()
        XCTAssertEqual(store.status(requested), .requested)
    }

    func testFollowButtonStates() {
        XCTAssertEqual(FollowButtonState(status: .none, followBack: false).title, "Seguir")
        XCTAssertEqual(FollowButtonState(status: .none, followBack: true).title, "Seguir también")
        XCTAssertEqual(FollowButtonState(status: .requested, followBack: true).title, "Solicitado")
        XCTAssertEqual(FollowButtonState(status: .following, followBack: false).title, "Siguiendo")
        XCTAssertTrue(FollowButtonState(status: .none, followBack: false).filled)
        XCTAssertFalse(FollowButtonState(status: .requested, followBack: false).filled)
    }

    func testCopy() {
        XCTAssertEqual(PrivacyCopy.approveAll(3), "Se aprobarán 3 solicitudes pendientes.")
        XCTAssertEqual(PrivacyCopy.approveAll(1), "Se aprobará 1 solicitud pendiente.")
        XCTAssertEqual(PrivacyCopy.blockMessage("@ana"), "@ana no podrá ver tu perfil ni escribirte. No le avisamos.")
        XCTAssertEqual(PrivacyCopy.requestsEntry(2), "Solicitudes (2)")
        XCTAssertEqual(L("Esta cuenta es privada", language: .en), "This account is private")
        XCTAssertEqual(L("Solicitado", language: .en), "Requested")
    }

    // MARK: Volver arriba

    func testTabReselectAction() {
        XCTAssertEqual(TabReselect.action(pathCount: 0), .scrollToTop)
        XCTAssertEqual(TabReselect.action(pathCount: 1), .popToRoot)
        XCTAssertEqual(TabReselect.action(pathCount: 3), .popToRoot)
    }

    @MainActor
    func testReselectingActiveTabPopsThenScrolls() {
        let app = AppState()
        app.tab = .inicio
        app.inicioPath.append(Route.notifications)
        app.select(.inicio)
        XCTAssertTrue(app.inicioPath.isEmpty)
        XCTAssertEqual(app.scrollTop[.inicio] ?? 0, 0)
        app.select(.inicio)
        XCTAssertEqual(app.scrollTop[.inicio], 1)
        // Cambiar de pestaña no sube nada.
        app.select(.perfil)
        XCTAssertEqual(app.scrollTop[.perfil] ?? 0, 0)
        app.select(.perfil)
        XCTAssertEqual(app.scrollTop[.perfil], 1)
        XCTAssertEqual(app.tab, .perfil)
    }
}
