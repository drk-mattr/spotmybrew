import SwiftUI
import UIKit

/// Lo último que sabemos de seguir a alguien, compartido entre pantallas (perfil, listas, avisos).
/// Los cambios se pintan antes de que responda el API y se revierten si falla.
@Observable
@MainActor
final class SocialStore {
    /// @usuario → si yo lo sigo (gana sobre lo que trajo cada lista).
    var following: [String: Bool] = [:]

    func isFollowing(_ user: User) -> Bool {
        user.username.flatMap { following[$0] } ?? (user.following == true)
    }

    func reset() { following = [:] }
}

extension AppState {
    /// Seguir / dejar de seguir con cambio inmediato. Regresa false si el API falló (y ya se revirtió).
    @discardableResult
    func setFollowing(_ user: User, _ on: Bool) async -> Bool {
        guard let name = user.username else { return false }
        let before = social.isFollowing(user)
        social.following[name] = on
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        do {
            let updated = try await api.follow(name, on)
            social.following[name] = updated.following ?? on
            return true
        } catch {
            social.following[name] = before
            notice = on ? "No pudimos seguir a @\(name). Intenta de nuevo." : "No pudimos dejar de seguir a @\(name)."
            return false
        }
    }

    // MARK: Avisos

    func refreshUnread() async {
        guard signedIn, let count = try? await api.unreadCount() else { return }
        unreadCount = count
    }

    /// Consulta `unread_count` cada 60 s mientras la app está al frente (y al volver a ella).
    func pollUnread() async {
        while !Task.isCancelled {
            await refreshUnread()
            try? await Task.sleep(for: .seconds(60))
        }
    }
}
