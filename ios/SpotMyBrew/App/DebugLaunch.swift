#if DEBUG
import CoreLocation
import Foundation
import SwiftUI
import UIKit

/// Solo en Debug: con `-mock YES` el app responde con datos de ejemplo (sin backend) y
/// `-screen <nombre>` abre directo una pantalla. Sirve para capturas y para revisar el diseño.
///
///     xcrun simctl launch booted com.spotmybrew.app -mock YES -screen cafe
///
/// v7 chat y stories: ver App/DebugChat.swift (inbox, chat, chatInfo, newConversation, share, storyCamera, storyEditor,
/// storyViewer, storyOwn, storyViewers; `-myStory YES` pone una story tuya en el rail).
/// v7: filters (editor de filtros sobre una foto de ejemplo; `-filter espresso` lo preselecciona, `-adjust YES` abre Ajustes);
/// rate con `-photo YES -filter roast` trae la foto ya filtrada.
/// v6: settings, comments (`-checkin 1|2|5`, `-fromPush YES`), checkin (la calificación sola; `-checkin 404|405`, `-toComments YES`), language (primer arranque), pushPrompt; `-appLanguage en` cambia el idioma.
/// Pantallas: login, feed, map, explore, profile, where, addplace, rate, done, cafe, search, notifications,
/// people, followers, following, likes, user, report, lock, faceidOffer (ver ios/README.md para los argumentos).
/// `-rating 4` preselecciona estrellas; `-kind beer` usa una cervecería en rate/cafe y filtra Explorar;
/// `-q ipa` llena la búsqueda; addplace con `-location denied|undetermined` finge el permiso y
/// `-placeName "Lejos"` llena el nombre (con "Lejos" el alta responde el 422 del API);
/// rate con `-photo YES` trae una foto elegida, `-autopublish YES` publica solo y `-uploadFail YES` hace fallar
/// la subida; cafe/profile con `-viewer YES` abren el visor de fotos.
/// Moderación: profile con `-edit YES` abre "Editar" (y `-deleteConfirm YES -deleteTyped ELIMINAR` la confirmación);
/// `report` abre "Reportar" sobre el feed (`-reason ofensivo` lo preselecciona); `user` abre el perfil de `-user ana`
/// (`-confirmBlock YES` muestra la confirmación de bloquear); `-notice "texto" -stickyNotice YES` deja fijo el aviso.
/// v5: `-admin YES` te hace admin (pantallas admin, adminReports, adminClaims, adminUsers, adminPlaces);
/// cafe con `-cafeId 1` abre un lugar con dueño, `-myClaim pending` finge tu solicitud, `-owner YES` te deja editarlo,
/// `-claim YES` / `-editPlace YES` abren esas hojas; `-avatar YES` te pone foto de perfil.
@MainActor
enum DebugLaunch {
    static var enabled: Bool { UserDefaults.standard.bool(forKey: "mock") }
    static var presetRating: Double? {
        let value = UserDefaults.standard.double(forKey: "rating")
        return enabled && value > 0 ? value : nil
    }
    static func flag(_ key: String) -> Bool { enabled && UserDefaults.standard.bool(forKey: key) }
    /// `-screen language`: el selector de idioma del primer arranque aunque ya se haya elegido.
    static var forceLanguagePicker: Bool { enabled && UserDefaults.standard.string(forKey: "screen") == "language" }
    static var presetReason: ReportReason? {
        guard enabled else { return nil }
        return UserDefaults.standard.string(forKey: "reason").flatMap(ReportReason.init(rawValue:))
    }

    static var kind: PlaceKind? {
        guard enabled else { return nil }
        return UserDefaults.standard.string(forKey: "kind").flatMap(PlaceKind.init(rawValue:))
    }

    /// En el modo de ejemplo la ubicación es fija (centro de MockData) y el permiso se finge.
    static var locationStatus: CLAuthorizationStatus? {
        guard enabled else { return nil }
        switch UserDefaults.standard.string(forKey: "location") {
        case "denied": return .denied
        case "undetermined": return .notDetermined
        default: return .authorizedWhenInUse
        }
    }

    static func configure(_ app: AppState) {
        guard enabled else { return }
        URLProtocol.registerClass(MockURLProtocol.self)
        let screen = UserDefaults.standard.string(forKey: "screen") ?? "feed"
        if screen == "login" {
            app.api.token = nil
            app.signedIn = false
            if let ref = UserDefaults.standard.string(forKey: "inviteRef") { InviteRef.save(ref); app.inviteRef = ref }
            return
        }
        app.api.token = "mock"
        app.signedIn = true
        app.username = "rafa"
        app.displayName = "Rafael"
        app.isAdmin = UserDefaults.standard.bool(forKey: "admin")
        if UserDefaults.standard.bool(forKey: "avatar") { app.avatarUrl = URL(string: MockPhotos.url(3, beer: false)) }
        let presetCafe = UserDefaults.standard.integer(forKey: "cafeId")
        let cafeId = presetCafe > 0 ? presetCafe : kind == .beer ? 11 : 2
        // Face ID: en el modo de ejemplo arranca apagado salvo que se pida.
        app.biometricEnabled = screen == "lock" || UserDefaults.standard.bool(forKey: "faceIDOn")
        if screen == "lock" {
            app.api.token = nil
            app.locked = true
            return
        }
        if screen == "language" {
            app.api.token = nil
            app.signedIn = false
            return
        }
        if screen == "pushPrompt" { app.pushPrompt = true }
        if UserDefaults.standard.bool(forKey: "commentsOn") { MockData.settingsComments = true }
        if screen == "faceidOffer" { app.offerBiometrics = true }
        MockV9.configure(app)
        if MockV10.configure(screen, app: app) { return }
        if MockV8.configure(screen, app: app) { return }
        if MockChat.configure(screen, app: app) {
            if let notice = UserDefaults.standard.string(forKey: "notice") { app.notice = notice }
            return
        }
        switch screen {
        case "explore": app.tab = .explorar
        case "map": app.tab = .mapa
        case "people":
            app.tab = .explorar
            app.explorarPath.append(Route.people(UserDefaults.standard.string(forKey: "q") ?? ""))
        case "followers", "following":
            app.tab = .perfil
            app.perfilPath.append(Route.follows("rafa", screen == "followers" ? .followers : .following))
        case "likes":
            app.tab = .inicio
            app.inicioPath.append(Route.likes(1))
        case "notifications":
            app.tab = .inicio
            app.inicioPath.append(Route.notifications)
        case "profile": app.tab = .perfil
        case "settings":
            app.tab = .perfil
            app.perfilPath.append(Route.settings)
        case "comments":
            app.tab = .inicio
            let id = UserDefaults.standard.integer(forKey: "checkin")
            let checkin = try? decoder.decode(Checkin.self, from: Data(MockData.checkin(id > 0 ? id : 1, user: id == 2 ? "beto" : id == 5 ? "rafa" : "ana", rating: 4.5, drink: "Latte", note: nil, cafe: 2, minutesAgo: 12, photo: true).utf8))
            app.comments = CommentsTarget(checkinId: id > 0 ? id : 1, checkin: UserDefaults.standard.bool(forKey: "fromPush") ? nil : checkin)
        case "checkin":
            // `-checkin 1|2|5` (404 = ya no está, 405 = API sin la ruta) y `-toComments YES`; `-cafeId` es el respaldo.
            let id = UserDefaults.standard.integer(forKey: "checkin")
            app.open(.checkin(id > 0 ? id : 1, comments: UserDefaults.standard.bool(forKey: "toComments"), cafe: presetCafe > 0 ? presetCafe : nil))
        case "admin":
            app.tab = .perfil
            app.perfilPath.append(Route.admin)
        case "adminReports", "adminClaims", "adminUsers", "adminPlaces":
            app.tab = .perfil
            app.perfilPath.append(Route.admin)
            let section: AdminSection = switch screen {
            case "adminReports": .reports
            case "adminClaims": .claims
            case "adminUsers": .users
            default: .places
            }
            app.perfilPath.append(Route.adminSection(section))
        case "cafe":
            app.tab = .explorar
            app.explorarPath.append(Route.cafe(cafeId))
        case "search":
            app.tab = .explorar
            app.explorarPath.append(Route.search)
        case "where": app.startRating()
        case "addplace":
            app.startRating()
            app.calificarPath.append(Route.addPlace)
        case "rate", "filters":
            app.startRating(RateTarget(cafe: try! decoder.decode(Cafe.self, from: Data(MockData.cafe(cafeId).utf8))))
        case "done":
            app.rating = true
            app.calificarPath.append(Route.done(DoneInfo(cafeId: cafeId, cafeName: MockData.find(cafeId).name, count: 12, myRating: 4)))
        case "report":
            app.tab = .inicio
            app.reporting = ReportTarget(kind: .checkin, targetId: "1", label: "el check-in de @ana")
        case "user":
            app.tab = .inicio
            app.inicioPath.append(Route.user(UserDefaults.standard.string(forKey: "user") ?? "ana"))
        default: app.tab = .inicio
        }
        if let notice = UserDefaults.standard.string(forKey: "notice") { app.notice = notice }
    }

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = APIDate.strategy
        return d
    }()
}

