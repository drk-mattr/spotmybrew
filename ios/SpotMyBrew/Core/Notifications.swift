import Foundation

/// Un aviso de /v1/notifications. Los `kind` que no conocemos se ignoran (no se muestran).
struct AppNotification: Decodable, Identifiable, Hashable {
    enum Kind: String { case follow, like }

    /// Lo que originó el aviso. En `like`, la calificación.
    struct Subject: Decodable, Hashable {
        let type: String
        let id: Int
        let cafe: CheckinCafe?
        let drink: String?
        let rating: Double?
        let photoUrl: URL?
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
        guard let kind, actor?.username != nil else { return false }
        switch kind {
        case .follow: return true
        case .like: return subject?.cafe != nil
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
        case nil: return ""
        }
    }

    /// "@ana te empezó a seguir".
    var text: String { "\(actor?.handle ?? "Alguien") \(message)" }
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
