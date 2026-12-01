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

    static func timeAgo(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "es_MX")
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: .now)
    }

    static func initials(_ name: String?) -> String {
        String((name ?? "?").prefix(2)).uppercased()
    }
}
