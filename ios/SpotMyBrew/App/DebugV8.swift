#if DEBUG
import Foundation

/// Datos de ejemplo del contrato v8 para `-mock YES`: destacadas, sugerencias e invitaciones.
///
/// Pantallas: `suggestions` (lista completa), `people` con la caja vacía (sugerencias), `profile` (tus destacadas,
/// "+ Nueva" e "Invitar amigos"; `-newHighlight YES` abre el alta, `-openHighlight YES` abre la primera,
/// `-editHighlight YES` la edita), `user -user ana -openHighlight YES` (destacada de otra persona),
/// `storyOwn -destacar YES` ("Destacar" desde el visor), `storyArchive`. En el feed el carrusel sale después de la
/// 3.ª tarjeta; `-following 1` lo sube hasta arriba y `-following 0` muestra "Encuentra gente para seguir" en el perfil.
/// `-noHighlights YES` = API sin destacadas; `-noSuggestions YES` = sin sugerencias. `-inviteRef ana` finge el link
/// `/i/ana` abierto antes de entrar (con `-screen login`).
enum MockV8 {
    /// Destacadas de esta sesión (se pueden crear, editar y borrar).
    static var highlights: [String: [(id: Int, title: String, stories: [Int], cover: Int?)]] = [
        "rafa": [
            (1, "Cafés TJ", [60, 63, 80], 60),
            (2, "Cervezas", [62, 65], 62),
            (3, "Viajes", [65, 61], nil),
        ],
        "ana": [
            (11, "Lattes", [170, 171, 172], 171),
            (12, "Roadtrip", [173], nil),
        ],
    ]
    static var nextId = 40

