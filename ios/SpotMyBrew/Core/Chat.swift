import Foundation

// MARK: - Modelos del chat (contrato v7 §2)

/// Bandeja de una conversación: la normal o "Desconocidos".
enum ChatFolder: String, Codable, CaseIterable, Identifiable {
    case inbox, strangers
    var id: String { rawValue }

    var title: String { self == .inbox ? L("Mensajes") : L("Desconocidos") }
}

/// Un miembro de la conversación (`user_summary` + `role`).
struct ChatMember: Codable, Hashable, Identifiable {
    let id: Int
    let username: String?
    var displayName: String? = nil
    var avatarUrl: URL? = nil
    /// "admin" | "member" (en grupos).
    var role: String? = nil

    var handle: String { username.map { "@\($0)" } ?? L("Alguien") }
    var name: String { displayName?.isEmpty == false ? displayName! : handle }
    var isAdmin: Bool { role == "admin" }
}

/// Lo que queda de una story dentro de un mensaje (`story_reply`); nil si ya expiró.
struct StoryRef: Codable, Hashable {
    let id: Int
    var userId: Int? = nil
    var mediaType: String? = nil
    var mediaUrl: URL? = nil
    var posterUrl: URL? = nil
    var expiresAt: Date? = nil

    /// Lo que se ve en miniatura: el póster del video o la foto.
    var thumbnailUrl: URL? { mediaType == "video" ? posterUrl : (mediaUrl ?? posterUrl) }
}

/// Un mensaje. Los `kind` que no conocemos se pintan como texto (o "Mensaje no disponible").
struct ChatMessage: Codable, Identifiable, Hashable {
    enum Kind: String { case text, photo, video, checkin, storyReply = "story_reply", system }

    /// Mensajes de sistema ("@ana agregó a @beto"): el texto ya viene traducido en `body`.
    struct SystemInfo: Codable, Hashable {
        var event: String? = nil
        var target: CheckinUser? = nil
    }

    let id: Int
    let conversationId: Int
    let rawKind: String
    var body: String?
    /// v11: @menciones del texto.
    var mentions: [Mention]? = nil
    var photoUrl: URL?
    var videoUrl: URL?
    var posterUrl: URL?
    var durationMs: Int?
    var checkin: Checkin?
    /// v10: compartiste un post que esta persona no puede ver (cuenta privada): "Post no disponible".
    var checkinUnavailable = false
    var story: StoryRef?
    var user: CheckinUser?
    var system: SystemInfo?
    let createdAt: Date
    var deleted: Bool
    /// Solo en el cliente: mensaje que se está mandando (id negativo hasta que contesta el API).
    var sending = false
    /// Solo en el cliente: falló al mandarse.
    var failed = false
    /// Solo en el cliente: la foto o el video local mientras sube.
    var localImage: Data? = nil

    enum CodingKeys: String, CodingKey {
        case id, conversationId, kind, body, mentions, photoUrl, videoUrl, posterUrl, durationMs, checkin, checkinUnavailable, story, user, system, createdAt, deleted
    }

    init(id: Int, conversationId: Int, kind: Kind, body: String? = nil, photoUrl: URL? = nil, videoUrl: URL? = nil, posterUrl: URL? = nil,
         durationMs: Int? = nil, checkin: Checkin? = nil, story: StoryRef? = nil, user: CheckinUser? = nil, system: SystemInfo? = nil,
         createdAt: Date = .now, deleted: Bool = false, sending: Bool = false) {
        self.id = id; self.conversationId = conversationId; rawKind = kind.rawValue; self.body = body
        self.photoUrl = photoUrl; self.videoUrl = videoUrl; self.posterUrl = posterUrl; self.durationMs = durationMs
        self.checkin = checkin; self.story = story; self.user = user; self.system = system
        self.createdAt = createdAt; self.deleted = deleted; self.sending = sending
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        conversationId = (try? c.decode(Int.self, forKey: .conversationId)) ?? 0
        rawKind = (try? c.decode(String.self, forKey: .kind)) ?? "text"
        body = try? c.decodeIfPresent(String.self, forKey: .body)
        mentions = try? c.decodeIfPresent([Mention].self, forKey: .mentions)
        photoUrl = try? c.decodeIfPresent(URL.self, forKey: .photoUrl)
        videoUrl = try? c.decodeIfPresent(URL.self, forKey: .videoUrl)
        posterUrl = try? c.decodeIfPresent(URL.self, forKey: .posterUrl)
        durationMs = try? c.decodeIfPresent(Int.self, forKey: .durationMs)
        // La calificación compartida puede venir null (borrada, bloqueo) o con una forma que no entendamos.
        checkin = try? c.decodeIfPresent(Checkin.self, forKey: .checkin)
        checkinUnavailable = (try? c.decodeIfPresent(Bool.self, forKey: .checkinUnavailable)) ?? false
        story = try? c.decodeIfPresent(StoryRef.self, forKey: .story)
        user = try? c.decodeIfPresent(CheckinUser.self, forKey: .user)
        system = try? c.decodeIfPresent(SystemInfo.self, forKey: .system)
        createdAt = (try? c.decode(Date.self, forKey: .createdAt)) ?? .now
        deleted = (try? c.decodeIfPresent(Bool.self, forKey: .deleted)) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(conversationId, forKey: .conversationId)
        try c.encode(rawKind, forKey: .kind)
        try c.encodeIfPresent(body, forKey: .body)
        try c.encodeIfPresent(mentions, forKey: .mentions)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(deleted, forKey: .deleted)
    }

