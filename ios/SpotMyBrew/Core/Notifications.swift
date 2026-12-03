import Foundation

/// Un aviso de /v1/notifications. Los `kind` que no conocemos se ignoran (no se muestran).
struct AppNotification: Decodable, Identifiable, Hashable {
    enum Kind: String { case follow, like, claim }

    /// Lo que originó el aviso. En `like`, la calificación; en `claim`, el lugar (`name`, `kind`, `status`).
    struct Subject: Decodable, Hashable {
        let type: String
        let id: Int
        var cafe: CheckinCafe? = nil
        var drink: String? = nil
        var rating: Double? = nil
        var photoUrl: URL? = nil
        var name: String? = nil
        var kind: String? = nil
        var status: String? = nil

        var placeKind: PlaceKind? { kind.flatMap(PlaceKind.init(rawValue:)) }
    }

    let id: Int
    let rawKind: String
    let createdAt: Date
    var read: Bool
    let actor: User?
    let subject: Subject?

    enum CodingKeys: String, CodingKey { case id, kind, createdAt, read, actor, subject }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        rawKind = try c.decode(String.self, forKey: .kind)
        createdAt = (try? c.decode(Date.self, forKey: .createdAt)) ?? .now
        read = (try? c.decode(Bool.self, forKey: .read)) ?? true
        // Lo demás puede cambiar de forma en kinds futuros: si no se entiende, el aviso se descarta en `known`.
        actor = try? c.decodeIfPresent(User.self, forKey: .actor)
        subject = try? c.decodeIfPresent(Subject.self, forKey: .subject)
    }

    var kind: Kind? { Kind(rawValue: rawKind) }

    /// Solo los que sabemos pintar.
    var isDisplayable: Bool {
        guard let kind else { return false }
        switch kind {
        case .follow: return actor?.username != nil
        case .like: return actor?.username != nil && subject?.cafe != nil
        // El de reclamo no trae quién: es del equipo de SpotMyBrew.
        case .claim: return subject?.type == "cafe" && subject?.name != nil && claimApproved != nil
        }
    }

    /// En `claim`: true si quedó aprobado, false si se rechazó, nil si es otro estado.
    var claimApproved: Bool? {
        switch subject?.status {
        case "approved": true
        case "rejected": false
        default: nil
        }
    }

    /// El texto después del @usuario: "te empezó a seguir", "le dio like a tu calificación de Latte en Café La Mesa".
    var message: String {
        switch kind {
        case .follow: return "te empezó a seguir"
        case .like:
            let place = subject?.cafe?.name ?? "un lugar"
            if let drink = subject?.drink, !drink.isEmpty {
                return "le dio like a tu calificación de \(drink) en \(place)"
            }
            return "le dio like a tu calificación en \(place)"
        case .claim:
            let place = subject?.name ?? "tu lugar"
            return claimApproved == true ? "Ya eres dueño de \(place) en SpotMyBrew" : "No pudimos confirmar que \(place) es tuyo"
        case nil: return ""
        }
    }

    /// "@ana te empezó a seguir". Los de reclamo van sin @usuario.
    var text: String { kind == .claim ? message : "\(actor?.handle ?? "Alguien") \(message)" }
}

struct NotificationsPage: Decodable {
    let items: [AppNotification]
    let nextBefore: Int?
    let unreadCount: Int?
}

/// Badge de la campana: el número o "9+"; nada si es 0.
enum Badge {
    static func text(_ count: Int) -> String? {
        count <= 0 ? nil : count > 9 ? "9+" : "\(count)"
    }
}
