import SwiftUI

/// Avisos: alguien te siguió o le dio like a una calificación tuya. Al abrir se marcan como leídos.
struct NotificationsView: View {
    @Environment(AppState.self) private var app
    @State private var items: [AppNotification] = []
    @State private var nextBefore: Int?
    @State private var loaded = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenHeader(title: L("Avisos")) {
                    if items.contains(where: { !$0.read }) {
                        Button("Marcar todo como leído") { Task { await markAll() } }
                            .font(AppFont.text(13, .semibold))
                            .foregroundStyle(Theme.accent)
                            .lineLimit(2).multilineTextAlignment(.trailing)
                            .frame(maxWidth: 110, alignment: .trailing)
                    }
                }
                // v10: "Solicitudes (N)" arriba de la lista.
                if app.pendingFollowRequests > 0 { FollowRequestsEntry(count: app.pendingFollowRequests) }
                LazyVStack(spacing: 4) {
                    if let error { Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger) }
                    if loaded && items.isEmpty && error == nil { empty }
                    if !loaded && error == nil { ProgressView().frame(maxWidth: .infinity).padding(.top, 60) }
                    ForEach(items) { n in
                        NotificationRow(notification: n, requestId: n.followRequestId)
                            .onAppear { if n == items.last { Task { await load(more: true) } } }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .task { if !loaded { await load() } }
        .refreshable { await load() }
    }

    private var empty: some View {
        VStack(spacing: 14) {
            Image(systemName: "bell")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 72, height: 72)
                .background(Theme.photo, in: Circle())
            Text("Aquí verás cuando alguien te siga, le dé like, comente o repostee tus calificaciones.")
                .font(AppFont.text(15)).foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60).padding(.horizontal, 20)
    }

    /// v10: cuántas solicitudes hay ("Solicitudes (N)"), de /v1/me. Con un API viejo no pasa nada.
    private func loadRequests() async {
        guard let me = try? await app.api.me(), let pending = me.pendingFollowRequests else { return }
        app.pendingFollowRequests = pending
    }

    private func load(more: Bool = false) async {
        if !more { await loadRequests() }
        if more && nextBefore == nil { return }
        do {
            let page = try await app.api.notifications(before: more ? nextBefore : nil)
            let shown = page.items.filter(\.isDisplayable)
            items = more ? items + shown : shown
            nextBefore = page.nextBefore
            if let unread = page.unreadCount { app.unreadCount = unread }
            loaded = true
            error = nil
            // Se marcan las que ya viste; el punto se queda en esta visita para que sepas cuáles eran nuevas.
            let unread = shown.filter { !$0.read }.map(\.id)
            if !unread.isEmpty, let left = try? await app.api.markRead(unread) { app.unreadCount = left }
        } catch {
            loaded = true
            if !more { self.error = L("No pudimos cargar tus avisos.") }
        }
    }

    private func markAll() async {
        guard let left = try? await app.api.markRead(nil) else { return }
        app.unreadCount = left
        withAnimation { for i in items.indices { items[i].read = true } }
    }
}

/// Fila de aviso: avatar, "@ana te empezó a seguir", tiempo, punto si es nuevo y el botón o la miniatura.
struct NotificationRow: View {
    @Environment(AppState.self) private var app
    let notification: AppNotification
    /// v10, en `follow_request`: la solicitud que contestan Aceptar / Rechazar.
    var requestId: Int? = nil

