import Foundation
import LocalAuthentication
import Security

/// Face ID / Touch ID / Optic ID del dispositivo.
enum Biometry: Equatable {
    case faceID, touchID, opticID, none

    /// Lo que tiene este dispositivo (y si está configurado). En el modo de ejemplo se finge con `-biometry`.
    static var current: Biometry {
        #if DEBUG
        if let forced = UserDefaults.standard.string(forKey: "biometry"), UserDefaults.standard.bool(forKey: "mock") {
            return ["faceID": .faceID, "touchID": .touchID, "opticID": .opticID][forced] ?? .none
        }
        if UserDefaults.standard.bool(forKey: "mock") { return .faceID }
        #endif
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return .none }
        return from(context.biometryType)
    }

    static func from(_ type: LABiometryType) -> Biometry {
        switch type {
        case .faceID: .faceID
        case .touchID: .touchID
        case .opticID: .opticID
        default: .none
        }
    }

    var available: Bool { self != .none }

    var name: String {
        switch self {
        case .faceID: "Face ID"
        case .touchID: "Touch ID"
        case .opticID: "Optic ID"
        case .none: ""
        }
    }

    var symbol: String {
        switch self {
        case .faceID: "faceid"
        case .touchID: "touchid"
        case .opticID: "opticid"
        case .none: "lock"
        }
    }

    /// "Entrar con Face ID".
    var signInLabel: String { L("Entrar con \(name)") }
}

/// Cuándo se vuelve a pedir Face ID: al abrir la app y al regresar después de más de 5 min en segundo plano.
enum LockPolicy {
    static let grace: TimeInterval = 5 * 60

    static func shouldLock(enabled: Bool, backgroundedAt: Date?, now: Date = .now) -> Bool {
        guard enabled, let backgroundedAt else { return false }
        return now.timeIntervalSince(backgroundedAt) > grace
    }
}

/// Preferencias de Face ID (no son secretas: el token vive en el llavero).
enum BiometricSettings {
    private static let enabledKey = "biometricEnabled"
    private static let declinedKey = "biometricDeclined"

    static var enabled: Bool {
        get { UserDefaults.standard.bool(forKey: enabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    /// Dijo "Ahora no": no se lo volvemos a ofrecer al entrar (sigue en Perfil › Configuración).
    static var declined: Bool {
        get { UserDefaults.standard.bool(forKey: declinedKey) }
        set { UserDefaults.standard.set(newValue, forKey: declinedKey) }
    }

    /// ¿Ofrecerlo después de entrar con el código?
    static func shouldOffer(biometry: Biometry, enabled: Bool, declined: Bool) -> Bool {
        biometry.available && !enabled && !declined
    }
}

/// El token de sesión protegido con biometría: solo se lee después de Face ID, solo en este dispositivo
/// (y solo si tiene código), y deja de servir si cambian las caras/huellas registradas.
enum SecureToken {
    private static let service = "com.spotmybrew.app"
    private static let account = "token.biometric"

    enum ReadError: Error, Equatable {
        /// Canceló o falló Face ID: puede reintentar o usar su correo.
        case canceled
        /// Cambió la biometría (o se borró el item): hay que entrar con el correo.
        case invalidated
        case failed(OSStatus)
    }

    private static var baseQuery: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    static func save(_ token: String) throws {
        delete()
        var error: Unmanaged<CFError>?
        guard let access = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, .biometryCurrentSet, &error) else {
            throw error!.takeRetainedValue() as Error
        }
        var attrs = baseQuery
        attrs[kSecValueData as String] = Data(token.utf8)
        attrs[kSecAttrAccessControl as String] = access
        let status = SecItemAdd(attrs as CFDictionary, nil)
        guard status == errSecSuccess else { throw ReadError.failed(status) }
    }

    /// Lee el token: el sistema muestra Face ID con `reason`.
    static func read(reason: String) async -> Result<String, ReadError> {
        await Task.detached(priority: .userInitiated) {
            let context = LAContext()
            context.localizedReason = reason
            context.localizedCancelTitle = L("Usar mi correo")
            var query = baseQuery
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            query[kSecUseAuthenticationContext as String] = context
            var out: AnyObject?
            let status = SecItemCopyMatching(query as CFDictionary, &out)
            return map(status, data: out as? Data)
        }.value
    }

    static func map(_ status: OSStatus, data: Data?) -> Result<String, ReadError> {
        switch status {
        case errSecSuccess:
            guard let data, let token = String(data: data, encoding: .utf8) else { return .failure(.invalidated) }
            return .success(token)
        case errSecUserCanceled, errSecAuthFailed: return .failure(.canceled)
        case errSecItemNotFound, errSecInvalidData: return .failure(.invalidated)
        default: return .failure(.failed(status))
        }
    }

    /// ¿Existe el item? Sin mostrar Face ID.
    static var exists: Bool {
        let context = LAContext()
        context.interactionNotAllowed = true
        var query = baseQuery
        query[kSecUseAuthenticationContext as String] = context
        let status = SecItemCopyMatching(query as CFDictionary, nil)
        return status == errSecSuccess || status == errSecInteractionNotAllowed
    }

    static func delete() {
        SecItemDelete(baseQuery as CFDictionary)
    }

    /// Pide Face ID una vez (al activar), para confirmar que es la persona y que el permiso está dado.
    static func confirm(reason: String) async -> Bool {
        let context = LAContext()
        context.localizedCancelTitle = L("Cancelar")
        return (try? await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason)) ?? false
    }
}
