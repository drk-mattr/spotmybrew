import Foundation
import Observation

/// Estado compartido del chat: no leídos (badges), la conexión en tiempo real y quién está escribiendo.
/// Las pantallas (bandeja, chat) se suscriben a los eventos con `listen`.
@Observable
@MainActor
final class ChatStore {
    /// Conversaciones con no leídos en cada bandeja.
    var unread = UnreadFolders()
    /// El socket está conectado y suscrito (si no, la conversación abierta se consulta cada 5 s).
    private(set) var live = false
    /// Conversación abierta en pantalla (no cuenta como no leída; el API no manda push de ella).
    private(set) var openConversation: Int?
    /// Quién está escribiendo en cada conversación (se borra a los 5 s sin otro aviso).
    private(set) var typing: [Int: [Int: TypingEntry]] = [:]

    struct TypingEntry: Equatable {
        let user: CheckinUser
        let until: Date
    }

    @ObservationIgnored private let cable = CableClient()
    @ObservationIgnored private var listeners: [UUID: (CableEvent) -> Void] = [:]
    @ObservationIgnored private var viewingTask: Task<Void, Never>?
    @ObservationIgnored private var unreadTask: Task<Void, Never>?
    @ObservationIgnored private var lastTypingSent: [Int: Date] = [:]
    @ObservationIgnored weak var app: AppState?

    init() {
        cable.onEvent = { [weak self] event in self?.handle(event) }
        cable.onState = { [weak self] state in
            guard let self else { return }
            self.live = state == .connected
            // Al reconectar puede haberse perdido algo: no leídos y la conversación abierta se ponen al día.
            if state == .connected {
                self.sendViewing()
                self.scheduleUnreadRefresh(after: 0)
                self.listeners.values.forEach { $0(.unknown("reconnected")) }
            }
        }
    }

    // MARK: Conexión

    /// Con sesión y la app al frente: conecta el socket.
    func start(api: APIClient) {
        #if DEBUG
        if DebugLaunch.enabled { return }
        #endif
        guard let token = api.token, let url = CableURL.make(base: api.baseURL, token: token) else { return }
        cable.connect(url)
    }

    /// Segundo plano o cerrar sesión: corta el socket.
    func stop() {
        cable.disconnect()
        live = false
    }

    func reset() {
        stop()
        unread = UnreadFolders()
        typing = [:]
        openConversation = nil
        viewingTask?.cancel()
    }

    // MARK: Suscripciones

    /// Recibe cada evento del canal (y `.unknown("reconnected")` al reconectar). Regresa el id para `unlisten`.
    @discardableResult
    func listen(_ handler: @escaping (CableEvent) -> Void) -> UUID {
        let id = UUID()
        listeners[id] = handler
        return id
    }

    func unlisten(_ id: UUID?) {
        guard let id else { return }
        listeners[id] = nil
    }

    private func handle(_ event: CableEvent) {
        switch event {
        case .typing(let conversationId, let user):
            guard user.id != app?.userId else { break }
            typing[conversationId, default: [:]][user.id] = TypingEntry(user: user, until: Date().addingTimeInterval(5))
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(5.2))
                self?.expireTyping()
            }
        case .message(let message, _):
            // Quien escribe ya no está "escribiendo".
            if let uid = message.user?.id { typing[message.conversationId]?[uid] = nil }
            scheduleUnreadRefresh()
        case .read, .conversation, .removed:
            scheduleUnreadRefresh()
        case .unknown:
            break
        }
        listeners.values.forEach { $0(event) }
    }

    #if DEBUG
    func debugHandle(_ event: CableEvent) {
        handle(event)
        // En capturas el "escribiendo…" se queda.
        if case .typing(let cid, let user) = event { typing[cid]?[user.id] = TypingEntry(user: user, until: Date().addingTimeInterval(600)) }
    }
    #endif

    private func expireTyping() {
        let now = Date()
        for (cid, users) in typing {
            let alive = users.filter { $0.value.until > now }
            typing[cid] = alive.isEmpty ? nil : alive
        }
    }

    /// Quién escribe en esta conversación (sin mí).
    func typingUsers(_ conversationId: Int) -> [CheckinUser] {
        let now = Date()
        return (typing[conversationId] ?? [:]).values.filter { $0.until > now }.map(\.user).sorted { $0.id < $1.id }
    }

    // MARK: Acciones del canal

    /// Avisa que estoy escribiendo (como mucho cada 3 s).
    func sendTyping(_ conversationId: Int) {
        let now = Date()
        if let last = lastTypingSent[conversationId], now.timeIntervalSince(last) < 3 { return }
        lastTypingSent[conversationId] = now
        cable.perform("typing", ["conversation_id": conversationId])
    }

    /// La conversación abierta en pantalla (nil al salir). Se repite cada 60 s mientras siga abierta.
    func setOpen(_ conversationId: Int?) {
        openConversation = conversationId
        sendViewing()
        viewingTask?.cancel()
        guard conversationId != nil else { return }
        viewingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                guard !Task.isCancelled else { return }
                self?.sendViewing()
            }
        }
    }

    private func sendViewing() {
        cable.perform("viewing", ["conversation_id": openConversation.map { $0 as Any } ?? NSNull()])
    }

    // MARK: No leídos

    func refreshUnread() async {
        guard let app, app.signedIn, !app.locked, let counts = try? await app.api.chatUnread() else { return }
        unread = counts
        app.syncBadge()
    }

    /// Junta varios eventos seguidos en una sola consulta.
    func scheduleUnreadRefresh(after seconds: Double = 0.6) {
        unreadTask?.cancel()
        unreadTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            await self?.refreshUnread()
        }
    }

    /// Lo que regresó `POST …/read`.
    func apply(_ result: ReadResult) {
        if let counts = result.unread {
            unread = counts
            app?.syncBadge()
        }
    }
}
