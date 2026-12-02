import SwiftUI

/// 8 · Perfil (propio si `username` es nil)
struct ProfileView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let username: String?
    @State private var user: User?
    @State private var history: [Checkin] = []
    @State private var error: String?
    @State private var editing = false

    private var resolved: String? { username ?? app.username }
    private var isMe: Bool { resolved == app.username }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if username != nil {
                    CircleIconButton(icon: .back, label: "Regresar") { dismiss() }
                }
                if let user {
                    header(user)
                    stats(user)
                    PhotoGrid(title: isMe ? "TUS FOTOS" : "FOTOS", photos: PhotoItem.from(history, place: true))
                    SectionLabel(text: isMe ? "TU HISTORIAL" : "HISTORIAL")
                    VStack(spacing: 8) {
                        if history.isEmpty {
                            Text(isMe ? "Aún no calificas ningún lugar." : "Aún no tiene check-ins.")
                                .font(AppFont.text(15)).foregroundStyle(Theme.muted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        ForEach(history) { checkin in
                            NavigationLink(value: Route.cafe(checkin.cafe.id)) {
                                CafeListRow(
                                    name: checkin.cafe.name,
                                    subtitle: Format.dot(Format.day(checkin.createdAt), checkin.drink),
                                    rating: checkin.rating,
                                    ratingSize: 20
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else if let error {
                    Text(error).font(AppFont.text(14)).foregroundStyle(.red)
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(60))
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .task(id: LoadKey(name: resolved, publishes: app.publishes)) { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $editing) {
            EditProfileSheet { await load() }
                .presentationDetents([.medium])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
    }

    private struct LoadKey: Hashable { let name: String?; let publishes: Int }

    private func header(_ user: User) -> some View {
        HStack(spacing: 16) {
            AvatarView(name: user.displayName ?? user.username, url: user.avatarUrl, size: 76, style: .me)
            VStack(alignment: .leading, spacing: 2) {
                Text(user.displayName ?? user.username ?? "")
                    .display(30, tracking: -0.03, lineHeight: 1)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                Text(user.handle).font(AppFont.text(15)).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if isMe {
                pill("Editar", filled: false) { editing = true }
            } else {
                let following = user.following == true
                pill(following ? "Siguiendo" : "Seguir", filled: !following) { Task { await toggleFollow(user) } }
            }
        }
    }

    private func pill(_ title: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppFont.text(14, .semibold))
                .foregroundStyle(filled ? Theme.onAccent : Theme.ink)
                .padding(.horizontal, 16).frame(minHeight: 40)
                .background(filled ? Theme.accent : Theme.card, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func stats(_ user: User) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("\(user.cafesCount)")
                    .display(72, tracking: -0.05, lineHeight: 0.85)
                    .foregroundStyle(Theme.accent)
                Text(user.cafesCount == 1 ? "lugar\ndescubierto" : "lugares\ndescubiertos")
                    .font(AppFont.display(20))
                    .lineSpacing(20 * (1.1 - 1.2))
            }
            .accessibilityElement(children: .combine)
            HStack(alignment: .top, spacing: 8) {
                stat(user.checkinsCount, "Check-ins")
                stat(user.followingCount, "Siguiendo")
                stat(user.followersCount, "Seguidores")
            }
            .padding(.top, 14)
            .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func stat(_ n: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(n)").font(AppFont.display(24))
            Text(label).font(AppFont.text(12)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func load() async {
        guard let name = resolved else { return }
        do {
            async let u = app.api.user(name)
            async let h = app.api.userCheckins(name)
            user = try await u
            history = try await h.items
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func toggleFollow(_ current: User) async {
        guard let name = current.username else { return }
        if let updated = try? await app.api.follow(name, current.following != true) {
            user = updated
        }
    }
}

/// "Editar": cambiar @usuario y cerrar sesión.
struct EditProfileSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    var onSaved: () async -> Void
    @State private var username = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Editar perfil").display(30, tracking: -0.03, lineHeight: 1)
            UsernameField(username: $username)
            if let error { Text(error).font(AppFont.text(13)).foregroundStyle(.red) }
            Button(busy ? "Guardando…" : "Guardar") { Task { await save() } }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy || username.count < 3 || username == app.username)
            Button("Cerrar sesión") {
                dismiss()
                Task { await app.logout() }
            }
            .buttonStyle(SecondaryButtonStyle(height: 60))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20).padding(.top, 28)
        .onAppear { username = app.username ?? "" }
    }

    private func save() async {
        busy = true
        error = nil
        do {
            let me = try await app.api.setUsername(username)
            app.apply(me)
            await onSaved()
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
        busy = false
    }
}
