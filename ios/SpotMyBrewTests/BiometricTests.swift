import LocalAuthentication
import XCTest
@testable import SpotMyBrew

final class BiometricTests: XCTestCase {
    func testLockTiming() {
        let now = Date(timeIntervalSince1970: 10_000)
        XCTAssertFalse(LockPolicy.shouldLock(enabled: true, backgroundedAt: nil, now: now))
        XCTAssertFalse(LockPolicy.shouldLock(enabled: true, backgroundedAt: now.addingTimeInterval(-60), now: now))
        XCTAssertFalse(LockPolicy.shouldLock(enabled: true, backgroundedAt: now.addingTimeInterval(-300), now: now))
        XCTAssertTrue(LockPolicy.shouldLock(enabled: true, backgroundedAt: now.addingTimeInterval(-301), now: now))
        // Sin Face ID nunca se bloquea.
        XCTAssertFalse(LockPolicy.shouldLock(enabled: false, backgroundedAt: now.addingTimeInterval(-3600), now: now))
    }

    func testOfferOnce() {
        XCTAssertTrue(BiometricSettings.shouldOffer(biometry: .faceID, enabled: false, declined: false))
        XCTAssertFalse(BiometricSettings.shouldOffer(biometry: .faceID, enabled: true, declined: false))
        XCTAssertFalse(BiometricSettings.shouldOffer(biometry: .faceID, enabled: false, declined: true))
        XCTAssertFalse(BiometricSettings.shouldOffer(biometry: .none, enabled: false, declined: false))
    }

    func testLabelsFollowBiometryType() {
        XCTAssertEqual(Biometry.from(.faceID).signInLabel, "Entrar con Face ID")
        XCTAssertEqual(Biometry.from(.touchID).signInLabel, "Entrar con Touch ID")
        XCTAssertEqual(Biometry.from(.opticID).signInLabel, "Entrar con Optic ID")
        XCTAssertFalse(Biometry.from(.none).available)
    }

    func testKeychainStatusMapping() {
        XCTAssertEqual(SecureToken.map(errSecSuccess, data: Data("tok".utf8)), .success("tok"))
        XCTAssertEqual(SecureToken.map(errSecUserCanceled, data: nil), .failure(.canceled))
        XCTAssertEqual(SecureToken.map(errSecAuthFailed, data: nil), .failure(.canceled))
        // Cambió la biometría: el item ya no se puede leer → entrar con el correo.
        XCTAssertEqual(SecureToken.map(errSecItemNotFound, data: nil), .failure(.invalidated))
        XCTAssertEqual(SecureToken.map(errSecSuccess, data: nil), .failure(.invalidated))
    }

    func testAPIClientDoesNotPersistTokenWhenProtected() {
        let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: nil)
        client.persistsToken = false
        client.token = "secreto"
        XCTAssertEqual(client.token, "secreto")
        XCTAssertNotEqual(Keychain.load("token"), "secreto")
    }

    // MARK: Abrir con Face ID

    private static let me = Me(id: 7, email: "r@d.mx", username: "rafaelcdelgado", displayName: "Rafael Delgado", needsUsername: false,
                               followingCount: 3, unreadNotifications: 4, avatarUrl: URL(string: "https://cdn.example.com/a.jpg"), admin: true)

    /// Bug 1.2.1: al abrir la app con Face ID se quitaba el candado antes de pedir /v1/me; la vista de bloqueo
    /// desaparecía, su tarea se cancelaba y la app abría sin @usuario, nombre, foto ni admin.
    @MainActor
    func testUnlockLoadsMeWhileStillLocked() async {
        let app = AppState()
        app.api.persistsToken = false
        defer { app.api.token = nil; app.api.persistsToken = true }
        app.signedIn = true
        app.locked = true
        XCTAssertFalse(app.sessionReady)

        var lockedDuringLoad: Bool?
        await app.completeUnlock(token: "tok") {
            lockedDuringLoad = app.locked
            // Como la petición real: si quien la pidió ya se canceló, falla.
            try Task.checkCancellation()
            return Self.me
        }

        XCTAssertEqual(lockedDuringLoad, true, "/v1/me se pide con el candado puesto (LockView sigue viva)")
        XCTAssertEqual(app.api.token, "tok")
        XCTAssertFalse(app.locked)
        XCTAssertTrue(app.sessionReady)
        XCTAssertEqual(app.username, "rafaelcdelgado")
        XCTAssertEqual(app.displayName, "Rafael Delgado")
        XCTAssertEqual(app.greetingName, "Rafael")
        XCTAssertEqual(app.avatarUrl, URL(string: "https://cdn.example.com/a.jpg"))
        XCTAssertTrue(app.isAdmin)
        XCTAssertEqual(app.unreadCount, 4)
    }

    /// Sin red al abrir: igual deja entrar, y `sessionReady` cambia para que RootView vuelva a pedir /v1/me.
    @MainActor
    func testUnlockStillOpensWhenMeFails() async {
        let app = AppState()
        app.api.persistsToken = false
        defer { app.api.token = nil; app.api.persistsToken = true }
        app.signedIn = true
        app.locked = true
        await app.completeUnlock(token: "tok") { throw URLError(.notConnectedToInternet) }
        XCTAssertFalse(app.locked)
        XCTAssertTrue(app.sessionReady)
        XCTAssertNil(app.username)
    }
}
