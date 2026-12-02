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

    /// Estado de like de una calificación.
    struct Like: Hashable {
        var liked: Bool
        var count: Int

        /// Lo que se pinta al tocar el corazón (antes de que conteste el API).
        func toggled() -> Like { Like(liked: !liked, count: max(0, count + (liked ? -1 : 1))) }
    }

    /// id del check-in → último estado conocido (gana sobre lo que trajo cada lista).
    var likes: [Int: Like] = [:]

    func like(_ checkin: Checkin) -> Like {
        likes[checkin.id] ?? Like(liked: checkin.liked == true, count: checkin.likesCount ?? 0)
    }

    /// Favoritos (lugares y bebidas) que cambiaste en esta sesión.
    var favorites: [APIClient.Favoritable: Bool] = [:]
    /// Sube con cada cambio, para que "FAVORITOS" del perfil se recargue.
    var favoritesVersion = 0

    func isFavorite(_ cafe: Cafe) -> Bool { favorites[.cafe(cafe.id)] ?? (cafe.favorited == true) }
    func isFavorite(_ drink: Drink) -> Bool { favorites[.drink(drink.id)] ?? (drink.favorited == true) }

    func reset() {
        following = [:]
        likes = [:]
        favorites = [:]
    }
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

    /// Like / quitar like con cambio inmediato y vibración; si el API falla, regresa a como estaba.
    func toggleLike(_ checkin: Checkin) async {
        let before = social.like(checkin)
        let next = before.toggled()
        social.likes[checkin.id] = next
        UIImpactFeedbackGenerator(style: next.liked ? .medium : .light).impactOccurred()
        do {
            let res = try await api.like(checkin.id, next.liked)
            social.likes[checkin.id] = SocialStore.Like(liked: res.liked, count: res.likesCount)
        } catch {
            social.likes[checkin.id] = before
            notice = (error as? APIError)?.status == 422 ? (error as? APIError)?.message : "No se pudo guardar tu like."
        }
    }

    /// Guardar / quitar de favoritos con cambio inmediato y vibración; si falla, se revierte.
    func setFavorite(_ item: APIClient.Favoritable, _ on: Bool, was: Bool) async {
        social.favorites[item] = on
        UIImpactFeedbackGenerator(style: on ? .medium : .light).impactOccurred()
        do {
            social.favorites[item] = try await api.favorite(item, on)
        } catch {
            social.favorites[item] = was
            notice = on ? "No se pudo guardar en favoritos." : "No se pudo quitar de favoritos."
        }
        social.favoritesVersion += 1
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
