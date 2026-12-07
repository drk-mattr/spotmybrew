import CoreLocation
import Foundation
import OSLog
import UIKit
import UserNotifications

// Contrato v9: avisos de lugares cerca. Todo se decide en el teléfono con monitoreo de regiones (CLMonitor, iOS 17+):
// 19 lugares + 1 región grande alrededor de ti para refrescar la lista. El aviso es una notificación local.
// El server solo recibe una ubicación redondeada a ~1 km para bajar la lista, y no la guarda.

// MARK: - API

/// Por qué está un lugar en la lista (de más a menos peso).
enum NearbyReason: String, Codable, Hashable {
    case favorite, friend, top
}

/// Un lugar a vigilar (GET /v1/nearby/watchlist).
struct NearbyWatch: Codable, Hashable {
    struct Place: Codable, Hashable {
        let id: Int
        let name: String
        let kind: PlaceKind
        let lat: Double
        let lng: Double
        var rating: Double? = nil
        var cityName: String? = nil
    }

    let cafe: Place
    let reason: NearbyReason
    /// Solo en `friend`: quién calificó y cuándo.
    var friend: CheckinUser? = nil
    var friendCheckinAt: Date? = nil
    /// Radio de la región (150 m si no viene).
    var radiusM: Int? = nil

    var radius: Double { Double(radiusM ?? 150) }
}

/// Respuesta de GET /v1/nearby/watchlist. Entradas que no se entiendan (p. ej. una razón nueva) se saltan.
struct NearbyWatchlist: Codable, Hashable {
    var refreshRadiusM: Int?
    var places: [NearbyWatch]

    init(refreshRadiusM: Int?, places: [NearbyWatch]) {
        self.refreshRadiusM = refreshRadiusM
        self.places = places
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        refreshRadiusM = try? c.decodeIfPresent(Int.self, forKey: .refreshRadiusM)
        let lossy = (try? c.decodeIfPresent([Lossy<NearbyWatch>].self, forKey: .places)) ?? []
        places = lossy.compactMap(\.value)
    }

    /// Radio de la región para refrescar (3 km si no viene).
    var refreshRadius: Double { Double(refreshRadiusM ?? 3000) }

    /// Lo que se vigila: máximo 19 (iOS permite 20 y una es la de refrescar), sin repetir lugar.
    var watched: [NearbyWatch] {
        var seen = Set<Int>()
        return Array(places.filter { seen.insert($0.cafe.id).inserted }.prefix(NearbyMonitor.maxPlaces))
    }
}

/// Decodifica un elemento o se queda en nil sin tirar la lista entera.
private struct Lossy<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws { value = try? T(from: decoder) }
}

extension APIClient {
    /// GET /v1/nearby/watchlist con lat/lng redondeadas a 2 decimales (~1 km): no se manda la ubicación exacta.
    static func nearbyWatchlistCall(lat: Double, lng: Double) -> Call {
        Call(method: "GET", path: "/v1/nearby/watchlist", query: [
            "lat": NearbyGeo.rounded(lat), "lng": NearbyGeo.rounded(lng),
        ])
    }

    func nearbyWatchlist(lat: Double, lng: Double) async throws -> NearbyWatchlist {
        try await request(Self.nearbyWatchlistCall(lat: lat, lng: lng))
    }
}

enum NearbyGeo {
    /// "32.53" — siempre con punto, sin importar el idioma.
    static func rounded(_ value: Double) -> String {
        let r = (value * 100).rounded() / 100
        return String(format: "%.2f", r == 0 ? 0 : r)
    }
}

extension RateTarget {
    /// "Recordar calificar": el lugar ya conocido, directo a las estrellas.
    init(cafeId: Int, name: String, kind: PlaceKind) {
        self.name = name
        address = nil
        self.cafeId = cafeId
        placeId = nil
        self.kind = kind
    }
}

// MARK: - Límites