    var kind: Kind? { Kind(rawValue: rawKind) }
    var isSystem: Bool { kind == .system }

    func isMine(_ userId: Int?) -> Bool { userId != nil && user?.id == userId }
}

/// Una conversación vista por mí (`GET /v1/conversations`).
struct Conversation: Codable, Identifiable, Hashable {
    let id: Int
    /// "direct" | "group".
    var kind: String
    /// Grupo: su nombre (puede venir vacío). Direct: el nombre del otro.
    var title: String?
    var avatarUrl: URL?
    var otherUser: CheckinUser?
    /// Hasta 5 miembros además de ti (en la lista) o todos, tú incluido (en el detalle).
    var members: [ChatMember]
    var membersCount: Int?
    var lastMessage: ChatMessage?
    var unreadCount: Int
    var folder: ChatFolder
    var muted: Bool
    /// Mi rol: "admin" | "member".
    var role: String?
    /// Direct: hasta qué mensaje leyó el otro ("Visto").
    var seenMessageId: Int?
    var createdAt: Date?
    var lastMessageAt: Date?

    enum CodingKeys: String, CodingKey {
        case id, kind, title, avatarUrl, otherUser, members, membersCount, lastMessage, unreadCount, folder, muted, role, seenMessageId, createdAt, lastMessageAt
    }

    init(id: Int, kind: String, title: String?, avatarUrl: URL? = nil, otherUser: CheckinUser? = nil, members: [ChatMember] = [],
         membersCount: Int? = nil, lastMessage: ChatMessage? = nil, unreadCount: Int = 0, folder: ChatFolder = .inbox, muted: Bool = false,
         role: String? = nil, seenMessageId: Int? = nil, createdAt: Date? = nil, lastMessageAt: Date? = nil) {
        self.id = id; self.kind = kind; self.title = title; self.avatarUrl = avatarUrl; self.otherUser = otherUser
        self.members = members; self.membersCount = membersCount; self.lastMessage = lastMessage; self.unreadCount = unreadCount
        self.folder = folder; self.muted = muted; self.role = role; self.seenMessageId = seenMessageId
        self.createdAt = createdAt; self.lastMessageAt = lastMessageAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        kind = (try? c.decode(String.self, forKey: .kind)) ?? "direct"
        title = try? c.decodeIfPresent(String.self, forKey: .title)
        avatarUrl = try? c.decodeIfPresent(URL.self, forKey: .avatarUrl)
        otherUser = try? c.decodeIfPresent(CheckinUser.self, forKey: .otherUser)
        members = (try? c.decodeIfPresent([ChatMember].self, forKey: .members)) ?? []
        membersCount = try? c.decodeIfPresent(Int.self, forKey: .membersCount)
        lastMessage = try? c.decodeIfPresent(ChatMessage.self, forKey: .lastMessage)
        unreadCount = (try? c.decodeIfPresent(Int.self, forKey: .unreadCount)) ?? 0
        folder = (try? c.decodeIfPresent(ChatFolder.self, forKey: .folder)) ?? .inbox
        muted = (try? c.decodeIfPresent(Bool.self, forKey: .muted)) ?? false
        role = try? c.decodeIfPresent(String.self, forKey: .role)
        seenMessageId = try? c.decodeIfPresent(Int.self, forKey: .seenMessageId)
        createdAt = try? c.decodeIfPresent(Date.self, forKey: .createdAt)
        lastMessageAt = try? c.decodeIfPresent(Date.self, forKey: .lastMessageAt)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(kind, forKey: .kind)
        try c.encodeIfPresent(title, forKey: .title)
    }

    var isGroup: Bool { kind == "group" }
    var isAdmin: Bool { role == "admin" }

