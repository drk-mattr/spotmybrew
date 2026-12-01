import SwiftUI

/// 8 · Perfil (propio si `username` es nil)
struct ProfileView: View {
    @Environment(AppState.self) private var app
    let username: String?
    @State private var user: User?
    @State private var history: [Checkin] = []
    @State private var error: String?

    private var resolved: String? { username ?? app.username }
    private var isMe: Bool { resolved == app.username }

    var body: some View {
        ScrollView {
            if let user {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 16) {
                        AvatarView(name: user.displayName ?? user.username, url: user.avatarUrl, size: 72)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(user.displayName ?? user.username ?? "").font(Theme.display(26))
                            Text(user.handle).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        if isMe {
                            Button("Salir") { Task { await app.logout() } }
                                .font(.subheadline.weight(.semibold))
                        } else {
                            Button(user.following == true ? "Siguiendo" : "Seguir") { Task { await toggleFollow(user) } }
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14).frame(minHeight: 40)
                                .foregroundStyle(user.following == true ? Theme.ink : Theme.onAccent)
                                .background(user.following == true ? Theme.card : Theme.accent, in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.field, lineWidth: user.following == true ? 1.5 : 0))
                        }
                    }

                    HStack {
                        stat(user.checkinsCount, "Check-ins")
                        stat(user.cafesCount, "Cafeterías")
                        stat(user.followingCount, "Siguiendo")
                        stat(user.followersCount, "Seguidores")
                    }
                    .padding(.vertical, 16)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.line))

                    Text("HISTORIAL").font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
                    if history.isEmpty {
                        Text(isMe ? "Aún no calificas ninguna cafetería." : "Aún no tiene check-ins.").foregroundStyle(Theme.muted)
                    }
                    ForEach(history) { checkin in
                        NavigationLink(value: Route.cafe(checkin.cafe.id)) {
                            CafeRow(
                                name: checkin.cafe.name,
                                subtitle: [Format.timeAgo(checkin.createdAt), checkin.drink].compactMap { $0 }.joined(separator: " · "),
                                rating: checkin.rating
                            )
                        }
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 24)
            } else if let error {
                Text(error).foregroundStyle(.red).padding()
            } else {
                ProgressView().padding(.top, 80)
            }
        }
        .screenBackground()
        .navigationTitle(isMe ? "Perfil" : "")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: resolved) { await load() }
        .refreshable { await load() }
    }

    private func stat(_ n: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(n)").font(Theme.display(22))
            Text(label).font(.caption).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
    }

    private func load() async {
        guard let name = resolved else { return }
        do {
            async let u = app.api.user(name)
            async let h = app.api.userCheckins(name)
            user = try await u
            history = try await h.items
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
