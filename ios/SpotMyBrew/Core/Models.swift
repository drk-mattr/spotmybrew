import Foundation

struct User: Codable, Identifiable, Hashable {
    let id: Int
    let username: String?
    let displayName: String?
    let avatarUrl: URL?
    let checkinsCount: Int
    let cafesCount: Int
    let followingCount: Int
    let followersCount: Int
    let following: Bool?
    /// Solo viene con sesión y si no eres tú: si tú lo bloqueaste.
    let blocked: Bool?
    /// Con sesión: si esa persona te sigue ("Te sigue").
    var followsYou: Bool? = nil
    /// En listas de seguidores/siguiendo: cursor de la página.
    var followId: Int? = nil
    /// v10: cuenta privada (candado junto al nombre). nil en respuestas viejas = pública.
    var `private`: Bool? = nil
    /// v10, con sesión: `"none" | "requested" | "following"` (de ti hacia esa persona).
    var followStatus: String? = nil
    /// v10: es privada y no la sigues: solo se ve el encabezado (sin posts, fotos, stories ni listas).
    var locked: Bool? = nil
    /// v12: la foto de perfil sin recortar a miniatura, para verla en grande.
    var avatarFullUrl: URL? = nil

    var handle: String { username.map { "@\($0)" } ?? L("Alguien") }
    var isPrivate: Bool { self.private == true }
    var isLocked: Bool { locked == true }

    /// Qué tan cerca estás de seguirla: `follow_status` si viene; si no (API viejo), `following`.
    var resolvedFollowStatus: FollowStatus {
        FollowStatus(rawValue: followStatus ?? "") ?? (following == true ? .following : .none)
    }
}

/// v10: tu relación con alguien: no lo sigues, le mandaste solicitud (cuenta privada) o ya lo sigues.
enum FollowStatus: String, Codable, Hashable {
    case none, requested, following
}

/// Las dos listas de un perfil.
enum FollowList: String, Hashable {
    case followers, following

    var title: String { self == .followers ? L("Seguidores") : L("Siguiendo") }
    var searchPrompt: String { self == .followers ? L("Buscar en seguidores…") : L("Buscar en siguiendo…") }
}

/// Qué se reporta: un check-in (por id), una persona (por id o @usuario) o un comentario.
struct ReportTarget: Identifiable, Hashable {
    enum Kind: String { case checkin, user, comment, message, story }
    let kind: Kind
    let targetId: String
    /// "este check-in de @ana" / "a @ana", para el encabezado de la hoja.
    let label: String

    var id: String { "\(kind.rawValue)-\(targetId)" }

    static func checkin(_ checkin: Checkin) -> ReportTarget {
        ReportTarget(kind: .checkin, targetId: String(checkin.id), label: L("el check-in de \(checkin.user.username.map { "@\($0)" } ?? L("alguien"))"))
    }

    static func user(_ username: String) -> ReportTarget {
        ReportTarget(kind: .user, targetId: username, label: L("a @\(username)"))
    }

    static func comment(_ comment: Comment) -> ReportTarget {
        ReportTarget(kind: .comment, targetId: String(comment.id), label: L("el comentario de \(comment.user.username.map { "@\($0)" } ?? L("alguien"))"))
    }

    /// v7: un mensaje del chat (solo si eres miembro de la conversación).
    static func message(_ message: ChatMessage) -> ReportTarget {
        ReportTarget(kind: .message, targetId: String(message.id), label: L("el mensaje de \(message.user?.username.map { "@\($0)" } ?? L("alguien"))"))
    }

    /// v7: una story.
    static func story(_ story: Story) -> ReportTarget {
        ReportTarget(kind: .story, targetId: String(story.id), label: L("la story de \(story.user.username.map { "@\($0)" } ?? L("alguien"))"))
    }
}

enum ReportReason: String, CaseIterable, Identifiable {
    case spam, ofensivo, inapropiado, otro
    var id: String { rawValue }

    var title: String {
        switch self {
        case .spam: L("Spam")
        case .ofensivo: L("Ofensivo")
        case .inapropiado: L("Inapropiado")
        case .otro: L("Otro")
        }
    }

    var detail: String {
        switch self {
        case .spam: L("Publicidad, enlaces o contenido repetido")
        case .ofensivo: L("Insultos, acoso u odio")
        case .inapropiado: L("Fotos o texto que no van aquí")
        case .otro: L("Cuéntanos qué pasa")
        }
    }
}

