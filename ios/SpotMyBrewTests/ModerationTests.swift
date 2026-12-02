import XCTest
@testable import SpotMyBrew

final class ModerationTests: XCTestCase {
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    private let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")

    private func user(_ extra: String) throws -> User {
        let json = """
        {"id":2,"username":"ana","display_name":"Ana","avatar_url":null,"checkins_count":3,"cafes_count":2,
         "following_count":1,"followers_count":4\(extra)}
        """
        return try decoder.decode(User.self, from: Data(json.utf8))
    }

    private func body(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    // MARK: blocked

    func testDecodesBlocked() throws {
        let blocked = try user(#","following":false,"blocked":true"#)
        XCTAssertEqual(blocked.blocked, true)
        XCTAssertEqual(blocked.following, false)
        XCTAssertEqual(try user(#","following":true,"blocked":false"#).blocked, false)
    }

    func testBlockedIsOptional() throws {
        // Sin sesión o en tu propio perfil el API no lo manda.
        XCTAssertNil(try user("").blocked)
        XCTAssertNil(try user(#","following":null,"blocked":null"#).blocked)
    }

    // MARK: Eliminar cuenta

    func testDeleteAccountRequest() throws {
        let req = try client.makeRequest(APIClient.deleteAccountCall())
        XCTAssertEqual(req.httpMethod, "DELETE")
        XCTAssertEqual(req.url?.absoluteString, "https://api.example.com/v1/me")
        XCTAssertEqual(req.value(forHTTPHeaderField: "Authorization"), "Bearer tok")
        XCTAssertEqual(req.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try body(req)["confirm"] as? String, "ELIMINAR")
        XCTAssertEqual(DeleteAccountCopy.confirmWord, "ELIMINAR")
    }

    // MARK: Reportar

    func testReportCheckinRequest() throws {
        let req = try client.makeRequest(APIClient.reportCall(ReportTarget(kind: .checkin, targetId: "42", label: ""), reason: .ofensivo, details: "  Insultos en la nota \n"))
        XCTAssertEqual(req.httpMethod, "POST")
        XCTAssertEqual(req.url?.path, "/v1/reports")
        let json = try body(req)
        XCTAssertEqual(json["target_type"] as? String, "checkin")
        XCTAssertEqual(json["target_id"] as? String, "42")
        XCTAssertEqual(json["reason"] as? String, "ofensivo")
        XCTAssertEqual(json["details"] as? String, "Insultos en la nota")
    }

    func testReportUserOmitsBlankDetailsAndClipsLongOnes() throws {
        let blank = try body(client.makeRequest(APIClient.reportCall(.user("ana"), reason: .spam, details: "   ")))
        XCTAssertEqual(blank["target_type"] as? String, "user")
        XCTAssertEqual(blank["target_id"] as? String, "ana")
        XCTAssertNil(blank["details"])

        let long = try body(client.makeRequest(APIClient.reportCall(.user("ana"), reason: .otro, details: String(repeating: "a", count: 600))))
        XCTAssertEqual((long["details"] as? String)?.count, 500)
    }

    func testReportReasonsMatchAPI() {
        XCTAssertEqual(ReportReason.allCases.map(\.rawValue), ["spam", "ofensivo", "inapropiado", "otro"])
        XCTAssertEqual(ReportReason.allCases.map(\.title), ["Spam", "Ofensivo", "Inapropiado", "Otro"])
    }

    func testReportTargets() throws {
        let json = """
        {"id":7,"rating":4.5,"drink":"Latte","note":null,"photo_url":null,"created_at":"2026-01-01T00:00:00Z",
         "user":{"id":2,"username":"ana","display_name":null,"avatar_url":null},
         "cafe":{"id":3,"kind":"coffee","name":"Tostador Norte","rating_avg":4.6}}
        """
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .iso8601
        let checkin = try d.decode(Checkin.self, from: Data(json.utf8))
        let target = ReportTarget.checkin(checkin)
        XCTAssertEqual(target.kind, .checkin)
        XCTAssertEqual(target.targetId, "7")
        XCTAssertEqual(target.label, "el check-in de @ana")
        XCTAssertNotEqual(target.id, ReportTarget.user("7").id)
    }

    // MARK: Bloquear

    func testBlockRequests() throws {
        let on = try client.makeRequest(APIClient.blockCall("ana", true))
        XCTAssertEqual(on.httpMethod, "POST")
        XCTAssertEqual(on.url?.path, "/v1/users/ana/block")
        XCTAssertNil(on.httpBody)

        let off = try client.makeRequest(APIClient.blockCall("ana", false))
        XCTAssertEqual(off.httpMethod, "DELETE")
        XCTAssertEqual(off.url?.path, "/v1/users/ana/block")
    }

    func testNoAuthHeaderWithoutSession() throws {
        let anon = APIClient(baseURL: URL(string: "https://api.example.com")!, token: nil)
        XCTAssertNil(try anon.makeRequest(APIClient.blockCall("ana", true)).value(forHTTPHeaderField: "Authorization"))
    }
}
