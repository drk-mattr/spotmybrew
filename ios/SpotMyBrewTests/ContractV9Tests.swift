import XCTest
@testable import SpotMyBrew

/// Contrato v9: avisos de lugares cerca (lista, límites, textos y a dónde lleva tocar el aviso).
final class ContractV9Tests: XCTestCase {
    private let decoder = APIDate.decoder()
    private let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")
    private var defaults: UserDefaults!
    private var limits: NearbyLimits!
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Tijuana")!
        return c
    }()

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "ContractV9Tests")!
        defaults.removePersistentDomain(forName: "ContractV9Tests")
        limits = NearbyLimits(defaults: defaults, calendar: calendar)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: "ContractV9Tests")
        super.tearDown()
    }

    /// 2026-12-07 a las `hour`:`minute` en Tijuana, más `days`.
    private func date(_ hour: Int, _ minute: Int = 0, days: Int = 0) -> Date {
        let base = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: hour, minute: minute))!
        return calendar.date(byAdding: .day, value: days, to: base)!
    }

    private func watch(_ reason: NearbyReason, name: String = "Tostador Norte", rating: Double? = 4.6,
                       friend: String? = "ana", at: Date? = nil) -> NearbyWatch {
        NearbyWatch(cafe: .init(id: 2, name: name, kind: .coffee, lat: 32.53, lng: -117.02, rating: rating, cityName: "Tijuana"),
                    reason: reason,
                    friend: reason == .friend ? friend.map { CheckinUser(id: 7, username: $0, displayName: nil, avatarUrl: nil) } : nil,
                    friendCheckinAt: at, radiusM: 150)
    }

    // MARK: API

    func testDecodesWatchlist() throws {
        let list = try decoder.decode(NearbyWatchlist.self, from: Data("""
        {"refresh_radius_m":3000,"places":[
          {"cafe":{"id":2,"name":"Tostador Norte","kind":"coffee","lat":32.5303,"lng":-117.0198,"rating":4.6,"city_name":"Tijuana"},
           "reason":"favorite","friend":null,"friend_checkin_at":null,"radius_m":150},
          {"cafe":{"id":12,"name":"Mamut","kind":"beer","lat":32.53,"lng":-117.02,"rating":null,"city_name":null},
           "reason":"friend","friend":{"id":7,"username":"ana","display_name":"Ana","avatar_url":null},
           "friend_checkin_at":"2026-12-04T18:00:00.000Z","radius_m":120},
          {"cafe":{"id":3,"name":"Nuevo","kind":"coffee","lat":32.5,"lng":-117.0},"reason":"sponsored","radius_m":150},
          {"cafe":{"id":1,"name":"Café La Mesa","kind":"coffee","lat":32.531,"lng":-117.018,"rating":4.8},"reason":"top"}
        ]}
        """.utf8))
        XCTAssertEqual(list.refreshRadius, 3000)
        // Una razón desconocida no tira la lista.
        XCTAssertEqual(list.places.map(\.cafe.id), [2, 12, 1])
        XCTAssertEqual(list.places[0].reason, .favorite)
        XCTAssertEqual(list.places[0].cafe.cityName, "Tijuana")
        XCTAssertEqual(list.places[1].friend?.username, "ana")
        XCTAssertNotNil(list.places[1].friendCheckinAt)
        XCTAssertEqual(list.places[1].radius, 120)
        XCTAssertEqual(list.places[1].cafe.kind, .beer)
        XCTAssertNil(list.places[1].cafe.rating)
        XCTAssertEqual(list.places[2].radius, 150) // sin radius_m
    }

    func testWatchedCapsAt19AndDedupes() {
        let places = (0..<25).map { i in
            NearbyWatch(cafe: .init(id: i % 22, name: "L\(i)", kind: .coffee, lat: 0, lng: 0), reason: .top)
        }
        let watched = NearbyWatchlist(refreshRadiusM: nil, places: places).watched
        XCTAssertEqual(watched.count, 19)
        XCTAssertEqual(Set(watched.map(\.cafe.id)).count, 19)
        XCTAssertEqual(NearbyWatchlist(refreshRadiusM: nil, places: []).refreshRadius, 3000)
    }

    func testWatchlistCallRoundsToAboutOneKm() throws {
        let req = try client.makeRequest(APIClient.nearbyWatchlistCall(lat: 32.534_871, lng: -117.016_29))
        XCTAssertEqual(req.httpMethod, "GET")
        XCTAssertEqual(req.url?.path, "/v1/nearby/watchlist")
        let items = URLComponents(url: req.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.first { $0.name == "lat" }?.value, "32.53")
        XCTAssertEqual(items.first { $0.name == "lng" }?.value, "-117.02")
        XCTAssertEqual(NearbyGeo.rounded(-0.001), "0.00")
        XCTAssertEqual(NearbyGeo.rounded(33.4484), "33.45")
    }

    func testStoredWatchlistRoundTrips() throws {
        let list = NearbyWatchlist(refreshRadiusM: 2500, places: [watch(.friend, at: Date(timeIntervalSince1970: 1_800_000_000))])
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .iso8601
        let back = try decoder.decode(NearbyWatchlist.self, from: encoder.encode(list))
        XCTAssertEqual(back, list)
    }

    func testNearbySettingDefaultsOffAndPatches() throws {
        XCTAssertFalse(PushPrefs().nearby)
        let old = try decoder.decode(UserSettings.self, from: Data(#"{"push":{"follow":false}}"#.utf8))
        XCTAssertFalse(old.push.nearby)
        XCTAssertTrue(old.push.like) // lo demás sigue prendido por defecto
        let on = try decoder.decode(UserSettings.self, from: Data(#"{"push":{"nearby":true}}"#.utf8))
        XCTAssertTrue(on.push.nearby)

        let req = try client.makeRequest(APIClient.settingsCall(.nearby(true)))
        XCTAssertEqual(req.httpMethod, "PATCH")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(req.httpBody)) as? [String: Any])
        XCTAssertEqual(body["push"] as? [String: Bool], ["nearby": true])
        // `nearby` no es un switch de push: no sale en la lista de tipos de aviso.
        XCTAssertFalse(PushPrefs.Kind.allCases.map(\.rawValue).contains("nearby"))
    }

    // MARK: Límites

    func testOneAlertPerDay() {
        XCTAssertEqual(limits.enter(place: 1, now: date(9)), .alert)
        // Otro lugar el mismo día: ya no hay aviso de cercanía (pero sí recordatorio).
        XCTAssertFalse(limits.canAlert(place: 2, now: date(18)))
        // Al día siguiente sí.
        XCTAssertTrue(limits.canAlert(place: 2, now: date(8, days: 1)))
    }

    func testSamePlaceNotRepeatedFor7Days() {
        XCTAssertEqual(limits.enter(place: 1, now: date(9)), .alert)
        XCTAssertFalse(limits.canAlert(place: 1, now: date(9, days: 6)))
        XCTAssertTrue(limits.canAlert(place: 2, now: date(9, days: 6)))
        XCTAssertTrue(limits.canAlert(place: 1, now: date(9, days: 7)))
    }

    func testReminderWhenAlertAlreadyUsed() {
        XCTAssertEqual(limits.enter(place: 1, now: date(9)), .alert)
        // Mismo lugar el mismo día: nunca dos avisos del mismo lugar.
        XCTAssertFalse(limits.canRemind(place: 1, now: date(12)))
        XCTAssertEqual(limits.enter(place: 1, now: date(12)), NearbyEntry.none)
        // Otro lugar: recordatorio a los 15 min.
        XCTAssertEqual(limits.enter(place: 2, now: date(13)), .remind(at: date(13, 15)))
    }

    func testReminderOncePerDayAndOnlyOnePending() {
        _ = limits.enter(place: 1, now: date(9)) // usa el aviso del día
        XCTAssertEqual(limits.enter(place: 2, now: date(10)), .remind(at: date(10, 15)))
        // Mientras está pendiente no se programa otro.
        XCTAssertEqual(limits.enter(place: 3, now: date(10, 5)), NearbyEntry.none)
        // Ya salió: máximo 1 al día.
        XCTAssertEqual(limits.enter(place: 3, now: date(16)), NearbyEntry.none)
        // Al día siguiente vuelve el aviso de cercanía (otro lugar).
        XCTAssertEqual(limits.enter(place: 3, now: date(9, days: 1)), .alert)
        XCTAssertEqual(limits.enter(place: 4, now: date(11, days: 1)), .remind(at: date(11, 15, days: 1)))
    }

    func testLeavingBeforeReminderCancelsItAndDoesNotCount() {
        _ = limits.enter(place: 1, now: date(9))
        XCTAssertEqual(limits.enter(place: 2, now: date(10)), .remind(at: date(10, 15)))
        // Salir de otro lugar no lo cancela.
        XCTAssertFalse(limits.exit(place: 3, now: date(10, 5)))
        XCTAssertTrue(limits.exit(place: 2, now: date(10, 10)))
        XCTAssertNil(limits.reminder)
        // No contó: más tarde se puede recordar otro.
        XCTAssertEqual(limits.enter(place: 5, now: date(15)), .remind(at: date(15, 15)))
        // Salir después de que ya salió no lo "regresa".
        XCTAssertFalse(limits.exit(place: 5, now: date(15, 20)))
        XCTAssertFalse(limits.canRemind(place: 6, now: date(17)))
    }

    func testReminderBlocksAlertForSamePlaceThatDay() {
        // Hoy ya se usó el aviso en el lugar 1; el lugar 2 recibe recordatorio…
        _ = limits.enter(place: 1, now: date(8))
        XCTAssertEqual(limits.enter(place: 2, now: date(9)), .remind(at: date(9, 15)))
        // …y aunque se libere el aviso de cercanía (otro día no, mismo día), el lugar 2 no repite hoy.
        defaults.removeObject(forKey: "nearby.lastAlert")
        XCTAssertFalse(limits.canAlert(place: 2, now: date(20)))
        XCTAssertTrue(limits.canAlert(place: 3, now: date(20)))
    }

    func testCancelPendingReminderOnDisable() {
        _ = limits.enter(place: 1, now: date(9))
        _ = limits.enter(place: 2, now: date(10))
        limits.cancelPendingReminder(now: date(10, 1))
        XCTAssertNil(limits.reminder)
        // No contó: se puede recordar más tarde (pero no en el lugar que ya tuvo aviso hoy).
        XCTAssertTrue(limits.canRemind(place: 2, now: date(11)))
        XCTAssertFalse(limits.canRemind(place: 1, now: date(11)))
    }

    func testLimitsPersistInUserDefaults() {
        _ = limits.enter(place: 1, now: date(9))
        let again = NearbyLimits(defaults: defaults, calendar: calendar)
        XCTAssertFalse(again.canAlert(place: 2, now: date(10)))
        XCTAssertNotNil(again.placeAlerts[1])
    }

    func testOldPlaceAlertsArePruned() {
        _ = limits.enter(place: 1, now: date(9))
        _ = limits.enter(place: 2, now: date(9, days: 8))
        XCTAssertEqual(Set(limits.placeAlerts.keys), [2])
    }

    // MARK: Textos

    func testMessagePerReason() {
        XCTAssertEqual(NearbyMessage.alert(for: watch(.favorite)), "Estás cerca de Tostador Norte ⭐ 4.6. ¿Pasas por uno?")
        XCTAssertEqual(NearbyMessage.alert(for: watch(.top, rating: 4.75)), "Tostador Norte está a unos pasos ⭐ 4.8. Todavía no lo calificas")
        let now = date(12)
        XCTAssertEqual(NearbyMessage.alert(for: watch(.friend, at: date(9, days: -3)), now: now, calendar: calendar), "@ana calificó Tostador Norte aquí cerca hace 3 días")
        XCTAssertEqual(NearbyMessage.alert(for: watch(.friend, at: date(8)), now: now, calendar: calendar), "@ana calificó Tostador Norte aquí cerca hoy")
        XCTAssertEqual(NearbyMessage.alert(for: watch(.friend, friend: nil, at: date(23, days: -1)), now: now, calendar: calendar), "Un amigo calificó Tostador Norte aquí cerca ayer")
        XCTAssertEqual(NearbyMessage.reminder("Tostador Norte"), "¿Sigues en Tostador Norte? Califica lo que pediste")
    }

    func testMessageWithoutRating() {
        XCTAssertEqual(NearbyMessage.alert(for: watch(.favorite, rating: nil)), "Estás cerca de Tostador Norte. ¿Pasas por uno?")
        XCTAssertEqual(NearbyMessage.alert(for: watch(.top, rating: nil)), "Tostador Norte está a unos pasos. Todavía no lo calificas")
    }

    func testMessagesInEnglish() {
        LanguageStore.shared.use(.en)
        defer { LanguageStore.shared.use(.es) }
        XCTAssertEqual(NearbyMessage.alert(for: watch(.favorite)), "You're near Tostador Norte ⭐ 4.6. Stopping by for one?")
        XCTAssertEqual(NearbyMessage.alert(for: watch(.friend, at: date(9, days: -2)), now: date(12), calendar: calendar), "@ana rated Tostador Norte nearby 2 days ago")
        XCTAssertEqual(NearbyMessage.reminder("Mamut"), "Still at Mamut? Rate what you ordered")
    }

    // MARK: Tocar el aviso

    func testAlertOpensPlaceAndReminderOpensRate() {
        let alert = PushTarget(userInfo: NearbyMessage.userInfo(watch(.favorite), reminder: false))
        XCTAssertEqual(alert, .cafe(2))
        let reminder = PushTarget(userInfo: NearbyMessage.userInfo(watch(.top), reminder: true))
        XCTAssertEqual(reminder, .rate(cafe: 2, name: "Tostador Norte", kind: .coffee))
        XCTAssertNil(PushTarget(userInfo: ["target": ["type": "rate", "id": 2]])) // sin nombre no hay a dónde
    }

    @MainActor
    func testReminderTapStartsRatingWithPlace() {
        let app = AppState()
        app.signedIn = true
        app.locked = false
        app.needsUsername = false
        app.open(.rate(cafe: 2, name: "Tostador Norte", kind: .coffee))
        XCTAssertTrue(app.rating)
        XCTAssertFalse(app.calificarPath.isEmpty)
    }

    /// Apagado (el default): abrir la app muchas veces o "apagar" de nuevo nunca crea el CLMonitor.
    @MainActor
    func testOffNeverTouchesCLMonitor() async {
        let monitor = NearbyMonitor.shared
        guard !monitor.enabled, !monitor.hasMonitor else { return } // el simulador ya lo tenía prendido
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<5 {
                group.addTask { await monitor.appBecameActive(signedIn: true) }
                group.addTask { await monitor.appBecameActive(signedIn: false) }
            }
        }
        monitor.resume()
        await monitor.disable()
        await monitor.refresh(force: true)
        XCTAssertFalse(monitor.enabled)
        XCTAssertFalse(monitor.hasMonitor)
    }

    func testRegionIdentifiers() {
        XCTAssertEqual(NearbyMonitor.identifier(12), "place-12")
        XCTAssertEqual(NearbyMonitor.placeId("place-12"), 12)
        XCTAssertNil(NearbyMonitor.placeId("refresh"))
    }
}
