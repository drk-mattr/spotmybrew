import Foundation

/// Un aviso de /v1/notifications. Los `kind` que no conocemos se ignoran (no se muestran).
struct AppNotification: Decodable, Identifiable, Hashable {
    enum Kind: String {
        case follow, like, claim, comment, repost, friendPost = "friend_post", inviteJoined = "invite_joined"
        /// v10: alguien pidió seguir tu cuenta privada / aceptó tu solicitud.
        case followRequest = "follow_request", followAccepted = "follow_accepted"
        /// v11: te mencionaron (o a un lugar tuyo) en un comentario o en la nota de una calificación.
        case mention
    }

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
        /// En `comment`: `{ id, body }` del comentario.
        var comment: CommentRef? = nil
        /// v11, en `mention`: la nota de la calificación y, si mencionaron un lugar tuyo, cuál.
        var note: String? = nil
        var mentionedPlace: PlaceRef? = nil

        struct PlaceRef: Decodable, Hashable {
            var slug: String? = nil
            var handle: String? = nil
            var name: String? = nil
        }

        struct CommentRef: Decodable, Hashable {
            var id: Int? = nil
            var body: String? = nil
        }

        var placeKind: PlaceKind? { kind.flatMap(PlaceKind.init(rawValue:)) }
    }

    /// v10, en `follow_request`: `follow_request_id` para Aceptar / Rechazar; nil = ya se resolvió (el API
    /// normalmente borra el aviso al resolverse).
    var followRequestResolved: Bool { kind == .followRequest && followRequestId == nil }

    let id: Int
    let rawKind: String
    let createdAt: Date
    var read: Bool
    let actor: User?
    let subject: Subject?
    /// v10: solo en `follow_request` (el `subject` viene null).
    var followRequestId: Int? = nil

    enum CodingKeys: String, CodingKey { case id, kind, createdAt, read, actor, subject, followRequestId }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        rawKind = try c.decode(String.self, forKey: .kind)
        createdAt = (try? c.decode(Date.self, forKey: .createdAt)) ?? .now
        read = (try? c.decode(Bool.self, forKey: .read)) ?? true
        // Lo demás puede cambiar de forma en kinds futuros: si no se entiende, el aviso se descarta en `known`.
        actor = try? c.decodeIfPresent(User.self, forKey: .actor)
        subject = try? c.decodeIfPresent(Subject.self, forKey: .subject)
        followRequestId = try? c.decodeIfPresent(Int.self, forKey: .followRequestId)
    }

    var kind: Kind? { Kind(rawValue: rawKind) }

    /// Solo los que sabemos pintar.
    var isDisplayable: Bool {
        guard let kind else { return false }
        switch kind {
        case .follow, .inviteJoined, .followRequest, .followAccepted: return actor?.username != nil
        case .like, .comment, .repost, .friendPost, .mention: return actor?.username != nil && subject?.cafe != nil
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
        let place = subject?.cafe?.name ?? L("un lugar")
        let drink = subject?.drink.flatMap { $0.isEmpty ? nil : $0 }
        switch kind {
        case .follow: return L("te empezó a seguir")
        case .followRequest: return L("quiere seguirte")
        case .followAccepted: return L("aceptó tu solicitud")
        case .inviteJoined: return L("se unió a SpotMyBrew con tu invitación")
        case .like:
            if let drink { return L("le dio like a tu calificación de \(drink) en \(place)") }
            return L("le dio like a tu calificación en \(place)")
        case .comment:
            if let body = subject?.comment?.body?.trimmingCharacters(in: .whitespacesAndNewlines), !body.isEmpty {
                let short = body.count > 60 ? String(body.prefix(60)) + "…" : body
                return L("comentó tu calificación en \(place): “\(short)”")
            }
            return L("comentó tu calificación en \(place)")
        case .mention:
            let text = (subject?.comment?.body ?? subject?.note)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let short = text.count > 60 ? String(text.prefix(60)) + "…" : text
            let lead: String
            if let mentioned = subject?.mentionedPlace?.name {
                lead = subject?.comment != nil ? L("mencionó a \(mentioned) en un comentario en \(place)") : L("mencionó a \(mentioned) en su calificación de \(place)")
            } else {
                lead = subject?.comment != nil ? L("te mencionó en un comentario en \(place)") : L("te mencionó en su calificación de \(place)")
            }
            return short.isEmpty ? lead : "\(lead): “\(short)”"
        case .repost:
            return L("reposteó tu calificación en \(place)")
        case .friendPost:
            let stars = subject?.rating.map { " ★ \(Format.rating($0))" } ?? ""
            if let drink { return L("calificó \(drink) en \(place)") + stars }
            return L("calificó \(place)") + stars
        case .claim:
            let place = subject?.name ?? L("tu lugar")
            return claimApproved == true ? L("Ya eres dueño de \(place) en SpotMyBrew") : L("No pudimos confirmar que \(place) es tuyo")
        case nil: return ""
        }
    }

    /// "@ana te empezó a seguir". Los de reclamo van sin @usuario.
    var text: String { kind == .claim ? message : "\(actor?.handle ?? L("Alguien")) \(message)" }

    /// Lo que abre al tocarlo: la calificación en like/repost/friend_post (en sus comentarios si es `comment`),
    /// el perfil en follow y el lugar en claim.
    var target: PushTarget? {
        switch kind {
        case .comment: return subject.map { .checkin($0.id, comments: true, cafe: $0.cafe?.id) }
        case .mention: return subject.map { .checkin($0.id, comments: $0.comment != nil, cafe: $0.cafe?.id) }
        case .like, .repost, .friendPost: return subject.map { .checkin($0.id, cafe: $0.cafe?.id) }
        case .follow, .inviteJoined, .followRequest, .followAccepted: return actor?.username.map { .user($0) }
        case .claim: return subject.map { .cafe($0.id) }
        case nil: return nil
        }
    }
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
