import SwiftUI

/// Texto con las @menciones como links (persona → perfil, lugar → su pantalla). Los links los abre
/// `MentionLinks` (lo pone `appDestinations()` en cada NavigationStack).
struct MentionText: View {
    let text: String
    let mentions: [Mention]?
    /// En burbujas del color de acento (mis mensajes) el link va subrayado y del color del texto.
    var onAccent = false

    var body: some View {
        Text(Mentions.attributed(text, mentions: mentions, linkColor: onAccent ? Theme.onAccent : Theme.accent, underline: onAccent))
    }
}

/// Abre los links de @menciones empujando la pantalla en el NavigationStack donde se tocaron.
struct MentionLinks: ViewModifier {
    @State private var route: Route?

    func body(content: Content) -> some View {
        content
            .environment(\.openURL, OpenURLAction { url in
                guard let next = Mentions.route(from: url) else { return .systemAction }
                route = next
                return .handled
            })
            .navigationDestination(item: $route) { RouteView(route: $0) }
    }
}

/// Sugerencias al escribir "@…" (personas que sigues primero, luego lugares). Tocar una completa el texto.
struct MentionSuggestionsBar: View {
    @Binding var text: String
    @State private var items: [MentionSuggestion] = []

    var body: some View {
        Group {
            if !items.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(items) { item in
                            Button {
                                text = Mentions.complete(text, with: item.handle)
                                items = []
                            } label: {
                                chip(item)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("@\(item.handle), \(item.subtitle)")
                        }
                    }
                    .padding(.horizontal, 2)
                }
                .transition(.opacity)
            }
        }
        .task(id: Mentions.trailingQuery(text)) {
            guard let query = Mentions.trailingQuery(text) else {
                items = []
                return
            }
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            let found = (try? await APIClient.shared.mentionSuggestions(query)) ?? []
            guard !Task.isCancelled else { return }
            items = found
        }
    }

    private func chip(_ item: MentionSuggestion) -> some View {
        HStack(spacing: 8) {
            if item.type == "cafe" {
                KindIcon(kind: item.placeKind, size: 14, lineWidth: 2.2)
                    .foregroundStyle(item.placeKind.color)
                    .frame(width: 28, height: 28)
                    .background(Theme.bg, in: Circle())
            } else {
                AvatarView(name: item.displayName ?? item.username, url: item.avatarUrl, size: 28)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text("@\(item.handle)").font(AppFont.text(14, .bold)).foregroundStyle(Theme.ink)
                if !item.subtitle.isEmpty {
                    Text(item.subtitle).font(AppFont.text(12)).foregroundStyle(Theme.muted)
                }
            }
            .lineLimit(1)
        }
        .padding(.leading, 6).padding(.trailing, 12).padding(.vertical, 6)
        .background(Theme.card, in: Capsule())
        .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
    }
}
