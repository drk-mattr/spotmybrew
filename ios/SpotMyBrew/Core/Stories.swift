import Foundation

// MARK: - Stories (contrato v7 §3)

enum StoryMediaType: String, Codable {
    case photo, video
}

struct StoryCafe: Codable, Hashable {
    let id: Int
    let name: String
    var kind: PlaceKind? = nil
}

struct Story: Codable, Identifiable, Hashable {
    let id: Int
    let user: CheckinUser
    let mediaType: StoryMediaType
    var mediaUrl: URL?
    var posterUrl: URL?
    var durationMs: Int?
    var caption: String?
    var cafe: StoryCafe?
    var drink: String?
    let createdAt: Date
    let expiresAt: Date
    /// Si yo ya la vi.
    var viewed: Bool
    /// Solo para el autor.
    var viewsCount: Int?
    /// En el archivo: ya pasaron sus 24 h (solo la ve el autor).
    var expired: Bool? = nil
    /// v8, solo para el autor: en qué destacadas está.
    var highlightIds: [Int]? = nil

    enum CodingKeys: String, CodingKey {
        case id, user, mediaType, mediaUrl, posterUrl, durationMs, caption, cafe, drink, createdAt, expiresAt, viewed, viewsCount, expired, highlightIds
    }

    init(id: Int, user: CheckinUser, mediaType: StoryMediaType, mediaUrl: URL?, posterUrl: URL? = nil, durationMs: Int? = nil,
         caption: String? = nil, cafe: StoryCafe? = nil, drink: String? = nil, createdAt: Date, expiresAt: Date? = nil,
         viewed: Bool = false, viewsCount: Int? = nil) {
        self.id = id; self.user = user; self.mediaType = mediaType; self.mediaUrl = mediaUrl; self.posterUrl = posterUrl
        self.durationMs = durationMs; self.caption = caption; self.cafe = cafe; self.drink = drink
        self.createdAt = createdAt; self.expiresAt = expiresAt ?? createdAt.addingTimeInterval(StoryLogic.lifetime)
        self.viewed = viewed; self.viewsCount = viewsCount
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        user = try c.decode(CheckinUser.self, forKey: .user)
        mediaType = (try? c.decode(StoryMediaType.self, forKey: .mediaType)) ?? .photo
        mediaUrl = try? c.decodeIfPresent(URL.self, forKey: .mediaUrl)
        posterUrl = try? c.decodeIfPresent(URL.self, forKey: .posterUrl)
        durationMs = try? c.decodeIfPresent(Int.self, forKey: .durationMs)
        caption = try? c.decodeIfPresent(String.self, forKey: .caption)
        cafe = try? c.decodeIfPresent(StoryCafe.self, forKey: .cafe)
        drink = try? c.decodeIfPresent(String.self, forKey: .drink)
        createdAt = (try? c.decode(Date.self, forKey: .createdAt)) ?? .now
        expiresAt = (try? c.decode(Date.self, forKey: .expiresAt)) ?? createdAt.addingTimeInterval(StoryLogic.lifetime)
        viewed = (try? c.decodeIfPresent(Bool.self, forKey: .viewed)) ?? false
        viewsCount = try? c.decodeIfPresent(Int.self, forKey: .viewsCount)
        expired = try? c.decodeIfPresent(Bool.self, forKey: .expired)
        highlightIds = try? c.decodeIfPresent([Int].self, forKey: .highlightIds)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(user, forKey: .user)
        try c.encode(mediaType, forKey: .mediaType)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(expiresAt, forKey: .expiresAt)
        try c.encode(viewed, forKey: .viewed)
    }

    func isExpired(now: Date = .now) -> Bool { expired == true || expiresAt <= now }
}

/// Un círculo del rail: una persona y sus stories vivas (de la más vieja a la más nueva).
struct StoryGroup: Codable, Identifiable, Hashable {
    let user: CheckinUser
    var stories: [Story]
    var hasUnseen: Bool

    var id: Int { user.id }

    enum CodingKeys: String, CodingKey { case user, stories, hasUnseen }

    init(user: CheckinUser, stories: [Story], hasUnseen: Bool) {
        self.user = user; self.stories = stories; self.hasUnseen = hasUnseen
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        user = try c.decode(CheckinUser.self, forKey: .user)
        stories = (try? c.decode([Story].self, forKey: .stories)) ?? []
        hasUnseen = (try? c.decodeIfPresent(Bool.self, forKey: .hasUnseen)) ?? stories.contains { !$0.viewed }
    }
}

struct StoryRail: Decodable {
    var items: [StoryGroup]
}

/// `GET /v1/me/stories/archive`: tus stories que ya pasaron sus 24 h (más nuevas primero).
struct StoryArchivePage: Decodable {
    var items: [Story]
    var nextBefore: Int? = nil
}

struct StoryViewer: Decodable, Hashable, Identifiable {
    let user: CheckinUser
    let viewedAt: Date
    var id: Int { user.id }
}

