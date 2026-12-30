import CryptoKit
import Foundation

struct APIError: LocalizedError {
    let status: Int
    let message: String
    /// 404 sin `{ error }` del API (la ruta no existe en este servidor, p. ej. un endpoint que aún no se despliega).
    var routeMissing = false
    /// `code` del JSON de error (v10: `"private_account"`), si viene.
    var code: String? = nil
    var errorDescription: String? { message }

    /// v10: 403 de una cuenta privada que no sigues (sus posts, fotos, listas…).
    var isPrivateAccount: Bool { status == 403 && code == "private_account" }

    /// El error de una respuesta fuera de 2xx: el mensaje es `error` del JSON del API (ya en tu idioma).
    static func from(status: Int, data: Data) -> APIError {
        let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        let message = json?["error"] as? String
        return APIError(status: status, message: message ?? L("Algo salió mal (\(status))"), routeMissing: status == 404 && message == nil,
                        code: json?["code"] as? String)
    }
}

/// `GET /v1/checkins/:id`: el check-in tal cual (como en los feeds) o envuelto en `{ checkin }`.
struct CheckinEnvelope: Decodable {
    let checkin: Checkin

    private enum CodingKeys: String, CodingKey { case checkin }

    init(from decoder: Decoder) throws {
        if let c = try? decoder.container(keyedBy: CodingKeys.self), let wrapped = try? c.decode(Checkin.self, forKey: .checkin) {
            checkin = wrapped
        } else {
            checkin = try Checkin(from: decoder)
        }
    }
}

/// Cliente del API /v1. Un solo lugar para auth, JSON y errores.
final class APIClient {
    static let shared = APIClient()

    let baseURL: URL
    var token: String? {
        didSet { if persistsToken { Keychain.save(token, for: "token") } }
    }
    /// Con Face ID el token vive en un item protegido (SecureToken), no en el llavero normal.
    var persistsToken = true
    var onUnauthorized: (() -> Void)?