    /// Lo que se ve como nombre: el del grupo, o el de la otra persona.
    var displayTitle: String {
        if let title = title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty { return title }
        if isGroup {
            let names = members.prefix(3).map { $0.username ?? $0.name }
            return names.isEmpty ? L("Grupo") : names.joined(separator: ", ")
        }
        return otherUser?.username.map { "@\($0)" } ?? L("Usuario eliminado")
    }

    /// El @usuario del otro (direct).
    var otherUsername: String? { isGroup ? nil : otherUser?.username }

    /// Orden de la bandeja: el último mensaje, o la creación.
    var sortDate: Date { lastMessageAt ?? lastMessage?.createdAt ?? createdAt ?? .distantPast }
}

struct ConversationsPage: Decodable {
    let items: [Conversation]
    var nextCursor: String? = nil

    enum CodingKeys: String, CodingKey { case items, nextCursor }

    init(items: [Conversation], nextCursor: String?) { self.items = items; self.nextCursor = nextCursor }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = try c.decode([Conversation].self, forKey: .items)
        let cursor = try? c.decodeIfPresent(FlexibleID.self, forKey: .nextCursor)
        nextCursor = cursor?.value.isEmpty == false ? cursor?.value : nil
    }
}

struct MessagesPage: Decodable {
    /// Nuevos primero (como los manda el API).
    let items: [ChatMessage]
    var nextBefore: Int? = nil
}

/// `GET /v1/conversations/unread_count`: conversaciones con algo sin leer en cada bandeja.
struct UnreadFolders: Codable, Equatable {
    var inbox = 0
    var strangers = 0

    subscript(folder: ChatFolder) -> Int { folder == .inbox ? inbox : strangers }
}

/// `POST /v1/conversations/:id/read`.
struct ReadResult: Decodable {
    let conversationId: Int
    var messageId: Int? = nil
    var unread: UnreadFolders? = nil
}

/// `POST /v1/checkins/:id/share`.
struct ShareResult: Decodable {
    var conversationIds: [Int] = []
}

// MARK: - Lógica pura (probada en ChatTests)

enum ChatLogic {
    /// Texto corto del último mensaje en la bandeja: "Tú: hola", "📷 Foto", "Mensaje eliminado"…
    static func preview(_ message: ChatMessage?, me: Int?, group: Bool = false) -> String {
        guard let message else { return "" }
        if message.deleted { return L("Mensaje eliminado") }
        let text: String
        switch message.kind {
        case .photo: text = L("📷 Foto")
        case .video: text = L("🎬 Video")
        case .checkin: text = L("Compartió una calificación")
        case .storyReply:
            let body = message.body?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            text = body.isEmpty ? L("Respondió a una story") : body
        case .system: return message.body ?? ""
        case .text, nil: text = message.body?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        }
        if message.isMine(me) { return L("Tú: \(text)") }
        if group, let name = message.user?.username { return "\(name): \(text)" }
        return text
    }

    /// Une lo que ya había con lo nuevo: sin repetidos (gana lo nuevo), del más viejo al más nuevo.
    /// Los que se están mandando (id negativo) van al final.
    static func merge(_ existing: [ChatMessage], _ incoming: [ChatMessage]) -> [ChatMessage] {
        var byId: [Int: ChatMessage] = [:]
        for m in existing { byId[m.id] = m }
        for m in incoming { byId[m.id] = m }
        return byId.values.sorted { a, b in
            if (a.id < 0) != (b.id < 0) { return b.id < 0 }
            if a.id < 0 { return a.id > b.id } // -1, -2, -3: en el orden en que se mandaron
            return a.id < b.id
        }
    }

    /// Un día del chat con sus mensajes (para los separadores "Hoy", "Ayer", "lun 3 dic").
    struct DaySection: Identifiable, Equatable {
        let day: Date
        let messages: [ChatMessage]
        var id: Date { day }
    }

    static func days(_ messages: [ChatMessage], calendar: Calendar = .current) -> [DaySection] {
        var sections: [DaySection] = []
        for message in messages {
            let day = calendar.startOfDay(for: message.createdAt)
            if let last = sections.last, last.day == day {
                sections[sections.count - 1] = DaySection(day: day, messages: last.messages + [message])
            } else {
                sections.append(DaySection(day: day, messages: [message]))
            }
        }
        return sections
    }

