import Foundation

// MARK: - Sugerencias de gente a seguir (contrato v8 §2)

struct Suggestion: Decodable, Identifiable, Hashable {
    enum Reason: String {
        case friendsOfFriends = "friends_of_friends", samePlaces = "same_places", nearby, popular
    }

    let user: User
    let rawReason: String
    var mutualsCount: Int
    var mutuals: [CheckinUser]

    var id: Int { user.id }
    var reason: Reason? { Reason(rawValue: rawReason) }

    enum CodingKeys: String, CodingKey { case user, reason, mutualsCount, mutuals }

    init(user: User, reason: String, mutualsCount: Int = 0, mutuals: [CheckinUser] = []) {
        self.user = user; self.rawReason = reason; self.mutualsCount = mutualsCount; self.mutuals = mutuals
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        user = try c.decode(LenientUser.self, forKey: .user).user
        rawReason = (try? c.decodeIfPresent(String.self, forKey: .reason)) ?? ""
        mutuals = (try? c.decodeIfPresent([CheckinUser].self, forKey: .mutuals)) ?? []
        mutualsCount = (try? c.decodeIfPresent(Int.self, forKey: .mutualsCount)) ?? mutuals.count
    }

    /// "Lo siguen @ana y 3 más" · "Calificó en lugares donde tú has estado" · "Cerca de ti" · "Popular en SpotMyBrew".
    var reasonText: String {
        switch reason {
        case .friendsOfFriends:
            let names = mutuals.compactMap(\.username).map { "@\($0)" }
            let count = max(mutualsCount, names.count)
            guard let first = names.first else { return L("Lo siguen personas que sigues") }
            if count <= 1 { return L("Lo sigue \(first)") }
            if count == 2, names.count >= 2 { return L("Lo siguen \(first) y \(names[1])") }
            return L("Lo siguen \(first) y \(count - 1) más")
        case .samePlaces: return L("Calificó en lugares donde tú has estado")
        case .nearby: return L("Cerca de ti")
        case .popular, nil: return L("Popular en SpotMyBrew")
        }
    }
}

/// El `user` de una sugerencia puede venir completo (con números) o corto (id, username, nombre, foto).
private struct LenientUser: Decodable {
    let user: User

    private enum CodingKeys: String, CodingKey {
        case id, username, displayName, avatarUrl, checkinsCount, cafesCount, followingCount, followersCount, following, blocked, followsYou
        case `private`, followStatus
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func int(_ key: CodingKeys) -> Int { (try? c.decodeIfPresent(Int.self, forKey: key)) ?? 0 }
        user = User(
            id: try c.decode(Int.self, forKey: .id),
            username: try? c.decodeIfPresent(String.self, forKey: .username),
            displayName: try? c.decodeIfPresent(String.self, forKey: .displayName),
            avatarUrl: try? c.decodeIfPresent(URL.self, forKey: .avatarUrl),
            checkinsCount: int(.checkinsCount), cafesCount: int(.cafesCount),
            followingCount: int(.followingCount), followersCount: int(.followersCount),
            following: try? c.decodeIfPresent(Bool.self, forKey: .following),
            blocked: try? c.decodeIfPresent(Bool.self, forKey: .blocked),
            followsYou: try? c.decodeIfPresent(Bool.self, forKey: .followsYou),
            private: try? c.decodeIfPresent(Bool.self, forKey: .private),
            followStatus: try? c.decodeIfPresent(String.self, forKey: .followStatus)
        )
    }
}

enum SuggestionLogic {
    /// Después de la 3.ª tarjeta; hasta arriba si sigues a menos de 3 personas.
    static func carouselIndex(following: Int?, items: Int) -> Int {
        if let following, following < 3 { return 0 }
        return min(3, items)
    }

    /// Lo que se muestra: sin descartados ni a quien ya sigues (en esta sesión), sin tu propio usuario.
    static func visible(_ items: [Suggestion], dismissed: Set<String>, me: String?) -> [Suggestion] {
        items.filter { s in
            guard let name = s.user.username, name != me else { return false }
            return !dismissed.contains(name)
        }
    }
}

extension APIClient {
    func suggestions(limit: Int = 20, near: (lat: Double, lng: Double)? = nil) async throws -> [Suggestion] {
        let res: SuggestionsPage = try await request(Self.suggestionsCall(limit: limit, near: near))
        return res.items
    }

    private struct SuggestionsPage: Decodable { let items: [Suggestion] }

    static func suggestionsCall(limit: Int, near: (lat: Double, lng: Double)?) -> Call {
        Call(method: "GET", path: "/v1/suggestions", query: [
            "limit": String(limit),
            "lat": near.map { String(format: "%.6f", $0.lat) }, "lng": near.map { String(format: "%.6f", $0.lng) },
        ])
    }