struct StoryViewersPage: Decodable {
    let items: [StoryViewer]
    var nextBefore: Int? = nil
    var viewsCount: Int? = nil
}

/// Lo que se manda en POST /v1/stories (con los signed_id ya subidos).
struct StoryUpload: Equatable {
    var media: String
    var mediaType: StoryMediaType
    var poster: String? = nil
    var durationMs: Int? = nil
    var caption: String? = nil
    var cafeId: Int? = nil
    var drink: String? = nil
}

// MARK: - Lógica pura (probada en StoryTests)

enum StoryLogic {
    /// 24 h.
    static let lifetime: TimeInterval = 24 * 3600
    /// Cuánto dura una foto en pantalla.
    static let photoSeconds: Double = 5

    /// Segundos que dura en pantalla: el video lo que dura (máx. 30 s), la foto 5 s.
    static func seconds(_ story: Story) -> Double {
        guard story.mediaType == .video, let ms = story.durationMs, ms > 0 else { return photoSeconds }
        return min(Double(ms), Double(VideoPrep.storyMaxMs)) / 1000
    }

    /// Quita lo que ya expiró (y los grupos que quedan vacíos). El tuyo (`me`) va primero.
    static func live(_ groups: [StoryGroup], now: Date = .now, me: Int? = nil) -> [StoryGroup] {
        var result: [StoryGroup] = []
        for var g in groups {
            g.stories = g.stories.filter { !$0.isExpired(now: now) }
            guard !g.stories.isEmpty else { continue }
            if g.user.id != me { g.hasUnseen = g.stories.contains { !$0.viewed } } else { g.hasUnseen = false }
            result.append(g)
        }
        if let me, let i = result.firstIndex(where: { $0.user.id == me }), i > 0 {
            result.insert(result.remove(at: i), at: 0)
        }
        return result
    }

    /// Dónde empezar a ver a alguien: la primera que no he visto (si ya vi todas, la primera).
    static func startIndex(_ group: StoryGroup) -> Int {
        group.stories.firstIndex { !$0.viewed } ?? 0
    }

    /// Relleno de cada barra de progreso: las anteriores llenas, la actual en `fraction`, las siguientes vacías.
    static func bars(count: Int, current: Int, fraction: Double) -> [Double] {
        (0..<max(0, count)).map { i in i < current ? 1 : i > current ? 0 : min(1, max(0, fraction)) }
    }

    /// "hace 3 h" de la story, o el tiempo que le queda ("quedan 5 h").
    static func remaining(_ story: Story, now: Date = .now) -> String {
        if story.isExpired(now: now) { return L("Archivada") }
        let s = max(0, Int(story.expiresAt.timeIntervalSince(now)))
        if s >= 3600 { return L("quedan \(s / 3600) h") }
        return L("quedan \(max(1, s / 60)) min")
    }

    /// Posición en el visor: grupo y story.
    struct Position: Equatable {
        var group: Int
        var story: Int
    }

    /// Qué sigue al tocar a la derecha o al terminar: la siguiente story, el siguiente grupo o cerrar (nil).
    static func next(_ p: Position, groups: [StoryGroup]) -> Position? {
        guard groups.indices.contains(p.group) else { return nil }
        if p.story + 1 < groups[p.group].stories.count { return Position(group: p.group, story: p.story + 1) }
        let g = p.group + 1
        guard groups.indices.contains(g) else { return nil }
        return Position(group: g, story: startIndex(groups[g]))
    }

    /// Al tocar a la izquierda: la anterior, la última del grupo anterior o la misma (reinicia).
    static func previous(_ p: Position, groups: [StoryGroup]) -> Position {
        if p.story > 0 { return Position(group: p.group, story: p.story - 1) }
        let g = p.group - 1
        guard groups.indices.contains(g) else { return p }
        return Position(group: g, story: max(0, groups[g].stories.count - 1))
    }

    /// Marca como vista una story en los grupos (y recalcula `has_unseen`).
    static func markViewed(_ id: Int, in groups: [StoryGroup], me: Int?) -> [StoryGroup] {
        groups.map { g in
            var g = g
            g.stories = g.stories.map { s in var s = s; if s.id == id { s.viewed = true }; return s }
            g.hasUnseen = g.user.id != me && g.stories.contains { !$0.viewed }
            return g
        }
    }

    /// El archivo agrupado por día (más nuevo primero) para la cuadrícula.
    static func archiveDays(_ stories: [Story], calendar: Calendar = .current) -> [(day: Date, stories: [Story])] {
        var result: [(day: Date, stories: [Story])] = []
        for s in stories.sorted(by: { $0.createdAt > $1.createdAt }) {
            let day = calendar.startOfDay(for: s.createdAt)
            if let last = result.last, last.day == day { result[result.count - 1].stories.append(s) } else { result.append((day, [s])) }
        }
        return result
    }

    /// Zona del toque en el visor: el tercio izquierdo regresa, el resto avanza.
    static func tapGoesBack(x: Double, width: Double) -> Bool { width > 0 && x < width / 3 }
}
