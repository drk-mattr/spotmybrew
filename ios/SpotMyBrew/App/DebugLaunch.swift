#if DEBUG
import Foundation

/// Solo en Debug: con `-mock YES` el app responde con datos de ejemplo (sin backend) y
/// `-screen <nombre>` abre directo una pantalla. Sirve para capturas y para revisar el diseño.
///
///     xcrun simctl launch booted com.spotmybrew.app -mock YES -screen cafe
///
/// Pantallas: login, feed, explore, profile, where, rate, done, cafe.
/// `-rating 4` preselecciona estrellas; `-kind beer` usa una cervecería en rate/cafe y filtra Explorar.
@MainActor
enum DebugLaunch {
    static var enabled: Bool { UserDefaults.standard.bool(forKey: "mock") }
    static var presetRating: Double? {
        let value = UserDefaults.standard.double(forKey: "rating")
        return enabled && value > 0 ? value : nil
    }
    static var kind: PlaceKind? {
        guard enabled else { return nil }
        return UserDefaults.standard.string(forKey: "kind").flatMap(PlaceKind.init(rawValue:))
    }

    static func configure(_ app: AppState) {
        guard enabled else { return }
        URLProtocol.registerClass(MockURLProtocol.self)
        let screen = UserDefaults.standard.string(forKey: "screen") ?? "feed"
        if screen == "login" {
            app.api.token = nil
            app.signedIn = false
            return
        }
        app.api.token = "mock"
        app.signedIn = true
        app.username = "rafa"
        app.displayName = "Rafael"
        let cafeId = kind == .beer ? 11 : 2
        switch screen {
        case "explore": app.tab = .explorar
        case "profile": app.tab = .perfil
        case "cafe":
            app.tab = .explorar
            app.explorarPath.append(Route.cafe(cafeId))
        case "where": app.startRating()
        case "rate":
            app.startRating(RateTarget(cafe: try! decoder.decode(Cafe.self, from: Data(MockData.cafe(cafeId).utf8))))
        case "done":
            app.rating = true
            app.calificarPath.append(Route.done(DoneInfo(cafeId: cafeId, cafeName: MockData.find(cafeId).name, count: 12, myRating: 4)))
        default: app.tab = .inicio
        }
    }

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()
}

/// Responde las rutas del API con los datos de MockData.
final class MockURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { request.url?.path.hasPrefix("/v1/") == true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let url = request.url!
        let query = Dictionary(
            (URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []).map { ($0.name, $0.value ?? "") },
            uniquingKeysWith: { a, _ in a }
        )
        let (status, body) = MockData.response(method: request.httpMethod ?? "GET", path: url.path, query: query)
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

enum MockData {
    static let base = (lat: 32.5300, lng: -117.0200)

    struct Spot {
        let id: Int, kind: PlaceKind, name: String, avg: Double, count: Int, m: Int, dLat: Double, dLng: Double, rank: Int
    }

    static let spots: [Spot] = [
        Spot(id: 1, kind: .coffee, name: "Café La Mesa", avg: 4.8, count: 21, m: 220, dLat: 0.0012, dLng: 0.0017, rank: 1),
        Spot(id: 2, kind: .coffee, name: "Tostador Norte", avg: 4.6, count: 39, m: 40, dLat: 0.0003, dLng: 0.0002, rank: 2),
        Spot(id: 3, kind: .coffee, name: "Barra 664", avg: 4.3, count: 9, m: 350, dLat: -0.0025, dLng: -0.0019, rank: 3),
        Spot(id: 4, kind: .coffee, name: "Grano Fino", avg: 4.1, count: 6, m: 600, dLat: 0.0041, dLng: -0.0038, rank: 4),
        Spot(id: 11, kind: .beer, name: "Cervecería Insurgente", avg: 4.8, count: 18, m: 480, dLat: -0.0031, dLng: 0.0026, rank: 1),
        Spot(id: 12, kind: .beer, name: "Mamut Brewery", avg: 4.5, count: 25, m: 150, dLat: 0.0009, dLng: -0.0011, rank: 2),
        Spot(id: 13, kind: .beer, name: "Border Psycho", avg: 4.4, count: 12, m: 900, dLat: 0.0062, dLng: 0.0048, rank: 3),
        Spot(id: 14, kind: .beer, name: "Norte Brewing", avg: 4.2, count: 7, m: 1300, dLat: -0.0090, dLng: -0.0071, rank: 4),
    ]

    static func find(_ id: Int) -> Spot { spots.first { $0.id == id } ?? spots[1] }

    static func cafe(_ id: Int) -> String {
        let c = find(id)
        return """
        {"id":\(c.id),"kind":"\(c.kind.rawValue)","place_id":null,"name":"\(c.name)","address":"Blvd. Agua Caliente 123","lat":\(base.lat + c.dLat),"lng":\(base.lng + c.dLng),
         "city":"tijuana","rating_avg":\(c.avg),"checkins_count":\(c.count),"score":\(c.avg - 0.2),"distance_m":\(c.m),"rank":\(c.rank),"photo_url":null}
        """
    }

