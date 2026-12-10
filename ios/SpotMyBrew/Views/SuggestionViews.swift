import SwiftUI

// MARK: - Sugerencias de gente a seguir (contrato v8 §2)

extension AppState {
    /// ✕ en una sugerencia: se quita al instante y se avisa al API (no vuelve en 90 días).
    func dismissSuggestion(_ s: Suggestion) async {
        guard let name = s.user.username else { return }
        withAnimation(.snappy) { _ = dismissedSuggestions.insert(name) }
        try? await api.dismissSuggestion(name)
    }
}

/// Carrusel "Sugerencias para ti" del feed (tarjetas con avatar, nombre, razón, Seguir y ✕).
struct SuggestionsCarousel: View {
    @Environment(AppState.self) private var app
    let items: [Suggestion]

    var body: some View {
        let shown = SuggestionLogic.visible(items, dismissed: app.dismissedSuggestions, me: app.username)
        if !shown.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionLabel(text: L("SUGERENCIAS PARA TI"))
                    Spacer()
                    NavigationLink(value: Route.suggestions) {
                        Text("Ver todas").font(AppFont.text(13, .bold)).foregroundStyle(Theme.accent)
                    }
                    .buttonStyle(.plain)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 10) {
                        ForEach(shown) { s in SuggestionCard(suggestion: s) }
                        InviteCardSmall()
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 2)
                }
                .padding(.horizontal, -20)
            }
            .padding(.vertical, 4)
        }
    }
}

/// Una tarjeta del carrusel.
struct SuggestionCard: View {
    @Environment(AppState.self) private var app
    let suggestion: Suggestion

