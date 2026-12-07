import Foundation

// MARK: - Destacadas (contrato v8 §1)

/// Una destacada: colección de stories del autor, fija en su perfil.
struct Highlight: Codable, Identifiable, Hashable {
    let id: Int
    var title: String
    /// Thumb de la portada (nil si no tiene stories o la portada no tiene imagen).
    var coverUrl: URL?
    var storiesCount: Int
    var updatedAt: Date?
    /// Solo en algunas respuestas (PATCH/POST): la story de la portada.
    var coverStoryId: Int? = nil

    enum CodingKeys: String, CodingKey { case id, title, coverUrl, storiesCount, updatedAt, coverStoryId }

    init(id: Int, title: String, coverUrl: URL? = nil, storiesCount: Int = 0, updatedAt: Date? = nil, coverStoryId: Int? = nil) {
        self.id = id; self.title = title; self.coverUrl = coverUrl; self.storiesCount = storiesCount
        self.updatedAt = updatedAt; self.coverStoryId = coverStoryId
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        coverUrl = try? c.decodeIfPresent(URL.self, forKey: .coverUrl)
        storiesCount = (try? c.decodeIfPresent(Int.self, forKey: .storiesCount)) ?? 0
        updatedAt = try? c.decodeIfPresent(Date.self, forKey: .updatedAt)
        coverStoryId = try? c.decodeIfPresent(Int.self, forKey: .coverStoryId)
    }
}

/// `GET /v1/highlights/:id`.
struct HighlightDetail: Decodable {
    var highlight: Highlight
    var stories: [Story]
}

/// `POST /v1/highlights` y `PATCH /v1/highlights/:id` regresan la destacada sola o envuelta en `{ highlight }`.
struct HighlightEnvelope: Decodable {
    let highlight: Highlight

    private enum CodingKeys: String, CodingKey { case highlight }

    init(from decoder: Decoder) throws {
        if let c = try? decoder.container(keyedBy: CodingKeys.self), let wrapped = try? c.decode(Highlight.self, forKey: .highlight) {
            highlight = wrapped
        } else {
            highlight = try Highlight(from: decoder)
        }
    }
}

/// Lo que cambia al editar una destacada (solo se mandan las llaves con valor).
struct HighlightChange: Equatable {
    var title: String? = nil
    var coverStoryId: Int? = nil
    var addStoryIds: [Int] = []
    var removeStoryIds: [Int] = []
    /// Orden completo (opcional).
    var storyIds: [Int]? = nil

    var isEmpty: Bool { title == nil && coverStoryId == nil && addStoryIds.isEmpty && removeStoryIds.isEmpty && storyIds == nil }

    var json: [String: Any] {
        var json: [String: Any] = [:]
        if let title { json["title"] = HighlightLogic.clean(title) }
        if let coverStoryId { json["cover_story_id"] = coverStoryId }
        if !addStoryIds.isEmpty { json["add_story_ids"] = addStoryIds }
        if !removeStoryIds.isEmpty { json["remove_story_ids"] = removeStoryIds }
        if let storyIds { json["story_ids"] = storyIds }
        return json
    }
}

// MARK: - Lógica pura (probada en ContractV8Tests)

enum HighlightLogic {
    static let maxTitle = 30
    static let maxHighlights = 50
    static let maxStories = 100

    /// Título sin espacios de más y a lo mucho 30 caracteres.
    static func clean(_ title: String) -> String {
        String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxTitle))
    }

    static func canSave(title: String) -> Bool { !clean(title).isEmpty }

    /// Tocar una story en la cuadrícula: la agrega al final o la quita (máx. 100).
    static func toggle(_ id: Int, in selection: [Int]) -> [Int] {
        if selection.contains(id) { return selection.filter { $0 != id } }
        guard selection.count < maxStories else { return selection }
        return selection + [id]
    }

    /// Portada: la elegida si sigue en la selección; si no, la primera.
    static func cover(_ chosen: Int?, selection: [Int]) -> Int? {
        if let chosen, selection.contains(chosen) { return chosen }
        return selection.first
    }

    /// Las stories para elegir: las vivas y las del archivo, sin repetir, más nuevas primero.
    static func pickable(live: [Story], archive: [Story]) -> [Story] {
        var seen = Set<Int>()
        return (live + archive)
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.createdAt > $1.createdAt }
    }

    /// Lo que cambia al guardar la edición (solo lo distinto).
    static func change(original: Highlight, stories: [Story], title: String, cover: Int?, removed: Set<Int>) -> HighlightChange {
        var change = HighlightChange()
        let clean = clean(title)
        if !clean.isEmpty, clean != original.title { change.title = clean }
        let remaining = stories.map(\.id).filter { !removed.contains($0) }
        let originalCover = original.coverStoryId ?? stories.first?.id
        if let newCover = HighlightLogic.cover(cover, selection: remaining), newCover != originalCover { change.coverStoryId = newCover }
        change.removeStoryIds = stories.map(\.id).filter { removed.contains($0) }
        return change
    }

    /// Mover una destacada (ordenar en el perfil).
    static func move(_ ids: [Int], from: Int, to: Int) -> [Int] {
        guard ids.indices.contains(from), to >= 0, to < ids.count, from != to else { return ids }
        var result = ids
        result.insert(result.remove(at: from), at: to)
        return result
    }
}

// MARK: - API

extension APIClient {
    func highlights(_ username: String) async throws -> [Highlight] {
        let res: Items<Highlight> = try await request(Self.highlightsCall(username))
        return res.items
    }

    static func highlightsCall(_ username: String) -> Call {
        Call(method: "GET", path: "/v1/users/\(username)/highlights")
    }

    func highlight(_ id: Int) async throws -> HighlightDetail {
        try await request(Call(method: "GET", path: "/v1/highlights/\(id)"))
    }

    func createHighlight(title: String, storyIds: [Int], cover: Int?) async throws -> Highlight {
        let res: HighlightEnvelope = try await request(Self.createHighlightCall(title: title, storyIds: storyIds, cover: cover))
        return res.highlight
    }

    static func createHighlightCall(title: String, storyIds: [Int], cover: Int?) -> Call {
        var json: [String: Any] = ["title": HighlightLogic.clean(title), "story_ids": storyIds]
        if let cover { json["cover_story_id"] = cover }
        return Call(method: "POST", path: "/v1/highlights", json: json)
    }

    func updateHighlight(_ id: Int, _ change: HighlightChange) async throws -> Highlight {
        let res: HighlightEnvelope = try await request(Self.updateHighlightCall(id, change))
        return res.highlight
    }

    static func updateHighlightCall(_ id: Int, _ change: HighlightChange) -> Call {
        Call(method: "PATCH", path: "/v1/highlights/\(id)", json: change.json)
    }

    func reorderHighlights(_ ids: [Int]) async throws {
        try await perform(Call(method: "PATCH", path: "/v1/me/highlights/order", json: ["ids": ids]))
    }

    func deleteHighlight(_ id: Int) async throws {
        try await perform(Call(method: "DELETE", path: "/v1/highlights/\(id)"))
    }
}