struct Me: Codable {
    let id: Int
    let email: String
    let username: String?
    let displayName: String?
    let needsUsername: Bool
    let followingCount: Int
    /// Para pintar el badge de la campana sin otra llamada.
    var unreadNotifications: Int? = nil
    /// Foto de perfil (nil si no tiene o en respuestas viejas).
    var avatarUrl: URL? = nil
    /// Solo en /v1/me: si puede entrar al panel de admin. nil en respuestas viejas = no.
    var admin: Bool? = nil
    /// v6: idioma guardado en el API y si habilitó comentarios en sus posts.
    var locale: String? = nil
    var commentsEnabled: Bool? = nil
    /// v7: conversaciones de la bandeja con mensajes sin leer (badge del avión de papel).
    var unreadMessages: Int? = nil
    /// v8: tu link para invitar (`https://spotmybrew.com/i/<username>`) y cuántos se unieron con él.
    var inviteUrl: URL? = nil
    var invitedCount: Int? = nil
    /// v10: tu cuenta es privada y cuántas solicitudes para seguirte tienes pendientes.
    var `private`: Bool? = nil
    var pendingFollowRequests: Int? = nil
}

/// Un lugar nuestro (cafetería o cervecería). El API lo sigue llamando "cafe".
struct Cafe: Codable, Identifiable, Hashable {
    let id: Int
    /// Para la URL pública (`/cafeterias/<slug>`); nil en respuestas viejas.
    var slug: String? = nil
    /// v11: @handle para mencionarlo ("cafe-imelda").
    var handle: String? = nil
    let kind: PlaceKind
    let placeId: String?
    let name: String
    let address: String?
    let lat: Double
    let lng: Double
    let ratingAvg: Double?
    let checkinsCount: Int
    let distanceM: Int?
    /// Lugar en el ranking de su zona (opcional: el API lo manda cuando lo conoce).
    let rank: Int?
    let photoUrl: URL?
    /// Con sesión: si lo tengo en favoritos.
    var favorited: Bool? = nil
    /// Ciudad para mostrar ("Phoenix") y país ("US"); nil en respuestas viejas.
    var cityName: String? = nil
    var countryCode: String? = nil
    /// Lo que edita el dueño (nil si no lo llenó o en respuestas viejas).
    var description: String? = nil
    var website: String? = nil
    var instagram: String? = nil
    var phone: String? = nil
    /// Si ya tiene dueño verificado; nil = API viejo (no se ofrece reclamar).
    var claimed: Bool? = nil
    var owner: CheckinUser? = nil
    /// Con sesión: mi solicitud para este lugar ("pending", "approved", "rejected") o nil.
    var myClaim: String? = nil
    /// Con sesión: dueño, admin o (v12) quien lo dio de alta a mano mientras no tenga dueño.
    var canEdit: Bool? = nil

    /// "#2 EN PHOENIX" (sin ciudad conocida: "#2 EN LA ZONA").
    var rankLabel: String? {
        rank.map { L("#\($0) EN \(Area.upper(cityName))") }
    }
}

/// Nombre de la zona ("Phoenix") que manda el API en el ranking y el feed cercano; nil = no se sabe.
enum Area {
    /// "Lo mejor de Phoenix" / "Lo mejor cerca de ti".
    static func bestTitle(_ area: String?) -> String {
        guard let area = clean(area) else { return L("Lo mejor cerca de ti") }
        return L("Lo mejor de \(area)")
    }

    /// "LO MEJOR DE PHOENIX" / "LO MEJOR CERCA DE TI".
    static func bestEyebrow(_ area: String?) -> String { bestTitle(area).uppercased() }

    static func upper(_ city: String?) -> String { clean(city)?.uppercased() ?? L("LA ZONA") }

    static func clean(_ area: String?) -> String? {
        guard let t = area?.trimmingCharacters(in: .whitespaces), !t.isEmpty, t.lowercased() != "otra" else { return nil }
        return t
    }
}

/// GET /v1/cafes/top: el ranking y el nombre de la zona.
struct Ranking: Decodable {
    let items: [Cafe]
    var areaName: String? = nil
}

