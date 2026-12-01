#if DEBUG
import Foundation

/// Solo en Debug: con `-mock YES` el app responde con datos de ejemplo (sin backend) y
/// `-screen <nombre>` abre directo una pantalla. Sirve para capturas y para revisar el diseño.
///
///     xcrun simctl launch booted com.spotmybrew.app -mock YES -screen cafe
///
/// Pantallas: login, feed, explore, profile, where, rate, done, cafe. `-rating 4` preselecciona estrellas.
@MainActor
enum DebugLaunch {
    static var enabled: Bool { UserDefaults.standard.bool(forKey: "mock") }
    static var presetRating: Double? {
        let value = UserDefaults.standard.double(forKey: "rating")
        return enabled && value > 0 ? value : nil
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
        switch screen {
        case "explore": app.tab = .explorar
        case "profile": app.tab = .perfil
        case "cafe":
            app.tab = .explorar
            app.explorarPath.append(Route.cafe(2))
        case "where": app.startRating()
        case "rate":
            app.startRating(RateTarget(cafe: try! decoder.decode(Cafe.self, from: Data(MockData.cafe(2).utf8))))
        case "done":
            app.rating = true
            app.calificarPath.append(Route.done(DoneInfo(cafeId: 2, cafeName: "Tostador Norte", count: 12, myRating: 4)))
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
        let path = request.url?.path ?? ""
        let body = MockData.response(method: request.httpMethod ?? "GET", path: path)
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

enum MockData {
    static let base = (lat: 32.5300, lng: -117.0200)

    static let cafes: [(id: Int, name: String, avg: Double, count: Int, m: Int, dLat: Double, dLng: Double)] = [
        (1, "Café La Mesa", 4.8, 21, 220, 0.0012, 0.0017),
        (2, "Tostador Norte", 4.6, 39, 40, 0.0003, 0.0002),
        (3, "Barra 664", 4.3, 9, 350, -0.0025, -0.0019),
        (4, "Grano Fino", 4.1, 6, 600, 0.0041, -0.0038),
    ]

    static func cafe(_ id: Int) -> String {
        let c = cafes.first { $0.id == id } ?? cafes[1]
        let rank = [1: 1, 2: 2, 3: 3, 4: 4][c.id] ?? 1
        return """
        {"id":\(c.id),"place_id":null,"name":"\(c.name)","address":"Blvd. Agua Caliente 123","lat":\(base.lat + c.dLat),"lng":\(base.lng + c.dLng),
         "rating_avg":\(c.avg),"checkins_count":\(c.count),"distance_m":\(c.m),"rank":\(rank),"photo_url":null}
        """
    }

    static func place(_ index: Int, new: Bool = false) -> String {
        let c = [cafes[1], cafes[0], cafes[2], cafes[3]][index]
        let count = new ? 0 : c.count
        return """
        {"id":\(new ? "null" : "\(c.id)"),"place_id":"p\(c.id)","name":"\(c.name)","address":null,"lat":\(base.lat + c.dLat),"lng":\(base.lng + c.dLng),
         "rating_avg":\(new ? "null" : "\(c.avg)"),"checkins_count":\(count),"distance_m":\(c.m)}
        """
    }

    static func checkin(_ id: Int, user: String, rating: Double, drink: String, note: String?, cafe: Int, minutesAgo: Double, photo: Bool) -> String {
        let c = cafes.first { $0.id == cafe }!
        let date = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-minutesAgo * 60))
        return """
        {"id":\(id),"rating":\(rating),"drink":"\(drink)","note":\(note.map { "\"\($0)\"" } ?? "null"),
         "photo_url":\(photo ? "\"https://example.invalid/foto.jpg\"" : "null"),"created_at":"\(date)",
         "user":{"id":\(id + 100),"username":"\(user)","display_name":null,"avatar_url":null},
         "cafe":{"id":\(c.id),"name":"\(c.name)","rating_avg":\(c.avg)}}
        """
    }

    static var feed: String {
        """
        {"items":[\(checkin(1, user: "ana", rating: 4.5, drink: "Latte", note: "El arte latte bien bonito y la leche en su punto.", cafe: 2, minutesAgo: 12, photo: true)),
        \(checkin(2, user: "luis", rating: 5.0, drink: "Cold brew", note: nil, cafe: 1, minutesAgo: 40, photo: false))],"next_before":null}
        """
    }

    static var reviews: String {
        """
        {"items":[\(checkin(3, user: "ana", rating: 4.5, drink: "Latte", note: "El arte latte bien bonito y la leche en su punto.", cafe: 2, minutesAgo: 12, photo: false)),
        \(checkin(4, user: "misa", rating: 4.0, drink: "Americano", note: "Buen café, se llena a la hora de la comida.", cafe: 2, minutesAgo: 300, photo: false))],"next_before":null}
        """
    }

    static var history: String {
        """
        {"items":[\(checkin(5, user: "rafa", rating: 4.0, drink: "Latte", note: nil, cafe: 2, minutesAgo: 1, photo: false)),
        \(checkin(6, user: "rafa", rating: 5.0, drink: "Cold brew", note: nil, cafe: 1, minutesAgo: 60 * 24, photo: false)),
        \(checkin(7, user: "rafa", rating: 4.5, drink: "Americano", note: nil, cafe: 3, minutesAgo: 60 * 24 * 3, photo: false))],"next_before":null}
        """
    }

    static func response(method: String, path: String) -> String {
        let p = Array(path.split(separator: "/").map(String.init).dropFirst()) // sin "v1"
        if p == ["me"] {
            return #"{"id":1,"email":"rafa@correo.com","username":"rafa","display_name":"Rafael","needs_username":false,"following_count":24}"#
        }
        if p == ["feed"] { return feed }
        if p.first == "places" { return "{\"items\":[\(place(0)),\(place(1)),\(place(2)),\(place(3, new: true))]}" }
        if p == ["cafes", "top"] { return "{\"items\":[\(cafe(1)),\(cafe(2)),\(cafe(3)),\(cafe(4))]}" }
        if p.count == 3, p[0] == "cafes", p[2] == "checkins" { return reviews }
        if p.count == 2, p[0] == "cafes" { return cafe(Int(p[1]) ?? 2) }
        if p.count == 3, p[0] == "users", p[2] == "checkins" { return history }
        if p.count >= 2, p[0] == "users" {
            let name = p[1]
            return """
            {"id":1,"username":"\(name)","display_name":"\(name == "rafa" ? "Rafael" : name.capitalized)","avatar_url":null,
             "checkins_count":12,"cafes_count":9,"following_count":24,"followers_count":31,"following":\(name == "rafa" ? "null" : "false")}
            """
        }
        if method == "POST", p == ["checkins"] {
            return "{\"checkin\":\(checkin(9, user: "rafa", rating: 4, drink: "Latte", note: nil, cafe: 2, minutesAgo: 0, photo: false)),\"cafes_count\":12}"
        }
        return "{}"
    }
}
#endif