    /// Las stories que existen en el modo de ejemplo (id → JSON), del archivo, el rail y las de @ana.
    static func storyJSON(_ id: Int, highlightIdsFor owner: String? = nil) -> String? {
        let rows: [Int: (user: String, minutes: Double, photo: Int, caption: String?, cafe: Int?, drink: String?, views: Int?)] = [
            60: ("rafa", 60 * 30, 2, "Domingo de café ☕️", 2, "Flat white", 14), 61: ("rafa", 60 * 31, 5, nil, nil, nil, 9),
            62: ("rafa", 60 * 53, 3, "Viernes de IPA", 11, "IPA", 22), 63: ("rafa", 60 * 54, 6, nil, 1, "Cold brew", 7),
            64: ("rafa", 60 * 55, 1, nil, nil, nil, 3), 65: ("rafa", 60 * 24 * 6, 7, "La mejor terraza", 12, nil, 31),
            80: ("rafa", 120, 2, "Domingo de café ☕️", 2, "Flat white", 14),
            170: ("ana", 60 * 40, 0, "El mejor latte de la ciudad", 2, "Latte", nil), 171: ("ana", 60 * 70, 4, nil, 1, "Latte", nil),
            172: ("ana", 60 * 100, 6, "Arte latte 🎨", 3, nil, nil), 173: ("ana", 60 * 24 * 9, 7, "Camino a Ensenada", nil, nil, nil),
        ]
        guard let r = rows[id] else { return nil }
        var json = MockChat.story(id, user: r.user, minutes: r.minutes, photo: r.photo, viewed: true, caption: r.caption, cafe: r.cafe, drink: r.drink, views: r.views)
        let expired = r.minutes > 60 * 24
        if expired { json = String(json.dropLast()) + #","expired":true}"# }
        if r.user == "rafa" {
            let ids = (highlights["rafa"] ?? []).filter { $0.stories.contains(id) }.map { String($0.id) }
            json = String(json.dropLast()) + #","highlight_ids":[\#(ids.joined(separator: ","))]}"#
        }
        return json
    }

    static func highlightJSON(_ h: (id: Int, title: String, stories: [Int], cover: Int?)) -> String {
        let cover = h.cover ?? h.stories.first
        let photo = cover.flatMap { storyJSON($0) }.flatMap { json -> String? in
            guard let r = json.range(of: #""media_url":""#) else { return nil }
            let rest = json[r.upperBound...]
            return rest.firstIndex(of: "\"").map { String(rest[..<$0]) }
        }
        return """
        {"id":\(h.id),"title":"\(h.title)","cover_url":\(photo.map { "\"\($0)\"" } ?? "null"),"stories_count":\(h.stories.count),
         "cover_story_id":\(cover.map(String.init) ?? "null"),"updated_at":"\(MockChat.at(60))"}
        """
    }

    static func find(_ id: Int) -> (owner: String, index: Int)? {
        for (owner, list) in highlights { if let i = list.firstIndex(where: { $0.id == id }) { return (owner, i) } }
        return nil
    }

    static let suggestionRows: [(user: String, reason: String, mutuals: [String], count: Int)] = [
        ("ana", "friends_of_friends", ["beto", "caro"], 4),
        ("misa", "friends_of_friends", ["luis"], 1),
        ("pau", "same_places", [], 0),
        ("dani", "nearby", [], 0),
        ("anahi", "friends_of_friends", ["beto", "sofi"], 2),
        ("andres", "popular", [], 0),
    ]

    static func response(method: String, path p: [String], query: [String: String], body: [String: Any]) -> (Int, String)? {
        let noHighlights = UserDefaults.standard.bool(forKey: "noHighlights")
        // Destacadas
        if p.count == 3, p[0] == "users", p[2] == "highlights" {
            if noHighlights { return (404, "") }
            return (200, MockData.list((highlights[p[1]] ?? []).map(highlightJSON)))
        }
        if p == ["users", "rafa"], let following {
            let json = MockData.user("rafa")
            let fixed = json.replacingOccurrences(of: #""following_count":\d+"#, with: "\"following_count\":\(following)", options: .regularExpression)
            return (200, fixed)
        }
        if p.count == 3, p[0] == "users", p[1] == "rafa", p[2] == "stories" {
            return (200, MockData.list([storyJSON(80)].compactMap { $0 }))
        }
        if p == ["me", "highlights", "order"], method == "PATCH" {
            let ids = body["ids"] as? [Int] ?? []
            let list = highlights["rafa"] ?? []
            highlights["rafa"] = ids.compactMap { id in list.first { $0.id == id } }
            return (200, #"{"ok":true}"#)
        }
        if p == ["highlights"], method == "POST" {
            nextId += 1
            let h = (id: nextId, title: body["title"] as? String ?? "", stories: body["story_ids"] as? [Int] ?? [], cover: body["cover_story_id"] as? Int)
            highlights["rafa", default: []].insert(h, at: 0) // la nueva sale primero (como en el API)
            return (201, highlightJSON(h))
        }
        if p.count == 2, p[0] == "highlights", let id = Int(p[1]) {
            if noHighlights { return (404, "") }
            guard let (owner, i) = find(id) else { return (404, #"{"error":"No encontramos esa destacada."}"#) }
            switch method {
            case "DELETE":
                highlights[owner]?.remove(at: i)
                return (204, "")
            case "PATCH":
                var h = highlights[owner]![i]
                if let title = body["title"] as? String { h.title = title }
                if let cover = body["cover_story_id"] as? Int { h.cover = cover }
                if let add = body["add_story_ids"] as? [Int] { h.stories += add.filter { !h.stories.contains($0) } }
                if let remove = body["remove_story_ids"] as? [Int] {
                    h.stories.removeAll { remove.contains($0) }
                    if let c = h.cover, remove.contains(c) { h.cover = h.stories.first }
                }
                if let order = body["story_ids"] as? [Int] { h.stories = order }
                highlights[owner]![i] = h
                return (200, highlightJSON(h))
            default:
                let h = highlights[owner]![i]
                let stories = h.stories.compactMap { storyJSON($0) }
                return (200, #"{"highlight":\#(highlightJSON(h)),"stories":[\#(stories.joined(separator: ","))]}"#)
            }
        }
        // Sugerencias
        if p == ["suggestions"] {
            if UserDefaults.standard.bool(forKey: "noSuggestions") { return (200, #"{"items":[]}"#) }
            let limit = Int(query["limit"] ?? "") ?? 20
            let items = suggestionRows.prefix(limit).map { r in
                #"{"user":\#(MockData.user(r.user)),"reason":"\#(r.reason)","mutuals_count":\#(r.count),"mutuals":[\#(r.mutuals.map(MockChat.short).joined(separator: ","))]}"#
            }
            return (200, MockData.list(Array(items)))
        }
        if p.count == 3, p[0] == "suggestions", p[2] == "dismiss" { return (200, #"{"ok":true}"#) }
        return nil
    }

    /// Lo que v8 agrega a /v1/me.
    static var meExtras: String {
        #","following_count":\#(following ?? 24),"invite_url":"https://spotmybrew.com/i/rafa","invited_count":3"#
    }

    /// `-following N`: a cuántos sigues (en /v1/me y en tu perfil).
    static var following: Int? {
        UserDefaults.standard.string(forKey: "following").flatMap { Int($0) }
    }

    @MainActor
    static func configure(_ screen: String, app: AppState) -> Bool {
        switch screen {
        case "suggestions":
            app.tab = .perfil
            app.perfilPath.append(Route.suggestions)
        default:
            return false
        }
        return true
    }
}
#endif
