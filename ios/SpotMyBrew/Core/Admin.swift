import Foundation

// MARK: - Fechas que vienen como texto

/// Fechas de los modelos nuevos: se guardan como texto y se leen con o sin milisegundos,
/// para que un formato distinto no tumbe toda la respuesta.
enum LenientDate {
    static func parse(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let plain = ISO8601DateFormatter()
        if let date = plain.date(from: raw) { return date }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: raw)
    }
}

// MARK: - Reclamar un lugar

/// Quién reclama el lugar. El API guarda el texto tal cual ("dueño", "gerente", "empleado").
enum ClaimRole: String, CaseIterable, Identifiable {
    case owner = "dueño", manager = "gerente", employee = "empleado"
    var id: String { rawValue }

    var title: String {
        switch self {
        case .owner: L("Dueño")
        case .manager: L("Gerente")
        case .employee: L("Empleado")
        }
    }

    /// Para mostrar lo que mandó el API, aunque sea un rol que no conocemos.
    static func title(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return nil }
        return ClaimRole(rawValue: raw)?.title ?? raw.capitalized
    }
}

enum ClaimStatus: String, CaseIterable, Identifiable {
    case pending, approved, rejected
    var id: String { rawValue }

    var title: String {
        switch self {
        case .pending: L("Pendientes")
        case .approved: L("Aprobados")
        case .rejected: L("Rechazados")
        }
    }

    var label: String {
        switch self {
        case .pending: L("En revisión")
        case .approved: L("Aprobado")
        case .rejected: L("Rechazado")
        }
    }
}

/// Solicitud para administrar un lugar. `user` solo viene en las rutas de admin.
struct Claim: Decodable, Identifiable, Hashable {
    struct Place: Decodable, Hashable {
        let id: Int
        let name: String
        var kind: String? = nil
        var address: String? = nil
        var cityName: String? = nil

        var placeKind: PlaceKind? { kind.flatMap(PlaceKind.init(rawValue:)) }
    }

    let id: Int
    let status: String
    var role: String? = nil
    var contactPhone: String? = nil
    var message: String? = nil
    var createdAt: String? = nil
    var reviewedAt: String? = nil
    var rejectReason: String? = nil
    let cafe: Place
    var user: AdminUser? = nil

    var claimStatus: ClaimStatus? { ClaimStatus(rawValue: status) }
    var created: Date? { LenientDate.parse(createdAt) }
}

/// Lo que se puede mandar al reclamar; el API acepta hasta 30 / 30 / 500 caracteres.
struct ClaimForm: Equatable {
    var role: ClaimRole = .owner
    var phone = ""
    var message = ""

    static let phoneLimit = 30
    static let messageLimit = 500

    var trimmedPhone: String { phone.trimmingCharacters(in: .whitespacesAndNewlines) }
    var trimmedMessage: String { message.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Teléfono y mensaje son opcionales; si hay teléfono, que tenga al menos 7 dígitos.
    var isValid: Bool { trimmedPhone.isEmpty || trimmedPhone.filter(\.isNumber).count >= 7 }

    var json: [String: Any] {
        var body: [String: Any] = ["role": role.rawValue]
        if !trimmedPhone.isEmpty { body["contact_phone"] = String(trimmedPhone.prefix(Self.phoneLimit)) }
        if !trimmedMessage.isEmpty { body["message"] = String(trimmedMessage.prefix(Self.messageLimit)) }
        return body
    }
}

/// Lo que el dueño (o un admin) edita de un lugar.
struct CafeEdit: Equatable {
    var name = ""
    var address = ""
    var description = ""
    var website = ""
    var instagram = ""
    var phone = ""
    var kind: PlaceKind = .coffee

    static let descriptionLimit = 300
    static let websiteLimit = 200
    static let instagramLimit = 60
    static let phoneLimit = 30

    init() {}

