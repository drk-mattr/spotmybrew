import Foundation

// MARK: - Protocolo de Action Cable (JSON sobre WebSocket)

/// Un mensaje del servidor de Action Cable (`actioncable-v1-json`).
enum CableFrame: Equatable {
    case welcome
    case ping
    case confirm(identifier: String)
    case reject(identifier: String)
    /// El servidor corta: `reconnect` = si vale la pena volver a intentar (false = token inválido).
    case disconnect(reason: String?, reconnect: Bool)
    /// Lo que emite un canal: `payload` es el JSON de `message`.
    case message(identifier: String, payload: Data)

    static func parse(_ text: String) -> CableFrame? {
        guard let data = text.data(using: .utf8),
              let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        let identifier = json["identifier"] as? String ?? ""
        switch json["type"] as? String {
        case "welcome": return .welcome
        case "ping": return .ping
        case "confirm_subscription": return .confirm(identifier: identifier)
        case "reject_subscription": return .reject(identifier: identifier)
        case "disconnect": return .disconnect(reason: json["reason"] as? String, reconnect: json["reconnect"] as? Bool ?? true)
        default:
            guard let message = json["message"], JSONSerialization.isValidJSONObject(message),
                  let payload = try? JSONSerialization.data(withJSONObject: message) else { return nil }
            return .message(identifier: identifier, payload: payload)
        }
    }
}

/// Los comandos que manda el cliente.
enum CableCommand {
    /// `{"channel":"UserChannel"}` (uno por usuario).
    static let userChannel = #"{"channel":"UserChannel"}"#

    static func subscribe(_ identifier: String = userChannel) -> String {
        json(["command": "subscribe", "identifier": identifier])
    }

