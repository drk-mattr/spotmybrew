import Foundation

/// v10: respuesta de `POST/DELETE /v1/users/:username/follow`: el usuario como antes, más `status`
/// (`"following"` o `"requested"` al seguir; `"none"` al dejar de seguir o cancelar la solicitud).
struct FollowResult: Decodable, Hashable {
    var status: String? = nil
    var following: Bool? = nil
    var followStatus: String? = nil

    /// `status` manda; si no viene (API viejo), `follow_status` o `following`.
    func resolved(requested on: Bool) -> FollowStatus {
        if let s = FollowStatus(rawValue: status ?? followStatus ?? "") { return s }
        if let following { return following ? .following : .none }
        return on ? .following : .none
    }
}

/// v10: una solicitud para seguir tu cuenta privada (`GET /v1/me/follow_requests`).
struct FollowRequest: Codable, Identifiable, Hashable {
    let id: Int
    let user: User
    var createdAt: Date? = nil
}

/// v10: una cuenta que bloqueaste (`GET /v1/me/blocks`).
struct BlockedAccount: Codable, Hashable, Identifiable {
    let user: User
    var blockedAt: Date? = nil
    var id: Int { user.id }
}

/// v10: textos de cuenta privada y bloqueos (los mismos en el perfil, la lista y Configuración).
enum PrivacyCopy {
    static var privateDetail: String {
        L("Solo tus seguidores aprobados ven tus posts, fotos y stories. Tus calificaciones siguen contando para el promedio de los lugares, sin tu nombre.")
    }

    /// Al apagar "Cuenta privada" con solicitudes pendientes.
    static func approveAll(_ n: Int) -> String {
        n == 1 ? L("Se aprobará 1 solicitud pendiente.") : L("Se aprobarán \(n) solicitudes pendientes.")
    }

    static func blockTitle(_ handle: String) -> String { L("¿Bloquear a \(handle)?") }

    static func blockMessage(_ handle: String) -> String { L("\(handle) no podrá ver tu perfil ni escribirte. No le avisamos.") }

    static var lockedTitle: String { L("Esta cuenta es privada") }
    static var lockedDetail: String { L("Síguela para ver sus posts") }

    /// "Solicitudes (3)" arriba de los avisos.
    static func requestsEntry(_ n: Int) -> String { L("Solicitudes (\(n))") }
}

/// v10: lo que se pinta en el botón de seguir para cada estado.
enum FollowButtonState: Equatable {
    case follow, followBack, requested, following

    init(status: FollowStatus, followBack: Bool) {
        switch status {
        case .following: self = .following
        case .requested: self = .requested
        case .none: self = followBack ? .followBack : .follow
        }
    }

    var title: String {
        switch self {
        case .follow: L("Seguir")
        case .followBack: L("Seguir también")
        case .requested: L("Solicitado")
        case .following: L("Siguiendo")
        }
    }

    /// Relleno naranja solo para seguir; "Solicitado" y "Siguiendo" van con contorno.
    var filled: Bool { self == .follow || self == .followBack }
}
