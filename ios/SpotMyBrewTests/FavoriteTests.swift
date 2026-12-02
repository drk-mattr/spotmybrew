import XCTest
@testable import SpotMyBrew

final class FavoriteTests: XCTestCase {
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    private let cafe = #"{"id":2,"kind":"beer","place_id":null,"name":"Mamut","address":null,"lat":32.5,"lng":-117.0,"rating_avg":4.5,"checkins_count":25,"distance_m":150,"rank":2,"photo_url":null,"favorited":true,"favorited_at":"2026-12-01T12:00:00Z"}"#
    private let drink = #"{"id":200,"name":"Latte","category":"coffee","rating_avg":4.6,"checkins_count":14,"favorited":true}"#

    func testDecodesFavorites() throws {
        let json = #"{"cafes":[\#(cafe)],"drinks":[{"drink":\#(drink),"cafe":\#(cafe),"favorited_at":"2026-12-01T12:00:00Z"}]}"#
        let favs = try decoder.decode(Favorites.self, from: Data(json.utf8))
        XCTAssertEqual(favs.cafes.first?.favorited, true)
        XCTAssertEqual(favs.cafes.first?.distanceM, 150)
        XCTAssertEqual(favs.drinks.first?.drink.name, "Latte")
        XCTAssertEqual(favs.drinks.first?.drink.favorited, true)
    }

    func testFavoritedIsOptional() throws {
        let json = #"{"id":2,"kind":"coffee","name":"X","address":null,"lat":1,"lng":2,"rating_avg":null,"checkins_count":0,"rank":null,"photo_url":null}"#
        XCTAssertNil(try decoder.decode(Cafe.self, from: Data(json.utf8)).favorited)
    }

    func testFavoriteCalls() throws {
        let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")
        let add = try client.makeRequest(APIClient.favoriteCall(.cafe(2), true))
        XCTAssertEqual(add.httpMethod, "POST")
        XCTAssertEqual(add.url?.path, "/v1/cafes/2/favorite")
        let remove = try client.makeRequest(APIClient.favoriteCall(.drink(200), false))
        XCTAssertEqual(remove.httpMethod, "DELETE")
        XCTAssertEqual(remove.url?.path, "/v1/drinks/200/favorite")
    }

    @MainActor
    func testStoreOverrides() throws {
        let store = SocialStore()
        let c = try decoder.decode(Cafe.self, from: Data(cafe.utf8))
        let d = try decoder.decode(Drink.self, from: Data(drink.utf8))
        XCTAssertTrue(store.isFavorite(c))
        store.favorites[.cafe(2)] = false
        XCTAssertFalse(store.isFavorite(c))
        // El id de bebida y el de lugar no se mezclan.
        store.favorites[.cafe(200)] = false
        XCTAssertTrue(store.isFavorite(d))
    }
}