    init(cafe: Cafe) {
        name = cafe.name
        address = cafe.address ?? ""
        description = cafe.description ?? ""
        website = cafe.website ?? ""
        instagram = cafe.instagram ?? ""
        phone = cafe.phone ?? ""
        kind = cafe.kind
    }

    private func clean(_ s: String) -> Any {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? NSNull() : t
    }

    var isValid: Bool { name.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 }

    /// PATCH /v1/cafes/:id (dueño o admin): los vacíos se mandan como null para borrarlos.
    var ownerJSON: [String: Any] {
        [
            "name": name.trimmingCharacters(in: .whitespacesAndNewlines),
            "address": clean(address),
            "description": clean(String(description.prefix(Self.descriptionLimit))),
            "website": clean(String(website.prefix(Self.websiteLimit))),
            "instagram": clean(String(instagram.trimmingCharacters(in: CharacterSet(charactersIn: "@ ")).prefix(Self.instagramLimit))),
            "phone": clean(String(phone.prefix(Self.phoneLimit))),
        ]
    }

    /// PATCH /v1/admin/cafes/:id: nombre, dirección y tipo.
    var adminJSON: [String: Any] {
        ["name": name.trimmingCharacters(in: .whitespacesAndNewlines), "address": clean(address), "kind": kind.rawValue]
    }
}

/// Ligas y datos de contacto que se muestran en la ficha del lugar.
enum PlaceLinks {
    /// "spotmybrew.com" → https://spotmybrew.com; nil si no parece una dirección.
    static func website(_ raw: String?) -> URL? {
        guard let t = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty, !t.contains(" "), t.contains(".") else { return nil }
        let full = t.lowercased().hasPrefix("http://") || t.lowercased().hasPrefix("https://") ? t : "https://\(t)"
        return URL(string: full)
    }

    /// Texto corto para mostrar: sin https:// ni la diagonal final.
    static func websiteLabel(_ raw: String) -> String {
        var t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in ["https://", "http://"] where t.lowercased().hasPrefix(prefix) { t = String(t.dropFirst(prefix.count)) }
        if t.lowercased().hasPrefix("www.") { t = String(t.dropFirst(4)) }
        while t.hasSuffix("/") { t.removeLast() }
        return t
    }

    /// "@tostador" / "instagram.com/tostador" / URL completa → el usuario sin @.
    static func instagramHandle(_ raw: String?) -> String? {
        guard var t = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
        if let range = t.range(of: "instagram.com/", options: .caseInsensitive) { t = String(t[range.upperBound...]) }
        t = t.trimmingCharacters(in: CharacterSet(charactersIn: "@/ "))
        if let slash = t.firstIndex(where: { $0 == "/" || $0 == "?" }) { t = String(t[..<slash]) }
        return t.isEmpty ? nil : t
    }

    static func instagram(_ raw: String?) -> URL? {
        instagramHandle(raw).flatMap { URL(string: "https://instagram.com/\($0)") }
    }

    /// tel: con solo dígitos (y + al inicio).
    static func phone(_ raw: String?) -> URL? {
        guard let raw else { return nil }
        let digits = raw.filter { $0.isNumber || $0 == "+" }
        guard digits.filter(\.isNumber).count >= 7 else { return nil }
        return URL(string: "tel:\(digits)")
    }
}

// MARK: - Admin

/// GET /v1/admin/summary.
struct AdminSummary: Decodable, Hashable {
    var openReports: Int = 0
    var pendingClaims: Int = 0
    var users: Int = 0
    var cafes: Int = 0
    var checkins: Int = 0
    var checkinsToday: Int = 0

    enum CodingKeys: String, CodingKey { case openReports, pendingClaims, users, cafes, checkins, checkinsToday }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func n(_ key: CodingKeys) -> Int { (try? c.decodeIfPresent(Int.self, forKey: key)) ?? 0 }
        openReports = n(.openReports); pendingClaims = n(.pendingClaims); users = n(.users)
        cafes = n(.cafes); checkins = n(.checkins); checkinsToday = n(.checkinsToday)
    }
}

