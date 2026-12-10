import SwiftUI

/// Links públicos de la web (para "Compartir fuera").
enum PublicLinks {
    static let base = URL(string: "https://spotmybrew.com")!

    /// La calificación dentro de la página del lugar (la web la resalta con `?checkin=`). Sin ids de la base:
    /// el lugar va por su slug y la calificación por su publicId (con respuestas viejas cae al id y la web redirige).
    static func checkin(_ c: Checkin) -> URL {
        Self.checkin(ref: c.publicId ?? String(c.id), cafeRef: c.cafe.slug ?? String(c.cafe.id))
    }

    static func checkin(ref: String, cafeRef: String) -> URL {
        var c = URLComponents(url: place(cafeRef), resolvingAgainstBaseURL: false)!
        c.queryItems = [URLQueryItem(name: "checkin", value: ref)]
        return c.url!
    }

    /// `/cafeterias/<slug>` (o el id si el API aún no manda slug).
    static func place(_ ref: String) -> URL { base.appendingPathComponent("cafeterias/\(ref)") }
    static func place(_ cafe: Cafe) -> URL { place(cafe.slug ?? String(cafe.id)) }
}

/// Avión de papel en la tarjeta: abre "Enviar a…".
struct SendToChatButton: View {
    @Environment(AppState.self) private var app
    let checkin: Checkin
    var size: CGFloat = 20

    var body: some View {
        Button { app.sharing = checkin } label: {
            Image(systemName: "paperplane")
                .font(.system(size: size * 0.9, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .padding(.horizontal, 8)
                .frame(minWidth: size + 18, minHeight: size + 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Enviar a…")
    }
}

/// A quién se manda: una persona (direct) o una conversación (grupo o direct que ya existe).
enum ShareDestination: Hashable, Identifiable {
    case person(ChatPerson)
    case conversation(Conversation)

    var id: String {
        switch self {
        case .person(let p): "u\(p.id)"
        case .conversation(let c): c.isGroup ? "c\(c.id)" : "u\(c.otherUser?.id ?? -c.id)"
        }
    }

    /// Ids que van en POST /v1/checkins/:id/share (personas y conversaciones de grupo).
    static func request(_ selected: [ShareDestination]) -> (userIds: [Int], conversationIds: [Int]) {
        var users: [Int] = [], conversations: [Int] = []
        for d in selected {
            switch d {
            case .person(let p): users.append(p.id)
            case .conversation(let c):
                if !c.isGroup, let other = c.otherUser?.id { users.append(other) } else { conversations.append(c.id) }
            }
        }
        var seenU = Set<Int>(), seenC = Set<Int>()
        return (users.filter { seenU.insert($0).inserted }, conversations.filter { seenC.insert($0).inserted })
    }
}

/// Hoja "Enviar a…": recientes + buscar personas, varios a la vez, mensaje opcional, y "Compartir fuera".
struct ShareToChatSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let checkin: Checkin

    @State private var recents: [Conversation] = []
    @State private var loaded = false
    @State private var query = ""
    @State private var results: [ChatPerson] = []
    @State private var selected: [ShareDestination] = []
    @State private var note = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Enviar a…").display(28, tracking: -0.03, lineHeight: 1)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(checkin.cafe.name) · ★ \(Format.rating(checkin.rating))")
                        .font(AppFont.text(14)).foregroundStyle(Theme.muted).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                CircleIconButton(icon: .close, label: L("Cerrar")) { dismiss() }
            }
            .padding(.horizontal, 20).padding(.top, 24)

            HStack(spacing: 10) {
                Icon(name: .search, size: 18, lineWidth: 2.2).foregroundStyle(Theme.muted)
                TextField("Buscar personas", text: $query)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .font(AppFont.text(16)).foregroundStyle(Theme.ink)
            }
            .padding(.horizontal, 16).frame(minHeight: 48)
            .background(Theme.card, in: Capsule())
            .padding(.horizontal, 20).padding(.top, 16)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ShortURLReader(url: PublicLinks.checkin(checkin)) { url in
                        ShareLink(item: url, subject: Text(checkin.cafe.name)) {
                            HStack(spacing: 12) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(Theme.ink)
                                    .frame(width: 44, height: 44)
                                    .background(Theme.card, in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Compartir fuera").font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink)
                                    Text("WhatsApp, Instagram, copiar link…").font(AppFont.text(13)).foregroundStyle(Theme.muted)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.bottom, 8)
                    }

                    if searching {
                        if !results.isEmpty { SectionLabel(text: L("PERSONAS")).padding(.vertical, 6) }
                        ForEach(results.filter { $0.id != app.userId && $0.username != nil }) { person in
                            let d = ShareDestination.person(person)
                            PersonPickRow(person: person, selected: isSelected(d)) { toggle(d) }
                        }
                    } else {
                        if !recents.isEmpty { SectionLabel(text: L("RECIENTES")).padding(.vertical, 6) }
                        if loaded && recents.isEmpty {
                            Text("Busca a alguien para mandarle esta calificación.")
                                .font(AppFont.text(14)).foregroundStyle(Theme.muted).padding(.top, 8)
                        }
                        ForEach(recents) { c in
                            let d = ShareDestination.conversation(c)
                            Button { toggle(d) } label: {
                                HStack(spacing: 12) {
                                    ConversationAvatar(conversation: c, size: 44)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(c.displayTitle).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                                        Text(c.isGroup ? L("\(c.membersCount ?? c.members.count + 1) miembros") : (c.otherUsername.map { "@\($0)" } ?? ""))
                                            .font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    SelectCircle(on: isSelected(d))
                                }
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(isSelected(d) ? .isSelected : [])
                        }
                    }
                }
                .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)

            if !selected.isEmpty { footer }
        }
        .background(Theme.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        .task { await loadRecents() }
        .task(id: query) { await search() }
    }

