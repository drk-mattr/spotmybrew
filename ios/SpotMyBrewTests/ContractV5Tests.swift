import UIKit
import XCTest
@testable import SpotMyBrew

/// Contrato v5: foto de perfil, admin y reclamar lugar.
final class ContractV5Tests: XCTestCase {
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try decoder.decode(T.self, from: Data(json.utf8))
    }

    private func body(_ call: APIClient.Call) throws -> [String: Any] {
        let data = try XCTUnwrap(try client.makeRequest(call).httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private let userJSON = #"{"id":2,"username":"ana","display_name":"Ana","avatar_url":"https://cdn.example.com/a.jpg","checkins_count":3,"cafes_count":2,"following_count":1,"followers_count":4}"#

    private let checkinJSON = """
    {"id":7,"rating":4.5,"drink":"Latte","note":null,"photo_url":null,"created_at":"2026-01-01T00:00:00Z",
     "user":{"id":2,"username":"ana","display_name":null,"avatar_url":null},
     "cafe":{"id":3,"kind":"coffee","name":"Tostador Norte","rating_avg":4.6}}
    """

    // MARK: Me

    func testMeDecodesAdminAndAvatar() throws {
        let me = try decode(Me.self, #"{"id":1,"email":"a@b.c","username":"rafa","display_name":null,"needs_username":false,"following_count":2,"admin":true,"avatar_url":"https://cdn.example.com/me.jpg"}"#)
        XCTAssertEqual(me.admin, true)
        XCTAssertEqual(me.avatarUrl?.absoluteString, "https://cdn.example.com/me.jpg")
    }

    func testOldMeHasNoAdmin() throws {
        let me = try decode(Me.self, #"{"id":1,"email":"a@b.c","username":"rafa","display_name":null,"needs_username":false,"following_count":2}"#)
        XCTAssertNil(me.admin)
        XCTAssertNil(me.avatarUrl)
    }

    @MainActor
    func testApplyMeSetsAdmin() throws {
        let app = AppState()
        app.apply(try decode(Me.self, #"{"id":1,"email":"a@b.c","username":"rafa","display_name":null,"needs_username":false,"following_count":2,"admin":true}"#))
        XCTAssertTrue(app.isAdmin)
        app.apply(try decode(Me.self, #"{"id":1,"email":"a@b.c","username":"rafa","display_name":null,"needs_username":false,"following_count":2}"#))
        XCTAssertFalse(app.isAdmin)
    }

    // MARK: Foto de perfil

    func testAvatarRequests() throws {
        let set = try client.makeRequest(APIClient.avatarCall("signed-1"))
        XCTAssertEqual(set.httpMethod, "PATCH")
        XCTAssertEqual(set.url?.path, "/v1/me")
        XCTAssertEqual(try body(APIClient.avatarCall("signed-1"))["avatar"] as? String, "signed-1")

        let removed = try body(APIClient.avatarCall(nil))
        XCTAssertTrue(removed["avatar"] is NSNull, "Quitar la foto manda avatar: null")
    }

    func testSquareCrop() {
        XCTAssertEqual(PhotoPrep.squareCrop(for: CGSize(width: 4000, height: 3000)), CGRect(x: 500, y: 0, width: 3000, height: 3000))
        XCTAssertEqual(PhotoPrep.squareCrop(for: CGSize(width: 1080, height: 1920)), CGRect(x: 0, y: 420, width: 1080, height: 1080))
        XCTAssertEqual(PhotoPrep.squareCrop(for: CGSize(width: 500, height: 500)), CGRect(x: 0, y: 0, width: 500, height: 500))
    }

    func testAvatarJpegIsSquareAndCapped() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let wide = UIGraphicsImageRenderer(size: CGSize(width: 1600, height: 1000), format: format).image { ctx in
            UIColor.orange.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 1600, height: 1000))
        }
        let data = try XCTUnwrap(PhotoPrep.avatarJpeg(from: wide))
        let out = try XCTUnwrap(UIImage(data: data))
        XCTAssertEqual(out.size.width * out.scale, PhotoPrep.avatarSide)
        XCTAssertEqual(out.size.height * out.scale, PhotoPrep.avatarSide)

        let small = UIGraphicsImageRenderer(size: CGSize(width: 300, height: 400), format: format).image { _ in }
        let smallOut = try XCTUnwrap(UIImage(data: try XCTUnwrap(PhotoPrep.avatarJpeg(from: small))))
        XCTAssertEqual(smallOut.size.width * smallOut.scale, 300, "No agranda fotos chicas")
        XCTAssertEqual(smallOut.size.height * smallOut.scale, 300)
    }

    // MARK: Lugar

    private let baseCafe = #""id":3,"kind":"coffee","place_id":null,"name":"Tostador Norte","address":"Calle 1","lat":32.5,"lng":-117.0,"rating_avg":4.6,"checkins_count":10,"distance_m":null,"rank":null,"photo_url":null"#

    func testCafeDecodesOwnerFields() throws {
        let cafe = try decode(Cafe.self, """
        {\(baseCafe),"description":"Tostamos en casa","website":"tostador.mx","instagram":"@tostador","phone":"664 123 4567",
         "claimed":true,"owner":\(userJSON),"my_claim":"pending","can_edit":true}
        """)
        XCTAssertEqual(cafe.description, "Tostamos en casa")
        XCTAssertEqual(cafe.website, "tostador.mx")
        XCTAssertEqual(cafe.instagram, "@tostador")
        XCTAssertEqual(cafe.phone, "664 123 4567")
        XCTAssertEqual(cafe.claimed, true)
        XCTAssertEqual(cafe.owner?.username, "ana")
        XCTAssertEqual(cafe.myClaim, "pending")
        XCTAssertEqual(cafe.canEdit, true)
    }

    func testOldCafeStillDecodes() throws {
        let cafe = try decode(Cafe.self, "{\(baseCafe)}")
        XCTAssertNil(cafe.claimed)
        XCTAssertNil(cafe.owner)
        XCTAssertNil(cafe.canEdit)
        XCTAssertNil(cafe.description)
        let unowned = try decode(Cafe.self, #"{\#(baseCafe),"claimed":false,"owner":null,"my_claim":null,"can_edit":false}"#)
        XCTAssertEqual(unowned.claimed, false)
        XCTAssertNil(unowned.owner)
    }

    func testClaimRequest() throws {
        var form = ClaimForm()
        XCTAssertTrue(form.isValid, "Teléfono y mensaje son opcionales")
        XCTAssertNil(form.json["contact_phone"])
        XCTAssertEqual(form.json["role"] as? String, "dueño")
        form.phone = "123"
        XCTAssertFalse(form.isValid, "Un teléfono muy corto no se manda")
        form.role = .manager
        form.phone = "  664 123 4567 "
        form.message = "  "
        XCTAssertTrue(form.isValid)
        let req = try client.makeRequest(APIClient.claimCall(cafe: 3, form))
        XCTAssertEqual(req.httpMethod, "POST")
        XCTAssertEqual(req.url?.path, "/v1/cafes/3/claim")
        let json = try body(APIClient.claimCall(cafe: 3, form))
        XCTAssertEqual(json["role"] as? String, "gerente")
        XCTAssertEqual(json["contact_phone"] as? String, "664 123 4567")
        XCTAssertNil(json["message"], "Mensaje vacío no se manda")

        form.message = String(repeating: "a", count: 600)
        XCTAssertEqual((try body(APIClient.claimCall(cafe: 3, form))["message"] as? String)?.count, 500)
        XCTAssertEqual(ClaimRole.allCases.map(\.rawValue), ["dueño", "gerente", "empleado"])
        XCTAssertEqual(ClaimRole.title("gerente"), "Gerente")
        XCTAssertEqual(ClaimRole.title("socio"), "Socio")
    }

    func testUpdateCafeRequests() throws {
        var edit = CafeEdit()
        edit.name = " Tostador Norte "
        edit.address = ""
        edit.description = String(repeating: "x", count: 400)
        edit.instagram = "@tostador"
        edit.kind = .beer
        let owner = try body(APIClient.updateCafeCall(3, edit))
        XCTAssertEqual(try client.makeRequest(APIClient.updateCafeCall(3, edit)).httpMethod, "PATCH")
        XCTAssertEqual(try client.makeRequest(APIClient.updateCafeCall(3, edit)).url?.path, "/v1/cafes/3")
        XCTAssertEqual(owner["name"] as? String, "Tostador Norte")
        XCTAssertTrue(owner["address"] is NSNull)
        XCTAssertEqual((owner["description"] as? String)?.count, 300)
        XCTAssertEqual(owner["instagram"] as? String, "tostador")
        XCTAssertTrue(owner["website"] is NSNull)
        XCTAssertNil(owner["kind"])

        let admin = try body(APIClient.adminUpdateCafeCall(3, edit))
        XCTAssertEqual(try client.makeRequest(APIClient.adminUpdateCafeCall(3, edit)).url?.path, "/v1/admin/cafes/3")
        XCTAssertEqual(admin["kind"] as? String, "beer")
        XCTAssertNil(admin["description"])
    }

    func testPlaceLinks() {
        XCTAssertEqual(PlaceLinks.website("tostador.mx")?.absoluteString, "https://tostador.mx")
        XCTAssertEqual(PlaceLinks.website("http://a.com/x")?.absoluteString, "http://a.com/x")
        XCTAssertNil(PlaceLinks.website("no es web"))
        XCTAssertEqual(PlaceLinks.websiteLabel("https://www.tostador.mx/"), "tostador.mx")
        XCTAssertEqual(PlaceLinks.instagramHandle("@tostador"), "tostador")
        XCTAssertEqual(PlaceLinks.instagramHandle("https://www.instagram.com/tostador/?hl=es"), "tostador")
        XCTAssertNil(PlaceLinks.instagramHandle(" @ "))
        XCTAssertEqual(PlaceLinks.phone("+52 (664) 123-4567")?.absoluteString, "tel:+526641234567")
        XCTAssertNil(PlaceLinks.phone("123"))
    }

    // MARK: Avisos

    private func notification(_ subject: String, kind: String = "claim") throws -> AppNotification {
        try decode(AppNotification.self, #"{"id":1,"kind":"\#(kind)","created_at":"2026-01-01T00:00:00Z","read":false,"actor":null,"subject":\#(subject)}"#)
    }

    func testClaimNotifications() throws {
        let ok = try notification(#"{"type":"cafe","id":3,"name":"Tostador Norte","kind":"coffee","status":"approved"}"#)
        XCTAssertEqual(ok.kind, .claim)
        XCTAssertTrue(ok.isDisplayable, "El de reclamo no necesita actor")
        XCTAssertEqual(ok.text, "Ya eres dueño de Tostador Norte en SpotMyBrew")
        XCTAssertEqual(ok.subject?.placeKind, .coffee)

        let no = try notification(#"{"type":"cafe","id":3,"name":"Tostador Norte","kind":"coffee","status":"rejected"}"#)
        XCTAssertEqual(no.message, "No pudimos confirmar que Tostador Norte es tuyo")

        XCTAssertFalse(try notification(#"{"type":"cafe","id":3,"name":"X","status":"pending"}"#).isDisplayable)
        XCTAssertFalse(try notification("null").isDisplayable)
        XCTAssertFalse(try notification(#"{"type":"cafe","id":3}"#, kind: "owner_reply").isDisplayable, "Kinds desconocidos se ignoran")
    }

    // MARK: Admin

    func testAdminSummary() throws {
        let s = try decode(AdminSummary.self, #"{"open_reports":3,"pending_claims":2,"users":10,"cafes":5,"checkins":40,"checkins_today":4}"#)
        XCTAssertEqual(s, { var x = AdminSummary(); x.openReports = 3; x.pendingClaims = 2; x.users = 10; x.cafes = 5; x.checkins = 40; x.checkinsToday = 4; return x }())
        XCTAssertEqual(try decode(AdminSummary.self, #"{"users":7}"#).users, 7)
    }

    func testAdminReportTargets() throws {
        let page = try decode(AdminPage<AdminReport>.self, """
        {"items":[
          {"id":3,"reason":"ofensivo","details":"Insultos","created_at":"2026-01-01T00:00:00.123Z","reviewed_at":null,
           "reporter":\(userJSON),"reports_count":2,"target_type":"checkin","target":\(checkinJSON)},
          {"id":2,"reason":"spam","details":null,"created_at":"2026-01-01T00:00:00Z","reviewed_at":"2026-01-02T00:00:00Z",
           "reporter":null,"reports_count":1,"target_type":"user","target":\(userJSON.dropLast()),"email":"ana@x.com","banned_at":null}},
          {"id":1,"reason":"nuevo","details":null,"created_at":"2026-01-01T00:00:00Z","reviewed_at":null,
           "reporter":null,"reports_count":1,"target_type":"checkin","target":null}
        ],"next_before":1}
        """)
        XCTAssertEqual(page.items.count, 3)
        XCTAssertEqual(page.nextBefore, 1)

        let first = page.items[0]
        guard case .checkin(let c) = first.target else { return XCTFail("Esperaba check-in") }
        XCTAssertEqual(c.id, 7)
        XCTAssertEqual(first.reportsCount, 2)
        XCTAssertEqual(first.reasonTitle, "Ofensivo")
        XCTAssertFalse(first.isReviewed)
        XCTAssertNotNil(first.created, "Fechas con milisegundos")
        XCTAssertEqual(first.reporter?.username, "ana")

        guard case .user(let u) = page.items[1].target else { return XCTFail("Esperaba usuario") }
        XCTAssertEqual(u.email, "ana@x.com")
        XCTAssertFalse(u.isBanned)
        XCTAssertTrue(page.items[1].isReviewed)

        XCTAssertNil(page.items[2].target, "Contenido que ya no existe")
        XCTAssertEqual(page.items[2].reasonTitle, "Nuevo")
    }

    func testAdminUsers() throws {
        let page = try decode(AdminPage<AdminUser>.self, """
        {"items":[{"id":2,"username":"ana","display_name":"Ana","avatar_url":null,"checkins_count":3,"cafes_count":2,"following_count":1,"followers_count":4,
          "email":"ana@x.com","admin":false,"banned_at":"2026-01-01T00:00:00Z","created_at":"2025-12-01T00:00:00Z"},
          {"id":1,"username":"rafa","email":"r@x.com","admin":true,"banned_at":null}],"next_before":null}
        """)
        XCTAssertTrue(page.items[0].isBanned)
        XCTAssertFalse(page.items[0].isAdmin)
        XCTAssertTrue(page.items[1].isAdmin)
        XCTAssertNil(page.nextBefore)
    }

    func testClaimDecoding() throws {
        let claim = try decode(Claim.self, """
        {"id":4,"status":"rejected","role":"dueño","contact_phone":"664","message":"Es mío","created_at":"2026-01-01T00:00:00Z",
         "reviewed_at":"2026-01-02T00:00:00Z","reject_reason":"No contestaron",
         "cafe":{"id":3,"name":"Tostador Norte","kind":"coffee","address":"Calle 1","city_name":"Tijuana"},
         "user":{"id":2,"username":"ana","email":"ana@x.com"}}
        """)
        XCTAssertEqual(claim.claimStatus, .rejected)
        XCTAssertEqual(claim.cafe.placeKind, .coffee)
        XCTAssertEqual(claim.user?.email, "ana@x.com")
        XCTAssertEqual(claim.rejectReason, "No contestaron")
        XCTAssertNotNil(claim.created)

        // Del lado del usuario el API no manda `user`.
        let mine = try decode(Claim.self, #"{"id":5,"status":"pending","cafe":{"id":3,"name":"Tostador Norte"}}"#)
        XCTAssertNil(mine.user)
        XCTAssertEqual(mine.claimStatus, .pending)
    }

    func testAdminRequests() throws {
        let reports = try client.makeRequest(APIClient.adminReportsCall(reviewed: true, before: 30))
        XCTAssertEqual(reports.url?.path, "/v1/admin/reports")
        let items = URLComponents(url: try XCTUnwrap(reports.url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(Set(items), [URLQueryItem(name: "status", value: "reviewed"), URLQueryItem(name: "before", value: "30")])

        let review = try client.makeRequest(APIClient.reviewReportCall(9, .remove))
        XCTAssertEqual(review.httpMethod, "POST")
        XCTAssertEqual(review.url?.path, "/v1/admin/reports/9/review")
        XCTAssertEqual(try body(APIClient.reviewReportCall(9, .ban))["action"] as? String, "ban")
        XCTAssertEqual(try body(APIClient.reviewReportCall(9, .dismiss))["action"] as? String, "dismiss")

        let ban = try client.makeRequest(APIClient.banCall("ana", true))
        XCTAssertEqual(ban.httpMethod, "POST")
        XCTAssertEqual(ban.url?.path, "/v1/admin/users/ana/ban")
        XCTAssertEqual(try client.makeRequest(APIClient.banCall("ana", false)).httpMethod, "DELETE")

        let users = try client.makeRequest(APIClient.adminUsersCall(q: "  ", before: nil))
        XCTAssertNil(users.url?.query, "Búsqueda vacía sin q")
        XCTAssertEqual(try client.makeRequest(APIClient.adminUsersCall(q: "ana", before: nil)).url?.query, "q=ana")

        let approve = try client.makeRequest(APIClient.reviewClaimCall(4, approve: true, reason: "x"))
        XCTAssertEqual(approve.url?.path, "/v1/admin/claims/4/approve")
        XCTAssertNil(approve.httpBody)
        XCTAssertEqual(try client.makeRequest(APIClient.reviewClaimCall(4, approve: false, reason: nil)).url?.path, "/v1/admin/claims/4/reject")
        XCTAssertEqual(try body(APIClient.reviewClaimCall(4, approve: false, reason: " Falso ")) ["reason"] as? String, "Falso")
        XCTAssertNil(try body(APIClient.reviewClaimCall(4, approve: false, reason: "")) ["reason"])
    }

    func testCheckinByOwner() throws {
        let owner = try decode(Checkin.self, String(checkinJSON.dropLast()) + #","by_owner":true}"#)
        XCTAssertEqual(owner.byOwner, true)
        XCTAssertNil(try decode(Checkin.self, checkinJSON).byOwner, "Respuestas viejas sin by_owner")
    }

    func testOwnerEditLimits() throws {
        var edit = CafeEdit()
        edit.name = "X Lugar"
        edit.website = String(repeating: "w", count: 250)
        edit.instagram = "@" + String(repeating: "i", count: 80)
        edit.phone = String(repeating: "5", count: 40)
        let json = try body(APIClient.updateCafeCall(1, edit))
        XCTAssertEqual((json["website"] as? String)?.count, 200)
        XCTAssertEqual((json["instagram"] as? String)?.count, 60)
        XCTAssertEqual((json["phone"] as? String)?.count, 30)
    }

    func testLenientDate() {
        XCTAssertNotNil(LenientDate.parse("2026-01-01T00:00:00Z"))
        XCTAssertNotNil(LenientDate.parse("2026-01-01T00:00:00.123Z"))
        XCTAssertNil(LenientDate.parse(""))
        XCTAssertNil(LenientDate.parse("ayer"))
    }
}