    var body: some View {
        if notification.kind == .claim, let subject = notification.subject {
            claimRow(subject)
        } else if let actor = notification.actor, let name = actor.username {
            HStack(alignment: .center, spacing: 12) {
                Button { open(name) } label: {
                    HStack(alignment: .center, spacing: 12) {
                        AvatarView(name: actor.displayName ?? actor.username, url: actor.avatarUrl, size: 40)
                            .overlay(alignment: .bottomTrailing) { kindBadge }
                        VStack(alignment: .leading, spacing: 3) {
                            (Text(actor.handle).font(AppFont.text(15, .bold)).foregroundColor(Theme.ink)
                                + Text(" \(notification.message)").font(AppFont.text(15)).foregroundColor(Theme.body))
                                .lineLimit(3)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(Format.shortAgo(notification.createdAt)).font(AppFont.text(12)).foregroundStyle(Theme.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(notification.text), \(Format.shortAgo(notification.createdAt))\(notification.read ? "" : L(", nuevo"))")

                trailing(actor)
            }
            .padding(.leading, 14).padding(.trailing, 12).padding(.vertical, 12)
            .background(notification.read ? Color.clear : Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(alignment: .leading) {
                if !notification.read {
                    Circle().fill(Theme.accent).frame(width: 7, height: 7).offset(x: 4)
                }
            }
        }
    }

    /// "Ya eres dueño de Tostador Norte en SpotMyBrew" / "No pudimos confirmar…": abre el lugar.
    private func claimRow(_ subject: AppNotification.Subject) -> some View {
        let approved = notification.claimApproved == true
        let kind = subject.placeKind ?? .coffee
        return Button { app.append(.cafe(subject.id)) } label: {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: approved ? "checkmark.seal.fill" : "xmark.seal")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(approved ? Theme.onAccent : Theme.muted)
                    .frame(width: 40, height: 40)
                    .background(approved ? kind.color : Theme.photo, in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(notification.message).font(AppFont.text(15, approved ? .bold : .regular)).foregroundStyle(approved ? Theme.ink : Theme.body)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(Format.shortAgo(notification.createdAt)).font(AppFont.text(12)).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.faint)
            }
            .padding(.leading, 14).padding(.trailing, 12).padding(.vertical, 12)
            .background(notification.read ? Color.clear : Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(alignment: .leading) {
                if !notification.read {
                    Circle().fill(Theme.accent).frame(width: 7, height: 7).offset(x: 4)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(notification.text), \(Format.shortAgo(notification.createdAt))\(notification.read ? "" : L(", nuevo"))")
    }

    /// Mini ícono del tipo de aviso sobre el avatar.
    private var kindBadge: some View {
        let (symbol, color): (String, Color) = switch notification.kind {
        case .like: ("heart.fill", Theme.like)
        case .comment: ("bubble.right.fill", Theme.accent)
        case .mention: ("at", Theme.accent)
        case .repost: ("arrow.2.squarepath", Theme.repost)
        case .friendPost: ("star.fill", Theme.star)
        case .inviteJoined: ("party.popper.fill", Theme.star)
        case .followRequest: ("person.badge.clock.fill", Theme.accent)
        case .followAccepted: ("checkmark", Theme.accent)
        default: ("person.fill", Theme.accent)
        }
        return Image(systemName: symbol)
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(notification.kind == .like ? Color.white : Theme.onAccent)
            .frame(width: 18, height: 18)
            .background(color, in: Circle())
            .overlay(Circle().stroke(Theme.bg, lineWidth: 2))
            .offset(x: 4, y: 4)
    }

    @ViewBuilder
    private func trailing(_ actor: User) -> some View {
        switch notification.kind {
        case .follow, .inviteJoined:
            FollowButton(user: actor, followBack: true, compact: true)
        case .followRequest:
            // Ya contestada (aquí o en otro lado): Seguir también; si no, Aceptar / Rechazar.
            if notification.followRequestResolved || requestId == nil {
                FollowButton(user: actor, followBack: true, compact: true)
            } else {
                FollowRequestActions(requestId: requestId, user: actor)
            }
        case .followAccepted:
            EmptyView()
        case .like, .comment, .repost, .friendPost, .mention:
            if let subject = notification.subject, let cafe = subject.cafe {
                Button { openSubject() } label: {
                    PhotoBlock(url: subject.photoUrl, kind: cafe.kind, iconSize: 22)
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(notification.kind == .comment ? "Ver comentarios" : "Ver calificación")
            }
        case .claim, nil:
            EmptyView()
        }
    }

    private func open(_ username: String) {
        if [.follow, .inviteJoined, .followRequest, .followAccepted].contains(notification.kind) {
            app.append(.user(username))
        } else {
            openSubject()
        }
    }

    /// like/repost/friend_post → la calificación; comment → la calificación en sus comentarios.
    private func openSubject() {
        switch notification.target {
        case .checkin(let id, let comments, let cafe): app.append(.checkin(CheckinLink(id: id, comments: comments, fallbackCafe: cafe)))
        case .cafe(let id): app.append(.cafe(id))
        case .user(let name): app.append(.user(name))
        case .conversation(let id): app.append(.conversation(id))
        case .rate(let cafe, let name, let kind): app.startRating(RateTarget(cafeId: cafe, name: name, kind: kind))
        case .followRequests: app.append(.followRequests)
        case nil: break
        }
    }
}
