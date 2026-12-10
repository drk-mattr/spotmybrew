import AVFoundation
import XCTest
@testable import SpotMyBrew

/// Contrato v7: chat (modelos, Action Cable, bandejas), compartir y video.
final class ChatTests: XCTestCase {
    private let decoder = APIDate.decoder()
    private let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")

    private func body(_ call: APIClient.Call) throws -> [String: Any] {
        let req = try client.makeRequest(call)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(req.httpBody)) as? [String: Any])
    }

    private func user(_ id: Int, _ name: String) -> String {
        #"{"id":\#(id),"username":"\#(name)","display_name":null,"avatar_url":null}"#
    }

    private func messageJSON(_ id: Int, conv: Int = 7, from: Int = 2, kind: String = "text", body: String? = "hola", extra: String = "") -> String {
        """
        {"id":\(id),"conversation_id":\(conv),"kind":"\(kind)","body":\(body.map { "\"\($0)\"" } ?? "null"),"photo_url":null,"video_url":null,
         "poster_url":null,"duration_ms":null,"checkin":null,"story":null,"user":\(user(from, from == 1 ? "rafa" : "ana")),"system":null,
         "created_at":"2026-12-05T10:00:00.123Z","deleted":false\(extra)}
        """
    }

    private func conversationJSON(_ id: Int = 7, kind: String = "direct", folder: String = "inbox", unread: Int = 0, last: String? = nil, at: String = "2026-12-05T10:00:00.123Z") -> String {
        """
        {"id":\(id),"kind":"\(kind)","title":"Ana","avatar_url":null,"other_user":\(kind == "direct" ? user(2, "ana") : "null"),
         "members":[\(user(2, "ana").dropLast()),"role":"member"}],"members_count":2,"last_message":\(last ?? "null"),"unread_count":\(unread),
         "folder":"\(folder)","muted":false,"role":"member","seen_message_id":12,"created_at":"2026-12-01T10:00:00.000Z","last_message_at":"\(at)"}
        """
    }

    // MARK: Decodificación

    func testDecodesConversationWithMillisecondDates() throws {
        let c = try decoder.decode(Conversation.self, from: Data(conversationJSON(last: messageJSON(12)).utf8))
        XCTAssertEqual(c.id, 7)
        XCTAssertFalse(c.isGroup)
        XCTAssertEqual(c.otherUser?.username, "ana")
        XCTAssertEqual(c.members.first?.role, "member")
        XCTAssertEqual(c.seenMessageId, 12)
        XCTAssertEqual(c.lastMessage?.body, "hola")
        XCTAssertEqual(c.folder, .inbox)
        XCTAssertNotNil(c.lastMessageAt)
        XCTAssertEqual(c.displayTitle, "Ana")
    }

    func testUnknownFolderAndMissingFieldsAreLenient() throws {
        let c = try decoder.decode(Conversation.self, from: Data(#"{"id":3,"kind":"group","title":null,"folder":"weird","members":[{"id":5,"username":"beto"},{"id":6,"username":"caro"}]}"#.utf8))
        XCTAssertEqual(c.folder, .inbox)
        XCTAssertTrue(c.isGroup)
        XCTAssertEqual(c.unreadCount, 0)
        // Grupo sin nombre: se arma con los miembros.
        XCTAssertEqual(c.displayTitle, "beto, caro")
    }

    func testDecodesMessageKinds() throws {
        let video = try decoder.decode(ChatMessage.self, from: Data(messageJSON(1, kind: "video", body: nil, extra: "").replacingOccurrences(of: "\"duration_ms\":null", with: "\"duration_ms\":7000").utf8))
        XCTAssertEqual(video.kind, .video)
        XCTAssertEqual(ChatLogic.duration(video.durationMs), "0:07")

        let system = try decoder.decode(ChatMessage.self, from: Data(messageJSON(2, kind: "system", body: "@ana agregó a @beto").replacingOccurrences(of: "\"system\":null", with: #""system":{"event":"added","target":{"id":3,"username":"beto","display_name":null,"avatar_url":null}}"#).utf8))
        XCTAssertTrue(system.isSystem)
        XCTAssertEqual(system.system?.event, "added")
        XCTAssertEqual(system.system?.target?.username, "beto")

        // Calificación borrada (null) o rara: el mensaje igual se decodifica.
        let shared = try decoder.decode(ChatMessage.self, from: Data(messageJSON(3, kind: "checkin").replacingOccurrences(of: "\"checkin\":null", with: #""checkin":{"weird":true}"#).utf8))
        XCTAssertEqual(shared.kind, .checkin)
        XCTAssertNil(shared.checkin)

        let unknown = try decoder.decode(ChatMessage.self, from: Data(messageJSON(4, kind: "sticker").utf8))
        XCTAssertNil(unknown.kind)
    }

    func testAPIDateParsesBothFormats() {
        XCTAssertNotNil(APIDate.parse("2026-12-05T10:00:00Z"))
        XCTAssertNotNil(APIDate.parse("2026-12-05T10:00:00.123Z"))
        XCTAssertNotNil(APIDate.parse("2026-12-01T10:32:00-08:00"))
        XCTAssertNil(APIDate.parse("ayer"))
    }

    // MARK: Action Cable

    func testParsesCableFrames() {
        XCTAssertEqual(CableFrame.parse(#"{"type":"welcome"}"#), .welcome)
        XCTAssertEqual(CableFrame.parse(#"{"type":"ping","message":1733400000}"#), .ping)
        XCTAssertEqual(CableFrame.parse(#"{"identifier":"{\"channel\":\"UserChannel\"}","type":"confirm_subscription"}"#),
                       .confirm(identifier: #"{"channel":"UserChannel"}"#))
        XCTAssertEqual(CableFrame.parse(#"{"type":"disconnect","reason":"unauthorized","reconnect":false}"#),
                       .disconnect(reason: "unauthorized", reconnect: false))
        XCTAssertNil(CableFrame.parse("no es json"))
        guard case .message(let id, let payload)? = CableFrame.parse(#"{"identifier":"x","message":{"type":"read","conversation_id":7,"user_id":2,"message_id":12}}"#) else {
            return XCTFail("message esperado")
        }
        XCTAssertEqual(id, "x")
        XCTAssertEqual(CableEvent.decode(payload), .read(conversationId: 7, userId: 2, messageId: 12))
    }

    func testCableCommands() throws {
        let sub = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(CableCommand.subscribe().utf8)) as? [String: String])
        XCTAssertEqual(sub["command"], "subscribe")
        XCTAssertEqual(sub["identifier"], #"{"channel":"UserChannel"}"#)

        let perform = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(CableCommand.perform("typing", ["conversation_id": 7]).utf8)) as? [String: String])
        XCTAssertEqual(perform["command"], "message")
        let data = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(XCTUnwrap(perform["data"]).utf8)) as? [String: Any])
        XCTAssertEqual(data["action"] as? String, "typing")
        XCTAssertEqual(data["conversation_id"] as? Int, 7)
    }

    func testDecodesChannelEvents() {
        let msg = #"{"type":"message","message":\#(messageJSON(20)),"conversation":\#(conversationJSON(unread: 1))}"#
        guard case .message(let m, let c)? = CableEvent.decode(Data(msg.utf8)) else { return XCTFail() }
        XCTAssertEqual(m.id, 20)
        XCTAssertEqual(c?.unreadCount, 1)

        XCTAssertEqual(CableEvent.decode(Data(#"{"type":"conversation_removed","conversation_id":9}"#.utf8)), .removed(conversationId: 9))
        XCTAssertEqual(CableEvent.decode(Data(#"{"type":"typing","conversation_id":7,"user":\#(user(2, "ana"))}"#.utf8)),
                       .typing(conversationId: 7, user: CheckinUser(id: 2, username: "ana", displayName: nil, avatarUrl: nil)))
        XCTAssertEqual(CableEvent.decode(Data(#"{"type":"nuevo"}"#.utf8)), .unknown("nuevo"))
    }

    func testBackoffAndURL() {
        let b = Backoff()
        XCTAssertEqual(b.delay(attempt: 0), 1)
        XCTAssertEqual(b.delay(attempt: 3), 8)
        XCTAssertEqual(b.delay(attempt: 9), 30)
        XCTAssertEqual(CableURL.make(base: URL(string: "https://api.spotmybrew.com")!, token: "a b")?.absoluteString, "wss://api.spotmybrew.com/cable?token=a%20b")
        XCTAssertEqual(CableURL.make(base: URL(string: "http://localhost:3000")!, token: "t")?.absoluteString, "ws://localhost:3000/cable?token=t")
    }

    // MARK: Bandejas y no leídos

    func testIncomingMessageMovesConversationToTopAndCountsUnread() throws {
        let older = try decoder.decode(Conversation.self, from: Data(conversationJSON(1, at: "2026-12-04T10:00:00.000Z").utf8))
        let target = try decoder.decode(Conversation.self, from: Data(conversationJSON(7, at: "2026-12-03T10:00:00.000Z").utf8))
        var list = [older, target]
        var m = try decoder.decode(ChatMessage.self, from: Data(messageJSON(30).utf8))
        list = ChatLogic.apply(.message(m, conversation: nil), to: list, folder: .inbox, me: 1)
        XCTAssertEqual(list.map(\.id), [7, 1])
        XCTAssertEqual(list[0].unreadCount, 1)

        // Mío o de la conversación abierta: no cuenta.
        m = try decoder.decode(ChatMessage.self, from: Data(messageJSON(31, from: 1).utf8))
        list = ChatLogic.apply(.message(m, conversation: nil), to: list, folder: .inbox, me: 1)
        XCTAssertEqual(list[0].unreadCount, 1)
        list = ChatLogic.apply(.read(conversationId: 7, userId: 1, messageId: 31), to: list, folder: .inbox, me: 1)
        XCTAssertEqual(list[0].unreadCount, 0)
    }

    func testStrangersFolderLogic() throws {
        let stranger = try decoder.decode(Conversation.self, from: Data(conversationJSON(5, folder: "strangers", unread: 1).utf8))
        // Un evento de una conversación de Desconocidos no entra a la bandeja normal…
        XCTAssertTrue(ChatLogic.apply(.conversation(stranger), to: [], folder: .inbox, me: 1).isEmpty)
        let strangers = ChatLogic.apply(.conversation(stranger), to: [], folder: .strangers, me: 1)
        XCTAssertEqual(strangers.map(\.id), [5])
        // …y al contestar pasa a Mensajes (sale de Desconocidos).
        let moved = ChatLogic.afterSending(stranger)
        XCTAssertEqual(moved.folder, .inbox)
        XCTAssertTrue(ChatLogic.upsert(moved, into: strangers, folder: .strangers).isEmpty)
        XCTAssertEqual(ChatLogic.upsert(moved, into: [], folder: .inbox).map(\.id), [5])
        // Salirse quita la conversación.
        XCTAssertTrue(ChatLogic.apply(.removed(conversationId: 5), to: strangers, folder: .strangers, me: 1).isEmpty)
        XCTAssertEqual(UnreadFolders(inbox: 2, strangers: 1)[.strangers], 1)
        XCTAssertEqual(ChatLogic.badge(12), "9+")
        XCTAssertNil(ChatLogic.badge(0))
    }

    func testMergeDedupesAndKeepsPendingLast() throws {
        let a = ChatMessage(id: 10, conversationId: 7, kind: .text, body: "a")
        let b = ChatMessage(id: 11, conversationId: 7, kind: .text, body: "b")
        let pending = ChatMessage(id: -1, conversationId: 7, kind: .text, body: "c", sending: true)
        var deletedB = b
        deletedB.deleted = true
        let merged = ChatLogic.merge([b, pending, a], [deletedB])
        XCTAssertEqual(merged.map(\.id), [10, 11, -1])
        XCTAssertTrue(merged[1].deleted)
    }

    func testSeenAndPreview() throws {
        let c = try decoder.decode(Conversation.self, from: Data(conversationJSON().utf8)) // seen_message_id 12
        let mine12 = try decoder.decode(ChatMessage.self, from: Data(messageJSON(12, from: 1).utf8))
        let mine13 = try decoder.decode(ChatMessage.self, from: Data(messageJSON(13, from: 1).utf8))
        XCTAssertTrue(ChatLogic.seen(c, messages: [mine12], me: 1))
        XCTAssertFalse(ChatLogic.seen(c, messages: [mine12, mine13], me: 1))
        XCTAssertEqual(ChatLogic.preview(mine12, me: 1), "Tú: hola")
        var photo = ChatMessage(id: 1, conversationId: 7, kind: .photo, user: CheckinUser(id: 2, username: "ana", displayName: nil, avatarUrl: nil))
        XCTAssertEqual(ChatLogic.preview(photo, me: 1), "📷 Foto")
        XCTAssertEqual(ChatLogic.preview(photo, me: 1, group: true), "ana: 📷 Foto")
        photo.deleted = true
        XCTAssertEqual(ChatLogic.preview(photo, me: 1), "Mensaje eliminado")
    }

    func testDaySections() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Tijuana")!
        let now = APIDate.parse("2026-12-05T20:00:00Z")!
        let msgs = [
            ChatMessage(id: 1, conversationId: 1, kind: .text, createdAt: now.addingTimeInterval(-86_400 * 1.2)),
            ChatMessage(id: 2, conversationId: 1, kind: .text, createdAt: now.addingTimeInterval(-60)),
            ChatMessage(id: 3, conversationId: 1, kind: .text, createdAt: now),
        ]
        let days = ChatLogic.days(msgs, calendar: cal)
        XCTAssertEqual(days.map { $0.messages.map(\.id) }, [[1], [2, 3]])
        XCTAssertEqual(ChatLogic.dayLabel(days[1].day, now: now, calendar: cal), "Hoy")
        XCTAssertEqual(ChatLogic.dayLabel(days[0].day, now: now, calendar: cal), "Ayer")
    }

    func testTypingLabel() {
        let ana = CheckinUser(id: 2, username: "ana", displayName: nil, avatarUrl: nil)
        XCTAssertNil(ChatLogic.typingLabel([], group: false))
        XCTAssertEqual(ChatLogic.typingLabel([ana], group: false), "escribiendo…")
        XCTAssertEqual(ChatLogic.typingLabel([ana], group: true), "@ana está escribiendo…")
        XCTAssertEqual(ChatLogic.typingLabel([ana, ana], group: true), "2 personas están escribiendo…")
    }

    // MARK: Llamadas

    func testConversationCalls() throws {
        let direct = try body(APIClient.createConversationCall(userIds: [5, 5], title: "ignorado"))
        XCTAssertEqual(direct["user_ids"] as? [Int], [5])
        XCTAssertNil(direct["title"])
        let group = try body(APIClient.createConversationCall(userIds: [5, 6], title: "  Café  "))
        XCTAssertEqual(group["title"] as? String, "Café")

        XCTAssertEqual(try body(APIClient.updateConversationCall(7, .moveToInbox))["folder"] as? String, "inbox")
        XCTAssertEqual(try body(APIClient.updateConversationCall(7, .muted(true)))["muted"] as? Bool, true)
        XCTAssertTrue(try body(APIClient.updateConversationCall(7, .avatar(nil)))["avatar"] is NSNull)
        XCTAssertEqual(APIClient.removeMemberCall(7, username: "@rafa").path, "/v1/conversations/7/members/rafa")

        let q = try client.makeRequest(APIClient.conversationsCall(.strangers, cursor: "123_4")).url!.query ?? ""
        XCTAssertTrue(q.contains("folder=strangers"))
        XCTAssertTrue(q.contains("cursor=123_4"))
    }

    func testSendCalls() throws {
        XCTAssertEqual(try body(APIClient.sendCall(7, .text("  hola  ")))["body"] as? String, "hola")
        let video = try body(APIClient.sendCall(7, .video(signedId: "v", poster: "p", durationMs: 90_000, caption: nil)))
        XCTAssertEqual(video["video"] as? String, "v")
        XCTAssertEqual(video["poster"] as? String, "p")
        XCTAssertEqual(video["duration_ms"] as? Int, 60_000)
        let shared = try body(APIClient.sendCall(7, .checkin(42, note: "mira")))
        XCTAssertEqual(shared["checkin_id"] as? Int, 42)
        XCTAssertEqual(shared["body"] as? String, "mira")
        XCTAssertEqual(try body(APIClient.readCall(7, messageId: 12))["message_id"] as? Int, 12)
    }

    func testShareRequest() throws {
        let direct = Conversation(id: 3, kind: "direct", title: "Ana", otherUser: CheckinUser(id: 2, username: "ana", displayName: nil, avatarUrl: nil))
        let group = Conversation(id: 9, kind: "group", title: "Viernes")
        let person = ChatPerson(id: 2, username: "ana")
        let beto = ChatPerson(id: 4, username: "beto")
        let ids = ShareDestination.request([.conversation(direct), .conversation(group), .person(person), .person(beto)])
        XCTAssertEqual(ids.userIds, [2, 4])
        XCTAssertEqual(ids.conversationIds, [9])
        // Un direct y la misma persona buscada son el mismo destino.
        XCTAssertEqual(ShareDestination.conversation(direct).id, ShareDestination.person(person).id)

        let call = APIClient.shareCall(checkin: 42, userIds: ids.userIds, conversationIds: ids.conversationIds, note: "  ¡ve!  ")
        XCTAssertEqual(call.path, "/v1/checkins/42/share")
        let json = try body(call)
        XCTAssertEqual(json["user_ids"] as? [Int], [2, 4])
        XCTAssertEqual(json["conversation_ids"] as? [Int], [9])
        XCTAssertEqual(json["body"] as? String, "¡ve!")
        XCTAssertNil(try body(APIClient.shareCall(checkin: 1, userIds: [2], conversationIds: [], note: " "))["body"])
        XCTAssertEqual(PublicLinks.checkin(ref: "aB3dE5fG7h", cafeRef: "praga-cafe-tijuana").absoluteString, "https://spotmybrew.com/cafeterias/praga-cafe-tijuana?checkin=aB3dE5fG7h")
    }

    func testPushTargetConversation() {
        XCTAssertEqual(PushTarget(userInfo: ["kind": "message", "conversation_id": 7, "target": ["type": "conversation", "id": 7]]), .conversation(7))
        XCTAssertEqual(PushTarget(userInfo: ["target": ["type": "conversation", "id": "8"]]), .conversation(8))
    }

    func testReportTargetsAndPushPrefs() throws {
        let m = ChatMessage(id: 5, conversationId: 1, kind: .text, user: CheckinUser(id: 2, username: "ana", displayName: nil, avatarUrl: nil))
        XCTAssertEqual(ReportTarget.message(m).kind.rawValue, "message")
        XCTAssertTrue(PushPrefs.Kind.allCases.contains(.message))
        let prefs = try decoder.decode(PushPrefs.self, from: Data(#"{"message":false}"#.utf8))
        XCTAssertFalse(prefs.message)
        XCTAssertTrue(try decoder.decode(PushPrefs.self, from: Data("{}".utf8)).message)
        let me = try decoder.decode(Me.self, from: Data(#"{"id":1,"email":"a@b.c","username":"rafa","display_name":null,"needs_username":false,"following_count":0,"unread_messages":3}"#.utf8))
        XCTAssertEqual(me.unreadMessages, 3)
    }

    // MARK: Video

    func testVideoExportSettings() {
        let s = VideoPrep.settings
        XCTAssertEqual(s.preset, AVAssetExportPreset1280x720)
        XCTAssertEqual(s.fileType, .mp4)
        XCTAssertTrue(s.optimizeForNetwork)
        XCTAssertEqual(VideoPrep.storyMaxMs, 30_000)
        XCTAssertEqual(VideoPrep.chatMaxMs, 60_000)
        XCTAssertEqual(VideoPrep.maxBytes, 50 * 1024 * 1024)
        // Recorta al máximo; si dura menos, todo.
        XCTAssertEqual(VideoPrep.timeRange(duration: CMTime(seconds: 45, preferredTimescale: 600), maxMs: 30_000).duration.seconds, 30, accuracy: 0.01)
        XCTAssertEqual(VideoPrep.timeRange(duration: CMTime(seconds: 12, preferredTimescale: 600), maxMs: 30_000).duration.seconds, 12, accuracy: 0.01)
        XCTAssertEqual(VideoPrep.durationMs(29.9996, maxMs: 30_000), 30_000)
        XCTAssertEqual(VideoPrep.durationMs(61, maxMs: 60_000), 60_000)
        XCTAssertEqual(VideoPrep.durationMs(.nan, maxMs: 60_000), 1)
        let mp4 = APIClient.UploadFile(mp4: Data([1, 2, 3]))
        XCTAssertEqual(mp4.blob["content_type"] as? String, "video/mp4")
        XCTAssertEqual(mp4.blob["byte_size"] as? Int, 3)
    }
}
