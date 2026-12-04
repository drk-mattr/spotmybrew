import Foundation

enum Format {
    static func rating(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.1f", value)
    }

    static func distance(_ meters: Int?) -> String {
        guard let meters else { return "" }
        return meters < 1000 ? "\(meters) m" : String(format: "%.1f km", Double(meters) / 1000)
    }

    /// "hace 12 min"
    static func timeAgo(_ date: Date, now: Date = .now) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = LanguageStore.shared.locale
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: now)
    }

    /// Tiempo corto de los avisos: "ahora", "hace 5 min", "hace 2 h", "hace 3 d", "hace 5 sem".
    static func shortAgo(_ date: Date, now: Date = .now) -> String {
        let s = max(0, Int(now.timeIntervalSince(date)))
        switch s {
        case ..<60: return "ahora"
        case ..<3600: return L("hace \(s / 60) min")
        case ..<86_400: return L("hace \(s / 3600) h")
        case ..<(86_400 * 7): return L("hace \(s / 86_400) d")
        default: return L("hace \(s / (86_400 * 7)) sem")
        }
    }

    /// Fecha a nivel día para el historial: "Hoy", "Ayer", "Hace 3 días".
    static func day(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        switch days {
        case ..<1: return L("Hoy")
        case 1: return L("Ayer")
        default: return L("Hace \(days) días")
        }
    }

    /// La palabra de la pantalla de estrellas. Medias estrellas van hacia abajo (4.5 = Muy bueno).
    static func ratingWord(_ value: Double) -> String {
        let words = [L("Nel"), L("Meh"), L("Está bien"), L("Muy bueno"), L("¡Brutal!")]
        let index = min(5, max(1, Int(value.rounded(.down)))) - 1
        return words[index]
    }

    /// Estrellas encendidas en StarsView: piso (4.6 → 4).
    static func litStars(_ value: Double?) -> Int {
        min(5, max(0, Int((value ?? 0).rounded(.down))))
    }

    /// "1 calificación" / "21 calificaciones".
    static func ratings(_ count: Int) -> String {
        count == 1 ? L("1 calificación") : L("\(count) calificaciones")
    }

    /// "1 lugar" / "12 lugares" (café y cerveza cuentan igual).
    static func places(_ count: Int) -> String {
        count == 1 ? L("1 lugar") : L("\(count) lugares")
    }

    static func initials(_ name: String?) -> String {
        String((name ?? "?").prefix(2)).uppercased()
    }

    static func initial(_ name: String?) -> String {
        String((name ?? "?").prefix(1)).uppercased()
    }

    /// Une partes no vacías con " · ".
    static func dot(_ parts: String?...) -> String {
        parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
