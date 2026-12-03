import SwiftUI

/// 2 · Inicio
struct FeedView: View {
    @Environment(AppState.self) private var app
    @State private var friends: Bool?
    @State private var items: [Checkin] = []
    @State private var nextBefore: Int?
    @State private var error: String?
    @State private var location = LocationProvider()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                PillToggle(options: [(true, "Amigos"), (false, "Cerca")], selection: Binding(get: { friends ?? false }, set: { friends = $0 }))
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(60))

            LazyVStack(spacing: 16) {
                if let error { Text(error).font(AppFont.text(14)).foregroundStyle(.red) }

                if items.isEmpty && error == nil && friends != nil {
                    VStack(spacing: 16) {
                        Text(friends == true ? "Aún no hay check-ins de la gente que sigues." : "Nadie ha calificado cerca de ti todavía. ¡Sé el primero!")
                            .font(AppFont.text(15)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                        Button("Calificar un lugar") { app.startRating() }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                    .padding(.vertical, 32)
                }

                ForEach(items) { checkin in
                    CheckinCard(checkin: checkin)
                        .onAppear { if checkin == items.last { Task { await load(more: true) } } }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .refreshable { await load() }
        .task {
            if friends == nil {
                // Si todavía no sigues a nadie, el feed abre en Cerca.
                let me = try? await app.api.me()
                friends = (me?.followingCount ?? 0) > 0
            }
        }
        .task(id: LoadKey(friends: friends, publishes: app.publishes)) { if friends != nil { await load() } }
    }

    private struct LoadKey: Hashable { let friends: Bool?; let publishes: Int }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Text("Hola, \(app.greetingName)").font(AppFont.text(14)).foregroundStyle(Theme.muted)
                Spacer()
                NavigationLink(value: Route.search) {
                    Icon(name: .search, size: 20, lineWidth: 2.2)
                        .foregroundStyle(Theme.ink)
                        .frame(width: 44, height: 44)
                        .background(Theme.card, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Buscar lugar o bebida")
                BellButton()
                Button { app.select(.perfil) } label: {
                    AvatarView(name: app.displayName ?? app.username, url: app.avatarUrl, size: 44, style: .me)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tu perfil")
            }
            Text("¿Qué tomamos hoy?").display(34, tracking: -0.03, lineHeight: 1)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func load(more: Bool = false) async {
        guard let friends else { return }
        if more && nextBefore == nil { return }
        do {
            // Cerca: con ubicación, lo de 50 km a la redonda; sin ella, el feed de siempre.
            let here = friends ? nil : await location.currentIfAuthorized()
            let page = try await app.api.feed(friends: friends, near: here.map { ($0.latitude, $0.longitude) }, before: more ? nextBefore : nil)
            items = more ? items + page.items : page.items
            nextBefore = page.nextBefore
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}