/// Responde las rutas del API con los datos de MockData.
final class MockURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host == MockPhotos.host || request.url?.path.hasPrefix("/v1/") == true
    }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    /// En un URLProtocol el body llega como stream.
    static func body(of request: URLRequest) -> [String: Any] {
        var data = request.httpBody ?? Data()
        if data.isEmpty, let stream = request.httpBodyStream {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let n = stream.read(&buffer, maxLength: buffer.count)
                if n <= 0 { break }
                data.append(buffer, count: n)
            }
            stream.close()
        }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }

    override func startLoading() {
        let url = request.url!
        if url.host == MockPhotos.host {
            // Fotos generadas y el PUT de la subida directa.
            let fail = request.httpMethod == "PUT" && UserDefaults.standard.bool(forKey: "uploadFail")
            let data = request.httpMethod == "PUT" ? Data() : MockPhotos.jpeg(url.deletingPathExtension().lastPathComponent)
            let response = HTTPURLResponse(url: url, statusCode: fail ? 500 : 200, httpVersion: nil, headerFields: ["Content-Type": "image/jpeg"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .allowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
            return
        }
        let query = Dictionary(
            (URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []).map { ($0.name, $0.value ?? "") },
            uniquingKeysWith: { a, _ in a }
        )
        let (status, body) = MockData.response(method: request.httpMethod ?? "GET", path: url.path, query: query, body: Self.body(of: request))
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

enum MockData {
    /// `-city phoenix`: la misma app con lugares de Phoenix (para probar que no hay nada fijo en Tijuana).
    static var phoenix: Bool { UserDefaults.standard.string(forKey: "city") == "phoenix" }
    static var base: (lat: Double, lng: Double) { phoenix ? (33.4484, -112.0740) : (32.5300, -117.0200) }
    static var cityName: String { phoenix ? "Phoenix" : "Tijuana" }
    static var cityJSON: String { phoenix ? #""city":"phoenix","city_name":"Phoenix","country_code":"US""# : #""city":"tijuana","city_name":"Tijuana","country_code":"MX""# }
    static let phoenixNames: [Int: String] = [
        1: "Cartel Coffee Lab", 2: "Press Coffee", 3: "Lux Central", 4: "Songbird Coffee",
        11: "Wren House Brewing", 12: "Arizona Wilderness", 13: "Helton Brewing", 14: "OHSO Brewery",
        21: "Futuro", 22: "Greenwood Brewing", 23: "Copper Star Coffee", 24: "Pedal Haus", 25: "Infusion Coffee",
        26: "Four Peaks Brewing", 27: "Provision Coffee",
    ]

    struct Spot {
        let id: Int, kind: PlaceKind, name: String, avg: Double, count: Int, m: Int, dLat: Double, dLng: Double, rank: Int
    }

    static var spots: [Spot] {
        guard phoenix else { return tjSpots }
        return tjSpots.map { Spot(id: $0.id, kind: $0.kind, name: phoenixNames[$0.id] ?? $0.name, avg: $0.avg, count: $0.count, m: $0.m, dLat: $0.dLat, dLng: $0.dLng, rank: $0.rank) }
    }

    static let tjSpots: [Spot] = [
        Spot(id: 1, kind: .coffee, name: "Café La Mesa", avg: 4.8, count: 21, m: 220, dLat: 0.0012, dLng: 0.0017, rank: 1),
        Spot(id: 2, kind: .coffee, name: "Tostador Norte", avg: 4.6, count: 39, m: 40, dLat: 0.0003, dLng: 0.0002, rank: 2),
        Spot(id: 3, kind: .coffee, name: "Barra 664", avg: 4.3, count: 9, m: 350, dLat: -0.0025, dLng: -0.0019, rank: 3),
        Spot(id: 4, kind: .coffee, name: "Grano Fino", avg: 4.1, count: 6, m: 600, dLat: 0.0041, dLng: -0.0038, rank: 4),
        Spot(id: 11, kind: .beer, name: "Cervecería Insurgente", avg: 4.8, count: 18, m: 480, dLat: -0.0031, dLng: 0.0026, rank: 1),
        Spot(id: 12, kind: .beer, name: "Mamut Brewery", avg: 4.5, count: 25, m: 150, dLat: 0.0009, dLng: -0.0011, rank: 2),
        Spot(id: 13, kind: .beer, name: "Border Psycho", avg: 4.4, count: 12, m: 900, dLat: 0.0062, dLng: 0.0048, rank: 3),
        Spot(id: 14, kind: .beer, name: "Norte Brewing", avg: 4.2, count: 7, m: 1300, dLat: -0.0090, dLng: -0.0071, rank: 4),
    ]

    /// Lugares sin calificaciones (solo salen en el mapa con radio), más lejos para probar 5 y 10 km.
    static var unrated: [(id: Int, kind: PlaceKind, name: String, dLat: Double, dLng: Double)] {
        tjUnrated.map { ($0.id, $0.kind, phoenix ? phoenixNames[$0.id] ?? $0.name : $0.name, $0.dLat, $0.dLng) }
    }

    static let tjUnrated: [(id: Int, kind: PlaceKind, name: String, dLat: Double, dLng: Double)] = [
        (21, .coffee, "Café Revolución", 0.0068, -0.0024),
        (22, .beer, "Taproom Cacho", -0.0052, 0.0091),
        (23, .coffee, "Molino Coffee", 0.0145, 0.0122),
        (24, .beer, "Wendlandt TJ", -0.0210, -0.0160),
        (25, .coffee, "Kahvi Playas", -0.0060, -0.0560),
        (26, .beer, "Cervecería Otay", -0.0350, 0.0640),
        (27, .coffee, "Café del Río", 0.0012, 0.0225),
    ]

    /// /v1/cafes/map con lat/lng/radius_m: calificados y sin calificar, con `distance_m` desde el centro.
    static func mapAround(lat: Double, lng: Double, radius: Int, kind: PlaceKind?) -> String {
        let center = CLLocationCoordinate2D(latitude: lat, longitude: lng)
        var rows: [(Int, String)] = []
        func add(_ id: Int, _ k: PlaceKind, _ name: String, _ la: Double, _ ln: Double, _ avg: Double?, _ count: Int, _ rank: Int?) {
            guard kind == nil || kind == k else { return }
            let d = Int(Geo.distance(center, CLLocationCoordinate2D(latitude: la, longitude: ln)))
            guard d <= radius else { return }
            rows.append((d, """
            {"id":\(id),"kind":"\(k.rawValue)","place_id":null,"name":"\(name)","address":"Zona Río","lat":\(la),"lng":\(ln),
             \(cityJSON),"rating_avg":\(avg.map { "\($0)" } ?? "null"),"checkins_count":\(count),"rank":\(rank.map(String.init) ?? "null"),
             "photo_url":\(avg == nil ? "null" : "\"\(MockPhotos.url(id, beer: k == .beer))\""),"distance_m":\(d),"favorited":\(favCafes.contains(id))}
            """))
        }
        for c in spots { add(c.id, c.kind, c.name, base.lat + c.dLat, base.lng + c.dLng, c.avg, c.count, c.rank) }
        for u in unrated { add(u.id, u.kind, u.name, base.lat + u.dLat, base.lng + u.dLng, nil, 0, nil) }
        let items = rows.sorted { $0.0 < $1.0 }.map(\.1)
        return "{\"items\":[\(items.joined(separator: ","))],\"center\":{\"lat\":\(lat),\"lng\":\(lng)},\"radius_m\":\(radius)}"
    }

    // MARK: Personas y avisos

    /// Gente de ejemplo: @usuario, nombre, ¿la sigo?, ¿me sigue?
    static let people: [(name: String, display: String, following: Bool, followsYou: Bool)] = [
        ("ana", "Ana Robles", false, true), ("beto", "Beto Garza", true, true), ("luis", "Luis Ochoa", true, false),
        ("misa", "Misael Pérez", false, true), ("caro", "Carolina Ruiz", true, true), ("pau", "Paulina Soto", false, false),
        ("dani", "Daniela Vega", false, true), ("sofi", "Sofía Lara", true, false), ("anahi", "Anahí Torres", false, false),
        ("andres", "Andrés Mena", false, false), ("rafa", "Rafael", false, false),
    ]

    static func user(_ name: String, followId: Int? = nil) -> String {
        let p = people.first { $0.name == name } ?? (name, name.capitalized, false, false)
        let me = name == "rafa"
        let n = 200 + (people.firstIndex { $0.name == name } ?? name.count * 7) * 13
        return """
        {"id":\(n),"username":"\(name)","display_name":"\(p.1)","avatar_url":null,"checkins_count":\(n % 40 + 3),"cafes_count":\(n % 17 + 2),
         "following_count":\(n % 30 + 4),"followers_count":\(n % 50 + 6)\(me ? "" : ",\"following\":\(p.2),\"follows_you\":\(p.3),\"blocked\":false")\(followId.map { ",\"follow_id\":\($0)" } ?? "")\(MockV10.userExtras(name))}
        """
    }

    static var unread = 3

    /// Resultados de Google Maps de ejemplo (no están en nuestra base). "Calendula Flores" no es café ni cerveza.
    static let googlePlaces: [(id: String, kind: PlaceKind, name: String, address: String, dLat: Double, dLng: Double)] = [
        ("gp-calendula", .coffee, "Calendula", "Av. Revolución 1102, Zona Centro", 0.0040, 0.0031),
        ("gp-calendula-lab", .coffee, "Calendula Coffee Lab", "Blvd. Sánchez Taboada 10488", -0.0072, 0.0105),
        ("gp-calendula-flores", .coffee, "Calendula Flores", "Calle 3ra 7845, Zona Centro", 0.0021, -0.0050),
        ("gp-pacifico", .coffee, "Tostadores del Pacífico", "Paseo de los Héroes 9350", 0.0110, 0.0090),
        ("gp-taproom", .beer, "Norte Brewing Taproom", "Calle 5ta 8124", -0.0040, -0.0021),
    ]
    /// Lugares agregados desde Google en esta sesión (id → JSON).
    static var created: [Int: String] = [:]

    /// Favoritos de ejemplo (cambian al tocar el marcador).
    static var favCafes: Set<Int> = [1, 12, 21]
    static var favDrinks: Set<Int> = [200, 202, 1100]

    /// Likes de ejemplo de cada calificación (algunas sin likes, algunas con el mío).
    static func likeCount(_ checkin: Int) -> Int { max([12, 3, 0, 7, 1, 24, 5, 0, 2][abs(checkin) % 9], likedByMe(checkin) ? 1 : 0) }
    static func likedByMe(_ checkin: Int) -> Bool { checkin % 3 == 1 }

    static var notifications: String {
        func at(_ minutes: Double) -> String { ISO8601DateFormatter().string(from: Date().addingTimeInterval(-minutes * 60)) }
        func like(_ id: Int, _ who: String, _ minutes: Double, checkin: Int, cafe: Int, drink: String?, photo: Bool, read: Bool) -> String {
            let c = find(cafe)
            return """
            {"id":\(id),"kind":"like","created_at":"\(at(minutes))","read":\(read),"actor":\(user(who)),
             "subject":{"type":"checkin","id":\(checkin),"cafe":{"id":\(c.id),"name":"\(c.name)","kind":"\(c.kind.rawValue)"},
             "drink":\(drink.map { "\"\($0)\"" } ?? "null"),"rating":4.5,"photo_url":\(photo ? "\"\(MockPhotos.url(checkin, beer: c.kind == .beer))\"" : "null")}}
            """
        }
        func follow(_ id: Int, _ who: String, _ minutes: Double, read: Bool) -> String {
            "{\"id\":\(id),\"kind\":\"follow\",\"created_at\":\"\(at(minutes))\",\"read\":\(read),\"actor\":\(user(who)),\"subject\":null}"
        }
        func v6(_ id: Int, _ kind: String, _ who: String, _ minutes: Double, checkin: Int, cafe: Int, drink: String?, body: String? = nil, read: Bool) -> String {
            let c = find(cafe)
            return """
            {"id":\(id),"kind":"\(kind)","created_at":"\(at(minutes))","read":\(read),"actor":\(user(who)),
             "subject":{"type":"checkin","id":\(checkin),"cafe":{"id":\(c.id),"name":"\(c.name)","kind":"\(c.kind.rawValue)"},
             "drink":\(drink.map { "\"\($0)\"" } ?? "null"),"rating":4.5,"photo_url":"\(MockPhotos.url(checkin, beer: c.kind == .beer))"\(body.map { ",\"comment\":{\"id\":\(id * 10),\"body\":\"\($0)\"}" } ?? "")}}
            """
        }
        let items = MockV10.notifications(at: at) + [
            v6(53, "comment", "caro", 1, checkin: 5, cafe: 2, drink: "Latte", body: "¡Se ve buenísimo! ¿Tenían leche de avena? Yo siempre la pido así y casi nunca tienen.", read: unread < 1),
            v6(52, "repost", "luis", 3, checkin: 6, cafe: 12, drink: "Pale Ale", read: unread < 2),
            v6(54, "friend_post", "beto", 8, checkin: 2, cafe: 11, drink: "IPA", read: unread < 3),
            like(50, "ana", 4, checkin: 5, cafe: 2, drink: "Latte", photo: true, read: unread < 1),
            follow(49, "dani", 22, read: unread < 2),
            // v8: alguien se unió con tu invitación.
            "{\"id\":55,\"kind\":\"invite_joined\",\"created_at\":\"\(at(40))\",\"read\":true,\"actor\":\(user("andres")),\"subject\":{\"type\":\"user\",\"id\":313}}",
            "{\"id\":51,\"kind\":\"claim\",\"created_at\":\"\(at(2))\",\"read\":true,\"actor\":null,\"subject\":{\"type\":\"cafe\",\"id\":2,\"name\":\"\(find(2).name)\",\"kind\":\"coffee\",\"status\":\"approved\"}}",
            // Un kind que esta versión no conoce: no se muestra.
            "{\"id\":48,\"kind\":\"checkin_at_your_place\",\"created_at\":\"\(at(30))\",\"read\":false,\"actor\":\(user("pau")),\"subject\":{\"type\":\"cafe\",\"weird\":true}}",
            like(47, "beto", 95, checkin: 6, cafe: 12, drink: "Pale Ale", photo: true, read: unread < 3),
            follow(46, "misa", 60 * 5, read: true),
            like(45, "caro", 60 * 26, checkin: 8, cafe: 3, drink: nil, photo: false, read: true),
            follow(44, "ana", 60 * 24 * 3, read: true),
            like(43, "luis", 60 * 24 * 4, checkin: 7, cafe: 1, drink: "Cold brew", photo: true, read: true),
        ]
        if UserDefaults.standard.bool(forKey: "emptyNotifications") { return #"{"items":[],"next_before":null,"unread_count":0}"# }
        return "{\"items\":[\(items.joined(separator: ","))],\"next_before\":null,\"unread_count\":\(unread)}"
    }

    static func find(_ id: Int) -> Spot { spots.first { $0.id == id } ?? spots[1] }

    static func cafe(_ id: Int) -> String {
        let c = find(id)
        return """
        {"id":\(c.id),"kind":"\(c.kind.rawValue)","place_id":null,"name":"\(c.name)","address":"\(phoenix ? "1 N Central Ave" : "Blvd. Agua Caliente 123")","lat":\(base.lat + c.dLat),"lng":\(base.lng + c.dLng),
         \(cityJSON),"rating_avg":\(c.avg),"checkins_count":\(c.count),"score":\(c.avg - 0.2),"distance_m":\(c.m),"rank":\(c.rank),"photo_url":null,"favorited":\(favCafes.contains(c.id)),
         \(ownerJSON(c.id))}
        """
    }

    static var isAdmin: Bool { UserDefaults.standard.bool(forKey: "admin") }

    /// Contrato v5: el lugar 1 (y el 11) tienen dueño verificado (@beto) con sus datos; los demás se pueden reclamar.
    static func ownerJSON(_ id: Int) -> String {
        let owned = id == 1 || id == 11
        let mine = UserDefaults.standard.bool(forKey: "owner")
        let myClaim = UserDefaults.standard.string(forKey: "myClaim").map { "\"\($0)\"" } ?? "null"
        if let edited = editedCafes[id] { return edited + ",\"claimed\":true,\"owner\":\(user("rafa")),\"my_claim\":\"approved\",\"can_edit\":true" }
        if owned {
            return """
            "description":"Tostamos en casa cada semana. Barra de métodos y pan de masa madre los fines de semana.",
            "website":"https://tostadornorte.mx","instagram":"tostadornorte","phone":"664 123 4567",
            "claimed":true,"owner":\(user("beto")),"my_claim":null,"can_edit":\(isAdmin)
            """
        }
        return #""description":null,"website":null,"instagram":null,"phone":null,"claimed":\#(mine),"owner":\#(mine ? user("rafa") : "null"),"my_claim":\#(mine ? "\"approved\"" : myClaim),"can_edit":\#(mine || isAdmin)"#
    }

    /// Lo que guardó el dueño en esta sesión (id → campos JSON).
    static var editedCafes: [Int: String] = [:]

    static func claim(_ id: Int, cafe: Int, user who: String, status: String, role: String, message: String?, minutes: Double) -> String {
        let c = find(cafe)
        let at = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-minutes * 60))
        let email = #","email":"\#(who)@correo.com"}"#
        return """
        {"id":\(id),"status":"\(status)","role":"\(role)","contact_phone":"664 555 01\(id)","message":\(message.map { "\"\($0)\"" } ?? "null"),
         "created_at":"\(at)","reviewed_at":\(status == "pending" ? "null" : "\"\(at)\""),"reject_reason":\(status == "rejected" ? "\"No contestaron al teléfono\"" : "null"),
         "cafe":{"id":\(c.id),"name":"\(c.name)","kind":"\(c.kind.rawValue)","address":"Blvd. Agua Caliente 123","city_name":"\(cityName)"},
         "user":\(String(user(who).dropLast()))\(email)}
        """
    }

    static var claimsHandled: Set<Int> = []
    static var reportsHandled: Set<Int> = []
    static var banned: Set<String> = ["pau"]

    static func adminUser(_ name: String) -> String {
        let admin = name == "rafa"
        let ban = banned.contains(name) ? "\"2026-11-30T10:00:00Z\"" : "null"
        return String(user(name).dropLast()) + #","email":"\#(name)@correo.com","admin":\#(admin),"banned_at":\#(ban),"created_at":"2026-10-01T12:00:00Z"}"#
    }

    static func adminResponse(method: String, path p: [String], query: [String: String], body: [String: Any]) -> (Int, String)? {
        guard p.first == "admin" else { return nil }
        guard isAdmin else { return (403, #"{"error":"Solo administradores"}"#) }
        func at(_ minutes: Double) -> String { ISO8601DateFormatter().string(from: Date().addingTimeInterval(-minutes * 60)) }
        switch (method, Array(p.dropFirst())) {
        case ("GET", ["summary"]):
            return (200, #"{"open_reports":\#(3 - reportsHandled.count),"pending_claims":\#(2 - claimsHandled.filter { $0 < 3 }.count),"users":1284,"cafes":312,"checkins":9876,"checkins_today":41}"#)
        case ("GET", ["reports"]):
            let reviewed = query["status"] == "reviewed"
            let rows: [(Int, String, String?, String, Int, String, String)] = [
                (31, "ofensivo", "Insulta al barista en la nota.", "checkin", 2, "ana", checkin(1, user: "ana", rating: 4.5, drink: "Latte", note: "El arte latte bien bonito y la leche en su punto.", cafe: 2, minutesAgo: 12, photo: true)),
                (30, "spam", nil, "user", 1, "misa", adminUser("andres")),
                (29, "inapropiado", "La foto no tiene nada que ver.", "checkin", 1, "dani", checkin(2, user: "beto", rating: 5.0, drink: "IPA", note: "La Lupulosa recién salida. Brutal.", cafe: 11, minutesAgo: 25, photo: false)),
            ]
            let items = rows.filter { reviewed == reportsHandled.contains($0.0) }.enumerated().map { i, r in
                """
                {"id":\(r.0),"reason":"\(r.1)","details":\(r.2.map { "\"\($0)\"" } ?? "null"),"created_at":"\(at(Double(30 + i * 90)))","reviewed_at":\(reviewed ? "\"\(at(5))\"" : "null"),
                 "reporter":\(user(r.5)),"reports_count":\(r.4),"target_type":"\(r.3)","target":\(r.6)}
                """
            }
            let gone = #"{"id":12,"reason":"otro","details":"Ya lo borraron","created_at":"\#(at(60 * 30))","reviewed_at":"\#(at(60 * 20))","reporter":\#(user("caro")),"reports_count":1,"target_type":"checkin","target":null}"#
            return (200, "{\"items\":[\((items + (reviewed ? [gone] : [])).joined(separator: ","))],\"next_before\":null}")
        case ("POST", let r) where r.count == 3 && r[0] == "reports" && r[2] == "review":
            if let id = Int(r[1]) { reportsHandled.insert(id) }
            return (200, #"{"ok":true}"#)
        case ("DELETE", let r) where r.count == 2 && (r[0] == "checkins" || r[0] == "cafes"):
            return (204, "")
        case ("PATCH", let r) where r.count == 2 && r[0] == "cafes":
            let id = Int(r[1]) ?? 2
            var json = cafe(id)
            if let name = body["name"] as? String { json = json.replacingOccurrences(of: "\"name\":\"\(find(id).name)\"", with: "\"name\":\"\(name)\"") }
            if let kind = body["kind"] as? String { json = json.replacingOccurrences(of: "\"kind\":\"\(find(id).kind.rawValue)\"", with: "\"kind\":\"\(kind)\"") }
            return (200, json)
        case ("GET", ["users"]):
            let q = DrinkName.normalize(query["q"] ?? "")
            let found = people.filter { q.isEmpty || DrinkName.normalize($0.name).contains(q) || DrinkName.normalize($0.display).contains(q) }
            return (200, "{\"items\":[\(found.map { adminUser($0.name) }.joined(separator: ","))],\"next_before\":null}")
        case (_, let r) where r.count == 3 && r[0] == "users" && r[2] == "ban":
            if method == "POST" { banned.insert(r[1]) } else { banned.remove(r[1]) }
            return (200, #"{"ok":true}"#)
        case ("DELETE", let r) where r.count == 2 && r[0] == "users":
            return (204, "")
        case ("GET", ["claims"]):
            let status = query["status"] ?? "pending"
            let all = [
                (1, 2, "rafa", "pending", "dueño", "Soy el dueño desde 2019. Pueden llamarme a la tienda."),
                (2, 12, "misa", "pending", "gerente", nil),
                (3, 1, "beto", "approved", "dueño", "Hola, es mi café."),
                (4, 3, "luis", "rejected", "empleado", nil),
            ]
            let items = all.filter { (claimsHandled.contains($0.0) ? "approved" : $0.3) == status }
                .map { claim($0.0, cafe: $0.1, user: $0.2, status: status, role: $0.4, message: $0.5, minutes: Double($0.0 * 200)) }
            return (200, "{\"items\":[\(items.joined(separator: ","))],\"next_before\":null}")
        case ("POST", let r) where r.count == 3 && r[0] == "claims":
            let id = Int(r[1]) ?? 1
            claimsHandled.insert(id)
            return (200, claim(id, cafe: 2, user: "rafa", status: r[2] == "approve" ? "approved" : "rejected", role: "dueño", message: nil, minutes: 1))
        default:
            return (404, #"{"error":"No encontrado"}"#)
        }
    }

    static func place(_ c: Spot, new: Bool = false) -> String {
        """
        {"id":\(new ? "null" : "\(c.id)"),"kind":"\(c.kind.rawValue)","place_id":"p\(c.id)","name":"\(new ? "Café Nuevo" : c.name)","address":null,"lat":\(base.lat + c.dLat),"lng":\(base.lng + c.dLng),
         "rating_avg":\(new ? "null" : "\(c.avg)"),"checkins_count":\(new ? 0 : c.count),"distance_m":\(new ? c.m + 50 : c.m)}
        """
    }

    static func checkin(_ id: Int, user: String, rating: Double, drink: String, note: String?, cafe: Int, minutesAgo: Double, photo: Bool, owner: Bool = false,
                        repostedBy: String? = nil, reason: String? = nil) -> String {
        let c = find(cafe)
        let date = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-minutesAgo * 60))
        let by = repostedBy.map { #","reposted_by":{"id":\#(300 + $0.count),"username":"\#($0)","display_name":null,"avatar_url":null}"# } ?? ""
        let feed = reason.map { #","feed_id":"\#(repostedBy == nil ? "c" : "r")\#(id)","feed_reason":"\#($0)""# } ?? ""
        return """
        {"id":\(id),"rating":\(rating),"drink":"\(drink)","drink_id":null,"note":\(note.map { "\"\($0)\"" } ?? "null"),
         "photo_url":\(photo ? "\"\(MockPhotos.url(id, beer: c.kind == .beer))\"" : "null"),"created_at":"\(date)",
         "photos":[\(photo ? (0..<(id == 1 || id == 5 ? 3 : 1)).map { "{\"id\":\"\(id * 10 + $0)\",\"url\":\"\(MockPhotos.url(id + $0, beer: c.kind == .beer))\"}" }.joined(separator: ",") : "")],
         "user":{"id":\(user == "rafa" ? 1 : id + 100),"username":"\(user)","display_name":null,"avatar_url":null},
         "cafe":{"id":\(c.id),"kind":"\(c.kind.rawValue)","name":"\(c.name)","rating_avg":\(c.avg)},
         "likes_count":\(likeCount(id)),"liked":\(likedByMe(id)),"by_owner":\(owner),
         "comments_count":\(commentCount(id)),"comments_enabled":\(commentsOn(id, user: user)),"reposts_count":\(repostCount(id)),"reposted":\(reposted.contains(id))\(by)\(feed)}
        """
    }

    // MARK: v6: comentarios, reposts, configuración

    /// Check-ins con comentarios habilitados (el 2 de @beto los tiene apagados pero con 2 viejos que se leen).
    static func commentsOn(_ id: Int, user: String) -> Bool { user == "rafa" ? settingsComments : id != 2 && id != 3 }
    static var addedComments: [Int: [String]] = [:]
    static var deletedComments: Set<Int> = []
    static var editedComments: [Int: String] = [:]
    static var deletedNotifications: Set<Int> = []
    static func commentCount(_ id: Int) -> Int {
        let base = id == 1 ? 34 : id == 2 ? 2 : id == 4 ? 1 : id == 5 ? 3 : 0
        return base + (addedComments[id]?.count ?? 0) - seedComments(id).filter { deletedComments.contains($0.id) }.count
    }
    static var reposted: Set<Int> = [10]
    static func repostCount(_ id: Int) -> Int { [3, 1, 0, 2, 0, 5, 0, 1, 0, 0, 4][abs(id) % 11] + (reposted.contains(id) ? 1 : 0) }

    static let commentTexts = [
        "¡Se ve buenísimo! ¿Tenían leche de avena?", "Ese lugar nunca falla.", "Mañana voy a probarlo 🙌",
        "The last time it was a bit cold, but the bread is the best.", "¿Cuánto cuesta?", "Brutal.",
        "Coincido, el mejor de la zona.", "Hay que ir el sábado.",
    ]

    /// Comentarios de ejemplo: el 1 tiene 34 (dos páginas), del más viejo al más nuevo.
    static func seedComments(_ checkin: Int) -> [(id: Int, user: String, text: String, minutes: Double)] {
        let count = checkin == 1 ? 34 : checkin == 2 ? 2 : checkin == 4 ? 1 : checkin == 5 ? 3 : 0
        let names = ["beto", "caro", "luis", "dani", "misa", "rafa", "sofi", "pau"]
        return (0..<count).map { i in
            (checkin * 1000 + i, names[(i + checkin) % names.count], commentTexts[(i + checkin) % commentTexts.count], Double((count - i) * 37))
        }
    }

    static func commentJSON(_ c: (id: Int, user: String, text: String, minutes: Double), checkinOwner: String) -> String {
        let at = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-c.minutes * 60))
        let canDelete = c.user == "rafa" || checkinOwner == "rafa" || isAdmin
        return #"{"id":\#(c.id),"body":"\#(editedComments[c.id] ?? c.text)","created_at":"\#(at)","user":{"id":\#(c.user == "rafa" ? 1 : 400 + c.user.count),"username":"\#(c.user)","display_name":null,"avatar_url":null},"can_delete":\#(canDelete),"can_edit":\#(c.user == "rafa"),"edited_at":\#(editedComments[c.id] == nil ? "null" : "\"\(at)\"")}"#
    }

    static func commentsPage(_ checkin: Int, before: Int?) -> String {
        let owner = [1: "ana", 2: "beto", 3: "luis", 4: "rafaelcdelgado", 5: "rafa"][checkin] ?? "ana"
        var all = seedComments(checkin).filter { !deletedComments.contains($0.id) }
        for (i, text) in (addedComments[checkin] ?? []).enumerated() { all.append((checkin * 1000 + 900 + i, "rafa", text, 0)) }
        let older = before.map { b in all.filter { $0.id < b } } ?? all
        let page = Array(older.suffix(30))
        let next = older.count > 30 ? page.first.map { String($0.id) } ?? "null" : "null"
        return "{\"items\":[\(page.map { commentJSON($0, checkinOwner: owner) }.joined(separator: ","))],\"next_before\":\(next)}"
    }

    static var settingsComments = false
    static var settingsLocale: String?
    static var settingsPush: [String: Bool] = ["follow": true, "follow_request": true, "like": true, "comment": true, "repost": true, "friend_post": false, "claim": true, "message": true]

    static var settingsJSON: String {
        let push = ["follow", "follow_request", "like", "comment", "repost", "friend_post", "claim", "message"].map { "\"\($0)\":\(settingsPush[$0] ?? true)" }.joined(separator: ",")
            + ",\"nearby\":\(settingsPush["nearby"] ?? false)"
        return "{\"locale\":\(settingsLocale.map { "\"\($0)\"" } ?? "null"),\"comments_enabled\":\(settingsComments),\"push\":{\(push)}}"
    }

    static func v6Response(method: String, path p: [String], query: [String: String], body: [String: Any]) -> (Int, String)? {
        if p == ["me", "settings"] {
            if method == "PATCH" {
                if let locale = body["locale"] as? String { settingsLocale = locale }
                if let on = body["comments_enabled"] as? Bool { settingsComments = on }
                if let push = body["push"] as? [String: Bool] { settingsPush.merge(push) { _, new in new } }
                if UserDefaults.standard.bool(forKey: "settingsFail") { return (500, #"{"error":"No se pudo guardar"}"#) }
            }
            return (200, settingsJSON)
        }
        if p == ["devices"], method == "POST" { return (201, #"{"ok":true}"#) }
        if p.count == 2, p[0] == "devices", method == "DELETE" { return (204, "") }
        if p.count == 3, p[0] == "checkins", p[2] == "repost", let id = Int(p[1]) {
            if method == "POST" { reposted.insert(id) } else { reposted.remove(id) }
            return (200, "{\"reposted\":\(reposted.contains(id)),\"reposts_count\":\(repostCount(id))}")
        }
        if p.count == 2, p[0] == "checkins", method == "GET", let id = Int(p[1]) {
            if id == 404 { return (404, #"{"error":"No encontrado"}"#) }
            if id == 405 { return (404, "<html>Not Found</html>") }
            return (200, checkin(id, user: id == 2 ? "beto" : id == 5 ? "rafa" : "ana", rating: 4.5, drink: "Latte", note: "Bien cremoso, con el punto justo de dulce.", cafe: 2, minutesAgo: 12, photo: true))
        }
        if p.count == 3, p[0] == "checkins", p[2] == "comments", let id = Int(p[1]) {
            if method == "POST" {
                guard commentsOn(id, user: id == 5 ? "rafa" : "x") else { return (422, #"{"error":"Los comentarios están desactivados"}"#) }
                let text = (body["body"] as? String ?? "").replacingOccurrences(of: "\"", with: "'")
                addedComments[id, default: []].append(text)
                let n = addedComments[id]!.count - 1
                return (201, commentJSON((id * 1000 + 900 + n, "rafa", text, 0), checkinOwner: "x"))
            }
            return (200, commentsPage(id, before: query["before"].flatMap(Int.init)))
        }
        if p.count == 2, p[0] == "comments", method == "PATCH", let id = Int(p[1]) {
            editedComments[id] = (body["body"] as? String ?? "").replacingOccurrences(of: "\"", with: "'")
            return (200, commentJSON((id, "rafa", "", 0), checkinOwner: "x"))
        }
        if p.count == 2, p[0] == "checkins", method == "PATCH", let id = Int(p[1]) {
            let note = body["note"] as? String ?? ""
            return (200, "{\"checkin\":\(checkin(id, user: "rafa", rating: body["rating"] as? Double ?? 4, drink: body["drink"] as? String ?? "", note: note.isEmpty ? nil : note, cafe: 2, minutesAgo: 12, photo: true))}")
        }
        if p.first == "notifications", method == "DELETE" {
            if p.count == 2, let id = Int(p[1]) { deletedNotifications.insert(id) } else { deletedNotifications.insert(-1) }
            return (200, "{\"unread_count\":0}")
        }
        if p.count == 2, p[0] == "comments", method == "DELETE", let id = Int(p[1]) {
            deletedComments.insert(id)
            if id % 1000 >= 900 { let c = id / 1000; addedComments[c]?.removeLast() }
            return (204, "")
        }
        if p == ["feed"], query["scope"] == "for_you" {
            if UserDefaults.standard.bool(forKey: "emptyFeed") { return (200, #"{"items":[],"next_cursor":null}"#) }
            if query["cursor"] == "p2" {
                return (200, """
                {"items":[\(checkin(5, user: "rafa", rating: 4.0, drink: "Latte", note: "Mi favorito de las mañanas.", cafe: 2, minutesAgo: 60 * 6, photo: true, reason: "own")),
                \(checkin(6, user: "caro", rating: 4.5, drink: "Pale Ale", note: nil, cafe: 12, minutesAgo: 60 * 9, photo: false, reason: "nearby"))],"next_cursor":null,"area_name":"\(cityName)"}
                """)
            }
            return (200, """
            {"items":[\(checkin(1, user: "ana", rating: 4.5, drink: "Latte", note: "El arte latte bien bonito y la leche en su punto.", cafe: 2, minutesAgo: 12, photo: true, reason: "friend")),
            \(checkin(10, user: "alejandra_hernandez_mtz", rating: 5.0, drink: "Honey Cinnamon Latte", note: "El mejor latte de la zona.", cafe: 1, minutesAgo: 60 * 30, photo: false, repostedBy: "beto", reason: "repost")),
            \(checkin(2, user: "beto", rating: 5.0, drink: "IPA", note: "La Lupulosa recién salida. Brutal.", cafe: 11, minutesAgo: 25, photo: false, reason: "following")),
            \(checkin(3, user: "luis", rating: 5.0, drink: "Cold brew", note: nil, cafe: 1, minutesAgo: 40, photo: false, reason: "nearby"))],"next_cursor":"p2","area_name":"\(cityName)"}
            """)
        }
        return nil
    }

    static var feed: String {
        // `-longFeed YES`: primero los nombres largos (para revisar que la tarjeta no se rompa).
        if UserDefaults.standard.bool(forKey: "longFeed") {
            return """
            {"items":[\(checkin(4, user: "rafaelcdelgado", rating: 4.5, drink: "Imperial Stout de barrica", note: "Está pasado de lanza, la mejor stout que he probado en la ciudad. Volvería mañana mismo y pediría otra.", cafe: 11, minutesAgo: 60 * 14, photo: false)),
            \(checkin(9, user: "misa", rating: 4.0, drink: "Hazy IPA", note: nil, cafe: 12, minutesAgo: 60 * 22, photo: false, owner: true)),
            \(checkin(10, user: "alejandra_hernandez_mtz", rating: 5.0, drink: "Honey Cinnamon Latte", note: "El mejor latte de la zona.", cafe: 1, minutesAgo: 60 * 30, photo: true))],"next_before":null}
            """
        }
        return """
        {"items":[\(checkin(1, user: "ana", rating: 4.5, drink: "Latte", note: "El arte latte bien bonito y la leche en su punto.", cafe: 2, minutesAgo: 12, photo: true)),
        \(checkin(2, user: "beto", rating: 5.0, drink: "IPA", note: "La Lupulosa recién salida. Brutal.", cafe: 11, minutesAgo: 25, photo: false)),
        \(checkin(3, user: "luis", rating: 5.0, drink: "Cold brew", note: nil, cafe: 1, minutesAgo: 40, photo: false))],"next_before":null}
        """
    }

    static func reviews(_ cafe: Int) -> String {
        let beer = find(cafe).kind == .beer
        let rows: [(String, Double, String, String?, Bool)] = beer ? [
            ("ana", 4.5, "Stout", "Cremosa, con notas de chocolate.", true),
            ("misa", 4.0, "IPA", "Buena terraza, se llena los viernes.", true),
            ("beto", 5.0, "Lupulosa Hazy IPA", nil, true),
            ("caro", 4.5, "Pale Ale", nil, false),
            ("luis", 4.0, "Lager", nil, true),
        ] : [
            ("ana", 4.5, "Latte", "El arte latte bien bonito y la leche en su punto.", true),
            ("misa", 4.0, "Americano", "Buen café, se llena a la hora de la comida.", true),
            ("beto", 5.0, "Honey Cinnamon Latte", nil, true),
            ("caro", 4.5, "Cappuccino", nil, true),
            ("luis", 4.0, "Cold brew", nil, false),
            ("pau", 4.5, "Latte", nil, true),
            ("dani", 5.0, "Americano", nil, true),
            ("rafa", 4.0, "Mocha", nil, true),
            ("sofi", 4.5, "Chai Latte", nil, true),
        ]
        let items = rows.enumerated().map { i, r in
            checkin(20 + i + (beer ? 10 : 0), user: r.0, rating: r.1, drink: r.2, note: r.3, cafe: cafe, minutesAgo: Double(12 + i * 140), photo: r.4)
        }
        return "{\"items\":[\(items.joined(separator: ","))],\"next_before\":null}"
    }

    static var history: String {
        """
        {"items":[\(checkin(5, user: "rafa", rating: 4.0, drink: "Latte", note: nil, cafe: 2, minutesAgo: 1, photo: true)),
        \(checkin(6, user: "rafa", rating: 4.5, drink: "Pale Ale", note: nil, cafe: 12, minutesAgo: 60 * 5, photo: true)),
        \(checkin(7, user: "rafa", rating: 5.0, drink: "Cold brew", note: nil, cafe: 1, minutesAgo: 60 * 24, photo: true)),
        \(checkin(10, user: "alejandra_hernandez_mtz", rating: 5.0, drink: "Honey Cinnamon Latte", note: "El mejor latte de la zona.", cafe: 1, minutesAgo: 60 * 30, photo: false, repostedBy: "rafa")),
        \(checkin(8, user: "rafa", rating: 4.5, drink: "Americano", note: nil, cafe: 3, minutesAgo: 60 * 24 * 3, photo: false))],"next_before":null}
        """
    }

    static let coffeeMenu: [(String, Double?, Int)] = [
        ("Latte", 4.6, 14), ("Americano", 4.4, 9), ("Honey Cinnamon Latte", 4.8, 5), ("Cappuccino", 4.5, 6),
        ("Cold brew", 4.7, 4), ("Chai Latte", 4.0, 2), ("Mocha", nil, 0),
    ]
    static let beerMenu: [(String, Double?, Int)] = [
        ("Lupulosa Hazy IPA", 4.8, 7), ("Pale Ale", 4.5, 5), ("Stout de Café", 4.6, 4), ("Lager", 4.2, 3),
        ("Sour de Maracuyá", 4.3, 2), ("Porter", nil, 0),
    ]

    /// Menú de un lugar: el del tipo, con calificaciones un poco distintas en cada lugar.
    static func menu(_ c: Spot) -> [(id: Int, name: String, avg: Double?, count: Int)] {
        let base = c.kind == .beer ? beerMenu : coffeeMenu
        let rotated = c.id % 2 == 0 ? base : Array(base.prefix(4))
        return rotated.enumerated().map { i, d in
            let avg = d.1.map { min(5, max(1, $0 - Double(c.id % 3) * 0.15)) }
            return (c.id * 100 + i, d.0, avg, max(0, d.2 - c.id % 3))
        }
    }

    static func drink(_ d: (id: Int, name: String, avg: Double?, count: Int), kind: PlaceKind) -> String {
        "{\"id\":\(d.id),\"name\":\"\(d.name)\",\"category\":\"\(kind.rawValue)\",\"rating_avg\":\(d.avg.map { String(format: "%.2f", $0) } ?? "null"),\"checkins_count\":\(d.count),\"favorited\":\(favDrinks.contains(d.id))}"
    }

    static func matches(_ name: String, _ q: String) -> Bool {
        let n = DrinkName.normalize(name)
        return DrinkName.normalize(q).split(separator: " ").allSatisfy { n.contains($0) }
    }

    static func list(_ items: [String]) -> String { "{\"items\":[\(items.joined(separator: ","))]}" }

    static func response(method: String, path: String, query: [String: String], body: [String: Any] = [:]) -> (Int, String) {
        let p = Array(path.split(separator: "/").map(String.init).dropFirst()) // sin "v1"
        let kind = query["kind"].flatMap(PlaceKind.init(rawValue:))
        let ofKind = spots.filter { kind == nil || $0.kind == kind }
        if method == "DELETE", p == ["me"] {
            guard body["confirm"] as? String == "ELIMINAR" else { return (422, #"{"error":"Escribe ELIMINAR para confirmar."}"#) }
            return (204, "")
        }
        if method == "POST", p == ["reports"] {
            return (201, "{\"id\":1,\"reason\":\"\(body["reason"] as? String ?? "otro")\",\"created_at\":\"2026-12-01T12:00:00Z\"}")
        }
        if let v10 = MockV10.response(method: method, path: p, query: query, body: body) { return v10 }
        if p.count == 3, p[0] == "users", p[2] == "block" {
            let on = method == "POST"
            return (on ? 201 : 200, """
            {"id":2,"username":"\(p[1])","display_name":"\(p[1].capitalized)","avatar_url":null,
             "checkins_count":12,"cafes_count":9,"following_count":24,"followers_count":\(on ? 30 : 31),"following":false,"blocked":\(on)}
            """)
        }
        if let admin = adminResponse(method: method, path: p, query: query, body: body) { return admin }
        if let v8 = MockV8.response(method: method, path: p, query: query, body: body) { return v8 }
        if let v9 = MockV9.response(method: method, path: p, query: query) { return v9 }
        if let chat = MockChat.response(method: method, path: p, query: query, body: body) { return chat }
        if let v6 = v6Response(method: method, path: p, query: query, body: body) { return v6 }
        if method == "PATCH", p == ["me"] {
            let avatar = body["avatar"] is String ? "\"\(MockPhotos.url(3, beer: false))\"" : "null"
            return (200, #"{"id":1,"email":"rafa@correo.com","username":"rafa","display_name":"Rafael","needs_username":false,"following_count":24,"avatar_url":\#(avatar),"admin":\#(isAdmin)}"#)
        }
        if method == "POST", p.count == 3, p[0] == "cafes", p[2] == "claim", let id = Int(p[1]) {
            if find(id).id == 1 { return (422, #"{"error":"Ese lugar ya tiene dueño"}"#) }
            UserDefaults.standard.set("pending", forKey: "myClaim")
            return (201, claim(9, cafe: id, user: "rafa", status: "pending", role: body["role"] as? String ?? "dueño", message: body["message"] as? String, minutes: 0))
        }
        if method == "PATCH", p.count == 2, p[0] == "cafes", let id = Int(p[1]) {
            func field(_ key: String) -> String { (body[key] as? String).map { "\"\($0)\"" } ?? "null" }
            editedCafes[id] = ["description", "website", "instagram", "phone"].map { "\"\($0)\":\(field($0))" }.joined(separator: ",")
            var json = cafe(id)
            if let name = body["name"] as? String { json = json.replacingOccurrences(of: "\"name\":\"\(find(id).name)\"", with: "\"name\":\"\(name)\"") }
            return (200, json)
        }
        if p == ["me"] {
            return (200, #"{"id":1,"email":"rafa@correo.com","username":"rafa","display_name":"Rafael","needs_username":false\#(MockV8.meExtras)\#(MockV10.meExtras),"unread_notifications":\#(unread),"unread_messages":\#(MockChat.sent[2] == nil ? 1 : 0),"admin":\#(isAdmin),"locale":\#(settingsLocale.map { "\"\($0)\"" } ?? "null"),"comments_enabled":\#(settingsComments),"avatar_url":\#(UserDefaults.standard.bool(forKey: "avatar") ? "\"\(MockPhotos.url(3, beer: false))\"" : "null")}"#)
        }
        if p == ["notifications"] { return (200, deletedNotifications.contains(-1) ? #"{"items":[],"next_before":null,"unread_count":0}"# : notifications) }
        if p == ["notifications", "unread_count"] { return (200, "{\"unread_count\":\(unread)}") }
        if method == "POST", p == ["notifications", "read"] {
            unread = (body["ids"] as? [Int]).map { ids in max(0, unread - ids.filter { [50, 49, 47].contains($0) }.count) } ?? 0
            if UserDefaults.standard.bool(forKey: "keepUnread") { return (200, "{\"unread_count\":3}") }
            if body["ids"] is [Int] { unread = max(0, unread - (body["ids"] as? [Int] ?? []).filter { [53, 52, 54].contains($0) }.count) }
            return (200, "{\"unread_count\":\(unread)}")
        }
        if p == ["feed"] {
            let area = query["scope"] == "nearby" ? ",\"area_name\":\"\(cityName)\"" : ""
            return (200, feed.replacingOccurrences(of: "\"next_before\":null}", with: "\"next_before\":null\(area)}"))
        }
        if p == ["places", "search"] {
            let q = DrinkName.normalize(query["q"] ?? "")
            let words = q.split(separator: " ")
            func hit(_ name: String) -> Bool { let n = DrinkName.normalize(name); return !words.isEmpty && words.allSatisfy { n.contains($0) } }
            let ours = ofKind.filter { hit($0.name) }.map { place($0).replacingOccurrences(of: "}", with: ",\"source_item\":\"spotmybrew\"}") }
            let fromGoogle: [String] = q.count < 3 ? [] : googlePlaces.filter { (kind == nil || $0.kind == kind) && hit($0.name) }.map { g -> String in
                let d = Int(Geo.distance(CLLocationCoordinate2D(latitude: base.lat, longitude: base.lng), CLLocationCoordinate2D(latitude: base.lat + g.dLat, longitude: base.lng + g.dLng)))
                return """
                {"id":null,"kind":"\(g.kind.rawValue)","place_id":"\(g.id)","name":"\(g.name)","address":"\(g.address)","lat":\(base.lat + g.dLat),"lng":\(base.lng + g.dLng),
                 "rating_avg":null,"checkins_count":0,"distance_m":\(d),"source_item":"google"}
                """
            }
            return (200, "{\"items\":[\((ours + fromGoogle).joined(separator: ","))],\"source\":\"\(q.count < 3 ? "local" : "google")\"}")
        }
        if method == "POST", p == ["cafes", "from_place"] {
            guard let g = googlePlaces.first(where: { $0.id == body["place_id"] as? String }) else { return (404, #"{"error":"No encontramos ese lugar"}"#) }
            if g.name.contains("Flores") { return (422, #"{"error":"Ese lugar no es cafetería ni cervecería"}"#) }
            let id = 90 + (googlePlaces.firstIndex { $0.id == g.id } ?? 0)
            let json = """
            {"id":\(id),"kind":"\(g.kind.rawValue)","place_id":"\(g.id)","name":"\(g.name)","address":"\(g.address)","lat":\(base.lat + g.dLat),"lng":\(base.lng + g.dLng),
             "city":"tijuana","rating_avg":null,"checkins_count":0,"score":null,"distance_m":420,"rank":null,"photo_url":null,"favorited":false}
            """
            let existed = created[id] != nil
            created[id] = json
            return (existed ? 200 : 201, json)
        }
        if p.count >= 2, p[0] == "cafes", let id = Int(p[1]), let json = created[id] {
            return (200, p.count == 2 ? json : (p.last == "checkins" ? #"{"items":[],"next_before":null}"# : list([])))
        }
        if p.first == "places" {
            let near = ofKind.sorted { $0.m < $1.m }.prefix(6).map { place($0) }
            return (200, list(near + (kind == .beer ? [] : [place(spots[3], new: true)])))
        }
        if p == ["cafes", "top"] {
            // Sin lat/lng el API da Tijuana; con ubicación, la zona del usuario.
            let area = query["lat"] == nil ? "Tijuana" : cityName
            let items = spots.filter { $0.kind == (kind ?? .coffee) }.map { cafe($0.id) }
            return (200, "{\"items\":[\(items.joined(separator: ","))],\"area_name\":\"\(area)\"}")
        }
        if p == ["cafes", "map"] {
            if let lat = query["lat"].flatMap(Double.init), let lng = query["lng"].flatMap(Double.init) {
                return (200, mapAround(lat: lat, lng: lng, radius: Int(query["radius_m"] ?? "") ?? 2000, kind: kind))
            }
            return (200, list(ofKind.map { cafe($0.id) }))
        }
        if p == ["drinks", "search"] {
            let q = query["q"] ?? ""
            guard !q.isEmpty else { return (200, list([])) }
            let hits = ofKind.flatMap { c in menu(c).filter { matches($0.name, q) }.map { (c, $0) } }
                .sorted { ($0.1.avg ?? 0, $1.0.m) > ($1.1.avg ?? 0, $0.0.m) }
            return (200, list(hits.prefix(50).map { "{\"drink\":\(drink($0.1, kind: $0.0.kind)),\"cafe\":\(cafe($0.0.id).replacingOccurrences(of: "\"rank\":\($0.0.rank)", with: "\"rank\":null"))}" }))
        }
        if p == ["drinks", "suggest"] {
            let q = query["q"] ?? ""
            var counts: [String: Int] = [:]
            for c in ofKind { for d in menu(c) where q.isEmpty || matches(d.name, q) { counts[d.name, default: 0] += 1 } }
            let top = counts.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(q.isEmpty ? 8 : 10)
            return (200, list(top.map { "{\"name\":\"\($0.key)\",\"places_count\":\($0.value)}" }))
        }
        if p.count == 3, p[0] == "cafes", p[2] == "drinks" {
            let c = find(Int(p[1]) ?? 2)
            return (200, list(menu(c).map { drink($0, kind: c.kind) }))
        }
        if p.count == 3, p[0] == "cafes", p[2] == "checkins" { return (200, reviews(Int(p[1]) ?? 2)) }
        if p.count == 2, p[0] == "cafes" { return (200, cafe(Int(p[1]) ?? 2)) }
        if p == ["users", "search"] {
            let q = DrinkName.normalize(query["q"] ?? "")
            let found = people.filter { DrinkName.normalize($0.name).contains(q) || DrinkName.normalize($0.display).contains(q) }
                .sorted { ($0.name.hasPrefix(q) ? 0 : 1) < ($1.name.hasPrefix(q) ? 0 : 1) }
            return (200, list(found.prefix(Int(query["limit"] ?? "") ?? 20).map { user($0.name) }))
        }
        if p.count == 3, p[0] == "users", p[2] == "followers" || p[2] == "following" {
            let q = DrinkName.normalize(query["q"] ?? "")
            let rows = people.filter { $0.name != "rafa" && (p[2] == "followers" ? $0.followsYou : $0.following) }
                .filter { q.isEmpty || DrinkName.normalize($0.name).contains(q) || DrinkName.normalize($0.display).contains(q) }
            let items = rows.enumerated().map { user($0.element.name, followId: 900 - $0.offset) }
            return (200, "{\"items\":[\(items.joined(separator: ","))],\"next_before\":null}")
        }
        if p.count == 3, p[0] == "users", p[2] == "follower", method == "DELETE" { return (204, "") }
        if p.count == 3, p[0] == "users", p[2] == "follow" {
            let on = method == "POST"
            return (200, user(p[1]).replacingOccurrences(of: "\"following\":\(people.first { $0.name == p[1] }?.following ?? false)", with: "\"following\":\(on)"))
        }
        if p.count == 3, p[0] == "cafes" || p[0] == "drinks", p[2] == "favorite", let id = Int(p[1]) {
            let on = method == "POST"
            if p[0] == "cafes" {
                if on { favCafes.insert(id) } else { favCafes.remove(id) }
            } else if on { favDrinks.insert(id) } else { favDrinks.remove(id) }
            return (200, "{\"favorited\":\(on)}")
        }
        if p == ["me", "favorites"] {
            if UserDefaults.standard.bool(forKey: "emptyFavorites") { return (200, #"{"cafes":[],"drinks":[]}"#) }
            let cafes = favCafes.sorted().compactMap { id in spots.contains { $0.id == id } ? cafe(id) : nil }
            let drinks = spots.flatMap { c in menu(c).filter { favDrinks.contains($0.id) }.map { (c, $0) } }
                .map { "{\"drink\":\(drink($0.1, kind: $0.0.kind)),\"cafe\":\(cafe($0.0.id)),\"favorited_at\":\"2026-12-01T12:00:00Z\"}" }
            return (200, "{\"cafes\":[\(cafes.joined(separator: ","))],\"drinks\":[\(drinks.joined(separator: ","))]}")
        }
        if p.count == 3, p[0] == "checkins", p[2] == "like", let id = Int(p[1]) {
            let on = method == "POST"
            let base = likeCount(id) - (likedByMe(id) ? 1 : 0)
            return (200, "{\"liked\":\(on),\"likes_count\":\(base + (on ? 1 : 0))}")
        }
        if p.count == 3, p[0] == "checkins", p[2] == "likes", let id = Int(p[1]) {
            let names = people.map(\.name).filter { $0 != "rafa" }
            let items = (0..<min(names.count, likeCount(id))).map { user(names[$0]) }
            return (200, "{\"items\":[\(items.joined(separator: ","))],\"next_before\":null}")
        }
        if p.count == 3, p[0] == "users", p[2] == "checkins" { return (200, history) }
        if p.count >= 2, p[0] == "users" {
            let name = p[1]
            if name == "rafa" {
                return (200, #"{"id":1,"username":"rafa","display_name":"Rafael","avatar_url":null,"checkins_count":12,"cafes_count":9,"following_count":24,"followers_count":31,"private":\#(MockV10.isPrivate)}"#)
            }
            return (200, user(name))
        }
        if method == "POST", p == ["cafes"] {
            let cafe = body["cafe"] as? [String: Any] ?? [:]
            let name = cafe["name"] as? String ?? "Lugar nuevo"
            guard body["user_lat"] is Double else {
                return (422, #"{"error":"Necesitamos tu ubicación para dar de alta un lugar"}"#)
            }
            if name.localizedCaseInsensitiveContains("lejos") {
                return (422, #"{"error":"El lugar tiene que estar a menos de 300 m de ti. Ve al lugar para darlo de alta."}"#)
            }
            let lat = cafe["lat"] as? Double ?? base.lat, lng = cafe["lng"] as? Double ?? base.lng
            return (201, """
            {"id":99,"kind":"\(cafe["kind"] as? String ?? "coffee")","place_id":null,"name":"\(name)","address":null,"lat":\(lat),"lng":\(lng),
             "city":"tijuana","rating_avg":null,"checkins_count":0,"score":null,"distance_m":null,"rank":null,"photo_url":null}
            """)
        }
        if method == "POST", p == ["uploads"] {
            return (200, #"{"signed_id":"mock-signed-id","direct_upload":{"url":"https://\#(MockPhotos.host)/put/1","headers":{"Content-Type":"image/jpeg"}}}"#)
        }
        if method == "POST", p == ["checkins"] {
            return (201, "{\"checkin\":\(checkin(9, user: "rafa", rating: 4, drink: "Latte", note: nil, cafe: 2, minutesAgo: 0, photo: false)),\"cafes_count\":12}")
        }
        return (200, "{}")
    }
}
/// Fotos de ejemplo dibujadas aquí mismo (sin red): tazas y tarros sobre fondos cálidos.
enum MockPhotos {
    static let host = "mock.spotmybrew.test"

    static func url(_ id: Int, beer: Bool) -> String { "https://\(host)/photos/\(id % 8)\(beer ? "b" : "c").jpg" }

    static func jpeg(_ name: String) -> Data {
        let index = Int(name.filter(\.isNumber)) ?? 0
        return image(index, beer: name.hasSuffix("b"), size: CGSize(width: 800, height: 800)).jpegData(compressionQuality: 0.8) ?? Data()
    }

    static func image(_ index: Int, beer: Bool, size: CGSize) -> UIImage {
        let palettes: [(UInt32, UInt32)] = [(0x6B3A1F, 0x2A1A10), (0xC27A3A, 0x4A2614), (0x3D5A4A, 0x1C241E), (0x8A4B2A, 0x24140C),
                                            (0xB8862E, 0x3A2408), (0x5B3B5E, 0x1E1420), (0xD49A5A, 0x5A3418), (0x2F4A5C, 0x121C24)]
        let (top, bottom) = palettes[abs(index) % palettes.count]
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            let colors = [UIColor(Color(hex: top)).cgColor, UIColor(Color(hex: bottom)).cgColor] as CFArray
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
            cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width * 0.3, y: size.height), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            // Mesa
            UIColor(Color(hex: 0x1A120C)).withAlphaComponent(0.55).setFill()
            cg.fill(CGRect(x: 0, y: size.height * 0.68, width: size.width, height: size.height * 0.32))
            let w = min(size.width, size.height)
            let cx = size.width * (0.42 + CGFloat(index % 3) * 0.08), cy = size.height * 0.5
            if beer {
                let glass = CGRect(x: cx - w * 0.16, y: cy - w * 0.24, width: w * 0.32, height: w * 0.46)
                UIColor(Color(hex: 0xF2A93B)).setFill()
                UIBezierPath(roundedRect: glass, cornerRadius: w * 0.04).fill()
                UIColor(Color(hex: 0xFFF3DC)).setFill()
                UIBezierPath(roundedRect: CGRect(x: glass.minX - w * 0.01, y: glass.minY - w * 0.05, width: glass.width + w * 0.02, height: w * 0.1), cornerRadius: w * 0.05).fill()
                UIColor.white.withAlphaComponent(0.25).setFill()
                cg.fill(CGRect(x: glass.minX + w * 0.04, y: glass.minY + w * 0.08, width: w * 0.03, height: glass.height * 0.7))
            } else {
                UIColor(Color(hex: 0xEFE4D6)).setFill()
                UIBezierPath(ovalIn: CGRect(x: cx - w * 0.3, y: cy - w * 0.22, width: w * 0.6, height: w * 0.44)).fill()
                UIColor(Color(hex: 0x9A5A2B)).setFill()
                UIBezierPath(ovalIn: CGRect(x: cx - w * 0.23, y: cy - w * 0.16, width: w * 0.46, height: w * 0.32)).fill()
                UIColor(Color(hex: 0xF3E3CC)).setFill()
                UIBezierPath(ovalIn: CGRect(x: cx - w * 0.08, y: cy - w * 0.07, width: w * 0.16, height: w * 0.13)).fill()
            }
        }
    }
}
#endif