/// Qué hacer al entrar a la región de un lugar.
enum NearbyEntry: Equatable {
    /// Aviso de cercanía ya.
    case alert
    /// "¿Sigues en…?" en 15 min (se cancela si sales antes).
    case remind(at: Date)
    case none
}

/// Límites guardados en UserDefaults:
/// - Aviso de cercanía: máximo 1 al día y el mismo lugar no repite en 7 días.
/// - Recordar calificar: cuenta aparte, máximo 1 al día (y uno pendiente a la vez).
/// - Nunca dos avisos del mismo lugar el mismo día.
struct NearbyLimits {
    static let placeCooldown: TimeInterval = 7 * 86_400
    static let reminderDelay: TimeInterval = 15 * 60

    let defaults: UserDefaults
    var calendar: Calendar = .current

    private static let lastAlertKey = "nearby.lastAlert"
    private static let placesKey = "nearby.placeAlerts"
    private static let reminderKey = "nearby.reminder"

    /// Último aviso de cercanía (cualquier lugar).
    var lastAlert: Date? {
        get { defaults.object(forKey: Self.lastAlertKey).flatMap { $0 as? Double }.map(Date.init(timeIntervalSince1970:)) }
        nonmutating set { defaults.set(newValue?.timeIntervalSince1970, forKey: Self.lastAlertKey) }
    }

    /// Último aviso de cercanía por lugar (id → fecha).
    var placeAlerts: [Int: Date] {
        get {
            let raw = defaults.dictionary(forKey: Self.placesKey) as? [String: Double] ?? [:]
            return Dictionary(uniqueKeysWithValues: raw.compactMap { k, v in Int(k).map { ($0, Date(timeIntervalSince1970: v)) } })
        }
        nonmutating set {
            defaults.set(Dictionary(uniqueKeysWithValues: newValue.map { (String($0.key), $0.value.timeIntervalSince1970) }), forKey: Self.placesKey)
        }
    }

    /// El último "recordar calificar" programado y no cancelado: lugar y cuándo sale (o salió).
    var reminder: (place: Int, fire: Date)? {
        get {
            guard let raw = defaults.dictionary(forKey: Self.reminderKey), let place = raw["place"] as? Int, let fire = raw["fire"] as? Double else { return nil }
            return (place, Date(timeIntervalSince1970: fire))
        }
        nonmutating set {
            defaults.set(newValue.map { ["place": $0.place, "fire": $0.fire.timeIntervalSince1970] as [String: Any] }, forKey: Self.reminderKey)
        }
    }

    func canAlert(place: Int, now: Date) -> Bool {
        if let lastAlert, calendar.isDate(lastAlert, inSameDayAs: now) { return false }
        if let last = placeAlerts[place], now.timeIntervalSince(last) < Self.placeCooldown { return false }
        // Ya hubo (o va a haber) un "recordar calificar" de este lugar hoy.
        if let reminder, reminder.place == place, calendar.isDate(reminder.fire, inSameDayAs: now) || reminder.fire > now { return false }
        return true
    }

    func canRemind(place: Int, now: Date) -> Bool {
        if let reminder {
            if reminder.fire > now { return false } // ya hay uno pendiente
            if calendar.isDate(reminder.fire, inSameDayAs: now) { return false } // ya salió uno hoy
        }
        if let last = placeAlerts[place], calendar.isDate(last, inSameDayAs: now) { return false }
        return true
    }

    /// Entraste a la región de `place`: decide y guarda. El aviso de cercanía gana; si no se puede, el recordatorio.
    func enter(place: Int, now: Date) -> NearbyEntry {
        if canAlert(place: place, now: now) {
            lastAlert = now
            var places = placeAlerts.filter { now.timeIntervalSince($0.value) < Self.placeCooldown }
            places[place] = now
            placeAlerts = places
            return .alert
        }
        if canRemind(place: place, now: now) {
            let fire = now.addingTimeInterval(Self.reminderDelay)
            reminder = (place, fire)
            return .remind(at: fire)
        }
        return .none
    }

