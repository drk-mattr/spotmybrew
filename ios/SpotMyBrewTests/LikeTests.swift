import XCTest
@testable import SpotMyBrew

final class LikeTests: XCTestCase {
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private func checkin(_ extra: String) throws -> Checkin {
        let json = """
        {"id":5,"rating":4.5,"drink":"Latte","drink_id":null,"note":null,"photo_url":null,"created_at":"2026-12-01T10:32:00-08:00",
         "user":{"id":1,"username":"ana","display_name":null,"avatar_url":null},
         "cafe":{"id":2,"kind":"coffee","name":"Café La Mesa","rating_avg":4.6}\(extra)}
        """
        return try decoder.decode(Checkin.self, from: Data(json.utf8))
    }

    func testDecodesLikes() throws {
        let c = try checkin(#","likes_count":7,"liked":true"#)
        XCTAssertEqual(c.likesCount, 7)
        XCTAssertEqual(c.liked, true)
        // Sin sesión no viene `liked`; respuestas viejas no traen ninguno.
        XCTAssertNil(try checkin(#","likes_count":0"#).liked)
        XCTAssertNil(try checkin("").likesCount)
    }

    func testDecodesLikeResult() throws {
        let res = try decoder.decode(LikeResult.self, from: Data(#"{"liked":false,"likes_count":3}"#.utf8))
        XCTAssertEqual(res, LikeResult(liked: false, likesCount: 3))
    }

    func testLikeCalls() throws {
        let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")
        let on = try client.makeRequest(APIClient.likeCall(5, true))
        XCTAssertEqual(on.httpMethod, "POST")
        XCTAssertEqual(on.url?.path, "/v1/checkins/5/like")
        XCTAssertEqual(try client.makeRequest(APIClient.likeCall(5, false)).httpMethod, "DELETE")
    }

    @MainActor
    func testOptimisticToggle() throws {
        let store = SocialStore()
        let c = try checkin(#","likes_count":2,"liked":false"#)
        let start = store.like(c)
        XCTAssertEqual(start, SocialStore.Like(liked: false, count: 2))
        XCTAssertEqual(start.toggled(), SocialStore.Like(liked: true, count: 3))
        XCTAssertEqual(start.toggled().toggled(), start)
        // Nunca baja de cero aunque el contador venga desfasado.
        XCTAssertEqual(SocialStore.Like(liked: true, count: 0).toggled().count, 0)
        // Lo guardado gana sobre lo que trae la lista.
        store.likes[c.id] = SocialStore.Like(liked: true, count: 3)
        XCTAssertEqual(store.like(c).count, 3)
    }
}
