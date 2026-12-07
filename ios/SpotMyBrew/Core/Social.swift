import SwiftUI
import UIKit

/// Lo último que sabemos de seguir a alguien, compartido entre pantallas (perfil, listas, avisos).
/// Los cambios se pintan antes de que responda el API y se revierten si falla.
@Observable
@MainActor
final class SocialStore {
    /// @usuario → si yo lo sigo (gana sobre lo que trajo cada lista).
    var following: [String: Bool] = [:]
    /// v10: @usuario → si le mandé solicitud (cuenta privada) y sigue pendiente.
    var requested: [String: Bool] = [:]

    func isFollowing(_ user: User) -> Bool { status(user) == .following }

    /// v10: no lo sigo / solicitud pendiente / lo sigo. Lo que cambió en esta sesión gana sobre la lista.
    func status(_ user: User) -> FollowStatus {
        guard let name = user.username else { return user.resolvedFollowStatus }
        if following[name] == true { return .following }
        if requested[name] == true { return .requested }
        if following[name] == false || requested[name] == false { return .none }
        return user.resolvedFollowStatus
    }

    func set(_ name: String, _ status: FollowStatus) {
        following[name] = status == .following
        requested[name] = status == .requested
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

    /// Estado de repost de una calificación (como los likes).
    struct Repost: Hashable {
        var reposted: Bool
        var count: Int

        func toggled() -> Repost { Repost(reposted: !reposted, count: max(0, count + (reposted ? -1 : 1))) }
    }

    var reposts: [Int: Repost] = [:]

    func repost(_ checkin: Checkin) -> Repost {
        reposts[checkin.id] ?? Repost(reposted: checkin.reposted == true, count: checkin.repostsCount ?? 0)
    }

    /// Comentarios que agregaste o borraste en esta sesión (id del check-in → número).
    var commentCounts: [Int: Int] = [:]

    func commentCount(_ checkin: Checkin) -> Int { commentCounts[checkin.id] ?? checkin.commentsCount ?? 0 }

    func reset() {
        following = [:]
        requested = [:]
        likes = [:]
        favorites = [:]
        reposts = [:]
        commentCounts = [:]
    }
}

extension AppState {
    /// Seguir / dejar de seguir (o, v10, pedir seguir a una cuenta privada / cancelar la solicitud) con cambio
    /// inmediato. Regresa false si el API falló (y ya se revirtió).
    @discardableResult
    func setFollowing(_ user: User, _ on: Bool) async -> Bool {
        guard let name = user.username else { return false }
        let before = social.status(user)
        social.set(name, on ? (user.isPrivate ? .requested : .following) : .none)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        do {
            let result = try await api.follow(name, on)
            social.set(name, result.resolved(requested: on))
            return true
        } catch {
            social.set(name, before)
            notice = on ? L("No pudimos seguir a @\(name). Intenta de nuevo.")
                : before == .requested ? L("No pudimos cancelar la solicitud a @\(name).") : L("No pudimos dejar de seguir a @\(name).")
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
            notice = (error as? APIError)?.status == 422 ? (error as? APIError)?.message : L("No se pudo guardar tu like.")
        }
    }

    /// Repostear / quitar repost con cambio inmediato; si el API falla, regresa a como estaba.
    func toggleRepost(_ checkin: Checkin) async {
        let before = social.repost(checkin)
        let next = before.toggled()
        social.reposts[checkin.id] = next
        UIImpactFeedbackGenerator(style: next.reposted ? .medium : .light).impactOccurred()
        do {
            let res = try await api.repost(checkin.id, next.reposted)
            social.reposts[checkin.id] = SocialStore.Repost(reposted: res.reposted, count: res.repostsCount)
            if res.reposted { notice = L("Lo compartiste con tus seguidores.") }
        } catch {
            social.reposts[checkin.id] = before
            notice = (error as? APIError)?.status == 422 ? (error as? APIError)?.message : L("No se pudo repostear.")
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
            notice = on ? L("No se pudo guardar en favoritos.") : L("No se pudo quitar de favoritos.")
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
            await chat.refreshUnread()
            try? await Task.sleep(for: .seconds(60))
        }
    }
}
