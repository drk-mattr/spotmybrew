import Foundation
import UIKit
import UserNotifications

/// Lo que se manda en POST /v1/devices.
struct DeviceRegistration: Equatable {
    let token: String
    let environment: String
    let appVersion: String
    let locale: String

    /// sandbox en Debug (APNs de desarrollo), production en Release.
    static var currentEnvironment: String {
        #if DEBUG
        "sandbox"
        #else
        "production"
        #endif
    }

    static var currentAppVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return build.isEmpty ? version : "\(version) (\(build))"
    }

    /// El token de APNs en hexadecimal (como lo espera el API).
    static func hex(_ token: Data) -> String { token.map { String(format: "%02x", $0) }.joined() }
}

/// A dónde lleva tocar un push o un aviso (`data.target` del payload).
enum PushTarget: Equatable {
    /// Una calificación: `comments` la abre en sus comentarios (aviso de comentario); `cafe` es el lugar
    /// al que se regresa si el API todavía no tiene `GET /v1/checkins/:id` (los avisos lo traen; el push no).
    case checkin(Int, comments: Bool = false, cafe: Int? = nil)
    case user(String)
    case cafe(Int)
    /// v7: un mensaje del chat abre la conversación.
    case conversation(Int)
    /// v9: "¿Sigues en…?" abre Calificar con el lugar ya puesto.
    case rate(cafe: Int, name: String, kind: PlaceKind)
    /// v10: "@x quiere seguirte" abre tus solicitudes.
    case followRequests

    /// APNs: `{ aps, notification_id, kind, target: { type, id, username?, comment_id? } }`. Acepta ids como número o texto.
    init?(userInfo: [AnyHashable: Any]) {
        let data = (userInfo["data"] as? [String: Any]) ?? (userInfo as? [String: Any]) ?? [:]
        if data["kind"] as? String == "follow_request" {
            self = .followRequests
            return
        }
        guard let target = data["target"] as? [String: Any], let type = target["type"] as? String else { return nil }
        func int(_ value: Any?) -> Int? { (value as? Int) ?? (value as? NSNumber)?.intValue ?? (value as? String).flatMap(Int.init) }
        switch type {
        case "checkin":
            guard let id = int(target["id"]) else { return nil }
            self = .checkin(id, comments: target["comment_id"] != nil || data["kind"] as? String == "comment")
        case "cafe": guard let id = int(target["id"]) else { return nil }; self = .cafe(id)
        case "user":
            guard let name = (target["username"] as? String) ?? (target["id"] as? String), !name.isEmpty else { return nil }
            self = .user(name)
        case "conversation":
            guard let id = int(target["id"]) ?? int(data["conversation_id"]) else { return nil }
            self = .conversation(id)
        case "rate":
            guard let id = int(target["id"]), let name = target["name"] as? String else { return nil }
            self = .rate(cafe: id, name: name, kind: (target["kind"] as? String).flatMap(PlaceKind.init(rawValue:)) ?? .coffee)
        default: return nil
        }
    }
}

/// Permiso, token y registro del dispositivo para push.
@MainActor
final class PushManager {
    static let shared = PushManager()

    private let defaults = UserDefaults.standard
    private static let tokenKey = "pushToken"
    private static let registeredKey = "pushTokenRegistered"
    private static let promptKey = "pushPromptShown"

    weak var app: AppState?

    /// Último token de APNs (hex) de este dispositivo.
    var token: String? { defaults.string(forKey: Self.tokenKey) }

    /// La pantalla previa ("Te avisamos cuando…") solo se muestra una vez, y solo si iOS todavía no preguntó.
    func shouldOfferPrompt() async -> Bool {
        guard !defaults.bool(forKey: Self.promptKey) else { return false }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .notDetermined
    }

    func markPromptShown() { defaults.set(true, forKey: Self.promptKey) }

    /// Ya dentro (feed visible, después de Face ID): quien venía con sesión de 1.2 nunca vio la pantalla
    /// previa (solo salía al entrar con el código). Se ofrece una vez si iOS no ha preguntado; si ya hay
    /// permiso, el token se registra solo (`refreshRegistration`).
    func offerPromptInside() async -> Bool {
        #if DEBUG
        if DebugLaunch.enabled { return false }
        #endif
        guard await shouldOfferPrompt() else { return false }
        markPromptShown()
        return true
    }

    /// "Activar notificaciones": pide permiso a iOS y, si lo da, registra el dispositivo.
    @discardableResult
    func requestPermission() async -> Bool {
        markPromptShown()
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])) ?? false
        if granted { UIApplication.shared.registerForRemoteNotifications() }
        return granted
    }

    /// Con sesión: si ya hay permiso, pide el token (iOS lo da cada arranque; si cambió se vuelve a registrar).
    func refreshRegistration() async {
        #if DEBUG
        if DebugLaunch.enabled { return }
        #endif
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: UIApplication.shared.registerForRemoteNotifications()
        default: break
        }
    }

    /// iOS nos dio el token: lo guarda y lo manda al API si es nuevo, cambió o cambió el idioma.
    func didRegister(token data: Data) {
        let hex = DeviceRegistration.hex(data)
        let previous = token
        defaults.set(hex, forKey: Self.tokenKey)
        Task { await upload(force: previous != hex) }
    }

    /// POST /v1/devices. Sin sesión no hace nada (se manda al entrar).
    func upload(force: Bool = false) async {
        guard let app, app.signedIn, !app.locked, let token else { return }
        let device = DeviceRegistration(token: token, environment: DeviceRegistration.currentEnvironment,
                                        appVersion: DeviceRegistration.currentAppVersion, locale: LanguageStore.shared.current.rawValue)
        let signature = "\(app.username ?? "")|\(token)|\(device.locale)|\(device.appVersion)"
        if !force, defaults.string(forKey: Self.registeredKey) == signature { return }
        do {
            try await app.api.registerDevice(device)
            defaults.set(signature, forKey: Self.registeredKey)
        } catch {
            // Se reintenta en el siguiente arranque.
        }
    }

    /// Al cerrar sesión: DELETE /v1/devices/:token (con el token de sesión todavía vivo).
    func unregister(api: APIClient) async {
        defer { defaults.removeObject(forKey: Self.registeredKey) }
        guard let token, api.token != nil else { return }
        try? await api.unregisterDevice(token: token)
    }

    /// Badge del ícono = avisos sin leer.
    func setBadge(_ count: Int) {
        UNUserNotificationCenter.current().setBadgeCount(max(0, count))
    }
}

/// Delegado del app para el token de APNs y para mostrar/abrir los push.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        // v9: si iOS despertó la app por una región, retoma los eventos de "Lugares cerca de ti".
        MainActor.assumeIsolated { NearbyMonitor.shared.resume() }
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { @MainActor in PushManager.shared.didRegister(token: deviceToken) }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {}

    /// Con la app abierta también se ve el banner; se actualiza el número de la campana.
    /// Un mensaje de la conversación que estás viendo no se muestra (ya lo ves en pantalla).
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        let target = PushTarget(userInfo: notification.request.content.userInfo)
        let open = await MainActor.run { () -> Int? in
            let app = PushManager.shared.app
            Task { await app?.refreshUnread(); await app?.chat.refreshUnread() }
            return app?.chat.openConversation
        }
        if case .conversation(let id) = target, id == open { return [] }
        return [.banner, .list, .sound, .badge]
    }

    /// Tocar el push abre su pantalla (check-in, perfil o lugar).
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let target = PushTarget(userInfo: response.notification.request.content.userInfo)
        await MainActor.run {
            guard let target else { return }
            PushManager.shared.app?.open(target)
        }
    }
}
