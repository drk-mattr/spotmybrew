import Foundation

/// Endpoints del chat, compartir y stories (contrato v7). Cada uno tiene su `Call` para probarlo sin red.
extension APIClient {
    // MARK: Conversaciones

    func conversations(_ folder: ChatFolder, cursor: String? = nil) async throws -> ConversationsPage {
        try await request(Self.conversationsCall(folder, cursor: cursor))
    }

    static func conversationsCall(_ folder: ChatFolder, cursor: String?) -> Call {
        Call(method: "GET", path: "/v1/conversations", query: ["folder": folder.rawValue, "cursor": cursor?.isEmpty == false ? cursor : nil])
    }

    func chatUnread() async throws -> UnreadFolders {
        try await request(Call(method: "GET", path: "/v1/conversations/unread_count"))
    }

    func conversation(_ id: Int) async throws -> Conversation {
        try await request(Call(method: "GET", path: "/v1/conversations/\(id)"))
    }

    /// Una persona = direct (el que ya existía o uno nuevo); varias = grupo nuevo.
    func createConversation(userIds: [Int], title: String?) async throws -> Conversation {
        try await request(Self.createConversationCall(userIds: userIds, title: title))
    }

    static func createConversationCall(userIds: [Int], title: String?) -> Call {
        var seen = Set<Int>()
        let ids = userIds.filter { seen.insert($0).inserted }
        var json: [String: Any] = ["user_ids": ids]
        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if ids.count > 1, !trimmed.isEmpty { json["title"] = String(trimmed.prefix(60)) }
        return Call(method: "POST", path: "/v1/conversations", json: json)
    }

    /// Lo que se cambia en PATCH /v1/conversations/:id.
    enum ConversationChange: Equatable {
        case title(String)
        /// signed_id de la foto nueva; nil la quita.
        case avatar(String?)
        case muted(Bool)
        case moveToInbox
    }

    func updateConversation(_ id: Int, _ change: ConversationChange) async throws -> Conversation {
        try await request(Self.updateConversationCall(id, change))
    }