    func dismissSuggestion(_ username: String) async throws {
        try await perform(Self.dismissSuggestionCall(username))
    }

    static func dismissSuggestionCall(_ username: String) -> Call {
        Call(method: "POST", path: "/v1/suggestions/\(username)/dismiss")
    }
}

// MARK: - Invitar amigos (contrato v8 §3)

enum Invite {
    static let host = "spotmybrew.com"

    /// `invite_url` de /v1/me o, si no viene, el link armado con tu @usuario.
    static func url(_ inviteUrl: URL?, username: String?) -> URL? {
        if let inviteUrl { return inviteUrl }
        guard let username, !username.isEmpty else { return nil }
        return URL(string: "https://\(host)/i/\(username)")
    }

    /// "Únete a SpotMyBrew, yo ahí califico mi café y mi cerveza: <link>".
    static func text(_ url: URL) -> String {
        L("Únete a SpotMyBrew, yo ahí califico mi café y mi cerveza: \(url.absoluteString)")
    }
}

/// Quién te invitó (de un link `/i/<username>` abierto sin sesión). Se manda como `ref` al verificar el código.
enum InviteRef {
    private static let key = "inviteRef"
    private static let dateKey = "inviteRefAt"
    /// Como la cookie de la web: 30 días.
    static let lifetime: TimeInterval = 30 * 24 * 3600

    static func save(_ username: String, now: Date = .now, defaults: UserDefaults = .standard) {
        defaults.set(username, forKey: key)
        defaults.set(now.timeIntervalSince1970, forKey: dateKey)
    }

    static func current(now: Date = .now, defaults: UserDefaults = .standard) -> String? {
        guard let name = defaults.string(forKey: key), !name.isEmpty else { return nil }
        let at = Date(timeIntervalSince1970: defaults.double(forKey: dateKey))
        guard now.timeIntervalSince(at) < lifetime else { clear(defaults: defaults); return nil }
        return name
    }

    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
        defaults.removeObject(forKey: dateKey)
    }
}

// MARK: - Universal links

/// Lo que abre un link de spotmybrew.com (universal links): `/u/<username>`, `/i/<username>`, un lugar
/// `/cafeterias/<slug>` o una calificación `/cafeterias/<slug>?checkin=<public_id>`. Los links públicos no llevan
/// ids numéricos: el slug y el public_id se resuelven con el API (`resolve`), que también acepta los links viejos
/// con número (`/cafeterias/123`, `/checkins/123`).
enum DeepLink: Equatable {
    case user(String)
    case invite(String)
    /// public_id de la calificación (o el id de un link viejo).
    case checkin(String)
    /// slug del lugar (o el id de un link viejo).
    case cafe(String)

    init?(url: URL) {
        guard let host = url.host?.lowercased(), host == Invite.host || host == "www.\(Invite.host)" else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" && !$0.isEmpty }
        guard parts.count >= 2 else { return nil }
        let value = parts[1]
        switch parts[0].lowercased() {
        case "u":
            guard Self.validUsername(value) else { return nil }
            self = .user(value)
        case "i":
            guard Self.validUsername(value) else { return nil }
            self = .invite(value)
        case "checkins", "c":
            guard Self.validRef(value) else { return nil }
            self = .checkin(value)
        case "cafeterias":
            let checkin = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "checkin" }?.value
            if let checkin, Self.validRef(checkin) {
                self = .checkin(checkin)
            } else {
                guard Self.validRef(value) else { return nil }
                self = .cafe(value)
            }
        default:
            return nil
        }
    }

    static func validUsername(_ s: String) -> Bool {
        !s.isEmpty && s.count <= 30 && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == ".") }
    }

    /// Slug, public_id o id: letras, números, `-` y `_` (va tal cual en la ruta del API).
    static func validRef(_ s: String) -> Bool {
        !s.isEmpty && s.count <= 120 && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
    }

    /// A dónde lleva con sesión (la invitación abre el perfil de quien invitó). Lugar y calificación preguntan su
    /// id al API; nil si ya no existe.
    func resolve(api: APIClient) async -> PushTarget? {
        switch self {
        case .user(let name), .invite(let name):
            return .user(name)
        case .cafe(let ref):
            if let id = Int(ref) { return .cafe(id) }
            guard let cafe = try? await api.cafe(ref: ref) else { return nil }
            return .cafe(cafe.id)
        case .checkin(let ref):
            guard let checkin = try? await api.checkin(ref: ref) else { return nil }
            return .checkin(checkin.id, cafe: checkin.cafe.id)
        }
    }
}