/// Resultado de /v1/places. `id` es nil si el lugar todavía no está en nuestra base.
struct Place: Codable, Hashable, Identifiable {
    let id: Int?
    let kind: PlaceKind
    let placeId: String?
    let name: String
    let address: String?
    let lat: Double
    let lng: Double
    let ratingAvg: Double?
    let checkinsCount: Int
    let distanceM: Int?
    /// "spotmybrew" (ya está en nuestra base) o "google" (solo existe en Google Maps).
    var sourceItem: String? = nil

    var key: String { placeId ?? "cafe-\(id ?? 0)" }

    /// Resultado de Google que todavía no tenemos: se agrega con POST /v1/cafes/from_place.
    var isGoogle: Bool { sourceItem == "google" || (sourceItem == nil && id == nil) }

    /// El lugar como `Cafe` si ya está en nuestra base (los de Google regresan nil).
    var cafe: Cafe? {
        guard !isGoogle, let id else { return nil }
        return Cafe(id: id, kind: kind, placeId: placeId, name: name, address: address, lat: lat, lng: lng,
                    ratingAvg: ratingAvg, checkinsCount: checkinsCount, distanceM: distanceM, rank: nil, photoUrl: nil)
    }
}

struct CheckinUser: Codable, Hashable {
    let id: Int
    let username: String?
    let displayName: String?
    let avatarUrl: URL?
}

struct CheckinCafe: Codable, Hashable {
    let id: Int
    /// Para la URL pública (`/cafeterias/<slug>`); nil en respuestas viejas.
    var slug: String? = nil
    /// v11: @handle para mencionarlo ("cafe-imelda").
    var handle: String? = nil
    let kind: PlaceKind
    let name: String
    let ratingAvg: Double?
}

struct Checkin: Codable, Identifiable, Hashable {
    let id: Int
    /// Id opaco para links públicos (`?checkin=<publicId>`); nil en respuestas viejas.
    var publicId: String? = nil
    let rating: Double
    let drink: String?
    let note: String?
    /// v11: @menciones de la nota (nil en respuestas viejas).
    var mentions: [Mention]? = nil
    let photoUrl: URL?
    let createdAt: Date
    let user: CheckinUser
    let cafe: CheckinCafe
    /// Siempre viene en el API nuevo; nil en respuestas viejas.
    var likesCount: Int? = nil
    /// Solo con sesión: si yo le di like.
    var liked: Bool? = nil
    /// El autor es el dueño verificado del lugar (badge "Dueño"); nil en respuestas viejas.
    var byOwner: Bool? = nil
    /// v6: comentarios y reposts (nil en respuestas viejas).
    var commentsCount: Int? = nil
    /// Si el autor tiene habilitados los comentarios en sus posts.
    var commentsEnabled: Bool? = nil
    var repostsCount: Int? = nil
    /// Solo con sesión: si yo lo reposteé.
    var reposted: Bool? = nil
    /// En el feed "Para ti" y en el perfil: quién lo reposteó ("↻ @ana reposteó").
    var repostedBy: CheckinUser? = nil
    /// En el feed "Para ti": id del evento (check-in o repost) y por qué salió.
    var feedId: FlexibleID? = nil
    var feedReason: String? = nil
    /// v12: todas las fotos, primero la portada (`photoUrl`); nil en respuestas viejas.
    var photos: [CheckinPhoto]? = nil
    /// v12: cuándo se editó (nil = nunca).
    var editedAt: Date? = nil

    /// Las fotos aunque el API sea viejo (solo la portada).
    var allPhotoUrls: [URL] {
        if let photos, !photos.isEmpty { return photos.map(\.url) }
        return photoUrl.map { [$0] } ?? []
    }

    /// Llave estable en listas: el mismo check-in puede salir como post y como repost.
    var listId: String { feedId?.value ?? (repostedBy.map { "r\($0.id)-\(id)" } ?? "c\(id)") }

    /// El botón de comentar sale si el autor los habilitó o si ya hay comentarios que leer.
    var showsComments: Bool { commentsEnabled == true || (commentsCount ?? 0) > 0 }
}

/// v12: una foto de una calificación. El `id` sirve para conservarla al editar.
struct CheckinPhoto: Codable, Hashable, Identifiable {
    let id: String
    let url: URL
}

/// Un id que el API puede mandar como número o como texto (`feed_id`).
struct FlexibleID: Codable, Hashable {
    let value: String

    init(_ value: String) { self.value = value }

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let s = try? c.decode(String.self) { value = s } else { value = String(try c.decode(Int.self)) }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(value)
    }
}

