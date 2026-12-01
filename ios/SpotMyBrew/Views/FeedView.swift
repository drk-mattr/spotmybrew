import SwiftUI

struct FeedView: View {
    @Environment(AppState.self) private var app
    @State private var friends: Bool?
    @State private var items: [Checkin] = []
    @State private var nextBefore: Int?
    @State private var error: String?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                Picker("Feed", selection: Binding(get: { friends ?? false }, set: { friends = $0 })) {
                    Text("Amigos").tag(true)
                    Text("Tijuana").tag(false)
                }
                .pickerStyle(.segmented)
                .padding(.bottom, 4)

                if let error { Text(error).foregroundStyle(.red) }

                if items.isEmpty && error == nil && friends != nil {
                    VStack(spacing: 12) {
                        Text(friends == true ? "Aún no hay check-ins de la gente que sigues." : "Nadie ha calificado todavía. ¡Sé el primero!")
                            .foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                        Button("Calificar una cafetería") { app.tab = .calificar }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                    .padding(.vertical, 32)
                }

                ForEach(items) { checkin in
                    CheckinCard(checkin: checkin)
                        .onAppear { if checkin == items.last { Task { await load(more: true) } } }
                }
            }
            .padding(.horizontal, 20).padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle("Inicio")
        .refreshable { await load() }
        .task {
            if friends == nil {
                // Si todavía no sigues a nadie, el feed abre en Tijuana.
                let me = try? await app.api.me()
                friends = (me?.followingCount ?? 0) > 0
            }
        }
        .task(id: friends) { if friends != nil { await load() } }
    }

    private func load(more: Bool = false) async {
        guard let friends else { return }
        if more && nextBefore == nil { return }
        do {
            let page = try await app.api.feed(friends: friends, before: more ? nextBefore : nil)
            items = more ? items + page.items : page.items
            nextBefore = page.nextBefore
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}
