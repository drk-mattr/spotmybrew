import Foundation
import SwiftUI

/// Contrato v11: una @mención dentro de un texto (comentario, nota de la calificación o mensaje).
/// `handle` es como se escribió (sin @, minúsculas). Persona → `username` actual; lugar → `id` para abrirlo.
struct Mention: Codable, Hashable {
    let handle: String
    let type: String
    var username: String? = nil
    var displayName: String? = nil
    var id: Int? = nil
    var slug: String? = nil
    var name: String? = nil

    var route: Route? {
        switch type {
        case "user": username.map { .user($0) }
        case "cafe": id.map { .cafe($0) }
        default: nil
        }
    }
}

/// GET /v1/mentions/suggestions?q=: persona o lugar para el autocompletado.
struct MentionSuggestion: Decodable, Hashable, Identifiable {
    let type: String
    let handle: String
    var username: String? = nil
    var displayName: String? = nil
    var avatarUrl: URL? = nil
    var slug: String? = nil
    var name: String? = nil
    var kind: String? = nil
    var cityName: String? = nil

    var id: String { "\(type)-\(handle)" }
    var placeKind: PlaceKind { kind.flatMap(PlaceKind.init(rawValue:)) ?? .coffee }
    var subtitle: String {
        type == "cafe" ? [name, cityName].compactMap { $0 }.joined(separator: " · ") : (displayName ?? "")
    }
}

enum Mentions {
    /// Links internos de las menciones (no salen de la app).
    static let scheme = "spotmybrew-mention"

    // Igual que el API: no cuenta pegado a letras (correos) y no termina en guion.
    private static let pattern = try! NSRegularExpression(
        pattern: "(?<![\\p{L}\\p{N}_@.\\-])@([a-z0-9](?:[a-z0-9_\\-]*[a-z0-9_])?)", options: [.caseInsensitive])
    // "@caf" al final de lo que se está escribiendo.
    private static let trailing = try! NSRegularExpression(pattern: "(?:^|[^\\p{L}\\p{N}_@.\\-])@([\\p{L}\\p{N}_\\-]{1,40})$")

    /// El texto con cada @mención resuelta como link (las demás "@algo" quedan como texto).
    static func attributed(_ text: String, mentions: [Mention]?, linkColor: Color = Theme.accent, underline: Bool = false) -> AttributedString {
        var result = AttributedString(text)
        guard let mentions, !mentions.isEmpty else { return result }
        let byHandle = Dictionary(mentions.map { ($0.handle.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        let ns = text as NSString
        for match in pattern.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let handle = ns.substring(with: match.range(at: 1)).lowercased()
            guard let mention = byHandle[handle], let url = url(for: mention),
                  let range = Range(match.range, in: text),
                  let lower = AttributedString.Index(range.lowerBound, within: result),
                  let upper = AttributedString.Index(range.upperBound, within: result) else { continue }
            result[lower..<upper].link = url
            result[lower..<upper].foregroundColor = linkColor
            if underline { result[lower..<upper].underlineStyle = Text.LineStyle.single }
        }
        return result
    }

    static func url(for mention: Mention) -> URL? {
        switch mention.type {
        case "user": mention.username.flatMap { URL(string: "\(scheme)://user/\($0)") }
        case "cafe": mention.id.flatMap { URL(string: "\(scheme)://cafe/\($0)") }
        default: nil
        }
    }

    static func route(from url: URL) -> Route? {
        guard url.scheme == scheme, let host = url.host() else { return nil }
        let value = url.lastPathComponent
        switch host {
        case "user": return value.isEmpty ? nil : .user(value)
        case "cafe": return Int(value).map { .cafe($0) }
        default: return nil
        }
    }

    /// "Vamos a @caf" → "caf". nil si no se está escribiendo una mención al final.
    static func trailingQuery(_ text: String) -> String? {
        let ns = text as NSString
        guard let match = trailing.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return ns.substring(with: match.range(at: 1))
    }

    /// Cambia el "@caf" del final por "@cafe-imelda ".
    static func complete(_ text: String, with handle: String) -> String {
        guard let query = trailingQuery(text) else { return text }
        return String(text.dropLast(query.count + 1)) + "@\(handle) "
    }
}

struct MentionSuggestions: Decodable {
    let items: [MentionSuggestion]
}