    static func place(_ c: Spot, new: Bool = false) -> String {
        """
        {"id":\(new ? "null" : "\(c.id)"),"kind":"\(c.kind.rawValue)","place_id":"p\(c.id)","name":"\(new ? "Café Nuevo" : c.name)","address":null,"lat":\(base.lat + c.dLat),"lng":\(base.lng + c.dLng),
         "rating_avg":\(new ? "null" : "\(c.avg)"),"checkins_count":\(new ? 0 : c.count),"distance_m":\(new ? c.m + 50 : c.m)}
        """
    }

    static func checkin(_ id: Int, user: String, rating: Double, drink: String, note: String?, cafe: Int, minutesAgo: Double, photo: Bool) -> String {
        let c = find(cafe)
        let date = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-minutesAgo * 60))
        return """
        {"id":\(id),"rating":\(rating),"drink":"\(drink)","drink_id":null,"note":\(note.map { "\"\($0)\"" } ?? "null"),
         "photo_url":\(photo ? "\"https://example.invalid/foto.jpg\"" : "null"),"created_at":"\(date)",
         "user":{"id":\(id + 100),"username":"\(user)","display_name":null,"avatar_url":null},
         "cafe":{"id":\(c.id),"kind":"\(c.kind.rawValue)","name":"\(c.name)","rating_avg":\(c.avg)}}
        """
    }

    static var feed: String {
        """
        {"items":[\(checkin(1, user: "ana", rating: 4.5, drink: "Latte", note: "El arte latte bien bonito y la leche en su punto.", cafe: 2, minutesAgo: 12, photo: true)),
        \(checkin(2, user: "beto", rating: 5.0, drink: "IPA", note: "La Lupulosa recién salida. Brutal.", cafe: 11, minutesAgo: 25, photo: false)),
        \(checkin(3, user: "luis", rating: 5.0, drink: "Cold brew", note: nil, cafe: 1, minutesAgo: 40, photo: false))],"next_before":null}
        """
    }

    static func reviews(_ cafe: Int) -> String {
        let beer = find(cafe).kind == .beer
        return """
        {"items":[\(checkin(3, user: "ana", rating: 4.5, drink: beer ? "Stout" : "Latte", note: beer ? "Cremosa, con notas de chocolate." : "El arte latte bien bonito y la leche en su punto.", cafe: cafe, minutesAgo: 12, photo: false)),
        \(checkin(4, user: "misa", rating: 4.0, drink: beer ? "IPA" : "Americano", note: beer ? "Buena terraza, se llena los viernes." : "Buen café, se llena a la hora de la comida.", cafe: cafe, minutesAgo: 300, photo: false))],"next_before":null}
        """
    }

    static var history: String {
        """
        {"items":[\(checkin(5, user: "rafa", rating: 4.0, drink: "Latte", note: nil, cafe: 2, minutesAgo: 1, photo: false)),
        \(checkin(6, user: "rafa", rating: 4.5, drink: "Pale Ale", note: nil, cafe: 12, minutesAgo: 60 * 5, photo: false)),
        \(checkin(7, user: "rafa", rating: 5.0, drink: "Cold brew", note: nil, cafe: 1, minutesAgo: 60 * 24, photo: false)),
        \(checkin(8, user: "rafa", rating: 4.5, drink: "Americano", note: nil, cafe: 3, minutesAgo: 60 * 24 * 3, photo: false))],"next_before":null}
        """
    }

    static func list(_ items: [String]) -> String { "{\"items\":[\(items.joined(separator: ","))]}" }

    static func response(method: String, path: String, query: [String: String]) -> (Int, String) {
        let p = Array(path.split(separator: "/").map(String.init).dropFirst()) // sin "v1"
        let kind = query["kind"].flatMap(PlaceKind.init(rawValue:))
        let ofKind = spots.filter { kind == nil || $0.kind == kind }
        if p == ["me"] {
            return (200, #"{"id":1,"email":"rafa@correo.com","username":"rafa","display_name":"Rafael","needs_username":false,"following_count":24}"#)
        }
        if p == ["feed"] { return (200, feed) }
        if p.first == "places" {
            let near = ofKind.sorted { $0.m < $1.m }.prefix(6).map { place($0) }
            return (200, list(near + (kind == .beer ? [] : [place(spots[3], new: true)])))
        }
        if p == ["cafes", "top"] { return (200, list(spots.filter { $0.kind == (kind ?? .coffee) }.map { cafe($0.id) })) }
        if p == ["cafes", "map"] { return (200, list(ofKind.map { cafe($0.id) })) }
        if p.count == 3, p[0] == "cafes", p[2] == "checkins" { return (200, reviews(Int(p[1]) ?? 2)) }
        if p.count == 2, p[0] == "cafes" { return (200, cafe(Int(p[1]) ?? 2)) }
        if p.count == 3, p[0] == "users", p[2] == "checkins" { return (200, history) }
        if p.count >= 2, p[0] == "users" {
            let name = p[1]
            return (200, """
            {"id":1,"username":"\(name)","display_name":"\(name == "rafa" ? "Rafael" : name.capitalized)","avatar_url":null,
             "checkins_count":12,"cafes_count":9,"following_count":24,"followers_count":31,"following":\(name == "rafa" ? "null" : "false")}
            """)
        }
        if method == "POST", p == ["checkins"] {
            return (201, "{\"checkin\":\(checkin(9, user: "rafa", rating: 4, drink: "Latte", note: nil, cafe: 2, minutesAgo: 0, photo: false)),\"cafes_count\":12}")
        }
        return (200, "{}")
    }
}
#endif