    static func updateConversationCall(_ id: Int, _ change: ConversationChange) -> Call {
        let json: [String: Any] = switch change {
        case .title(let t): ["title": String(t.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))]
        case .avatar(let signed): ["avatar": signed ?? NSNull()]
        case .muted(let on): ["muted": on]
        case .moveToInbox: ["folder": "inbox"]
        }
        return Call(method: "PATCH", path: "/v1/conversations/\(id)", json: json)
    }

    func addMembers(_ id: Int, userIds: [Int]) async throws -> Conversation {
        try await request(Call(method: "POST", path: "/v1/conversations/\(id)/members", json: ["user_ids": userIds]))
    }

    /// Un admin saca a alguien, o tú te sales (con tu @usuario).
    func removeMember(_ id: Int, username: String) async throws {
        try await perform(Self.removeMemberCall(id, username: username))
    }

    static func removeMemberCall(_ id: Int, username: String) -> Call {
        let name = username.hasPrefix("@") ? String(username.dropFirst()) : username
        return Call(method: "DELETE", path: "/v1/conversations/\(id)/members/\(name)")
    }

    // MARK: Mensajes

    func messages(_ conversationId: Int, before: Int? = nil) async throws -> MessagesPage {
        try await request(Call(method: "GET", path: "/v1/conversations/\(conversationId)/messages", query: ["before": before.map(String.init)]))
    }

    /// Lo que se manda en un mensaje.
    enum OutgoingMessage: Equatable {
        case text(String)
        case photo(signedId: String, caption: String?)
        case video(signedId: String, poster: String?, durationMs: Int, caption: String?)
        case checkin(Int, note: String?)
    }

    func send(_ conversationId: Int, _ message: OutgoingMessage) async throws -> ChatMessage {
        try await request(Self.sendCall(conversationId, message))
    }

    static func sendCall(_ conversationId: Int, _ message: OutgoingMessage) -> Call {
        func clean(_ s: String?) -> String? {
            let t = s?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return t.isEmpty ? nil : String(t.prefix(2000))
        }
        var json: [String: Any] = [:]
        switch message {
        case .text(let body): json["body"] = clean(body) ?? ""
        case .photo(let id, let caption):
            json["photo"] = id
            if let c = clean(caption) { json["body"] = c }
        case .video(let id, let poster, let ms, let caption):
            json["video"] = id
            if let poster { json["poster"] = poster }
            json["duration_ms"] = min(ms, VideoPrep.chatMaxMs)
            if let c = clean(caption) { json["body"] = c }
        case .checkin(let id, let note):
            json["checkin_id"] = id
            if let c = clean(note) { json["body"] = c }
        }
        return Call(method: "POST", path: "/v1/conversations/\(conversationId)/messages", json: json)
    }

    func deleteMessage(_ id: Int) async throws {
        try await perform(Call(method: "DELETE", path: "/v1/messages/\(id)"))
    }

    @discardableResult
    func markConversationRead(_ id: Int, messageId: Int?) async throws -> ReadResult {
        try await request(Self.readCall(id, messageId: messageId))
    }

    static func readCall(_ id: Int, messageId: Int?) -> Call {
        Call(method: "POST", path: "/v1/conversations/\(id)/read", json: messageId.map { ["message_id": $0] } ?? [:])
    }

    // MARK: Compartir

    /// Manda la calificación a personas (direct) y conversaciones, con un mensaje opcional.
    func share(checkin id: Int, userIds: [Int], conversationIds: [Int], note: String?) async throws -> ShareResult {
        try await request(Self.shareCall(checkin: id, userIds: userIds, conversationIds: conversationIds, note: note))
    }

    static func shareCall(checkin id: Int, userIds: [Int], conversationIds: [Int], note: String?) -> Call {
        var json: [String: Any] = ["user_ids": userIds, "conversation_ids": conversationIds]
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmed.isEmpty { json["body"] = String(trimmed.prefix(2000)) }
        return Call(method: "POST", path: "/v1/checkins/\(id)/share", json: json)
    }

    // MARK: Stories

    func storyRail(near: (lat: Double, lng: Double)?) async throws -> StoryRail {
        try await request(Self.storyRailCall(near: near))
    }

    static func storyRailCall(near: (lat: Double, lng: Double)?) -> Call {
        Call(method: "GET", path: "/v1/stories", query: [
            "lat": near.map { String(format: "%.6f", $0.lat) }, "lng": near.map { String(format: "%.6f", $0.lng) },
        ])
    }

    func userStories(_ username: String) async throws -> [Story] {
        let res: Items<Story> = try await request(Call(method: "GET", path: "/v1/users/\(username)/stories"))
        return res.items
    }

    func createStory(_ draft: StoryUpload) async throws -> Story {
        try await request(Self.createStoryCall(draft))
    }

    static func createStoryCall(_ draft: StoryUpload) -> Call {
        var json: [String: Any] = ["media": draft.media, "media_type": draft.mediaType.rawValue]
        if let poster = draft.poster { json["poster"] = poster }
        if draft.mediaType == .video { json["duration_ms"] = min(max(1, draft.durationMs ?? 1), VideoPrep.storyMaxMs) }
        let caption = draft.caption?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !caption.isEmpty { json["caption"] = String(caption.prefix(200)) }
        if let cafe = draft.cafeId { json["cafe_id"] = cafe }
        let drink = draft.drink?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !drink.isEmpty { json["drink"] = String(drink.prefix(60)) }
        return Call(method: "POST", path: "/v1/stories", json: json)
    }

    /// Tu archivo (stories que ya pasaron sus 24 h). 404 mientras el API no lo tenga.
    func storyArchive(before: Int? = nil) async throws -> StoryArchivePage {
        try await request(Self.storyArchiveCall(before: before))
    }

    static func storyArchiveCall(before: Int?) -> Call {
        Call(method: "GET", path: "/v1/me/stories/archive", query: ["before": before.map(String.init)])
    }

    func deleteStory(_ id: Int) async throws {
        try await perform(Call(method: "DELETE", path: "/v1/stories/\(id)"))
    }

    func markStoryViewed(_ id: Int) async throws {
        try await perform(Call(method: "POST", path: "/v1/stories/\(id)/view"))
    }

    func storyViewers(_ id: Int, before: Int? = nil) async throws -> StoryViewersPage {
        try await request(Call(method: "GET", path: "/v1/stories/\(id)/viewers", query: ["before": before.map(String.init)]))
    }

    func replyToStory(_ id: Int, body: String) async throws -> ChatMessage {
        try await request(Self.storyReplyCall(id, body: body))
    }

    static func storyReplyCall(_ id: Int, body: String) -> Call {
        Call(method: "POST", path: "/v1/stories/\(id)/reply", json: ["body": String(body.trimmingCharacters(in: .whitespacesAndNewlines).prefix(2000))])
    }
}
