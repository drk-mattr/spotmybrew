#if DEBUG
import Foundation
import UserNotifications

/// Datos de ejemplo del contrato v9 (Lugares cerca de ti) para `-mock YES`.
///
/// `-screen settings` muestra el interruptor; `-nearbyOn YES` lo arranca prendido; `-nearbyDenied YES` finge que no dio
/// "Siempre" (sale la explicación). `-nearbyReal YES` usa permisos y regiones de verdad contra esta lista de ejemplo
/// (mover el simulador con `xcrun simctl location`). `-nearbyDemo favorite|friend|top|reminder` manda ese aviso a los
/// 2 s para revisar el texto y a dónde lleva tocarlo.
enum MockV9 {
    @MainActor
    static func configure(_ app: AppState) {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "nearbyOn") {
            MockData.settingsPush["nearby"] = true
            if !defaults.bool(forKey: "nearbyReal") { NearbyMonitor.shared.mockSetEnabled(true) }
        }
        if let demo = defaults.string(forKey: "nearbyDemo") {
            Task { await fire(demo) }
        }
    }

    /// GET /v1/nearby/watchlist: favorito, de un amigo y lo mejor de la zona alrededor del centro de ejemplo.
    static func response(method: String, path p: [String], query: [String: String]) -> (Int, String)? {
        guard method == "GET", p == ["nearby", "watchlist"] else { return nil }
        guard query["lat"] != nil, query["lng"] != nil else { return (422, #"{"error":"Falta tu ubicación."}"#) }
        return (200, watchlistJSON)
    }

    static var watchlistJSON: String {
        let reasons: [Int: String] = [2: "favorite", 12: "friend", 1: "top", 11: "top", 3: "top"]
        let rows = MockData.spots.filter { reasons[$0.id] != nil }.map { spot -> String in
            let reason = reasons[spot.id]!
            let friend = reason == "friend"
                ? #""friend":{"id":7,"username":"ana","display_name":"Ana","avatar_url":null},"friend_checkin_at":"\#(ISO8601DateFormatter().string(from: .now.addingTimeInterval(-3 * 86_400)))""#
                : #""friend":null,"friend_checkin_at":null"#
            return """
            {"cafe":{"id":\(spot.id),"name":"\(spot.name)","kind":"\(spot.kind.rawValue)","lat":\(MockData.base.lat + spot.dLat),"lng":\(MockData.base.lng + spot.dLng),"rating":\(spot.avg),"city_name":"\(MockData.cityName)"},
             "reason":"\(reason)",\(friend),"radius_m":150}
            """
        }
        return "{\"refresh_radius_m\":3000,\"places\":[\(rows.joined(separator: ","))]}"
    }

    /// Manda el aviso de ejemplo como lo haría el monitor al entrar a la región.
    static func fire(_ demo: String) async {
        guard let list = try? APIDate.decoder().decode(NearbyWatchlist.self, from: Data(watchlistJSON.utf8)) else { return }
        let reason = NearbyReason(rawValue: demo) ?? .favorite
        guard let watch = list.places.first(where: { $0.reason == reason }) else { return }
        let reminder = demo == "reminder"
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        let content = UNMutableNotificationContent()
        content.body = reminder ? NearbyMessage.reminder(watch.cafe.name) : NearbyMessage.alert(for: watch)
        content.userInfo = NearbyMessage.userInfo(watch, reminder: reminder)
        content.sound = .default
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(
            identifier: "nearby.demo", content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false)))
    }
}
#endif