/// GET /v1/feed?scope=for_you: página con cursor opaco.
struct FeedPage: Decodable {
    let items: [Checkin]
    var nextCursor: String? = nil
    var areaName: String? = nil

    enum CodingKeys: String, CodingKey { case items, nextCursor, areaName }

    init(items: [Checkin], nextCursor: String?, areaName: String? = nil) {
        self.items = items; self.nextCursor = nextCursor; self.areaName = areaName
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = try c.decode([Checkin].self, forKey: .items)
        // El cursor es opaco: puede venir como texto o número; vacío = no hay más.
        let cursor = try? c.decodeIfPresent(FlexibleID.self, forKey: .nextCursor)
        nextCursor = cursor?.value.isEmpty == false ? cursor?.value : nil
        areaName = try? c.decodeIfPresent(String.self, forKey: .areaName)
    }
}

/// Respuesta de POST/DELETE /v1/checkins/:id/repost.
struct RepostResult: Codable, Hashable {
    let reposted: Bool
    let repostsCount: Int
}

/// Un comentario de una calificación.
struct Comment: Codable, Identifiable, Hashable {
    let id: Int
    let body: String
    /// v11: @menciones del texto.
    var mentions: [Mention]? = nil
    let createdAt: Date
    let user: CheckinUser
    /// Con sesión: lo escribiste tú, es tu post o eres admin.
    var canDelete: Bool? = nil
    /// v12: con sesión, si lo escribiste tú; y cuándo se editó (nil = nunca).
    var canEdit: Bool? = nil
    var editedAt: Date? = nil
}

/// Configuración del usuario (GET/PATCH /v1/me/settings).
struct UserSettings: Codable, Equatable {
    var locale: String?
    var commentsEnabled: Bool
    var push: PushPrefs

    static let defaults = UserSettings(locale: nil, commentsEnabled: false, push: PushPrefs())

    init(locale: String?, commentsEnabled: Bool, push: PushPrefs) {
        self.locale = locale; self.commentsEnabled = commentsEnabled; self.push = push
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        locale = try? c.decodeIfPresent(String.self, forKey: .locale)
        commentsEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .commentsEnabled)) ?? false
        push = (try? c.decodeIfPresent(PushPrefs.self, forKey: .push)) ?? PushPrefs()
    }
}

/// Qué avisos llegan como push. Lo que no venga cuenta como prendido.
struct PushPrefs: Codable, Equatable {
    var follow = true
    var like = true
    var comment = true
    var repost = true
    var friendPost = true
    var claim = true
    /// v7: mensajes del chat.
    var message = true
    /// v8: alguien se unió con tu invitación (grupo de push de "follow").
    var inviteJoined = true
    /// v9: "Lugares cerca de ti" (solo iOS). Apagado por defecto: si no viene, cuenta como apagado.
    var nearby = false
    /// v10: alguien pidió seguir tu cuenta privada.
    var followRequest = true
    /// v11: te mencionaron (o a tu lugar) en un comentario o calificación.
    var mention = true

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func on(_ key: CodingKeys) -> Bool { (try? c.decodeIfPresent(Bool.self, forKey: key)) ?? true }
        follow = on(.follow); like = on(.like); comment = on(.comment)
        repost = on(.repost); friendPost = on(.friendPost); claim = on(.claim); message = on(.message)
        inviteJoined = on(.inviteJoined)
        followRequest = on(.followRequest)
        mention = on(.mention)
        nearby = (try? c.decodeIfPresent(Bool.self, forKey: .nearby)) ?? false
    }

    /// Los switches de Configuración › Notificaciones, en orden, con su llave del API.
    enum Kind: String, CaseIterable, Identifiable {
        case follow, inviteJoined = "invite_joined", followRequest = "follow_request", like, comment, mention, repost, friendPost = "friend_post", claim, message
        var id: String { rawValue }

        var title: String {
            switch self {
            case .follow: L("Nuevos seguidores")
            case .followRequest: L("Solicitudes para seguirte")
            case .inviteJoined: L("Amigos que se unen con tu invitación")
            case .like: L("Likes")
            case .comment: L("Comentarios")
            case .mention: L("Menciones")
            case .repost: L("Reposts")
            case .friendPost: L("Publicaciones de amigos")
            case .claim: L("Reclamos de lugar")
            case .message: L("Mensajes")
            }
        }

        var keyPath: WritableKeyPath<PushPrefs, Bool> {
            switch self {
            case .follow: \.follow
            case .followRequest: \.followRequest
            case .inviteJoined: \.inviteJoined
            case .like: \.like
            case .comment: \.comment
            case .mention: \.mention
            case .repost: \.repost
            case .friendPost: \.friendPost
            case .claim: \.claim
            case .message: \.message
            }
        }
    }
}

