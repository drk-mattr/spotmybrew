import Foundation
import SwiftUI

/// Links cortos `https://spotmybrew.com/s/<code>` (cuentan los clics). Al compartir se pide el corto del link
/// público; al abrir uno (universal link), el API cuenta el clic y dice a qué link público lleva.
struct ShortLinkResponse: Decodable {
    let code: String
    let url: String
    let path: String
}

extension APIClient {
    /// POST /v1/links { path, channel } → el link corto (el mismo para el mismo destino y canal).
    func createShortLink(path: String, channel: String = "ios") async throws -> ShortLinkResponse {
        try await request(Call(method: "POST", path: "/v1/links", json: ["path": path, "channel": channel]))
    }

    /// POST /v1/links/:code/open — cuenta el clic como abierto en la app y regresa el destino.
    func openShortLink(code: String) async throws -> ShortLinkResponse {
        try await request(Call(method: "POST", path: "/v1/links/\(Self.pathSegment(code))/open",
                               json: ["via": "app", "platform": "ios"]))
    }
}

@MainActor
enum ShortLinks {
    private static var cache: [URL: URL] = [:]
    private static var inflight: [URL: Task<URL?, Never>] = [:]

    /// `/s/<code>` de spotmybrew.com → code; cualquier otro link → nil.
    nonisolated static func code(from url: URL) -> String? {
        guard let host = url.host?.lowercased(), host == Invite.host || host == "www.\(Invite.host)" else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" && !$0.isEmpty }
        guard parts.count == 2, parts[0] == "s" else { return nil }
        let code = parts[1]
        guard (4...12).contains(code.count), code.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }
        return code
    }

    /// El link público al que lleva un código (y cuenta el clic). nil si no existe o no hay red.
    static func resolve(_ code: String, api: APIClient = .shared) async -> URL? {
        guard let link = try? await api.openShortLink(code: code) else { return nil }
        return URL(string: link.path, relativeTo: PublicLinks.base)?.absoluteURL
    }

    /// El corto de un link público de spotmybrew.com; nil si falla (se comparte el largo).
    static func shorten(_ url: URL, api: APIClient = .shared) async -> URL? {
        if let short = cache[url] { return short }
        if let task = inflight[url] { return await task.value }
        var path = url.path
        if let query = url.query, !query.isEmpty { path += "?\(query)" }
        let task = Task<URL?, Never> {
            guard let link = try? await api.createShortLink(path: path) else { return nil }
            return URL(string: link.url)
        }
        inflight[url] = task
        let short = await task.value
        inflight[url] = nil
        if let short { cache[url] = short }
        return short
    }
}

/// Pinta `content` con el link corto de `url` en cuanto llega (antes, con el largo). Para `ShareLink`, que necesita
/// el link al pintarse: así el toque abre la hoja de compartir sin esperar al API.
struct ShortURLReader<Content: View>: View {
    let url: URL
    let content: (URL) -> Content
    @State private var short: URL?

    init(url: URL, @ViewBuilder content: @escaping (URL) -> Content) {
        self.url = url
        self.content = content
    }

    var body: some View {
        content(short ?? url)
            .task(id: url) { short = await ShortLinks.shorten(url) }
    }
}