    private var searching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    private var footer: some View {
        VStack(spacing: 10) {
            TextField("Agrega un mensaje (opcional)", text: $note, axis: .vertical)
                .lineLimit(1...3)
                .font(AppFont.text(16)).foregroundStyle(Theme.ink)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            if let error { Text(error).font(AppFont.text(13, .semibold)).foregroundStyle(Theme.danger) }
            Button { Task { await send() } } label: {
                ZStack {
                    Text(selected.count == 1 ? L("Enviar") : L("Enviar a \(selected.count)")).opacity(busy ? 0 : 1)
                    if busy { ProgressView().tint(Theme.onAccent) }
                }
            }
            .buttonStyle(PrimaryButtonStyle(height: 54))
            .disabled(busy)
        }
        .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 12)
        .background(Theme.bg)
    }

    private func isSelected(_ d: ShareDestination) -> Bool { selected.contains { $0.id == d.id } }

    private func toggle(_ d: ShareDestination) {
        if let i = selected.firstIndex(where: { $0.id == d.id }) { selected.remove(at: i) } else if selected.count < 20 { selected.append(d) }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func loadRecents() async {
        defer { loaded = true }
        guard let page = try? await app.api.conversations(.inbox) else { return }
        recents = Array(page.items.prefix(12))
    }

    private func search() async {
        guard searching else { results = []; return }
        try? await Task.sleep(for: .milliseconds(250))
        guard !Task.isCancelled else { return }
        if let users = try? await app.api.searchUsers(query.trimmingCharacters(in: .whitespaces), limit: 20) {
            results = users.map(ChatPerson.init)
        }
    }

    private func send() async {
        busy = true
        error = nil
        defer { busy = false }
        let ids = ShareDestination.request(selected)
        do {
            _ = try await app.api.share(checkin: checkin.id, userIds: ids.userIds, conversationIds: ids.conversationIds, note: note)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            dismiss()
            app.notice = selected.count == 1 ? L("Enviado.") : L("Enviado a \(selected.count).")
        } catch {
            self.error = (error as? APIError)?.message ?? L("No se pudo enviar. Intenta de nuevo.")
        }
    }
}