    let session = URLSession.shared
    /// Fechas con o sin milisegundos (el chat y las stories las mandan con milisegundos).
    let decoder: JSONDecoder = APIDate.decoder()
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        return e
    }()

    init() {
        let raw = Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String ?? "https://api.spotmybrew.com"
        baseURL = URL(string: raw)!
        token = Keychain.load("token")
    }

    /// Para pruebas: no lee ni escribe el llavero al crearse.
    init(baseURL: URL, token: String?) {
        self.baseURL = baseURL
        self.token = token
    }

    // MARK: - Endpoints

    func requestCode(email: String) async throws {
        try await perform("POST", "/v1/auth/code", json: ["email": email])
    }

    /// `ref` (v8): @usuario de quien te invitó; el API solo lo usa si la cuenta se crea aquí.
    func verify(email: String, code: String, ref: String? = nil) async throws -> Me {
        struct Response: Decodable { let token: String; let user: Me }
        let res: Response = try await request(Self.verifyCall(email: email, code: code, ref: ref))
        token = res.token
        return res.user
    }

    static func verifyCall(email: String, code: String, ref: String?) -> Call {
        var json: [String: Any] = ["email": email, "code": code]
        if let ref, !ref.isEmpty { json["ref"] = ref }
        return Call(method: "POST", path: "/v1/auth/verify", json: json)
    }

    func logout() async {
        try? await perform("DELETE", "/v1/auth/session")
        token = nil
    }

    func me() async throws -> Me { try await request("GET", "/v1/me") }

    /// Borra la cuenta y todo lo suyo para siempre. El API pide la palabra de confirmación.
    func deleteAccount() async throws {
        try await perform(Self.deleteAccountCall())
        token = nil
    }

    static func deleteAccountCall() -> Call {
        Call(method: "DELETE", path: "/v1/me", json: ["confirm": "ELIMINAR"])
    }

    func report(_ target: ReportTarget, reason: ReportReason, details: String?) async throws {
        try await perform(Self.reportCall(target, reason: reason, details: details))
    }

    static func reportCall(_ target: ReportTarget, reason: ReportReason, details: String?) -> Call {
        var body: [String: Any] = ["target_type": target.kind.rawValue, "target_id": target.targetId, "reason": reason.rawValue]
        let trimmed = details?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmed.isEmpty { body["details"] = String(trimmed.prefix(500)) }
        return Call(method: "POST", path: "/v1/reports", json: body)
    }

    /// Bloquear también deja de seguirse en los dos sentidos. Regresa el usuario con `blocked`.
    func block(_ username: String, _ on: Bool) async throws -> User {
        try await request(Self.blockCall(username, on))
    }

    static func blockCall(_ username: String, _ on: Bool) -> Call {
        Call(method: on ? "POST" : "DELETE", path: "/v1/users/\(username)/block")
    }

    func setUsername(_ username: String) async throws -> Me {
        try await request("PATCH", "/v1/me", json: ["username": username])
    }

    /// Amigos, o "Cerca": con ubicación `scope=nearby` (50 km); sin ella, `scope=city` (como antes).
    func feed(friends: Bool, near: (lat: Double, lng: Double)? = nil, before: Int? = nil) async throws -> Page<Checkin> {
        try await request(Self.feedCall(friends: friends, near: near, before: before))
    }

    static func feedCall(friends: Bool, near: (lat: Double, lng: Double)?, before: Int?) -> Call {
        var query: [String: String?] = ["before": before.map(String.init)]
        if friends {
            query["scope"] = "friends"
        } else if let near {
            query["scope"] = "nearby"
            query["lat"] = String(format: "%.6f", near.lat)
            query["lng"] = String(format: "%.6f", near.lng)
            query["radius_km"] = "50"
        } else {
            query["scope"] = "city"
        }
        return Call(method: "GET", path: "/v1/feed", query: query)
    }

    /// Inicio "Para ti": tuyos, de quien sigues, sus reposts y lo de 50 km a la redonda. Pagina con `cursor` opaco.
    func forYou(near: (lat: Double, lng: Double)?, cursor: String?) async throws -> FeedPage {
        try await request(Self.forYouCall(near: near, cursor: cursor))
    }

    static func forYouCall(near: (lat: Double, lng: Double)?, cursor: String?) -> Call {
        Call(method: "GET", path: "/v1/feed", query: [
            "scope": "for_you",
            "lat": near.map { String(format: "%.6f", $0.lat) },
            "lng": near.map { String(format: "%.6f", $0.lng) },
            "cursor": cursor?.isEmpty == false ? cursor : nil,
        ])
    }

    func nearby(lat: Double, lng: Double, kind: PlaceKind? = nil) async throws -> [Place] {
        let res: Items<Place> = try await request("GET", "/v1/places/nearby", query: ["lat": "\(lat)", "lng": "\(lng)", "kind": kind?.rawValue])
        return res.items
    }

    /// Nuestros lugares y, con q de 3 letras o más, los de Google Maps que no tenemos (`source_item`).
    func search(_ q: String, lat: Double?, lng: Double?, kind: PlaceKind? = nil) async throws -> [Place] {
        let res: Items<Place> = try await request(Self.placesSearchCall(q, lat: lat, lng: lng, kind: kind))
        return res.items
    }

    static func placesSearchCall(_ q: String, lat: Double?, lng: Double?, kind: PlaceKind?) -> Call {
        Call(method: "GET", path: "/v1/places/search", query: [
            "q": q.trimmingCharacters(in: .whitespaces), "lat": lat.map { "\($0)" }, "lng": lng.map { "\($0)" }, "kind": kind?.rawValue,
        ])
    }

    /// Agrega un lugar de Google Maps a SpotMyBrew (o regresa el que ya existe). No pide ubicación.
    func addFromGoogle(placeId: String) async throws -> Cafe {
        try await request(Self.fromPlaceCall(placeId))
    }

    static func fromPlaceCall(_ placeId: String) -> Call {
        Call(method: "POST", path: "/v1/cafes/from_place", json: ["place_id": placeId])
    }

    /// Alta manual. `user` es tu ubicación actual: el API exige que el lugar quede a menos de 300 m de ti.
    func addCafe(name: String, kind: PlaceKind, at spot: (lat: Double, lng: Double), user: (lat: Double, lng: Double)) async throws -> Cafe {
        try await request("POST", "/v1/cafes", json: [
            "cafe": ["name": name, "lat": spot.lat, "lng": spot.lng, "kind": kind.rawValue] as [String: Any],
            "user_lat": user.lat, "user_lng": user.lng,
        ])
    }

    /// Con `lat`/`lng` el API también regresa `distance_m`.
    func cafe(_ id: Int, lat: Double? = nil, lng: Double? = nil) async throws -> Cafe {
        try await request("GET", "/v1/cafes/\(id)", query: ["lat": lat.map { "\($0)" }, "lng": lng.map { "\($0)" }])
    }

    func cafeCheckins(_ id: Int) async throws -> Page<Checkin> { try await request("GET", "/v1/cafes/\(id)/checkins") }

    /// Ranking por tipo dentro de `radiusKm` de ti (sin ubicación, el de Tijuana). Trae `area_name`.
    func top(kind: PlaceKind, lat: Double? = nil, lng: Double? = nil, radiusKm: Int = 25) async throws -> Ranking {
        try await request(Self.topCall(kind: kind, lat: lat, lng: lng, radiusKm: radiusKm))
    }

    static func topCall(kind: PlaceKind, lat: Double?, lng: Double?, radiusKm: Int = 25) -> Call {
        let located = lat != nil && lng != nil
        return Call(method: "GET", path: "/v1/cafes/top", query: [
            "kind": kind.rawValue, "lat": lat.map { "\($0)" }, "lng": lng.map { "\($0)" },
            "radius_km": located ? String(min(100, max(1, radiusKm))) : nil,
        ])
    }

    /// Lugares calificados de la ciudad (los dos tipos sin `kind`), en orden de score. Público.
    func map(kind: PlaceKind? = nil) async throws -> [Cafe] {
        let res: Items<Cafe> = try await request("GET", "/v1/cafes/map", query: ["kind": kind?.rawValue])
        return res.items
    }

    /// Todos los lugares (aunque no tengan calificaciones) a `radius` de un punto, más cercanos primero.
    func map(lat: Double, lng: Double, radius: Int, kind: PlaceKind?) async throws -> MapResult {
        try await request(Self.mapCall(lat: lat, lng: lng, radius: radius, kind: kind))
    }

    static func mapCall(lat: Double, lng: Double, radius: Int, kind: PlaceKind?) -> Call {
        Call(method: "GET", path: "/v1/cafes/map", query: [
            "lat": String(format: "%.6f", lat), "lng": String(format: "%.6f", lng),
            "radius_m": String(min(20000, max(100, radius))), "kind": kind?.rawValue,
        ])
    }

    // MARK: Bebidas

    /// El menú del lugar, lo más pedido primero.
    func cafeDrinks(_ id: Int) async throws -> [Drink] {
        let res: Items<Drink> = try await request("GET", "/v1/cafes/\(id)/drinks")
        return res.items
    }

    /// Autocompletar: nombres distintos en todos los lugares (máx. 10).
    func suggestDrinks(_ q: String, kind: PlaceKind?) async throws -> [DrinkSuggestion] {
        let res: Items<DrinkSuggestion> = try await request("GET", "/v1/drinks/suggest", query: ["q": q, "kind": kind?.rawValue])
        return res.items
    }

    /// "¿Dónde hay Honey Cinnamon Latte?". Con `lat`/`lng` desempata por distancia y regresa `distance_m`.
    func searchDrinks(_ q: String, kind: PlaceKind?, lat: Double?, lng: Double?) async throws -> [DrinkHit] {
        let res: Items<DrinkHit> = try await request("GET", "/v1/drinks/search", query: [
            "q": q, "kind": kind?.rawValue, "lat": lat.map { "\($0)" }, "lng": lng.map { "\($0)" },
        ])
        return res.items
    }

    func user(_ username: String) async throws -> User { try await request("GET", "/v1/users/\(username)") }

    /// Sus calificaciones y (API v6) sus reposts mezclados por fecha. Con `next_cursor` se pagina con `cursor`;
    /// en el API viejo, con `before`.
    func userCheckins(_ username: String, before: Int? = nil, cursor: String? = nil) async throws -> Page<Checkin> {
        try await request(Self.userCheckinsCall(username, before: before, cursor: cursor))
    }

    static func userCheckinsCall(_ username: String, before: Int?, cursor: String?) -> Call {
        Call(method: "GET", path: "/v1/users/\(username)/checkins", query: [
            "cursor": cursor, "before": cursor == nil ? before.map(String.init) : nil,
        ])
    }

    /// v10: a una cuenta privada que no sigues, seguir manda solicitud (`status: "requested"`); DELETE cancela la
    /// solicitud o deja de seguir.
    func follow(_ username: String, _ on: Bool) async throws -> FollowResult {
        try await request(Self.followCall(username, on))
    }

    static func followCall(_ username: String, _ on: Bool) -> Call {
        Call(method: on ? "POST" : "DELETE", path: "/v1/users/\(username)/follow")
    }

    // MARK: v10: cuenta privada y bloqueados

    /// `PATCH /v1/me { private }`. Al volverla pública el API aprueba las solicitudes pendientes.
    func setPrivate(_ on: Bool) async throws -> Me {
        try await request(Self.privateCall(on))
    }

    static func privateCall(_ on: Bool) -> Call {
        Call(method: "PATCH", path: "/v1/me", json: ["private": on])
    }

    func followRequests(before: Int? = nil) async throws -> Page<FollowRequest> {
        try await request(Self.followRequestsCall(before: before))
    }

    static func followRequestsCall(before: Int?) -> Call {
        Call(method: "GET", path: "/v1/me/follow_requests", query: ["before": before.map(String.init)])
    }

    /// Aceptar (crea el follow) o rechazar (sin avisar) una solicitud.
    func answerFollowRequest(_ id: Int, approve: Bool) async throws {
        try await perform(Self.answerFollowRequestCall(id, approve: approve))
    }

    static func answerFollowRequestCall(_ id: Int, approve: Bool) -> Call {
        Call(method: "POST", path: "/v1/me/follow_requests/\(id)/\(approve ? "approve" : "decline")")
    }

    /// Cuentas que bloqueaste, 30 por página (`before` = `next_before`).
    func blocks(before: Int? = nil) async throws -> Page<BlockedAccount> {
        try await request(Self.blocksCall(before: before))
    }

    static func blocksCall(before: Int?) -> Call {
        Call(method: "GET", path: "/v1/me/blocks", query: ["before": before.map(String.init)])
    }

    // MARK: Personas

    /// v11: autocompletado de @menciones (personas y lugares).
    func mentionSuggestions(_ q: String) async throws -> [MentionSuggestion] {
        let res: MentionSuggestions = try await request("GET", "/v1/mentions/suggestions", query: ["q": q])
        return res.items
    }

    func searchUsers(_ q: String, limit: Int = 20) async throws -> [User] {
        let res: Items<User> = try await request("GET", "/v1/users/search", query: ["q": q, "limit": String(limit)])
        return res.items
    }

    /// Seguidores o seguidos de alguien, 30 por página (`before` = follow_id). `q` filtra dentro de la lista.
    func follows(_ username: String, _ list: FollowList, q: String?, before: Int?) async throws -> Page<User> {
        try await request(Self.followsCall(username, list, q: q, before: before))
    }

    static func followsCall(_ username: String, _ list: FollowList, q: String?, before: Int?) -> Call {
        let trimmed = q?.trimmingCharacters(in: .whitespaces)
        return Call(method: "GET", path: "/v1/users/\(username)/\(list.rawValue)", query: [
            "q": trimmed?.isEmpty == false ? trimmed : nil, "before": before.map(String.init),
        ])
    }

    /// Quita a esa persona de MIS seguidores.
    func removeFollower(_ username: String) async throws {
        try await perform("DELETE", "/v1/users/\(username)/follower")
    }

    // MARK: Favoritos

    enum Favoritable: Hashable {
        case cafe(Int), drink(Int)
        var path: String {
            switch self {
            case .cafe(let id): "/v1/cafes/\(id)/favorite"
            case .drink(let id): "/v1/drinks/\(id)/favorite"
            }
        }
    }

    func favorite(_ item: Favoritable, _ on: Bool) async throws -> Bool {
        struct Response: Decodable { let favorited: Bool }
        let res: Response = try await request(Self.favoriteCall(item, on))
        return res.favorited
    }

    static func favoriteCall(_ item: Favoritable, _ on: Bool) -> Call {
        Call(method: on ? "POST" : "DELETE", path: item.path)
    }

    /// Mis favoritos (lugares y bebidas, los primeros 30 de cada uno). Con `lat`/`lng` trae distancias.
    func favorites(lat: Double?, lng: Double?) async throws -> Favorites {
        try await request("GET", "/v1/me/favorites", query: ["lat": lat.map { "\($0)" }, "lng": lng.map { "\($0)" }])
    }

    // MARK: Likes

    func like(_ checkinId: Int, _ on: Bool) async throws -> LikeResult {
        try await request(Self.likeCall(checkinId, on))
    }

    static func likeCall(_ checkinId: Int, _ on: Bool) -> Call {
        Call(method: on ? "POST" : "DELETE", path: "/v1/checkins/\(checkinId)/like")
    }

    /// Quién le dio like a una calificación, más recientes primero.
    func likes(_ checkinId: Int, before: Int? = nil) async throws -> Page<User> {
        try await request("GET", "/v1/checkins/\(checkinId)/likes", query: ["before": before.map(String.init)])
    }

    /// Una calificación (la misma forma que en los feeds). 404 si ya no existe, está bloqueada o su autor fue baneado.
    func checkin(_ id: Int) async throws -> Checkin {
        let envelope: CheckinEnvelope = try await request(Self.checkinCall(id))
        return envelope.checkin
    }

    static func checkinCall(_ id: Int) -> Call {
        Call(method: "GET", path: "/v1/checkins/\(id)")
    }

    /// Links públicos: el API acepta el slug del lugar o el public_id de la calificación (o el id numérico).
    func cafe(ref: String) async throws -> Cafe {
        try await request("GET", "/v1/cafes/\(Self.pathSegment(ref))")
    }

    func checkin(ref: String) async throws -> Checkin {
        let envelope: CheckinEnvelope = try await request(Call(method: "GET", path: "/v1/checkins/\(Self.pathSegment(ref))"))
        return envelope.checkin
    }

    static func pathSegment(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_"))) ?? s
    }

    // MARK: Comentarios y reposts

    /// Una página de comentarios (más viejos primero dentro de la página); `before` trae los anteriores.
    func comments(_ checkinId: Int, before: Int? = nil) async throws -> Page<Comment> {
        try await request(Self.commentsCall(checkinId, before: before))
    }

    static func commentsCall(_ checkinId: Int, before: Int?) -> Call {
        Call(method: "GET", path: "/v1/checkins/\(checkinId)/comments", query: ["before": before.map(String.init)])
    }

    func addComment(_ checkinId: Int, body: String) async throws -> Comment {
        try await request(Self.addCommentCall(checkinId, body: body))
    }

    static func addCommentCall(_ checkinId: Int, body: String) -> Call {
        Call(method: "POST", path: "/v1/checkins/\(checkinId)/comments", json: ["body": String(body.trimmingCharacters(in: .whitespacesAndNewlines).prefix(500))])
    }

    /// v12: cambiar el texto de un comentario tuyo.
    func editComment(_ id: Int, body: String) async throws -> Comment {
        try await request(Self.editCommentCall(id, body: body))
    }

    static func editCommentCall(_ id: Int, body: String) -> Call {
        Call(method: "PATCH", path: "/v1/comments/\(id)", json: ["body": String(body.trimmingCharacters(in: .whitespacesAndNewlines).prefix(500))])
    }

    func deleteComment(_ id: Int) async throws {
        try await perform("DELETE", "/v1/comments/\(id)")
    }

    func repost(_ checkinId: Int, _ on: Bool) async throws -> RepostResult {
        try await request(Self.repostCall(checkinId, on))
    }

    static func repostCall(_ checkinId: Int, _ on: Bool) -> Call {
        Call(method: on ? "POST" : "DELETE", path: "/v1/checkins/\(checkinId)/repost")
    }

    // MARK: Configuración

    func settings() async throws -> UserSettings { try await request("GET", "/v1/me/settings") }

    /// PATCH parcial: solo las llaves que cambian.
    func updateSettings(_ changes: SettingsChange) async throws -> UserSettings {
        try await request(Self.settingsCall(changes))
    }

    /// Lo que se manda en PATCH /v1/me/settings.
    enum SettingsChange: Equatable {
        case locale(AppLanguage)
        case commentsEnabled(Bool)
        case push(PushPrefs.Kind, Bool)
        /// v9: `push.nearby` (Lugares cerca de ti).
        case nearby(Bool)
    }

    static func settingsCall(_ change: SettingsChange) -> Call {
        let json: [String: Any] = switch change {
        case .locale(let lang): ["locale": lang.rawValue]
        case .commentsEnabled(let on): ["comments_enabled": on]
        case .push(let kind, let on): ["push": [kind.rawValue: on]]
        case .nearby(let on): ["push": ["nearby": on]]
        }
        return Call(method: "PATCH", path: "/v1/me/settings", json: json)
    }

    // MARK: Push

    /// Registra (o actualiza) este dispositivo para recibir push.
    func registerDevice(_ device: DeviceRegistration) async throws {
        try await perform(Self.registerDeviceCall(device))
    }

    static func registerDeviceCall(_ device: DeviceRegistration) -> Call {
        Call(method: "POST", path: "/v1/devices", json: [
            "token": device.token, "platform": "ios", "environment": device.environment,
            "app_version": device.appVersion, "locale": device.locale,
        ])
    }

    func unregisterDevice(token: String) async throws {
        try await perform(Self.unregisterDeviceCall(token: token))
    }

    static func unregisterDeviceCall(token: String) -> Call {
        Call(method: "DELETE", path: "/v1/devices/\(token)")
    }

    // MARK: Avisos

    func notifications(before: Int? = nil) async throws -> NotificationsPage {
        try await request("GET", "/v1/notifications", query: ["before": before.map(String.init)])
    }

    func unreadCount() async throws -> Int {
        struct Response: Decodable { let unreadCount: Int }
        let res: Response = try await request("GET", "/v1/notifications/unread_count")
        return res.unreadCount
    }

    /// Marca como leídas (`ids` nil = todas). Regresa cuántas quedan sin leer.
    func markRead(_ ids: [Int]?) async throws -> Int {
        struct Response: Decodable { let unreadCount: Int }
        let res: Response = try await request(Self.markReadCall(ids))
        return res.unreadCount
    }

    static func markReadCall(_ ids: [Int]?) -> Call {
        Call(method: "POST", path: "/v1/notifications/read", json: ids.map { ["ids": $0] })
    }

    /// v12: borra un aviso tuyo. Regresa cuántos quedan sin leer.
    func deleteNotification(_ id: Int) async throws -> Int {
        struct Response: Decodable { let unreadCount: Int }
        let res: Response = try await request("DELETE", "/v1/notifications/\(id)")
        return res.unreadCount
    }

    /// v12: borra todos tus avisos hasta `upTo` (los que lleguen mientras tanto se quedan).
    func deleteNotifications(upTo id: Int) async throws -> Int {
        struct Response: Decodable { let unreadCount: Int }
        let res: Response = try await request("DELETE", "/v1/notifications", query: ["up_to": String(id)])
        return res.unreadCount
    }

    /// `photoIds`: los signed_id de fotos ya subidas con `upload(jpeg:progress:)`; la primera es la portada.
    func createCheckin(target: RateTarget, rating: Double, drink: String?, note: String?, photoIds: [String]) async throws -> CheckinResult {
        var body: [String: Any] = ["rating": rating]
        if let id = target.cafeId { body["cafe_id"] = id } else if let place = target.placeId { body["place_id"] = place }
        if let drink { body["drink"] = drink }
        if let note, !note.isEmpty { body["note"] = note }
        // `photo` es para un API que todavía no conoce `photos`.
        if let cover = photoIds.first { body["photo"] = cover; body["photos"] = photoIds }
        return try await request("POST", "/v1/checkins", json: body)
    }

    /// v12: edita una calificación tuya. `photos`: `id` de las que se quedan y signed_id de las nuevas; nil = no tocarlas.
    func updateCheckin(_ id: Int, rating: Double, drink: String, note: String, photos: [String]?) async throws -> Checkin {
        let envelope: CheckinEnvelope = try await request(Self.updateCheckinCall(id, rating: rating, drink: drink, note: note, photos: photos))
        return envelope.checkin
    }

    static func updateCheckinCall(_ id: Int, rating: Double, drink: String, note: String, photos: [String]?) -> Call {
        var json: [String: Any] = ["rating": rating, "drink": drink, "note": note]
        if let photos { json["photos"] = photos }
        return Call(method: "PATCH", path: "/v1/checkins/\(id)", json: json)
    }

    /// Sube la foto directo a R2 (direct upload de Active Storage) y regresa el signed_id.
    /// `progress` va de 0 a 1 mientras se manda el archivo.
    func upload(jpeg: Data, progress: (@Sendable (Double) -> Void)? = nil) async throws -> String {
        try await upload(UploadFile(jpeg: jpeg), progress: progress)
    }

    /// Lo que se sube a R2: foto JPEG o video MP4 (v7: solo stories y mensajes aceptan video).
    struct UploadFile {
        let data: Data
        let filename: String
        let contentType: String

        init(jpeg: Data) { data = jpeg; filename = "foto.jpg"; contentType = "image/jpeg" }
        init(mp4: Data) { data = mp4; filename = "video.mp4"; contentType = "video/mp4" }

        /// `blob` de POST /v1/uploads (checksum = MD5 en base64).
        var blob: [String: Any] {
            ["filename": filename, "byte_size": data.count, "checksum": Data(Insecure.MD5.hash(data: data)).base64EncodedString(), "content_type": contentType]
        }
    }

    static func uploadCall(_ file: UploadFile) -> Call {
        Call(method: "POST", path: "/v1/uploads", json: ["blob": file.blob])
    }

    func upload(_ file: UploadFile, progress: (@Sendable (Double) -> Void)? = nil) async throws -> String {
        struct Direct: Decodable { let url: URL; let headers: [String: String] }
        struct Response: Decodable { let signedId: String; let directUpload: Direct }

        let res: Response = try await request(Self.uploadCall(file))

        var put = URLRequest(url: res.directUpload.url)
        put.httpMethod = "PUT"
        res.directUpload.headers.forEach { put.setValue($0.value, forHTTPHeaderField: $0.key) }
        let (_, response) = try await session.upload(for: put, from: file.data, delegate: UploadProgress(progress))
        guard (response as? HTTPURLResponse)?.statusCode ?? 500 < 300 else {
            throw APIError(status: 500, message: file.contentType.hasPrefix("video") ? L("No se pudo subir el video") : L("No se pudo subir la foto"))
        }
        progress?(1)
        return res.signedId
    }

    private final class UploadProgress: NSObject, URLSessionTaskDelegate {
        let onProgress: (@Sendable (Double) -> Void)?
        init(_ onProgress: (@Sendable (Double) -> Void)?) { self.onProgress = onProgress }

        func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64, totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
            guard totalBytesExpectedToSend > 0 else { return }
            onProgress?(Double(totalBytesSent) / Double(totalBytesExpectedToSend))
        }
    }

    // MARK: Foto de perfil

    /// `signedId` de una foto ya subida con `upload(jpeg:)`; nil quita la foto.
    func setAvatar(_ signedId: String?) async throws -> Me {
        try await request(Self.avatarCall(signedId))
    }

    static func avatarCall(_ signedId: String?) -> Call {
        Call(method: "PATCH", path: "/v1/me", json: ["avatar": signedId ?? NSNull()])
    }

    // MARK: Dueños

    func claim(cafe id: Int, _ form: ClaimForm) async throws -> Claim {
        try await request(Self.claimCall(cafe: id, form))
    }

    static func claimCall(cafe id: Int, _ form: ClaimForm) -> Call {
        Call(method: "POST", path: "/v1/cafes/\(id)/claim", json: form.json)
    }

    /// Quien puede editar el lugar (`can_edit`): nombre, dirección, descripción, web, Instagram y teléfono.
    func updateCafe(_ id: Int, _ edit: CafeEdit) async throws -> Cafe {
        try await request(Self.updateCafeCall(id, edit))
    }

    static func updateCafeCall(_ id: Int, _ edit: CafeEdit) -> Call {
        Call(method: "PATCH", path: "/v1/cafes/\(id)", json: edit.ownerJSON)
    }

    // MARK: Admin

    func adminSummary() async throws -> AdminSummary { try await request("GET", "/v1/admin/summary") }

    func adminReports(reviewed: Bool, before: Int? = nil) async throws -> AdminPage<AdminReport> {
        try await request(Self.adminReportsCall(reviewed: reviewed, before: before))
    }

    static func adminReportsCall(reviewed: Bool, before: Int?) -> Call {
        Call(method: "GET", path: "/v1/admin/reports", query: ["status": reviewed ? "reviewed" : "open", "before": before.map(String.init)])
    }

    func reviewReport(_ id: Int, _ action: ReportAction) async throws {
        try await perform(Self.reviewReportCall(id, action))
    }

    static func reviewReportCall(_ id: Int, _ action: ReportAction) -> Call {
        Call(method: "POST", path: "/v1/admin/reports/\(id)/review", json: ["action": action.rawValue])
    }

    func adminDeleteCheckin(_ id: Int) async throws {
        try await perform("DELETE", "/v1/admin/checkins/\(id)")
    }

    func adminDeleteCafe(_ id: Int) async throws {
        try await perform("DELETE", "/v1/admin/cafes/\(id)")
    }

    func adminUpdateCafe(_ id: Int, _ edit: CafeEdit) async throws -> Cafe {
        try await request(Self.adminUpdateCafeCall(id, edit))
    }

    static func adminUpdateCafeCall(_ id: Int, _ edit: CafeEdit) -> Call {
        Call(method: "PATCH", path: "/v1/admin/cafes/\(id)", json: edit.adminJSON)
    }

    func adminUsers(q: String?, before: Int? = nil) async throws -> AdminPage<AdminUser> {
        try await request(Self.adminUsersCall(q: q, before: before))
    }

    static func adminUsersCall(q: String?, before: Int?) -> Call {
        let trimmed = q?.trimmingCharacters(in: .whitespaces)
        return Call(method: "GET", path: "/v1/admin/users", query: [
            "q": trimmed?.isEmpty == false ? trimmed : nil, "before": before.map(String.init),
        ])
    }

    func ban(_ username: String, _ on: Bool) async throws {
        try await perform(Self.banCall(username, on))
    }

    static func banCall(_ username: String, _ on: Bool) -> Call {
        Call(method: on ? "POST" : "DELETE", path: "/v1/admin/users/\(username)/ban")
    }

    func adminDeleteUser(_ username: String) async throws {
        try await perform("DELETE", "/v1/admin/users/\(username)")
    }

    func adminClaims(_ status: ClaimStatus, before: Int? = nil) async throws -> AdminPage<Claim> {
        try await request("GET", "/v1/admin/claims", query: ["status": status.rawValue, "before": before.map(String.init)])
    }

    func reviewClaim(_ id: Int, approve: Bool, reason: String? = nil) async throws -> Claim {
        try await request(Self.reviewClaimCall(id, approve: approve, reason: reason))
    }

    static func reviewClaimCall(_ id: Int, approve: Bool, reason: String?) -> Call {
        if approve { return Call(method: "POST", path: "/v1/admin/claims/\(id)/approve") }
        let trimmed = reason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return Call(method: "POST", path: "/v1/admin/claims/\(id)/reject", json: trimmed.isEmpty ? [:] : ["reason": trimmed])
    }

    // MARK: - Transporte

    private struct Empty: Decodable {}

    /// Una llamada al API sin mandar: método, ruta, query y cuerpo JSON.
    struct Call {
        let method: String
        let path: String
        var query: [String: String?] = [:]
        var json: [String: Any]?
    }

    private func perform(_ method: String, _ path: String, json: [String: Any]? = nil) async throws {
        try await perform(Call(method: method, path: path, json: json))
    }

    func perform(_ call: Call) async throws {
        let _: Empty = try await request(call)
    }

    private func request<T: Decodable>(_ method: String, _ path: String, query: [String: String?] = [:], json: [String: Any]? = nil) async throws -> T {
        try await request(Call(method: method, path: path, query: query, json: json))
    }

    /// Idioma que mandamos en `Accept-Language` (el de la app, no necesariamente el del sistema).
    var acceptLanguage: String { (languageOverride ?? LanguageStore.shared.current).rawValue }
    /// Para pruebas.
    var languageOverride: AppLanguage?

    /// Arma el URLRequest (con el token si hay sesión).
    func makeRequest(_ call: Call) throws -> URLRequest {
        var components = URLComponents(url: baseURL.appendingPathComponent(call.path), resolvingAgainstBaseURL: false)!
        let items = call.query.compactMap { key, value in value.map { URLQueryItem(name: key, value: $0) } }
        if !items.isEmpty { components.queryItems = items }

        var req = URLRequest(url: components.url!)
        req.httpMethod = call.method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        // El API contesta errores y textos en el idioma de la app.
        req.setValue(acceptLanguage, forHTTPHeaderField: "Accept-Language")
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let json = call.json {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: json)
        }
        return req
    }

    func request<T: Decodable>(_ call: Call) async throws -> T {
        let path = call.path
        let req = try makeRequest(call)
        let (data, response) = try await session.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0

        if status == 401, token != nil, !path.hasPrefix("/v1/auth") {
            token = nil
            let handler = onUnauthorized
            await MainActor.run { handler?() }
        }
        guard (200..<300).contains(status) else {
            throw APIError.from(status: status, data: data)
        }
        return try decoder.decode(T.self, from: data.isEmpty ? Data("{}".utf8) : data)
    }
}