    /// Saliste de la región de `place`: si su recordatorio no ha salido se cancela (y no cuenta). true = quitarlo de iOS.
    @discardableResult
    func exit(place: Int, now: Date) -> Bool {
        guard let reminder, reminder.place == place, reminder.fire > now else { return false }
        self.reminder = nil
        return true
    }

    /// Al apagar: un recordatorio pendiente ya no sale (y no cuenta). Los límites ya usados se quedan.
    func cancelPendingReminder(now: Date) {
        if let reminder, reminder.fire > now { self.reminder = nil }
    }
}

// MARK: - Textos

enum NearbyMessage {
    /// El texto del aviso de cercanía según la razón.
    static func alert(for watch: NearbyWatch, now: Date = .now, calendar: Calendar = .current) -> String {
        let name = watch.cafe.name
        let rating = watch.cafe.rating.map(Format.rating)
        switch watch.reason {
        case .favorite:
            if let rating { return L("Estás cerca de \(name) ⭐ \(rating). ¿Pasas por uno?") }
            return L("Estás cerca de \(name). ¿Pasas por uno?")
        case .friend:
            let when = ago(watch.friendCheckinAt, now: now, calendar: calendar)
            if let username = watch.friend?.username, !username.isEmpty {
                return L("@\(username) calificó \(name) aquí cerca \(when)")
            }
            return L("Un amigo calificó \(name) aquí cerca \(when)")
        case .top:
            if let rating { return L("\(name) está a unos pasos ⭐ \(rating). Todavía no lo calificas") }
            return L("\(name) está a unos pasos. Todavía no lo calificas")
        }
    }

    /// "Recordar calificar".
    static func reminder(_ name: String) -> String { L("¿Sigues en \(name)? Califica lo que pediste") }

    /// "hoy", "ayer", "hace 3 días" (días de calendario).
    static func ago(_ date: Date?, now: Date = .now, calendar: Calendar = .current) -> String {
        guard let date else { return L("hace poco") }
        let days = max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0)
        switch days {
        case 0: return L("hoy")
        case 1: return L("ayer")
        default: return L("hace \(days) días")
        }
    }

    /// Lo que se manda en `userInfo` para que tocar el aviso abra el lugar (o "Calificar" con el lugar puesto).
    static func userInfo(_ watch: NearbyWatch, reminder: Bool) -> [String: Any] {
        var target: [String: Any] = ["type": reminder ? "rate" : "cafe", "id": watch.cafe.id]
        if reminder {
            target["name"] = watch.cafe.name
            target["kind"] = watch.cafe.kind.rawValue
        }
        return ["nearby": reminder ? "reminder" : watch.reason.rawValue, "target": target]
    }
}

// MARK: - Monitor

/// Monitoreo de regiones y avisos locales. Vive mientras el interruptor esté prendido en este teléfono.
@Observable
@MainActor
final class NearbyMonitor: NSObject, CLLocationManagerDelegate {
    static let shared = NearbyMonitor()

    /// iOS permite 20 regiones por app: 19 lugares + la de refrescar.
    nonisolated static let maxPlaces = 19
    nonisolated static let refreshId = "refresh"
    nonisolated static let reminderRequestId = "nearby.reminder"
    nonisolated static let refreshInterval: TimeInterval = 6 * 3600
    private static let monitorName = "SpotMyBrewNearby"

    private static let enabledKey = "nearby.enabled"
    private static let watchlistKey = "nearby.watchlist"
    private static let lastRefreshKey = "nearby.lastRefresh"
    private static let lastSyncKey = "nearby.lastSync"

    private let defaults = UserDefaults.standard
    private let log = Logger(subsystem: "com.spotmybrew.app", category: "nearby")
    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var monitorTask: Task<CLMonitor, Never>?
    @ObservationIgnored private var eventsTask: Task<Void, Never>?
    @ObservationIgnored private var authWaiter: AuthWaiter?
    @ObservationIgnored private var refreshing = false
    @ObservationIgnored private var syncing = false
    var limits: NearbyLimits { NearbyLimits(defaults: defaults) }
    var api: APIClient { .shared }

