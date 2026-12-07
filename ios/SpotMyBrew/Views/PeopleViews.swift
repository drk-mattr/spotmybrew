import SwiftUI

/// Fila de persona: avatar, nombre, @usuario, "Te sigue", Seguir/Siguiendo y "⋯" (Quitar seguidor, Bloquear).
struct PersonRow: View {
    @Environment(AppState.self) private var app
    @Environment(\.openRoute) private var openRoute
    let user: User
    /// Solo en MIS seguidores: muestra "Quitar seguidor".
    var canRemove = false
    var onRemoved: ((User) -> Void)?
    @State private var confirmBlock = false
    @State private var confirmRemove = false

    private var isMe: Bool { user.username == app.username }

    var body: some View {
        HStack(spacing: 12) {
            Button {
                guard let name = user.username else { return }
                if let openRoute { openRoute(.user(name)) } else { app.append(.user(name)) }
            } label: {
                HStack(spacing: 12) {
                    AvatarView(name: user.displayName ?? user.username, url: user.avatarUrl, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(user.displayName ?? user.handle).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                            if user.isPrivate { PrivateBadge() }
                        }
                        HStack(spacing: 6) {
                            Text(user.handle).font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
                            if user.followsYou == true && !isMe { FollowsYouBadge() }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)

            if !isMe {
                FollowButton(user: user, compact: true)
                menu
            }
        }
        .padding(.vertical, 8)
        .confirmationDialog(PrivacyCopy.blockTitle(user.handle), isPresented: $confirmBlock, titleVisibility: .visible) {
            Button("Bloquear", role: .destructive) { Task { await block() } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text(PrivacyCopy.blockMessage(user.handle))
        }
        .confirmationDialog("¿Quitar a \(user.handle) de tus seguidores?", isPresented: $confirmRemove, titleVisibility: .visible) {
            Button("Quitar seguidor", role: .destructive) { Task { await remove() } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Deja de seguirte. No le avisamos y puede volver a seguirte.")
        }
    }

    private var menu: some View {
        Menu {
            if canRemove {
                Button("Quitar seguidor", systemImage: "person.badge.minus") { confirmRemove = true }
            }
            Button("Bloquear", systemImage: "hand.raised", role: .destructive) { confirmBlock = true }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.muted)
                .frame(width: 30, height: 40)
                .contentShape(Rectangle())
        }
        .menuOrder(.fixed)
        .accessibilityLabel("Más opciones para \(user.handle)")
    }

    private func remove() async {
        guard let name = user.username else { return }
        onRemoved?(user)
        do {
            try await app.api.removeFollower(name)
            app.notice = L("Quitaste a @\(name) de tus seguidores.")
        } catch {
            app.notice = L("No pudimos quitar a @\(name). Intenta de nuevo.")
            app.publishes += 1
        }
    }

    private func block() async {
        guard let name = user.username else { return }
        onRemoved?(user)
        do {
            _ = try await app.api.block(name, true)
            app.social.set(name, .none)
            app.publishes += 1
            app.notice = L("Bloqueaste a @\(name).")
        } catch {
            app.notice = L("No pudimos bloquear a @\(name).")
            app.publishes += 1
        }
    }
}

/// Campo de búsqueda en píldora para las listas de personas.
struct PeopleSearchField: View {
    let prompt: String
    @Binding var text: String
    var focused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 10) {
            Icon(name: .search, size: 18).foregroundStyle(Theme.muted)
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(Theme.muted))
                .font(AppFont.text(16))
                .foregroundStyle(Theme.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused(focused)
                .accessibilityLabel(prompt)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Icon(name: .close, size: 14, lineWidth: 2.4).foregroundStyle(Theme.muted).frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Borrar búsqueda")
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 48)
        .background(Theme.card, in: Capsule())
        .overlay(Capsule().stroke(focused.wrappedValue ? Theme.accent : Theme.line, lineWidth: 1))
    }
}

/// "Buscar personas": por nombre o @usuario.
struct PeopleSearchView: View {
    @Environment(AppState.self) private var app
    var initial = ""
    @State private var query = ""
    @State private var results: [User]?
    @State private var error: String?
    @FocusState private var focused: Bool
    /// v8: con la caja vacía, las sugerencias.
    @State private var suggestions: [Suggestion]?
    @State private var location = LocationProvider()

