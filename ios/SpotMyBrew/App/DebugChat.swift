#if DEBUG
import Foundation

/// Datos de ejemplo del chat y las stories (v7) para `-mock YES`.
///
/// Pantallas: `inbox` (`-folder strangers`), `chat` (`-conversation 1` direct con "Visto" · `2` grupo · `3` desconocidos;
/// `-typing YES` muestra "escribiendo…"), `chatInfo` (`-conversation 2`), `newConversation`, `share` (hoja "Enviar a…"),
/// `storyCamera`, `storyEditor`, `storyViewer` (de @ana; `-storyIndex 1`), `storyOwn` (la tuya con "Visto por"),
/// `storyViewers` (la lista de quién la vio), `storyArchive` (`-emptyArchive YES` = API sin archivo). El rail sale arriba del feed.
enum MockChat {
    static func at(_ minutes: Double) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: Date().addingTimeInterval(-minutes * 60))
    }

    static func short(_ name: String) -> String {
        let id = name == "rafa" ? 1 : 200 + (MockData.people.firstIndex { $0.name == name } ?? name.count * 7) * 13
        let display = MockData.people.first { $0.name == name }?.display ?? name.capitalized
        return #"{"id":\#(id),"username":"\#(name)","display_name":"\#(display)","avatar_url":null}"#
    }

    static func userId(_ name: String) -> Int { name == "rafa" ? 1 : 200 + (MockData.people.firstIndex { $0.name == name } ?? name.count * 7) * 13 }

    /// Mensajes enviados en esta sesión (conversación → JSON).
    static var sent: [Int: [String]] = [:]
    static var nextId = 900
    static var deleted: Set<Int> = []
    static var moved: Set<Int> = []

    static func message(_ id: Int, _ conv: Int, _ who: String?, _ minutes: Double, kind: String = "text", body: String? = nil,
                        photo: Int? = nil, checkin: String? = nil, system: String? = nil, story: Bool = false, duration: Int? = nil) -> String {
        let del = deleted.contains(id)
        let photoURL = photo.map { "\"\(MockPhotos.url($0, beer: $0 % 2 == 1))\"" } ?? "null"
        let storyJSON = story ? #"{"id":71,"user_id":1,"media_type":"photo","media_url":"\#(MockPhotos.url(2, beer: false))","poster_url":null,"expires_at":"\#(at(-600))"}"# : "null"
        return """
        {"id":\(id),"conversation_id":\(conv),"kind":"\(kind)","body":\(del ? "null" : body.map { "\"\($0)\"" } ?? "null"),
         "photo_url":\(del ? "null" : kind == "video" ? photoURL : (kind == "photo" ? photoURL : "null")),"video_url":\(kind == "video" ? "\"https://\(MockPhotos.host)/v.mp4\"" : "null"),
         "poster_url":\(kind == "video" ? photoURL : "null"),"duration_ms":\(duration.map(String.init) ?? "null"),
         "checkin":\(del ? "null" : checkin ?? "null"),"story":\(storyJSON),"user":\(who.map(short) ?? "null"),
         "system":\(system.map { #"{"event":"\#($0)","target":null}"# } ?? "null"),"created_at":"\(at(minutes))","deleted":\(del)}
        """
    }

    static func messages(_ conv: Int) -> [String] {
        var items: [String]
        switch conv {
        case 2:
            items = [
                message(20, 2, "rafa", 60 * 26, kind: "system", body: "@rafa creó el grupo “Café de los viernes”", system: "created"),
                message(21, 2, "beto", 60 * 25, body: "¿Quién se apunta el viernes?"),
                message(22, 2, "caro", 60 * 24.9, body: "Yo! ¿A qué hora?"),
                message(23, 2, "rafa", 60 * 24.5, body: "Como a las 9 en Tostador Norte"),
                message(24, 2, "beto", 45, kind: "checkin", body: "Miren lo que probé hoy 👇",
                        checkin: MockData.checkin(2, user: "beto", rating: 5.0, drink: "IPA", note: "La Lupulosa recién salida. Brutal.", cafe: 11, minutesAgo: 50, photo: true)),
                message(25, 2, "caro", 30, kind: "photo", photo: 3),
                message(26, 2, "caro", 29, body: "Así quedó el latte de hoy"),
            ]
        case 3:
            items = [message(30, 3, "pau", 90, body: "¡Hola! Vi tu calificación de Café La Mesa, ¿qué me recomiendas pedir?")]
        default:
            items = [
                message(10, 1, "ana", 60 * 28, body: "¿Ya fuiste al nuevo de Zona Río?"),
                message(11, 1, "rafa", 60 * 27.9, body: "Todavía no, ¿qué tal está?"),
                message(12, 1, "ana", 60 * 27.8, body: "Muy bueno, el cold brew está brutal"),
                message(13, 1, "ana", 60 * 3, kind: "checkin",
                        checkin: MockData.checkin(1, user: "ana", rating: 4.5, drink: "Latte", note: "El arte latte bien bonito.", cafe: 2, minutesAgo: 12, photo: true)),
                message(14, 1, "ana", 60 * 2.9, kind: "story_reply", body: "Jajaja yo también quiero 😍", story: true),
                message(15, 1, "rafa", 12, kind: "video", photo: 6, duration: 7000),
                message(16, 1, "rafa", 11, body: "Mañana vamos, te aviso 🙌"),
            ]
        }
        return items + (sent[conv] ?? [])
    }

    static func conversation(_ id: Int, all: Bool = false) -> String {
        let me = #"{"id":1,"username":"rafa","display_name":"Rafael","avatar_url":null,"role":"admin"}"#
        func member(_ n: String, _ role: String = "member") -> String { String(short(n).dropLast()) + #","role":"\#(role)"}"# }
        let msgs = messages(id)
        let last = msgs.last ?? "null"
        switch id {
        case 2:
            let members = ["beto", "caro", "luis", "dani"].map { member($0) }
            return """
            {"id":2,"kind":"group","title":"Café de los viernes","avatar_url":null,"other_user":null,
             "members":[\(((all ? [me] : []) + members).joined(separator: ","))],"members_count":5,"last_message":\(last),
             "unread_count":\(sent[2] == nil ? 2 : 0),"folder":"inbox","muted":false,"role":"admin","seen_message_id":null,"created_at":"\(at(60 * 26))","last_message_at":"\(at(29))"}
            """
        case 3:
            let folder = moved.contains(3) || sent[3] != nil ? "inbox" : "strangers"
            return """
            {"id":3,"kind":"direct","title":"Paulina Soto","avatar_url":null,"other_user":\(short("pau")),
             "members":[\(((all ? [me] : []) + [member("pau")]).joined(separator: ","))],"members_count":2,"last_message":\(last),
             "unread_count":\(folder == "strangers" ? 1 : 0),"folder":"\(folder)","muted":false,"role":"member","seen_message_id":null,"created_at":"\(at(90))","last_message_at":"\(at(90))"}
            """
        case 4:
            return """
            {"id":4,"kind":"direct","title":"Luis Ochoa","avatar_url":null,"other_user":\(short("luis")),
             "members":[\(member("luis"))],"members_count":2,"last_message":\(message(40, 4, "luis", 60 * 30, body: "Va, nos vemos ahí")),
             "unread_count":0,"folder":"inbox","muted":true,"role":"member","seen_message_id":40,"created_at":"\(at(60 * 40))","last_message_at":"\(at(60 * 30))"}
            """
        default:
            return """
            {"id":1,"kind":"direct","title":"Ana Robles","avatar_url":null,"other_user":\(short("ana")),
             "members":[\(((all ? [me] : []) + [member("ana")]).joined(separator: ","))],"members_count":2,"last_message":\(last),
             "unread_count":0,"folder":"inbox","muted":false,"role":"member","seen_message_id":\(sent[1] == nil ? 16 : 0),"created_at":"\(at(60 * 28))","last_message_at":"\(at(11))"}
            """
        }
    }

    static func story(_ id: Int, user: String, minutes: Double, photo: Int, viewed: Bool, caption: String?, cafe: Int?, drink: String?, views: Int? = nil) -> String {
        let c = cafe.map { MockData.find($0) }
        return """
        {"id":\(id),"user":\(short(user)),"media_type":"photo","media_url":"\(MockPhotos.url(photo, beer: photo % 2 == 1))","poster_url":null,"duration_ms":null,
         "caption":\(caption.map { "\"\($0)\"" } ?? "null"),"cafe":\(c.map { #"{"id":\#($0.id),"name":"\#($0.name)","kind":"\#($0.kind.rawValue)"}"# } ?? "null"),
         "drink":\(drink.map { "\"\($0)\"" } ?? "null"),"created_at":"\(at(minutes))","expires_at":"\(at(minutes - 60 * 24))","viewed":\(viewed)\(views.map { ",\"views_count\":\($0)" } ?? "")}
        """
    }

    static var rail: String {
        let own = UserDefaults.standard.bool(forKey: "myStory") || UserDefaults.standard.string(forKey: "screen")?.hasPrefix("storyOwn") == true
            || UserDefaults.standard.string(forKey: "screen") == "storyViewers"
        var groups: [String] = []
        if own {
            groups.append(#"{"user":\#(short("rafa")),"stories":[\#(story(80, user: "rafa", minutes: 120, photo: 2, viewed: false, caption: "Domingo de café ☕️", cafe: 2, drink: "Flat white", views: 14))],"has_unseen":false}"#)
        }
        groups += [
            #"{"user":\#(short("ana")),"stories":[\#(story(70, user: "ana", minutes: 300, photo: 1, viewed: false, caption: "Probando el nuevo tueste", cafe: 1, drink: "Cold brew")),\#(story(71, user: "ana", minutes: 60, photo: 5, viewed: false, caption: nil, cafe: nil, drink: nil))],"has_unseen":true}"#,
            #"{"user":\#(short("beto")),"stories":[\#(story(72, user: "beto", minutes: 200, photo: 3, viewed: false, caption: "Viernes de IPA 🍺", cafe: 11, drink: "IPA"))],"has_unseen":true}"#,
            #"{"user":\#(short("caro")),"stories":[\#(story(73, user: "caro", minutes: 500, photo: 6, viewed: true, caption: nil, cafe: 2, drink: "Latte"))],"has_unseen":false}"#,
            #"{"user":\#(short("luis")),"stories":[\#(story(74, user: "luis", minutes: 700, photo: 7, viewed: true, caption: nil, cafe: nil, drink: nil))],"has_unseen":false}"#,
            #"{"user":\#(short("sofi")),"stories":[\#(story(75, user: "sofi", minutes: 40, photo: 4, viewed: false, caption: nil, cafe: 12, drink: "Pale Ale"))],"has_unseen":true}"#,
        ]
        return "{\"items\":[\(groups.joined(separator: ","))]}"
    }

    static func response(method: String, path p: [String], query: [String: String], body: [String: Any]) -> (Int, String)? {
        if p == ["conversations", "unread_count"] { return (200, #"{"inbox":\#(sent[2] == nil ? 1 : 0),"strangers":\#(moved.contains(3) || sent[3] != nil ? 0 : 1)}"#) }
        if p == ["conversations"], method == "GET" {
            if UserDefaults.standard.bool(forKey: "emptyInbox") { return (200, #"{"items":[],"next_cursor":null}"#) }
            let folder = query["folder"] ?? "inbox"
            let ids = folder == "strangers" ? [3] : [2, 1, 4, 3]
            let items = ids.map { conversation($0) }.filter { $0.contains("\"folder\":\"\(folder)\"") }
            return (200, "{\"items\":[\(items.joined(separator: ","))],\"next_cursor\":null}")
        }
        if p == ["conversations"], method == "POST" {
            let ids = body["user_ids"] as? [Int] ?? []
            return (ids.count > 1 ? 201 : 200, conversation(ids.count > 1 ? 2 : 1, all: true))
        }
        if p.count >= 2, p[0] == "conversations", let id = Int(p[1]) {
            if p.count == 2 {
                if method == "PATCH", body["folder"] != nil { moved.insert(id) }
                var json = conversation(id, all: true)
                if method == "PATCH", let muted = body["muted"] as? Bool { json = json.replacingOccurrences(of: "\"muted\":false", with: "\"muted\":\(muted)") }
                return (200, json)
            }
            switch p[2] {
            case "messages" where method == "GET":
                return (200, "{\"items\":[\(messages(id).reversed().joined(separator: ","))],\"next_before\":null}")
            case "messages":
                nextId += 1
                let kind = body["checkin_id"] != nil ? "checkin" : body["video"] != nil ? "video" : body["photo"] != nil ? "photo" : "text"
                let json = message(nextId, id, "rafa", 0, kind: kind, body: (body["body"] as? String)?.replacingOccurrences(of: "\"", with: "'"), photo: kind == "text" ? nil : 4)
                sent[id, default: []].append(json)
                return (201, json)
            case "read":
                return (200, #"{"conversation_id":\#(id),"message_id":\#(body["message_id"] ?? 0),"unread":{"inbox":0,"strangers":\#(moved.contains(3) ? 0 : 1)}}"#)
            case "members":
                return method == "DELETE" ? (204, "") : (200, conversation(id, all: true))
            default: break
            }
        }
        if p.count == 2, p[0] == "messages", method == "DELETE", let id = Int(p[1]) { deleted.insert(id); return (204, "") }
        if p.count == 3, p[0] == "checkins", p[2] == "share" { return (201, #"{"conversation_ids":[1]}"#) }
        if p == ["stories"], method == "GET" { return (200, rail) }
        if p == ["me", "stories", "archive"] {
            if UserDefaults.standard.bool(forKey: "emptyArchive") { return (404, "") }
            let rows: [(Int, Double, Int, String?, Int?, String?, Int)] = [
                (60, 60 * 30, 2, "Domingo de café ☕️", 2, "Flat white", 14), (61, 60 * 31, 5, nil, nil, nil, 9),
                (62, 60 * 53, 3, "Viernes de IPA", 11, "IPA", 22), (63, 60 * 54, 6, nil, 1, "Cold brew", 7),
                (64, 60 * 55, 1, nil, nil, nil, 3), (65, 60 * 24 * 6, 7, "La mejor terraza", 12, nil, 31),
            ]
            let items = rows.map { r in
                String(story(r.0, user: "rafa", minutes: r.1, photo: r.2, viewed: false, caption: r.3, cafe: r.4, drink: r.5, views: r.6).dropLast()) + #","expired":true}"#
            }
            return (200, "{\"items\":[\(items.joined(separator: ","))],\"next_before\":null}")
        }
        if p == ["stories"], method == "POST" { return (201, story(81, user: "rafa", minutes: 0, photo: 2, viewed: false, caption: nil, cafe: nil, drink: nil, views: 0)) }
        if p.count == 3, p[0] == "stories", p[2] == "view" { return (200, #"{"viewed":true,"viewed_at":"\#(at(0))"}"#) }
        if p.count == 3, p[0] == "stories", p[2] == "reply" { return (201, message(950, 1, "rafa", 0, kind: "story_reply", body: body["body"] as? String, story: true)) }
        if p.count == 3, p[0] == "stories", p[2] == "viewers" {
            let names = ["ana", "beto", "caro", "luis", "dani", "sofi", "misa", "pau"]
            let items = names.enumerated().map { #"{"user":\#(short($0.element)),"viewed_at":"\#(at(Double(5 + $0.offset * 11)))"}"# }
            return (200, "{\"items\":[\(items.joined(separator: ","))],\"next_before\":null,\"views_count\":14}")
        }
        if p.count == 2, p[0] == "stories", method == "DELETE" { return (204, "") }
        if p.count == 3, p[0] == "users", p[2] == "stories" { return (200, #"{"items":[]}"#) }
        return nil
    }

    /// Abre la pantalla pedida con `-screen`.
    @MainActor
    static func configure(_ screen: String, app: AppState) -> Bool {
        let conv = UserDefaults.standard.integer(forKey: "conversation")
        switch screen {
        case "inbox":
            app.tab = .inicio
            app.inicioPath.append(Route.inbox)
        case "chat":
            app.tab = .inicio
            app.inicioPath.append(Route.inbox)
            app.inicioPath.append(Route.conversation(conv > 0 ? conv : 1))
            if UserDefaults.standard.bool(forKey: "typing") {
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(1.2))
                    app.chat.simulate(.typing(conversationId: conv > 0 ? conv : 1, user: CheckinUser(id: userId("ana"), username: conv == 2 ? "caro" : "ana", displayName: nil, avatarUrl: nil)))
                }
            }
        case "chatInfo":
            app.tab = .inicio
            app.inicioPath.append(Route.inbox)
            app.inicioPath.append(Route.conversation(conv > 0 ? conv : 2))
            app.inicioPath.append(Route.chatInfo(conv > 0 ? conv : 2))
        case "newConversation":
            app.tab = .inicio
            app.inicioPath.append(Route.inbox)
            app.inicioPath.append(Route.newConversation)
        case "share":
            app.tab = .inicio
            let json = MockData.checkin(1, user: "ana", rating: 4.5, drink: "Latte", note: "El arte latte bien bonito.", cafe: 2, minutesAgo: 12, photo: true)
            app.sharing = try? APIDate.decoder().decode(Checkin.self, from: Data(json.utf8))
        case "storyArchive":
            app.tab = .perfil
            app.perfilPath.append(Route.storyArchive)
        case "storyCamera", "storyEditor":
            app.tab = .inicio
            app.composingStory = true
        case "storyViewer", "storyOwn", "storyViewers":
            app.tab = .inicio
            guard let groups = try? APIDate.decoder().decode(StoryRail.self, from: Data(rail.utf8)).items else { return true }
            let own = screen != "storyViewer"
            let index = own ? 0 : groups.firstIndex { $0.user.username == "ana" } ?? 0
            let story = UserDefaults.standard.integer(forKey: "storyIndex")
            app.storyViewer = StorySession(groups: groups, start: .init(group: index, story: min(story, groups[index].stories.count - 1)))
        default:
            return false
        }
        return true
    }
}

extension ChatStore {
    /// Solo modo de ejemplo: finge un evento del canal.
    func simulate(_ event: CableEvent) { debugHandle(event) }
}
#endif