    /// Interruptor prendido en este teléfono (con permiso "Siempre").
    private(set) var enabled: Bool

    override init() {
        enabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        super.init()
        manager.delegate = self
    }

    var authorizationStatus: CLAuthorizationStatus { manager.authorizationStatus }

    /// Resultado de prender el interruptor.
    enum EnableResult: Equatable {
        case enabled
        /// No dio "Siempre": el interruptor se queda apagado y se explica cómo darlo en Ajustes.
        case needsAlways
        /// Sin permiso de notificaciones no hay cómo avisar.
        case needsNotifications
    }

    // MARK: Prender / apagar

    /// Pide "Siempre" (primero "Mientras se usa" si hace falta) y permiso de notificaciones; si los da, empieza.
    func enable() async -> EnableResult {
        guard await requestAlways() else { return .needsAlways }
        guard await notificationsAllowed() else { return .needsNotifications }
        setEnabled(true)
        start()
        await refresh(force: true)
        return .enabled
    }

    /// Al apagar el interruptor o cerrar sesión: deja de monitorear todo y quita el recordatorio pendiente.
    func disable() async {
        let wasOn = enabled || monitorTask != nil
        setEnabled(false)
        eventsTask?.cancel()
        eventsTask = nil
        // Apagado de antes (o nunca prendido): no se toca CLMonitor.
        if wasOn {
            let monitor = await currentMonitor()
            for id in await monitor.identifiers { await monitor.remove(id) }
        }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.reminderRequestId])
        limits.cancelPendingReminder(now: .now)
        defaults.removeObject(forKey: Self.watchlistKey)
        defaults.removeObject(forKey: Self.lastRefreshKey)
        log.notice("nearby: apagado")
    }

    private func setEnabled(_ on: Bool) {
        enabled = on
        defaults.set(on, forKey: Self.enabledKey)
    }

    /// Al arrancar el app (también cuando iOS lo despierta en segundo plano por una región): retoma los eventos.
    func resume() {
        guard enabled, authorizationStatus == .authorizedAlways else { return }
        start()
    }

    /// Con la app al frente y sesión lista: sincroniza la preferencia (`push.nearby`) y refresca cada 6 h.
    func appBecameActive(signedIn: Bool) async {
        // refreshMe y el regreso al frente llegan juntos: uno a la vez.
        guard signedIn, !syncing, api.token != nil else { return }
        syncing = true
        defer { syncing = false }
        #if DEBUG
        if DebugLaunch.enabled && !DebugLaunch.flag("nearbyReal") { return }
        #endif
        if enabled, authorizationStatus != .authorizedAlways {
            // Quitó "Siempre" en Ajustes: aquí ya no se puede avisar.
            await disable()
            return
        }
        let last = defaults.object(forKey: Self.lastSyncKey) as? Date
        guard last.map({ Date.now.timeIntervalSince($0) >= Self.refreshInterval }) ?? true else { return }
        guard let settings = try? await api.settings() else { return }
        defaults.set(Date.now, forKey: Self.lastSyncKey)
        if enabled, !settings.push.nearby {
            await disable() // lo apagó en otro dispositivo
        } else if !enabled, settings.push.nearby, authorizationStatus == .authorizedAlways, await notificationsAllowed(prompt: false) {
            setEnabled(true) // lo prendió en otro dispositivo y aquí ya hay permisos
            start()
            await refresh(force: true)
        } else if enabled {
            await refresh(force: false)
        }
    }

    // MARK: Permisos

    /// "Mientras se usa" → "Siempre". true solo si quedó en "Siempre".
    func requestAlways() async -> Bool {
        if authorizationStatus == .notDetermined {
            _ = await waitForAuthorization { $0.requestWhenInUseAuthorization() }
        }
        if authorizationStatus == .authorizedWhenInUse {
            _ = await waitForAuthorization { $0.requestAlwaysAuthorization() }
        }
        return authorizationStatus == .authorizedAlways
    }

    func notificationsAllowed(prompt: Bool = true) async -> Bool {
        #if DEBUG
        if DebugLaunch.flag("nearbyReal") { return true } // simulador: el permiso no se puede dar por línea de comandos
        #endif
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        switch status {
        case .authorized, .provisional, .ephemeral: return true
        case .notDetermined: return prompt ? await PushManager.shared.requestPermission() : false
        default: return false
        }
    }

    /// Pide permiso y espera: la respuesta del usuario, o (si iOS no muestra el diálogo, p. ej. ya preguntó "Siempre"
    /// antes) un momento sin que la app pierda el foco.
    private func waitForAuthorization(_ request: (CLLocationManager) -> Void) async -> CLAuthorizationStatus {
        let waiter = AuthWaiter()
        waiter.startStatus = authorizationStatus
        authWaiter = waiter
        let center = NotificationCenter.default
        let resign = center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { waiter.prompted = true }
        }
        let active = center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { if waiter.prompted { waiter.finish() } }
        }
        defer {
            center.removeObserver(resign)
            center.removeObserver(active)
            authWaiter = nil
        }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            waiter.continuation = continuation
            request(manager)
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.5))
                if !waiter.prompted { waiter.finish() }
            }
        }
        return authorizationStatus
    }

    @MainActor
    private final class AuthWaiter {
        var continuation: CheckedContinuation<Void, Never>?
        var prompted = false
        var startStatus: CLAuthorizationStatus = .notDetermined
        func finish() {
            continuation?.resume()
            continuation = nil
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            // Respondió al diálogo: el permiso cambió.
            guard let waiter = self.authWaiter, status != waiter.startStatus else { return }
            waiter.finish()
        }
    }

    // MARK: Regiones

    /// Para pruebas: si ya se creó el CLMonitor.
    var hasMonitor: Bool { monitorTask != nil }

    /// Un solo CLMonitor por nombre en todo el proceso (crear dos con el mismo nombre truena).
    private func currentMonitor() async -> CLMonitor {
        if let monitorTask { return await monitorTask.value }
        let task = Task { await CLMonitor(Self.monitorName) }
        monitorTask = task
        return await task.value
    }

    /// Escucha los eventos de las regiones (iOS reentrega los pendientes al volver a crear el monitor).
    private func start() {
        guard enabled, eventsTask == nil else { return }
        eventsTask = Task { [weak self] in
            guard let self else { return }
            let monitor = await self.currentMonitor()
            do {
                for try await event in await monitor.events {
                    await self.handle(identifier: event.identifier, state: event.state, at: event.date)
                }
            } catch {
                self.log.error("nearby: eventos terminaron: \(error.localizedDescription, privacy: .public)")
            }
            self.eventsTask = nil
        }
    }

    /// GET /v1/nearby/watchlist y vuelve a armar las regiones. Sin `force` solo si pasaron 6 h.
    func refresh(force: Bool) async {
        guard enabled, !refreshing, api.token != nil else { return }
        if !force, let last = defaults.object(forKey: Self.lastRefreshKey) as? Date, Date.now.timeIntervalSince(last) < Self.refreshInterval { return }
        refreshing = true
        defer { refreshing = false }
        guard let here = await location() else { return }
        do {
            let list = try await fetch(lat: here.latitude, lng: here.longitude)
            guard enabled else { return }
            save(list)
            defaults.set(Date.now, forKey: Self.lastRefreshKey)
            await apply(list, center: here)
        } catch {
            log.error("nearby: no se pudo bajar la lista: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func fetch(lat: Double, lng: Double) async throws -> NearbyWatchlist {
        try await api.nearbyWatchlist(lat: lat, lng: lng)
    }

    /// La ubicación reciente que ya tiene iOS (al salir de una región es fresca) o una nueva.
    private func location() async -> CLLocationCoordinate2D? {
        if let cached = manager.location, cached.timestamp.timeIntervalSinceNow > -600 { return cached.coordinate }
        return try? await LocationProvider().current()
    }

    private func apply(_ list: NearbyWatchlist, center: CLLocationCoordinate2D) async {
        guard enabled else { return }
        let monitor = await currentMonitor()
        let wanted = Dictionary(uniqueKeysWithValues: list.watched.map { (Self.identifier($0.cafe.id), $0) })
        let existing = Set(await monitor.identifiers)
        for id in existing where id != Self.refreshId && wanted[id] == nil { await monitor.remove(id) }
        for (id, watch) in wanted where !existing.contains(id) {
            let condition = CLMonitor.CircularGeographicCondition(center: CLLocationCoordinate2D(latitude: watch.cafe.lat, longitude: watch.cafe.lng), radius: watch.radius)
            await monitor.add(condition, identifier: id)
        }
        // La región grande va centrada en ti (ya estás adentro): al salir se refresca.
        await monitor.remove(Self.refreshId)
        await monitor.add(CLMonitor.CircularGeographicCondition(center: center, radius: list.refreshRadius), identifier: Self.refreshId, assuming: .satisfied)
        log.notice("nearby: vigilando \(wanted.count) lugares")
    }

    nonisolated static func identifier(_ placeId: Int) -> String { "place-\(placeId)" }

    nonisolated static func placeId(_ identifier: String) -> Int? {
        identifier.hasPrefix("place-") ? Int(identifier.dropFirst(6)) : nil
    }

    // MARK: Eventos

    func handle(identifier: String, state: CLMonitor.Event.State, at date: Date = .now) async {
        guard enabled else { return }
        if identifier == Self.refreshId {
            if state == .unsatisfied { await refresh(force: true) }
            return
        }
        guard let id = Self.placeId(identifier), let watch = storedWatchlist()?.places.first(where: { $0.cafe.id == id }) else { return }
        let now = Date.now
        switch state {
        case .satisfied:
            switch limits.enter(place: id, now: now) {
            case .alert:
                await notify(id: "nearby.\(id)", body: NearbyMessage.alert(for: watch, now: now), userInfo: NearbyMessage.userInfo(watch, reminder: false), after: nil)
            case .remind:
                await notify(id: Self.reminderRequestId, body: NearbyMessage.reminder(watch.cafe.name), userInfo: NearbyMessage.userInfo(watch, reminder: true), after: NearbyLimits.reminderDelay)
            case .none:
                break
            }
        case .unsatisfied:
            if limits.exit(place: id, now: now) {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.reminderRequestId])
            }
        default:
            break
        }
    }

    private func notify(id: String, body: String, userInfo: [String: Any], after delay: TimeInterval?) async {
        let content = UNMutableNotificationContent()
        content.body = body
        content.sound = .default
        content.userInfo = userInfo
        content.threadIdentifier = "nearby"
        let trigger = delay.map { UNTimeIntervalNotificationTrigger(timeInterval: $0, repeats: false) }
        do {
            try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            log.notice("nearby: aviso \(id, privacy: .public)")
        } catch {
            log.error("nearby: no se pudo avisar: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: Lista guardada (para cuando iOS despierta la app en segundo plano)

    private func save(_ list: NearbyWatchlist) {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .iso8601
        defaults.set(try? encoder.encode(list), forKey: Self.watchlistKey)
    }

    func storedWatchlist() -> NearbyWatchlist? {
        guard let data = defaults.data(forKey: Self.watchlistKey) else { return nil }
        return try? APIDate.decoder().decode(NearbyWatchlist.self, from: data)
    }

    #if DEBUG
    /// Modo de ejemplo: prende sin pedir permisos ni monitorear (para capturas de Configuración).
    func mockSetEnabled(_ on: Bool) { setEnabled(on) }
    #endif
}