    /// Llama a una acción del canal (`typing`, `viewing`) con sus datos.
    static func perform(_ action: String, _ data: [String: Any], identifier: String = userChannel) -> String {
        var payload = data
        payload["action"] = action
        let inner = (try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return json(["command": "message", "identifier": identifier, "data": inner])
    }

    private static func json(_ object: [String: Any]) -> String {
        (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
}

/// Lo que emite `UserChannel`.
enum CableEvent: Equatable {
    case message(ChatMessage, conversation: Conversation?)
    case read(conversationId: Int, userId: Int?, messageId: Int?)
    case conversation(Conversation)
    case removed(conversationId: Int)
    case typing(conversationId: Int, user: CheckinUser)
    case unknown(String)

    private struct Envelope: Decodable {
        let type: String
        var message: ChatMessage? = nil
        var conversation: Conversation? = nil
        var conversationId: Int? = nil
        var userId: Int? = nil
        var messageId: Int? = nil
        var user: CheckinUser? = nil
    }

    static func decode(_ payload: Data, decoder: JSONDecoder = APIDate.decoder()) -> CableEvent? {
        guard let env = try? decoder.decode(Envelope.self, from: payload) else { return nil }
        switch env.type {
        case "message":
            guard let message = env.message else { return nil }
            return .message(message, conversation: env.conversation)
        case "read":
            guard let id = env.conversationId else { return nil }
            return .read(conversationId: id, userId: env.userId, messageId: env.messageId)
        case "conversation":
            return env.conversation.map(CableEvent.conversation)
        case "conversation_removed":
            return env.conversationId.map { .removed(conversationId: $0) }
        case "typing":
            guard let id = env.conversationId, let user = env.user else { return nil }
            return .typing(conversationId: id, user: user)
        default:
            return .unknown(env.type)
        }
    }

    /// La conversación a la que pertenece el evento.
    var conversationId: Int? {
        switch self {
        case .message(let m, _): m.conversationId
        case .read(let id, _, _), .removed(let id), .typing(let id, _): id
        case .conversation(let c): c.id
        case .unknown: nil
        }
    }
}

/// Espera entre reintentos de conexión: 1, 2, 4, 8, 16, 30, 30… segundos (± `jitter`).
struct Backoff {
    var base: Double = 1
    var cap: Double = 30

    func delay(attempt: Int, jitter: Double = 0) -> Double {
        let raw = base * pow(2, Double(max(0, min(attempt, 10))))
        return min(cap, raw) * (1 + jitter)
    }
}

/// URL del socket: `wss://<host del API>/cable?token=…` (http → ws en local).
enum CableURL {
    static func make(base: URL, token: String) -> URL? {
        guard var c = URLComponents(url: base, resolvingAgainstBaseURL: false) else { return nil }
        c.scheme = c.scheme == "http" ? "ws" : "wss"
        c.path = "/cable"
        c.queryItems = [URLQueryItem(name: "token", value: token)]
        return c.url
    }
}

// MARK: - Cliente

/// Conexión a Action Cable con `URLSessionWebSocketTask`: se suscribe a `UserChannel`, contesta los ping del
/// servidor (si pasan 15 s sin ping, reconecta), reintenta con espera creciente y se pausa en segundo plano.
@MainActor
final class CableClient {
    enum State: Equatable { case idle, connecting, connected, waiting }

    private(set) var state: State = .idle {
        didSet { if state != oldValue { onState?(state) } }
    }
    var onEvent: ((CableEvent) -> Void)?
    var onState: ((State) -> Void)?

    private let session: URLSession
    private var task: URLSessionWebSocketTask?
    private var url: URL?
    private var attempt = 0
    private var retry: Task<Void, Never>?
    private var watchdog: Task<Void, Never>?
    private var lastPing = Date()
    private var generation = 0
    private let backoff = Backoff()

    init(session: URLSession = .shared) { self.session = session }

    /// Conecta (o reconecta) con este URL. Si ya estaba conectado al mismo, no hace nada.
    func connect(_ url: URL) {
        if self.url == url, state == .connected || state == .connecting { return }
        self.url = url
        attempt = 0
        open()
    }

    /// Corta y no reintenta (segundo plano, cerrar sesión).
    func disconnect() {
        generation += 1
        retry?.cancel(); retry = nil
        watchdog?.cancel(); watchdog = nil
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        url = nil
        state = .idle
    }

    /// Manda una acción al canal (`typing`, `viewing`). Sin conexión se pierde (son "best effort").
    func perform(_ action: String, _ data: [String: Any]) {
        guard state == .connected, let task else { return }
        task.send(.string(CableCommand.perform(action, data))) { _ in }
    }

    private func open() {
        guard let url else { return }
        generation += 1
        let gen = generation
        retry?.cancel(); retry = nil
        task?.cancel(with: .goingAway, reason: nil)
        state = .connecting
        let task = session.webSocketTask(with: url, protocols: ["actioncable-v1-json", "actioncable-unsupported"])
        self.task = task
        task.resume()
        lastPing = Date()
        receive(task, gen)
        startWatchdog(gen)
    }

    private func receive(_ task: URLSessionWebSocketTask, _ gen: Int) {
        task.receive { [weak self] result in
            Task { @MainActor in
                guard let self, gen == self.generation else { return }
                switch result {
                case .failure:
                    self.scheduleReconnect()
                case .success(let message):
                    let text: String? = switch message {
                    case .string(let s): s
                    case .data(let d): String(data: d, encoding: .utf8)
                    @unknown default: nil
                    }
                    if let text, let frame = CableFrame.parse(text) { self.handle(frame, task) }
                    if gen == self.generation { self.receive(task, gen) }
                }
            }
        }
    }

    private func handle(_ frame: CableFrame, _ task: URLSessionWebSocketTask) {
        switch frame {
        case .welcome:
            lastPing = Date()
            task.send(.string(CableCommand.subscribe())) { _ in }
        case .ping:
            lastPing = Date()
        case .confirm:
            attempt = 0
            state = .connected
        case .reject:
            // Sin canal no sirve la conexión: se reintenta más tarde.
            scheduleReconnect()
        case .disconnect(_, let reconnect):
            if reconnect { scheduleReconnect() } else { disconnect() }
        case .message(_, let payload):
            if let event = CableEvent.decode(payload) { onEvent?(event) }
        }
    }

    private func startWatchdog(_ gen: Int) {
        watchdog?.cancel()
        watchdog = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard let self, gen == self.generation else { return }
                // El servidor manda ping cada 3 s: 15 s sin nada = conexión muerta.
                if Date().timeIntervalSince(self.lastPing) > 15 { self.scheduleReconnect(); return }
            }
        }
    }

    private func scheduleReconnect() {
        guard url != nil, retry == nil else { return }
        generation += 1
        watchdog?.cancel(); watchdog = nil
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        state = .waiting
        let wait = backoff.delay(attempt: attempt, jitter: Double.random(in: 0...0.2))
        attempt += 1
        retry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled, let self else { return }
            self.retry = nil
            self.open()
        }
    }
}
