import XCTest
@testable import SpotMyBrew

final class PeopleTests: XCTestCase {
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()
    private let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")

    func testDecodesFollowersPage() throws {
        let json = """
        {"items":[
          {"id":7,"username":"ana","display_name":"Ana","avatar_url":null,"checkins_count":12,"cafes_count":9,"following_count":4,"followers_count":10,
           "following":false,"follows_you":true,"blocked":false,"follow_id":88},
          {"id":8,"username":"beto","display_name":null,"avatar_url":null,"checkins_count":1,"cafes_count":1,"following_count":0,"followers_count":2,"follow_id":80}
        ],"next_before":80}
        """
        let page = try decoder.decode(Page<User>.self, from: Data(json.utf8))
        XCTAssertEqual(page.nextBefore, 80)
        XCTAssertEqual(page.items[0].followsYou, true)
        XCTAssertEqual(page.items[0].followId, 88)
        XCTAssertEqual(page.items[0].following, false)
        // Sin sesión no vienen los flags.
        XCTAssertNil(page.items[1].followsYou)
        XCTAssertNil(page.items[1].following)
    }

    func testDecodesSearch() throws {
        let json = #"{"items":[{"id":7,"username":"ana","display_name":"Ana","avatar_url":null,"checkins_count":1,"cafes_count":1,"following_count":0,"followers_count":0}]}"#
        XCTAssertEqual(try decoder.decode(Items<User>.self, from: Data(json.utf8)).items.first?.handle, "@ana")
    }

    func testFollowsCall() throws {
        let req = try client.makeRequest(APIClient.followsCall("ana", .followers, q: "  be ", before: 80))
        let url = try XCTUnwrap(req.url)
        XCTAssertEqual(url.path, "/v1/users/ana/followers")
        let q = Dictionary(uniqueKeysWithValues: URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!.map { ($0.name, $0.value!) })
        XCTAssertEqual(q["q"], "be")
        XCTAssertEqual(q["before"], "80")
        let plain = try client.makeRequest(APIClient.followsCall("ana", .following, q: " ", before: nil))
        XCTAssertEqual(plain.url?.absoluteString, "https://api.example.com/v1/users/ana/following")
    }

    func testFollowListCopy() {
        XCTAssertEqual(FollowList.followers.title, "Seguidores")
        XCTAssertEqual(FollowList.following.title, "Siguiendo")
        XCTAssertEqual(FollowList.followers.searchPrompt, "Buscar en seguidores…")
    }

    @MainActor
    func testSocialStoreOverridesList() throws {
        let store = SocialStore()
        let json = #"{"id":7,"username":"ana","display_name":null,"avatar_url":null,"checkins_count":1,"cafes_count":1,"following_count":0,"followers_count":0,"following":false}"#
        let ana = try decoder.decode(User.self, from: Data(json.utf8))
        XCTAssertFalse(store.isFollowing(ana))
        store.following["ana"] = true
        XCTAssertTrue(store.isFollowing(ana))
        store.reset()
        XCTAssertFalse(store.isFollowing(ana))
    }
}
