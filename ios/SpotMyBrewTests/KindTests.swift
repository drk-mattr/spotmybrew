import XCTest
@testable import SpotMyBrew

final class KindTests: XCTestCase {
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    func testDecodesKindOnCafe() throws {
        let json = """
        {"id":15,"kind":"beer","place_id":null,"name":"Cervecería Insurgente","address":"Zona Río","lat":32.52,"lng":-117.02,
         "city":"tijuana","rating_avg":4.81,"checkins_count":8,"score":4.5,"distance_m":null,"rank":1,"photo_url":null}
        """
        let cafe = try decoder.decode(Cafe.self, from: Data(json.utf8))
        XCTAssertEqual(cafe.kind, .beer)
        XCTAssertEqual(RateTarget(cafe: cafe).kind, .beer)
    }

    func testMissingNullOrUnknownKindIsCoffee() throws {
        for kind in ["", #""kind":null,"#, #""kind":"tea","#, #""kind":7,"#] {
            let json = "{\"id\":1,\(kind)\"name\":\"X\",\"lat\":1,\"lng\":2,\"checkins_count\":0}"
            let cafe = try decoder.decode(Cafe.self, from: Data(json.utf8))
            XCTAssertEqual(cafe.kind, .coffee, json)
        }
    }

    func testDecodesMapItemWithoutPlaceIdOrDistance() throws {
        let json = """
        {"items":[{"id":15,"kind":"beer","name":"Cervecería Insurgente","address":"Calle Ignacio Comonfort 2012, Zona Río",
          "lat":32.5218,"lng":-117.0232,"rating_avg":4.81,"checkins_count":8,"rank":1,"photo_url":null}]}
        """
        let items = try decoder.decode(Items<Cafe>.self, from: Data(json.utf8)).items
        XCTAssertEqual(items.first?.kind, .beer)
        XCTAssertNil(items.first?.distanceM)
    }

    func testDecodesKindOnPlaceAndCheckinCafe() throws {
        let place = try decoder.decode(Place.self, from: Data("""
        {"id":null,"kind":"beer","place_id":"ChIJ","name":"Mamut","address":null,"lat":1,"lng":2,"rating_avg":null,"checkins_count":0,"distance_m":120}
        """.utf8))
        XCTAssertEqual(place.kind, .beer)
        XCTAssertEqual(RateTarget(place: place).kind, .beer)

        let checkin = try decoder.decode(Checkin.self, from: Data("""
        {"id":1,"rating":4.5,"drink":"IPA","drink_id":3,"note":null,"photo_url":null,"created_at":"2026-12-01T10:00:00Z",
         "user":{"id":2,"username":"ana","display_name":null,"avatar_url":null},
         "cafe":{"id":7,"kind":"beer","name":"Mamut","rating_avg":4.6}}
        """.utf8))
        XCTAssertEqual(checkin.cafe.kind, .beer)
    }

    func testDrinkChipsByKind() {
        XCTAssertEqual(PlaceKind.coffee.drinks, ["Americano", "Latte", "Cappuccino", "Cold brew", "Otro"])
        XCTAssertEqual(PlaceKind.beer.drinks, ["IPA", "Lager", "Stout", "Pale Ale", "Sour", "Otro"])
        XCTAssertEqual(PlaceKind.beer.label, "Cerveza")
    }
}