    var body: some View {
        let user = suggestion.user
        VStack(spacing: 8) {
            NavigationLink(value: Route.user(user.username ?? "")) {
                VStack(spacing: 6) {
                    AvatarView(name: user.displayName ?? user.username, url: user.avatarUrl, size: 64)
                    HStack(spacing: 4) {
                        Text(user.displayName ?? user.handle).font(AppFont.text(14, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                        if user.isPrivate { PrivateBadge(size: 10) }
                    }
                    Text(user.handle).font(AppFont.text(12)).foregroundStyle(Theme.muted).lineLimit(1)
                    Text(suggestion.reasonText).font(AppFont.text(12)).foregroundStyle(Theme.body)
                        .multilineTextAlignment(.center).lineLimit(2)
                        .frame(height: 32, alignment: .top)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            FollowButton(user: user, compact: true)
        }
        .padding(.horizontal, 12).padding(.top, 18).padding(.bottom, 14)
        .frame(width: 164)
        .cardStyle(radius: 22)
        .overlay(alignment: .topTrailing) {
            Button { Task { await app.dismissSuggestion(suggestion) } } label: {
                Icon(name: .close, size: 12, lineWidth: 2.4).foregroundStyle(Theme.muted)
                    .frame(width: 32, height: 32).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(4)
            .accessibilityLabel(L("Quitar sugerencia de \(user.handle)"))
        }
    }
}

/// Fila de sugerencia (Buscar personas con la caja vacía y la lista completa).
struct SuggestionRow: View {
    @Environment(AppState.self) private var app
    let suggestion: Suggestion

    var body: some View {
        let user = suggestion.user
        HStack(spacing: 12) {
            NavigationLink(value: Route.user(user.username ?? "")) {
                HStack(spacing: 12) {
                    AvatarView(name: user.displayName ?? user.username, url: user.avatarUrl, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(user.displayName ?? user.handle).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                            if user.isPrivate { PrivateBadge() }
                        }
                        Text(user.handle).font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
                        Text(suggestion.reasonText).font(AppFont.text(12)).foregroundStyle(Theme.body).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            FollowButton(user: user, compact: true)
            Button { Task { await app.dismissSuggestion(suggestion) } } label: {
                Icon(name: .close, size: 12, lineWidth: 2.4).foregroundStyle(Theme.muted)
                    .frame(width: 30, height: 40).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Quitar sugerencia de \(user.handle)"))
        }
        .padding(.vertical, 8)
    }
}

/// Carga las sugerencias (con tu ubicación si diste permiso). nil = el API todavía no las tiene.
@MainActor
enum SuggestionLoader {
    static func load(_ app: AppState, location: LocationProvider, limit: Int = 20) async -> [Suggestion]? {
        let here = await location.currentIfAuthorized().map { (lat: $0.latitude, lng: $0.longitude) }
        do {
            return try await app.api.suggestions(limit: limit, near: here)
        } catch let e as APIError where e.routeMissing {
            return nil
        } catch {
            return []
        }
    }
}

/// "Encuentra gente para seguir": la lista completa de sugerencias.
struct SuggestionsListView: View {
    @Environment(AppState.self) private var app
    @State private var items: [Suggestion] = []
    @State private var loaded = false
    @State private var location = LocationProvider()

    var body: some View {
        let shown = SuggestionLogic.visible(items, dismissed: app.dismissedSuggestions, me: app.username)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: L("Gente para seguir"), subtitle: L("Sugerencias para ti"))
                LazyVStack(spacing: 0) {
                    if !loaded { ProgressView().frame(maxWidth: .infinity).padding(.top, 40) }
                    if loaded && shown.isEmpty {
                        Text("Por ahora no tenemos más sugerencias. Busca a tus amigos por nombre o invítalos.")
                            .font(AppFont.text(15)).foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.bottom, 12)
                        NavigationLink(value: Route.people("")) {
                            Text("Buscar personas")
                        }
                        .buttonStyle(SecondaryButtonStyle(height: 48, size: 15))
                    }
                    ForEach(shown) { s in SuggestionRow(suggestion: s) }
                }
                InviteCard()
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .refreshable { await load() }
        .task { await load() }
    }

    private func load() async {
        items = await SuggestionLoader.load(app, location: location, limit: 50) ?? []
        loaded = true
    }
}

// MARK: - Invitar amigos (contrato v8 §3)

/// Tarjeta "Invitar amigos" (perfil y listas): logo, cuántos se unieron y compartir el link.
struct InviteCard: View {
    @Environment(AppState.self) private var app

    var body: some View {
        if let url = Invite.url(app.inviteUrl, username: app.username) {
            ShortURLReader(url: url) { url in
                ShareLink(item: Invite.text(url), preview: SharePreview(Text(verbatim: "SpotMyBrew"), image: Image("BrandLogo"))) {
                    HStack(spacing: 12) {
                        BrandLogo(size: 40, decorative: true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Invitar amigos").font(AppFont.text(16, .bold)).foregroundStyle(Theme.ink)
                            Text(subtitle).font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.onAccent)
                            .frame(width: 36, height: 36).background(Theme.accent, in: Circle())
                    }
                    .rowStyle()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(L("Invitar amigos. \(subtitle)"))
            }
        }
    }

    private var subtitle: String {
        switch app.invitedCount {
        case 0: L("Comparte tu link y te siguen al unirse")
        case 1: L("1 amigo se unió con tu link")
        default: L("\(app.invitedCount) amigos se unieron con tu link")
        }
    }
}

/// Botón "Invitar amigos" para estados vacíos.
struct InviteButton: View {
    @Environment(AppState.self) private var app

    var body: some View {
        if let url = Invite.url(app.inviteUrl, username: app.username) {
            ShortURLReader(url: url) { url in
                ShareLink(item: Invite.text(url), preview: SharePreview(Text(verbatim: "SpotMyBrew"), image: Image("BrandLogo"))) {
                    Label("Invitar amigos", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(SecondaryButtonStyle(height: 50, size: 15))
            }
        }
    }
}

/// Última tarjeta del carrusel: invitar.
struct InviteCardSmall: View {
    @Environment(AppState.self) private var app

    var body: some View {
        if let url = Invite.url(app.inviteUrl, username: app.username) {
            ShortURLReader(url: url) { url in
                ShareLink(item: Invite.text(url), preview: SharePreview(Text(verbatim: "SpotMyBrew"), image: Image("BrandLogo"))) {
                    VStack(spacing: 8) {
                        BrandLogo(size: 64, decorative: true)
                        Text("¿No ves a tus amigos?").font(AppFont.text(14, .bold)).foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.center).lineLimit(2)
                        Text("Invítalos con tu link").font(AppFont.text(12)).foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.center).lineLimit(2)
                            .frame(height: 32, alignment: .top)
                        Text("Invitar").font(AppFont.text(13, .bold)).foregroundStyle(Theme.onAccent)
                            .padding(.horizontal, 14).frame(minHeight: 34).background(Theme.accent, in: Capsule())
                    }
                    .padding(.horizontal, 12).padding(.top, 18).padding(.bottom, 14)
                    .frame(width: 164)
                    .cardStyle(radius: 22)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Invitar amigos")
            }
        }
    }
}
