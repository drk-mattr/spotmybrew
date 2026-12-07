#if DEBUG
import Foundation

/// Datos de ejemplo del contrato v10 (cuenta privada, solicitudes, bloqueados) para `-mock YES`.
///
/// - `-privateAccount YES`: tu cuenta es privada con 2 solicitudes (@misa, @andres); `-pending 0` cambia el número.
/// - `-screen requests` abre Solicitudes; `-screen blocked` abre Cuentas bloqueadas (`-emptyBlocks YES` sin nadie).
/// - `-screen user -user sofi`: cuenta privada que no sigues (candado). @luis es privada y sí la sigues; @dani es
///   privada y ya le mandaste solicitud ("Solicitado"). `-forbidden YES` finge que el perfil no trae `locked` pero
///   sus posts contestan 403 `private_account`.
/// - `-screen notifications` trae un `follow_request` (@misa) y un `follow_accepted` (@luis).
/// - `-screen conversation -conversation 3`: un post compartido que no puedes ver ("Post no disponible").
enum MockV10 {
    static var isPrivate = UserDefaults.standard.bool(forKey: "privateAccount")
    /// Solicitudes pendientes de ejemplo (id fijo → @usuario).
    static var pending: [(id: Int, name: String)] = {
        let n = UserDefaults.standard.object(forKey: "pending") == nil ? 2 : UserDefaults.standard.integer(forKey: "pending")
        return Array([(70, "misa"), (71, "andres"), (72, "anahi")].prefix(max(0, n)))
    }()
    static var blocked: [String] = UserDefaults.standard.bool(forKey: "emptyBlocks") ? [] : ["pau", "anahi"]

    /// Cuentas privadas de ejemplo y tu relación con ellas.
    static let privateUsers: [String: FollowStatus] = ["sofi": .none, "luis": .following, "dani": .requested]
    static var requested: Set<String> = ["dani"]

    @MainActor
    static func configure(_ screen: String, app: AppState) -> Bool {
        switch screen {
        case "requests":
            app.tab = .inicio
            app.inicioPath.append(Route.notifications)
            app.inicioPath.append(Route.followRequests)
        case "blocked":
            app.tab = .perfil
            app.perfilPath.append(Route.settings)
            app.perfilPath.append(Route.blockedAccounts)
        default:
            return false
        }
        return true
    }

    /// Lo que va en /v1/me además de lo de v8.
    static var meExtras: String { ",\"private\":\(isPrivate),\"pending_follow_requests\":\(isPrivate ? pending.count : 0)" }

    /// `private`, `follow_status` y `locked` del user JSON de ejemplo.
    static func userExtras(_ name: String) -> String {
        guard name != "rafa" else { return ",\"private\":\(isPrivate)" }
        guard let base = privateUsers[name] else { return ",\"private\":false,\"follow_status\":\"none\",\"locked\":false" }
        let status: FollowStatus = base == .following ? .following : requested.contains(name) ? .requested : .none
        let locked = status != .following && !UserDefaults.standard.bool(forKey: "forbidden")
        return ",\"private\":true,\"follow_status\":\"\(status.rawValue)\",\"locked\":\(locked)"
    }

    static func isLockedForMe(_ name: String) -> Bool {
        guard let base = privateUsers[name] else { return false }
        return base != .following
    }

    static func response(method: String, path p: [String], query: [String: String], body: [String: Any]) -> (Int, String)? {
        if p == ["me"], method == "PATCH", let on = body["private"] as? Bool {
            isPrivate = on
            if !on { pending = [] }
            return (200, #"{"id":1,"email":"rafa@correo.com","username":"rafa","display_name":"Rafael","needs_username":false,"following_count":24\#(meExtras)}"#)
        }
        if p == ["me", "follow_requests"], method == "GET" {
            let items = pending.enumerated().map { i, r in
                #"{"id":\#(r.id),"user":\#(MockData.user(r.name)),"created_at":"\#(ISO8601DateFormatter().string(from: Date().addingTimeInterval(Double(-(i + 1) * 3600))))"}"#
            }
            return (200, "{\"items\":[\(items.joined(separator: ","))],\"next_before\":null}")
        }
        if p.count == 4, p[0] == "me", p[1] == "follow_requests", let id = Int(p[2]), method == "POST" {
            pending.removeAll { $0.id == id }
            return (200, #"{"ok":true}"#)
        }
        if p == ["me", "blocks"], method == "GET" {
            let items = blocked.map { #"{"user":\#(MockData.user($0)),"blocked_at":"2026-12-01T12:00:00Z"}"# }
            return (200, "{\"items\":[\(items.joined(separator: ","))],\"next_before\":null}")
        }
        if p.count == 3, p[0] == "users", p[2] == "block", method == "DELETE" {
            blocked.removeAll { $0 == p[1] }
            return nil
        }
        if p.count == 3, p[0] == "users", p[2] == "follow", privateUsers[p[1]] != nil {
            let name = p[1]
            if method == "POST" { requested.insert(name) } else { requested.remove(name) }
            let status = privateUsers[name] == .following ? (method == "POST" ? "following" : "none") : (method == "POST" ? "requested" : "none")
            return (200, String(MockData.user(name).dropLast()) + ",\"status\":\"\(status)\"}")
        }
        if p.count == 3, p[0] == "users", isLockedForMe(p[1]),
           ["checkins", "photos", "favorites", "followers", "following", "stories", "highlights"].contains(p[2]) {
            return (403, #"{"error":"Esta cuenta es privada","code":"private_account"}"#)
        }
        return nil
    }

    /// Avisos v10 (van arriba de la lista de ejemplo).
    static func notifications(at: (Double) -> String) -> [String] {
        [
            #"{"id":60,"kind":"follow_request","created_at":"\#(at(2))","read":false,"actor":\#(MockData.user("misa")),"subject":null,"follow_request_id":70}"#,
            #"{"id":61,"kind":"follow_accepted","created_at":"\#(at(15))","read":true,"actor":\#(MockData.user("luis")),"subject":null}"#,
        ]
    }

    /// Un post compartido que ya no puedes ver (cuenta privada).
    static var unavailableMessage: String {
        let at = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-60 * 80))
        return #"{"id":31,"conversation_id":3,"kind":"checkin","body":"Mira este lugar","checkin":null,"checkin_unavailable":true,"user":{"id":210,"username":"pau","display_name":"Paulina Soto","avatar_url":null},"created_at":"\#(at)","deleted":false}"#
    }
}
#endif
