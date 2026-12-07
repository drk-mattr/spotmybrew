import SwiftUI

/// 2 · Inicio: un solo feed "Para ti" (tuyos, de quien sigues, sus reposts y lo de cerca).
struct FeedView: View {
    @Environment(AppState.self) private var app
    @State private var items: [Checkin] = []
    @State private var nextCursor: String?
    @State private var loaded = false
    @State private var loadingMore = false
    @State private var error: String?
    @State private var location = LocationProvider()
    /// v8: "Sugerencias para ti" (después de la 3.ª tarjeta; arriba si sigues a menos de 3).
    @State private var suggestions: [Suggestion] = []

    var body: some View {
        ScrollView {
            header
                .padding(.horizontal, 20)
                .padding(.top, Theme.top(60))
                .id(ScrollTop.id)

            // v7: stories (tú primero, con "+").
            StoryRailView()
                .padding(.top, 16)

            LazyVStack(spacing: 16) {
                SectionLabel(text: L("PARA TI"))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                if let error { Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger) }

                if !loaded && error == nil { ProgressView().frame(maxWidth: .infinity).padding(.top, 40) }

                if loaded && items.isEmpty && error == nil {
                    VStack(spacing: 16) {
                        Text("Todavía no hay nada por aquí. Sigue a tus amigos o califica el primer lugar.")
                            .font(AppFont.text(15)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                        Button("Calificar un lugar") { app.startRating() }
                            .buttonStyle(PrimaryButtonStyle())
                        InviteButton()
                    }
                    .padding(.vertical, 32)
                }

                ForEach(Array(items.enumerated()), id: \.element.listId) { index, checkin in
                    if loaded && index == carouselAt { SuggestionsCarousel(items: suggestions) }
                    CheckinCard(checkin: checkin)
                        .onAppear { if checkin.listId == items.last?.listId { Task { await load(more: true) } } }
                }
                if loaded && carouselAt >= items.count { SuggestionsCarousel(items: suggestions) }

                if loadingMore { ProgressView().frame(maxWidth: .infinity).padding(.vertical, 8) }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, Theme.navClearance)
        }
        .scrollsToTopOnReselect(.inicio) { await load() }
        .screenBackground()
        .refreshable { await load() }
        .task(id: app.publishes) { await load() }
    }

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
                MessagesButton()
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

    private var carouselAt: Int { SuggestionLogic.carouselIndex(following: app.followingCount, items: items.count) }

    private func load(more: Bool = false) async {
        if more {
            guard let cursor = nextCursor, !loadingMore else { return }
            loadingMore = true
            defer { loadingMore = false }
            do {
                let page = try await app.api.forYou(near: await here(), cursor: cursor)
                let seen = Set(items.map(\.listId))
                items += page.items.filter { !seen.contains($0.listId) }
                nextCursor = page.nextCursor
            } catch {
                // Se reintenta al volver a llegar al final.
            }
            return
        }
        Task { suggestions = await SuggestionLoader.load(app, location: location) ?? [] }
        do {
            let page = try await app.api.forYou(near: await here(), cursor: nil)
            items = page.items
            nextCursor = page.nextCursor
            error = nil
        } catch {
            if items.isEmpty { self.error = error.localizedDescription }
        }
        loaded = true
    }

    /// Con permiso de ubicación, lo de 50 km a tu alrededor; sin él, el API usa Tijuana.
    private func here() async -> (lat: Double, lng: Double)? {
        await location.currentIfAuthorized().map { ($0.latitude, $0.longitude) }
    }
}
