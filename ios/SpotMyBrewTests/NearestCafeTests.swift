import XCTest
@testable import SpotMyBrew

final class NearestCafeTests: XCTestCase {
    private func cafe(distance: Int, rating: Double? = nil, count: Int = 0, slug: String? = nil) -> NearestCafe {
        NearestCafe(name: "Uno", slug: slug, ratingAvg: rating, checkinsCount: count, distanceM: distance)
    }

    func testRequestOnlyAsksForCoffeeAndCarriesNoSession() throws {
        let request = try XCTUnwrap(NearestCafe.request(base: URL(string: "https://api.spotmybrew.com")!, lat: 33.45, lng: -112.07, radius: 2000))
        XCTAssertEqual(request.url?.absoluteString, "https://api.spotmybrew.com/v1/cafes/map?kind=coffee&lat=33.45&lng=-112.07&radius_m=2000")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
    }

    func testPicksTheNearest() throws {
        let json = Data("""
        {"items":[
          {"id":1,"slug":"lejos","kind":"coffee","name":"Lejos","address":null,"lat":1,"lng":1,"rating_avg":4.9,"checkins_count":8,"rank":1,"photo_url":null,"distance_m":900},
          {"id":2,"slug":"cerca","kind":"coffee","name":"Cerca","address":null,"lat":1,"lng":1,"rating_avg":null,"checkins_count":0,"rank":null,"photo_url":null,"distance_m":120}
        ],"center":{"lat":1,"lng":1},"radius_m":2000}
        """.utf8)
        let nearest = try XCTUnwrap(NearestCafe.nearest(in: json))
        XCTAssertEqual(nearest.name, "Cerca")
        XCTAssertNil(nearest.rating)
        XCTAssertEqual(nearest.url?.absoluteString, "https://spotmybrew.com/cafeterias/cerca")
        XCTAssertNil(try NearestCafe.nearest(in: Data(#"{"items":[]}"#.utf8)))
    }

    func testLabels() {
        XCTAssertEqual(cafe(distance: 350).distanceLabel, "350 m")
        XCTAssertEqual(cafe(distance: 2_430).distanceLabel, "2.4 km")
        XCTAssertEqual(cafe(distance: 1, rating: 4.6, count: 3).rating, 4.6)
        XCTAssertNil(cafe(distance: 1, rating: 0, count: 0).rating)
        XCTAssertNil(cafe(distance: 1).url)
    }
}