    private var q: String { query.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: L("Buscar personas"))
                PeopleSearchField(prompt: L("Nombre o @usuario"), text: $query, focused: $focused)
                LazyVStack(spacing: 0) {
                    if let error { Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger) }
                    if q.isEmpty {
                        let shown = SuggestionLogic.visible(suggestions ?? [], dismissed: app.dismissedSuggestions, me: app.username)
                        if shown.isEmpty {
                            Text("Encuentra a tus amigos y sigue lo que toman. Cuando se siguen los dos, son amigos y ves lo que califican en Inicio.")
                                .font(AppFont.text(15)).lineSpacing(15 * 0.25).foregroundStyle(Theme.muted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.bottom, 16)
                        } else {
                            SectionLabel(text: L("SUGERENCIAS PARA TI"))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.bottom, 4)
                            ForEach(shown) { s in SuggestionRow(suggestion: s) }
                        }
                        InviteCard().padding(.top, 12)
                    } else if let results {
                        if results.isEmpty {
                            Text("Nadie con “\(q)”.").font(AppFont.text(15)).foregroundStyle(Theme.muted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        ForEach(results) { user in
                            PersonRow(user: user) { removed in
                                withAnimation(.snappy) { self.results?.removeAll { $0.id == removed.id } }
                            }
                        }
                    } else {
                        ProgressView().frame(maxWidth: .infinity).padding()
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, Theme.navClearance)
        }
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .onAppear {
            if query.isEmpty {
                query = initial
                focused = initial.isEmpty
            }
        }
        .task {
            guard suggestions == nil else { return }
            suggestions = await SuggestionLoader.load(app, location: location) ?? []
        }
        .task(id: q) {
            guard !q.isEmpty else { results = nil; return }
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            do {
                let found = try await app.api.searchUsers(q)
                if !Task.isCancelled { results = found; error = nil }
            } catch {
                if !Task.isCancelled { self.error = L("No pudimos buscar. Intenta de nuevo.") }
            }
        }
    }
}

/// "Seguidores" / "Siguiendo" de alguien, con buscador y paginación.
struct FollowListView: View {
    @Environment(AppState.self) private var app
    let username: String
    let list: FollowList
    @State private var query = ""
    @State private var items: [User] = []
    @State private var nextBefore: Int?
    @State private var loaded = false
    @State private var error: String?
    @FocusState private var focused: Bool

    private var mine: Bool { username == app.username }
    private var q: String { query.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: list.title, subtitle: "@\(username)")
                PeopleSearchField(prompt: list.searchPrompt, text: $query, focused: $focused)
                LazyVStack(spacing: 0) {
                    if let error { Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger) }
                    if loaded && items.isEmpty && error == nil {
                        Text(emptyText).font(AppFont.text(15)).foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if mine && list == .following && q.isEmpty {
                            // v8: sin nadie a quien seguir, sugerencias e invitar.
                            VStack(spacing: 10) {
                                NavigationLink(value: Route.suggestions) { Text("Encuentra gente para seguir") }
                                    .buttonStyle(PrimaryButtonStyle(height: 50, size: 15))
                                InviteButton()
                            }
                            .padding(.top, 16)
                        }
                    }
                    if !loaded && error == nil { ProgressView().frame(maxWidth: .infinity).padding() }
                    ForEach(items) { user in
                        PersonRow(user: user, canRemove: mine && list == .followers) { removed in
                            withAnimation(.snappy) { items.removeAll { $0.id == removed.id } }
                        }
                        .onAppear { if user == items.last { Task { await load(more: true) } } }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, Theme.navClearance)
        }
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .refreshable { await load() }
        .task(id: LoadKey(q: q, publishes: app.publishes)) {
            if loaded { try? await Task.sleep(for: .milliseconds(250)) }
            guard !Task.isCancelled else { return }
            await load()
        }
    }

    private struct LoadKey: Hashable { let q: String; let publishes: Int }

    private var emptyText: String {
        if !q.isEmpty { return L("Nadie con “\(q)” en esta lista.") }
        switch list {
        case .followers: return mine ? L("Todavía nadie te sigue.") : L("Todavía nadie sigue a @\(username).")
        case .following: return mine ? L("Todavía no sigues a nadie. Busca personas en Explorar.") : L("@\(username) todavía no sigue a nadie.")
        }
    }

    private func load(more: Bool = false) async {
        if more && nextBefore == nil { return }
        do {
            let page = try await app.api.follows(username, list, q: q, before: more ? nextBefore : nil)
            items = more ? items + page.items.filter { u in !items.contains { $0.id == u.id } } : page.items
            nextBefore = page.nextBefore
            error = nil
        } catch is CancellationError {
        } catch {
            if (error as? URLError)?.code == .cancelled { return }
            if !more { self.error = L("No pudimos cargar la lista.") }
        }
        loaded = true
    }
}
