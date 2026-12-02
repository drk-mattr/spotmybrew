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
}
