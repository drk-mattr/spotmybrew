import XCTest
@testable import SpotMyBrew

final class DrinkTests: XCTestCase {
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    func testDecodesDrinkSearch() throws {
        let json = """
        { "items": [ { "drink": { "id": 12, "name": "Honey Cinnamon Latte", "category": "coffee", "rating_avg": 4.25, "checkins_count": 2 },
                       "cafe": { "id": 3, "kind": "coffee", "place_id": "ChIJ", "name": "Milo & Rocco", "address": "Zona Río", "lat": 32.52, "lng": -117.03,
                                 "city": "tijuana", "rating_avg": 4.4, "checkins_count": 9, "score": 4.21, "distance_m": 350, "rank": null,
                                 "photo_url": "https://example.com/a.jpg" } },
                     { "drink": { "id": 13, "name": "Hazy IPA", "category": "beer", "rating_avg": null, "checkins_count": 0 },
                       "cafe": { "id": 4, "kind": "beer", "place_id": null, "name": "Mamut", "address": null, "lat": 32.5, "lng": -117.0,
                                 "city": "tijuana", "rating_avg": null, "checkins_count": 0, "score": null, "distance_m": null, "rank": null, "photo_url": null } } ] }
        """
        let hits = try decoder.decode(Items<DrinkHit>.self, from: Data(json.utf8)).items
        XCTAssertEqual(hits.count, 2)
        XCTAssertEqual(hits[0].drink.name, "Honey Cinnamon Latte")
        XCTAssertEqual(hits[0].drink.ratingAvg, 4.25)
        XCTAssertEqual(hits[0].cafe.distanceM, 350)
        XCTAssertEqual(hits[1].drink.category, .beer)
        XCTAssertNil(hits[1].drink.ratingAvg)
        XCTAssertEqual(hits[1].cafe.kind, .beer)
    }

    func testDecodesSuggestAndMenu() throws {
        let suggest = try decoder.decode(Items<DrinkSuggestion>.self, from: Data("""
        { "items": [ { "name": "Honey Cinnamon Latte", "places_count": 3 }, { "name": "Cinnamon Roll Latte", "places_count": 1 } ] }
        """.utf8)).items
        XCTAssertEqual(suggest.map(\.placesCount), [3, 1])

        let menu = try decoder.decode(Items<Drink>.self, from: Data("""
        { "items": [ { "id": 1, "name": "Latte", "category": "coffee", "rating_avg": 4.5, "checkins_count": 9 } ] }
        """.utf8)).items
        XCTAssertEqual(menu.first?.checkinsCount, 9)
    }

    func testCheckinWithDrinkId() throws {
        let checkin = try JSONDecoder.api.decode(Checkin.self, from: Data("""
        {"id":1,"rating":4,"drink":"Latte","drink_id":12,"note":null,"photo_url":null,"created_at":"2026-12-01T10:00:00Z",
         "user":{"id":2,"username":"ana","display_name":null,"avatar_url":null},"cafe":{"id":7,"kind":"coffee","name":"X","rating_avg":null}}
        """.utf8))
        XCTAssertEqual(checkin.drink, "Latte")
    }

    func testNormalizeLikeTheAPI() {
        XCTAssertEqual(DrinkName.normalize(" LATTÉ  frío "), "latte frio")
        XCTAssertEqual(DrinkName.normalize("latté"), DrinkName.normalize("Latte"))
    }

    func testChipsMergeMenuWithoutDuplicates() {
        let menu = [
            Drink(id: 1, name: "latte", category: .coffee, ratingAvg: 4, checkinsCount: 9),
            Drink(id: 2, name: "Honey Cinnamon Latte", category: .coffee, ratingAvg: 4.8, checkinsCount: 5),
            Drink(id: 3, name: "x", category: .coffee, ratingAvg: nil, checkinsCount: 1),
        ]
        XCTAssertEqual(DrinkName.chips(kind: .coffee, menu: menu),
                       ["Americano", "Latte", "Cappuccino", "Cold brew", "Honey Cinnamon Latte", "Otro"])
        XCTAssertEqual(DrinkName.chips(kind: .beer, menu: []).last, "Otro")
    }
}

extension JSONDecoder {
    static var api: JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .iso8601
        return d
    }
}