/// Respuesta de POST/DELETE /v1/checkins/:id/like.
struct LikeResult: Codable, Hashable {
    let liked: Bool
    let likesCount: Int
}

/// GET /v1/cafes/map con lat/lng/radius_m: todos los lugares dentro del radio, por distancia.
struct MapResult: Codable {
    struct Center: Codable, Hashable { let lat: Double; let lng: Double }
    let items: [Cafe]
    let center: Center?
    let radiusM: Int?
}

struct Page<T: Codable>: Codable {
    let items: [T]
    let nextBefore: Int?
    /// En el feed cercano: el nombre de la zona ("Phoenix").
    var areaName: String? = nil
    /// v6, en el perfil (check-ins + reposts): cursor opaco de la siguiente página.
    var nextCursor: String? = nil
}

struct Items<T: Codable>: Codable {
    let items: [T]
}

/// Lo que necesita la pantalla de estrellas: un lugar nuestro o uno de Google.
struct RateTarget: Hashable {
    let name: String
    let address: String?
    let cafeId: Int?
    let placeId: String?
    let kind: PlaceKind

    init(place: Place) {
        name = place.name; address = place.address; cafeId = place.id; placeId = place.placeId; kind = place.kind
    }

    init(cafe: Cafe) {
        name = cafe.name; address = cafe.address; cafeId = cafe.id; placeId = cafe.placeId; kind = cafe.kind
    }
}

struct CheckinResult: Codable, Hashable {
    let checkin: Checkin
    let cafesCount: Int
}

/// Lo que necesita la pantalla de Listo.
struct DoneInfo: Hashable {
    let cafeId: Int
    let cafeName: String
    let count: Int
    let myRating: Double

    init(cafeId: Int, cafeName: String, count: Int, myRating: Double) {
        self.cafeId = cafeId; self.cafeName = cafeName; self.count = count; self.myRating = myRating
    }

    init(result: CheckinResult) {
        self.init(cafeId: result.checkin.cafe.id, cafeName: result.checkin.cafe.name, count: result.cafesCount, myRating: result.checkin.rating)
    }
}

/// Una bebida del menú de un lugar. `category` es el `kind` del lugar.
struct Drink: Codable, Identifiable, Hashable {
    let id: Int
    let name: String
    let category: PlaceKind
    let ratingAvg: Double?
    let checkinsCount: Int
    /// Con sesión: si tengo esta bebida (de este lugar) en favoritos.
    var favorited: Bool? = nil
}

/// GET /v1/me/favorites sin `type`: los primeros 30 de cada uno.
struct Favorites: Decodable {
    let cafes: [Cafe]
    let drinks: [DrinkHit]
}

/// Resultado de /v1/drinks/search: la bebida y el lugar donde la sirven.
struct DrinkHit: Codable, Hashable, Identifiable {
    let drink: Drink
    let cafe: Cafe
    var id: Int { drink.id }
}

/// Autocompletar de /v1/drinks/suggest.
struct DrinkSuggestion: Codable, Hashable {
    let name: String
    let placesCount: Int
}

enum DrinkName {
    /// Como agrupa el API: sin mayúsculas, acentos ni espacios de más ("latté " == "Latte").
    static func normalize(_ name: String) -> String {
        name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "es_MX"))
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// Chips de "¿Qué tomaste?": los del tipo y luego lo más pedido del menú que no esté repetido; "Otro" al final.
    static func chips(kind: PlaceKind, menu: [Drink], limit: Int = 6) -> [String] {
        let base = kind.drinks.filter { $0 != "Otro" }
        var seen = Set(base.map(normalize))
        var extra: [String] = []
        for drink in menu where extra.count < limit {
            let key = normalize(drink.name)
            if key.count >= 2, !seen.contains(key) {
                seen.insert(key)
                extra.append(drink.name)
            }
        }
        return base + extra + ["Otro"]
    }
}
