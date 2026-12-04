import SwiftUI

/// Corazón con el número de likes. Tocar el corazón da/quita like; tocar el número abre "Les gustó".
struct LikeButton: View {
    @Environment(AppState.self) private var app
    let checkin: Checkin
    var size: CGFloat = 18
    /// Fuera de un NavigationStack (visor de fotos) quien lo usa decide cómo abrir la lista.
    var onShowLikes: ((Int) -> Void)?
    var color: Color = Theme.muted

    var body: some View {
        let state = app.social.like(checkin)
        HStack(spacing: 2) {
            Button { Task { await app.toggleLike(checkin) } } label: {
                Image(systemName: state.liked ? "heart.fill" : "heart")
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(state.liked ? Theme.like : color)
                    .symbolEffect(.bounce, value: state.liked)
                    .frame(width: size + 18, height: size + 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(state.liked ? "Quitar like" : "Dar like")
            .accessibilityValue(state.count == 1 ? "1 like" : "\(state.count) likes")

            if state.count > 0 {
                Button {
                    if let onShowLikes { onShowLikes(checkin.id) } else { app.append(.likes(checkin.id)) }
                } label: {
                    Text("\(state.count)")
                        .font(AppFont.text(size * 0.78, .bold))
                        .foregroundStyle(state.liked ? Theme.ink : color)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(state.count)))
                        .padding(.trailing, 6)
                        .frame(minWidth: 20, minHeight: size + 18, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ver a quién le gustó")
            }
        }
        .animation(.snappy(duration: 0.2), value: state)
    }
}

/// Cómo abrir una ruta desde una vista que puede vivir fuera de las pestañas (p. ej. una hoja).
private struct OpenRouteKey: EnvironmentKey {
    static let defaultValue: ((Route) -> Void)? = nil
}

extension EnvironmentValues {
    var openRoute: ((Route) -> Void)? {
        get { self[OpenRouteKey.self] }
        set { self[OpenRouteKey.self] = newValue }
    }
}

/// "Les gustó" en una hoja (desde el visor de fotos), con su propia navegación.
struct LikesSheet: View {
    let checkinId: Int
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            LikesListView(checkinId: checkinId, showsBack: false).appDestinations()
        }
        .environment(\.openRoute) { path.append($0) }
    }
}

/// "Les gustó": quién le dio like a una calificación.
struct LikesListView: View {
    @Environment(AppState.self) private var app
    let checkinId: Int
    var showsBack = true
    @State private var items: [User] = []
    @State private var nextBefore: Int?
    @State private var loaded = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if showsBack {
                    ScreenHeader(title: L("Les gustó"))
                } else {
                    Text("Les gustó").display(26, tracking: -0.03, lineHeight: 1.05)
                        .accessibilityAddTraits(.isHeader)
                }
                LazyVStack(spacing: 0) {
                    if let error { Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger) }
                    if !loaded && error == nil { ProgressView().frame(maxWidth: .infinity).padding() }
                    if loaded && items.isEmpty && error == nil {
                        Text("Todavía nadie le da like.").font(AppFont.text(15)).foregroundStyle(Theme.muted)
                    }
                    ForEach(items) { user in
                        PersonRow(user: user) { removed in items.removeAll { $0.id == removed.id } }
                            .onAppear { if user == items.last { Task { await load(more: true) } } }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, showsBack ? Theme.top(56) : 28)
            .padding(.bottom, showsBack ? Theme.navClearance : 32)
        }
        .screenBackground()
        .task { if !loaded { await load() } }
        .refreshable { await load() }
    }

    private func load(more: Bool = false) async {
        if more && nextBefore == nil { return }
        do {
            let page = try await app.api.likes(checkinId, before: more ? nextBefore : nil)
            items = more ? items + page.items : page.items
            nextBefore = page.nextBefore
            error = nil
        } catch {
            if !more { self.error = L("No pudimos cargar la lista.") }
        }
        loaded = true
    }
}