    /// "Hoy", "Ayer", "miércoles", "3 dic", "3 dic 2025".
    static func dayLabel(_ day: Date, now: Date = .now, calendar: Calendar = .current, locale: Locale = LanguageStore.shared.locale) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: day), to: calendar.startOfDay(for: now)).day ?? 0
        if days <= 0 { return L("Hoy") }
        if days == 1 { return L("Ayer") }
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        if days < 7 { return day.formatted(style.weekday(.wide)) }
        style = calendar.component(.year, from: day) == calendar.component(.year, from: now)
            ? style.day().month(.abbreviated) : style.day().month(.abbreviated).year()
        return day.formatted(style)
    }

    /// "Visto" en un direct: el último mensaje (no de sistema) es mío y el otro ya lo leyó.
    static func seen(_ conversation: Conversation, messages: [ChatMessage], me: Int?) -> Bool {
        guard !conversation.isGroup, let seen = conversation.seenMessageId,
              let last = messages.last(where: { !$0.isSystem && $0.id > 0 }), last.isMine(me) else { return false }
        return seen >= last.id
    }

    /// Mete (o mueve) una conversación en la bandeja `folder`, ordenada por su último mensaje.
    /// Si ya no es de esa bandeja, sale de la lista.
    static func upsert(_ conversation: Conversation, into list: [Conversation], folder: ChatFolder) -> [Conversation] {
        var next = list.filter { $0.id != conversation.id }
        guard conversation.folder == folder else { return next }
        let index = next.firstIndex { $0.sortDate < conversation.sortDate } ?? next.count
        next.insert(conversation, at: index)
        return next
    }

    /// Aplica un evento del canal a la bandeja que se está viendo.
    /// `open` = la conversación abierta en pantalla (sus mensajes nuevos no cuentan como no leídos).
    static func apply(_ event: CableEvent, to list: [Conversation], folder: ChatFolder, me: Int?, open: Int? = nil) -> [Conversation] {
        switch event {
        case .message(let message, let conversation):
            if var conversation {
                if conversation.id == open || message.isMine(me) { conversation.unreadCount = 0 }
                return upsert(conversation, into: list, folder: folder)
            }
            guard var current = list.first(where: { $0.id == message.conversationId }) else { return list }
            current.lastMessage = message
            current.lastMessageAt = message.createdAt
            if !message.isMine(me), message.conversationId != open { current.unreadCount += 1 }
            return upsert(current, into: list, folder: folder)
        case .conversation(let conversation):
            return upsert(conversation, into: list, folder: folder)
        case .removed(let id):
            return list.filter { $0.id != id }
        case .read(let conversationId, let userId, let messageId):
            return list.map { c in
                var c = c
                guard c.id == conversationId else { return c }
                if userId == me { c.unreadCount = 0 } else if !c.isGroup { c.seenMessageId = max(c.seenMessageId ?? 0, messageId ?? 0) }
                return c
            }
        case .typing, .unknown:
            return list
        }
    }

    /// Tras mandar mi primer mensaje en una de Desconocidos, la conversación pasa a la bandeja normal.
    static func afterSending(_ conversation: Conversation) -> Conversation {
        var c = conversation
        c.folder = .inbox
        return c
    }

    /// Texto del badge de una pestaña (0 = nada).
    static func badge(_ count: Int) -> String? { Badge.text(count) }

    /// "escribiendo…" / "@ana está escribiendo…" / "2 personas están escribiendo…".
    static func typingLabel(_ users: [CheckinUser], group: Bool) -> String? {
        guard !users.isEmpty else { return nil }
        if !group { return L("escribiendo…") }
        if users.count == 1 { return L("\(users[0].username.map { "@\($0)" } ?? L("Alguien")) está escribiendo…") }
        return L("\(users.count) personas están escribiendo…")
    }

    /// Nombre a mostrar de un remitente en grupos.
    static func senderName(_ user: CheckinUser?) -> String {
        user?.username.map { "@\($0)" } ?? L("Usuario eliminado")
    }

    /// Duración corta de un video: "0:07", "1:00".
    static func duration(_ ms: Int?) -> String? {
        guard let ms, ms > 0 else { return nil }
        let s = Int((Double(ms) / 1000).rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

// MARK: - Fechas del API

/// El API manda fechas ISO 8601 con y sin milisegundos (`2026-12-05T10:00:00.123Z`).
enum APIDate {
    private static let fractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let plain: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func parse(_ string: String) -> Date? {
        fractional.date(from: string) ?? plain.date(from: string)
    }

    static let strategy: JSONDecoder.DateDecodingStrategy = .custom { decoder in
        let c = try decoder.singleValueContainer()
        let raw = try c.decode(String.self)
        guard let date = parse(raw) else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Fecha inválida: \(raw)")
        }
        return date
    }

    /// El decodificador del API (snake_case y fechas con o sin milisegundos).
    static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = strategy
        return d
    }
}