/// Usuario como lo ve un admin: con correo, si es admin y si está baneado.
struct AdminUser: Decodable, Identifiable, Hashable {
    let id: Int
    var username: String? = nil
    var displayName: String? = nil
    var avatarUrl: URL? = nil
    var email: String? = nil
    var admin: Bool? = nil
    var bannedAt: String? = nil
    var createdAt: String? = nil
    var checkinsCount: Int? = nil

    var handle: String { username.map { "@\($0)" } ?? L("Sin usuario") }
    var isBanned: Bool { bannedAt?.isEmpty == false }
    var isAdmin: Bool { admin == true }
}

/// Un reporte en el panel. `target` es nil si el contenido ya no existe.
struct AdminReport: Decodable, Identifiable, Hashable {
    enum Target: Hashable {
        case checkin(Checkin)
        case user(AdminUser)
    }

    let id: Int
    let reason: String
    let details: String?
    let createdAt: String?
    let reviewedAt: String?
    let reporter: CheckinUser?
    let reportsCount: Int
    let targetType: String
    let target: Target?

    enum CodingKeys: String, CodingKey { case id, reason, details, createdAt, reviewedAt, reporter, reportsCount, targetType, target }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        reason = (try? c.decodeIfPresent(String.self, forKey: .reason)) ?? "otro"
        details = try? c.decodeIfPresent(String.self, forKey: .details)
        createdAt = try? c.decodeIfPresent(String.self, forKey: .createdAt)
        reviewedAt = try? c.decodeIfPresent(String.self, forKey: .reviewedAt)
        reporter = try? c.decodeIfPresent(CheckinUser.self, forKey: .reporter)
        reportsCount = (try? c.decodeIfPresent(Int.self, forKey: .reportsCount)) ?? 1
        targetType = (try? c.decodeIfPresent(String.self, forKey: .targetType)) ?? ""
        switch targetType {
        case "checkin": target = (try? c.decodeIfPresent(Checkin.self, forKey: .target)).flatMap { $0 }.map(Target.checkin)
        case "user": target = (try? c.decodeIfPresent(AdminUser.self, forKey: .target)).flatMap { $0 }.map(Target.user)
        default: target = nil
        }
    }

    var reasonTitle: String { ReportReason(rawValue: reason)?.title ?? reason.capitalized }
    var isReviewed: Bool { reviewedAt?.isEmpty == false }
    var created: Date? { LenientDate.parse(createdAt) }
}

/// Qué hacer con un reporte (POST /v1/admin/reports/:id/review).
enum ReportAction: String {
    case dismiss, remove, ban

    var title: String {
        switch self {
        case .dismiss: L("Descartar")
        case .remove: L("Borrar contenido")
        case .ban: L("Banear")
        }
    }

    var done: String {
        switch self {
        case .dismiss: L("Reporte descartado.")
        case .remove: L("Contenido borrado.")
        case .ban: L("Cuenta baneada.")
        }
    }
}

/// Páginas de las rutas de admin (cursor `before`).
struct AdminPage<T: Decodable>: Decodable {
    let items: [T]
    var nextBefore: Int? = nil

    enum CodingKeys: String, CodingKey { case items, nextBefore }

    init(items: [T], nextBefore: Int?) { self.items = items; self.nextBefore = nextBefore }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = try c.decode([T].self, forKey: .items)
        nextBefore = try? c.decodeIfPresent(Int.self, forKey: .nextBefore)
    }
}

/// Secciones del panel.
enum AdminSection: String, Hashable, CaseIterable {
    case reports, claims, users, places

    var title: String {
        switch self {
        case .reports: L("Reportes")
        case .claims: L("Reclamos")
        case .users: L("Usuarios")
        case .places: L("Lugares")
        }
    }

    var symbol: String {
        switch self {
        case .reports: "flag"
        case .claims: "checkmark.seal"
        case .users: "person.2"
        case .places: "mappin.and.ellipse"
        }
    }
}
