import SwiftUI

// MARK: - Botón del header de Inicio

/// Avión de papel con el número de conversaciones sin leer. Abre Mensajes.
struct MessagesButton: View {
    @Environment(AppState.self) private var app

    var body: some View {
        let count = app.chat.unread.inbox
        NavigationLink(value: Route.inbox) {
            Image(systemName: "paperplane")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .background(Theme.card, in: Circle())
                .overlay(alignment: .topTrailing) {
                    if let badge = Badge.text(count) { CountBadge(text: badge).offset(x: 4, y: -3) }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(count > 0 ? L("Mensajes, \(count) sin leer") : L("Mensajes"))
    }
}

/// Píldora naranja con un número (badges).
struct CountBadge: View {
    let text: String
    var body: some View {
        Text(text)
            .font(AppFont.text(11, .heavy))
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, 5)
            .frame(minWidth: 20, minHeight: 20)
            .background(Theme.accent, in: Capsule())
            .overlay(Capsule().stroke(Theme.bg, lineWidth: 2))
    }
}

// MARK: - Persona (para elegir a quién escribir)

struct ChatPerson: Hashable, Identifiable {
    let id: Int
    let username: String?
    var displayName: String?
    var avatarUrl: URL?

    init(id: Int, username: String?, displayName: String? = nil, avatarUrl: URL? = nil) {
        self.id = id; self.username = username; self.displayName = displayName; self.avatarUrl = avatarUrl
    }
    init(_ u: User) { self.init(id: u.id, username: u.username, displayName: u.displayName, avatarUrl: u.avatarUrl) }
    init(_ u: CheckinUser) { self.init(id: u.id, username: u.username, displayName: u.displayName, avatarUrl: u.avatarUrl) }
    init(_ m: ChatMember) { self.init(id: m.id, username: m.username, displayName: m.displayName, avatarUrl: m.avatarUrl) }

    var handle: String { username.map { "@\($0)" } ?? L("Alguien") }
    var name: String? { displayName?.isEmpty == false ? displayName : nil }
}

// MARK: - Avatar de conversación

/// El avatar del grupo (o dos caras encimadas si no tiene foto) o el de la otra persona.
struct ConversationAvatar: View {
    @Environment(AppState.self) private var app
    let conversation: Conversation
    var size: CGFloat = 52

    var body: some View {
        if conversation.isGroup && conversation.avatarUrl == nil {
            // En el detalle los miembros te incluyen: las caras son de los demás.
            let faces = Array(conversation.members.filter { $0.id != app.userId }.prefix(2))
            ZStack(alignment: .topLeading) {
                if let first = faces.first {
                    AvatarView(name: first.displayName ?? first.username, url: first.avatarUrl, size: size * 0.66)
                } else {
                    groupGlyph
                }
                if faces.count > 1 {
                    AvatarView(name: faces[1].displayName ?? faces[1].username, url: faces[1].avatarUrl, size: size * 0.66)
                        .overlay(Circle().stroke(Theme.bg, lineWidth: 2.5))
                        .offset(x: size * 0.34, y: size * 0.34)
                }
            }
            .frame(width: size, height: size, alignment: .topLeading)
            .accessibilityHidden(true)
        } else {
            AvatarView(name: conversation.isGroup ? conversation.displayTitle : (conversation.otherUser?.displayName ?? conversation.otherUser?.username),
                       url: conversation.avatarUrl, size: size)
        }
    }

    private var groupGlyph: some View {
        Image(systemName: "person.3.fill")
            .font(.system(size: size * 0.3, weight: .semibold))
            .foregroundStyle(Theme.avatarInk)
            .frame(width: size, height: size)
            .background(Theme.avatarBg, in: Circle())
    }
}

// MARK: - Bandeja

/// Mensajes: pestañas Mensajes · Desconocidos (con badge cada una), lista en tiempo real y "Nuevo mensaje".
struct InboxView: View {
    @Environment(AppState.self) private var app
    @State private var folder: ChatFolder = .inbox
    @State private var lists: [ChatFolder: [Conversation]] = [:]
    @State private var cursors: [ChatFolder: String] = [:]
    @State private var loaded: Set<ChatFolder> = []
    @State private var loadingMore = false
    @State private var error: String?
    @State private var listener: UUID?

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: L("Mensajes")) {
                NavigationLink(value: Route.newConversation) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 44, height: 44)
                        .background(Theme.card, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Nuevo mensaje")
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))

            FolderTabs(selection: $folder, counts: app.chat.unread)
                .padding(.horizontal, 20)
                .padding(.top, 16)

            ScrollView {
                LazyVStack(spacing: 4) {
                    if folder == .strangers {
                        Text("Mensajes de gente que no sigues. Si contestas, la conversación pasa a Mensajes.")
                            .font(AppFont.text(13)).foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.bottom, 8)
                    }
                    if let error, (lists[folder] ?? []).isEmpty {
                        Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger).padding(.top, 24)
                    }
                    if !loaded.contains(folder) && error == nil {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
                    } else if (lists[folder] ?? []).isEmpty && error == nil {
                        empty
                    }
                    ForEach(lists[folder] ?? []) { conversation in
                        NavigationLink(value: Route.conversation(conversation.id)) {
                            ConversationRow(conversation: conversation, me: app.userId, typing: !app.chat.typingUsers(conversation.id).isEmpty)
                        }
                        .buttonStyle(.plain)
                        .onAppear { if conversation.id == lists[folder]?.last?.id { Task { await load(folder, more: true) } } }
                    }
                    if loadingMore { ProgressView().padding(.vertical, 12) }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, Theme.navClearance)
            }
            .refreshable { await load(folder) }
        }
        .screenBackground()
        .task(id: folder) { if !loaded.contains(folder) { await load(folder) } }
        #if DEBUG
        .onAppear { if DebugLaunch.enabled, UserDefaults.standard.string(forKey: "folder") == "strangers" { folder = .strangers } }
        #endif
        .task { await app.chat.refreshUnread() }
        .onAppear {
            listener = app.chat.listen { event in
                if case .unknown("reconnected") = event {
                    Task { await load(folder) }
                    return
                }
                for f in ChatFolder.allCases where loaded.contains(f) {
                    lists[f] = ChatLogic.apply(event, to: lists[f] ?? [], folder: f, me: app.userId, open: app.chat.openConversation)
                }
            }
            // Al regresar de un chat, la lista se pone al día (leídos, último mensaje).
            if loaded.contains(folder) { Task { await load(folder) } }
        }
        .onDisappear { app.chat.unlisten(listener) }
    }

    private var empty: some View {
        VStack(spacing: 14) {
            Image(systemName: folder == .inbox ? "paperplane" : "tray")
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(Theme.faint)
                .accessibilityHidden(true)
            Text(folder == .inbox ? L("Todavía no tienes mensajes") : L("Nadie nuevo por aquí"))
                .font(AppFont.text(17, .bold)).foregroundStyle(Theme.ink)
            Text(folder == .inbox ? L("Escríbele a alguien o comparte una calificación.") : L("Cuando alguien que no sigues te escriba, aparecerá aquí."))
                .font(AppFont.text(14)).foregroundStyle(Theme.muted)
            if folder == .inbox {
                NavigationLink(value: Route.newConversation) { Text("Nuevo mensaje") }
                    .buttonStyle(PrimaryButtonStyle(height: 48, size: 16))
                    .frame(maxWidth: 240)
                    .padding(.top, 4)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
    }

    private func load(_ folder: ChatFolder, more: Bool = false) async {
        if more {
            guard let cursor = cursors[folder], !loadingMore else { return }
            loadingMore = true
            defer { loadingMore = false }
            if let page = try? await app.api.conversations(folder, cursor: cursor) {
                let seen = Set((lists[folder] ?? []).map(\.id))
                lists[folder, default: []] += page.items.filter { !seen.contains($0.id) }
                cursors[folder] = page.nextCursor
            }
            return
        }
        do {
            let page = try await app.api.conversations(folder, cursor: nil)
            lists[folder] = page.items
            cursors[folder] = page.nextCursor
            error = nil
        } catch is CancellationError {
            return
        } catch {
            if (lists[folder] ?? []).isEmpty { self.error = error.localizedDescription }
        }
        loaded.insert(folder)
    }
}

/// Pestañas Mensajes · Desconocidos con el número de conversaciones sin leer de cada una.
struct FolderTabs: View {
    @Binding var selection: ChatFolder
    let counts: UnreadFolders

    var body: some View {
        HStack(spacing: 4) {
            ForEach(ChatFolder.allCases) { folder in
                let on = folder == selection
                Button { selection = folder } label: {
                    HStack(spacing: 6) {
                        Text(folder.title).font(AppFont.text(15, .semibold))
                        if let badge = ChatLogic.badge(counts[folder]) {
                            Text(badge)
                                .font(AppFont.text(11, .heavy))
                                .foregroundStyle(on ? Theme.accent : Theme.onAccent)
                                .padding(.horizontal, 5)
                                .frame(minWidth: 20, minHeight: 20)
                                .background(on ? Theme.onAccent : Theme.accent, in: Capsule())
                        }
                    }
                    .foregroundStyle(on ? Theme.onAccent : Theme.muted)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(on ? Theme.accent : .clear, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(counts[folder] > 0 ? L("\(folder.title), \(counts[folder]) sin leer") : folder.title)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// Fila de la bandeja: avatar, nombre, último mensaje (o "escribiendo…"), hora y no leídos.
struct ConversationRow: View {
    let conversation: Conversation
    let me: Int?
    var typing = false

    var body: some View {
        let unread = conversation.unreadCount > 0
        HStack(spacing: 14) {
            ConversationAvatar(conversation: conversation)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(conversation.displayTitle)
                        .font(AppFont.text(16, unread ? .heavy : .bold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    if conversation.muted {
                        Image(systemName: "bell.slash.fill").font(.system(size: 11)).foregroundStyle(Theme.faint)
                            .accessibilityLabel("Silenciada")
                    }
                }
                Text(typing ? L("escribiendo…") : ChatLogic.preview(conversation.lastMessage, me: me, group: conversation.isGroup))
                    .font(AppFont.text(14, unread ? .semibold : .regular))
                    .foregroundStyle(typing ? Theme.accent : unread ? Theme.ink : Theme.muted)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 6) {
                Text(Format.shortAgo(conversation.sortDate))
                    .font(AppFont.text(12, unread ? .bold : .regular))
                    .foregroundStyle(unread ? Theme.accent : Theme.faint)
                if unread {
                    Text(conversation.unreadCount > 9 ? "9+" : "\(conversation.unreadCount)")
                        .font(AppFont.text(11, .heavy))
                        .foregroundStyle(Theme.onAccent)
                        .padding(.horizontal, 5)
                        .frame(minWidth: 20, minHeight: 20)
                        .background(Theme.accent, in: Capsule())
                }
            }
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Elegir personas

/// Buscar personas con multi-selección. Arriba las elegidas (chips), luego recientes y resultados.
struct PeoplePicker: View {
    @Environment(AppState.self) private var app
    @Binding var selected: [ChatPerson]
    /// Ids que no se ofrecen (ya están en el grupo).
    var excluded: Set<Int> = []
    var recents: [ChatPerson] = []
    var limit = 49

    @State private var query = ""
    @State private var results: [ChatPerson] = []
    @State private var searching = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Icon(name: .search, size: 18, lineWidth: 2.2).foregroundStyle(Theme.muted)
                TextField("Buscar personas", text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(AppFont.text(16))
                    .foregroundStyle(Theme.ink)
                if searching { ProgressView().controlSize(.small) }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .background(Theme.card, in: Capsule())

            if !selected.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(selected) { person in
                            Button { toggle(person) } label: {
                                HStack(spacing: 6) {
                                    Text(person.handle).font(AppFont.text(14, .semibold))
                                    Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
                                }
                                .foregroundStyle(Theme.onAccent)
                                .padding(.horizontal, 12).frame(height: 32)
                                .background(Theme.accent, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L("Quitar a \(person.handle)"))
                        }
                    }
                }
            }

            let list = shown
            if !list.isEmpty {
                SectionLabel(text: query.trimmingCharacters(in: .whitespaces).isEmpty ? L("RECIENTES") : L("PERSONAS"))
            }
            ForEach(list) { person in
                PersonPickRow(person: person, selected: selected.contains { $0.id == person.id }) { toggle(person) }
            }
            if list.isEmpty && !query.trimmingCharacters(in: .whitespaces).isEmpty && !searching {
                Text("No encontramos a nadie con “\(query)”.").font(AppFont.text(14)).foregroundStyle(Theme.muted)
            }
        }
        .task(id: query) { await search() }
    }

    private var shown: [ChatPerson] {
        let base = query.trimmingCharacters(in: .whitespaces).isEmpty ? recents : results
        var seen = Set<Int>()
        return base.filter { $0.id != app.userId && !excluded.contains($0.id) && $0.username != nil && seen.insert($0.id).inserted }
    }

    private func toggle(_ person: ChatPerson) {
        if let i = selected.firstIndex(where: { $0.id == person.id }) {
            selected.remove(at: i)
        } else if selected.count < limit {
            selected.append(person)
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func search() async {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { results = []; return }
        try? await Task.sleep(for: .milliseconds(250))
        guard !Task.isCancelled else { return }
        searching = true
        defer { searching = false }
        if let users = try? await app.api.searchUsers(q, limit: 20) { results = users.map(ChatPerson.init) }
    }
}

struct PersonPickRow: View {
    let person: ChatPerson
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                AvatarView(name: person.displayName ?? person.username, url: person.avatarUrl, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(person.handle).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                    if let name = person.name {
                        Text(name).font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                SelectCircle(on: selected)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Círculo de selección (vacío o naranja con palomita).
struct SelectCircle: View {
    let on: Bool
    var body: some View {
        ZStack {
            Circle().strokeBorder(on ? Theme.accent : Theme.line, lineWidth: 2)
            if on {
                Circle().fill(Theme.accent)
                Image(systemName: "checkmark").font(.system(size: 12, weight: .heavy)).foregroundStyle(Theme.onAccent)
            }
        }
        .frame(width: 26, height: 26)
        .accessibilityHidden(true)
    }
}

// MARK: - Nuevo mensaje

/// Una persona = chat directo; varias = grupo (con nombre opcional).
struct NewConversationView: View {
    @Environment(AppState.self) private var app
    @State private var selected: [ChatPerson] = []
    @State private var title = ""
    @State private var recents: [ChatPerson] = []
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: L("Nuevo mensaje"))
                if selected.count > 1 {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: L("NOMBRE DEL GRUPO (OPCIONAL)"))
                        TextField("Ej. Café de los viernes", text: $title)
                            .fieldStyle()
                            .onChange(of: title) { _, v in if v.count > 60 { title = String(v.prefix(60)) } }
                    }
                }
                PeoplePicker(selected: $selected, recents: recents)
                if let error { Text(error).font(AppFont.text(14, .semibold)).foregroundStyle(Theme.danger) }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, 200)
        }
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .safeAreaInset(edge: .bottom) {
            if !selected.isEmpty {
                Button { Task { await create() } } label: {
                    ZStack {
                        Text(selected.count == 1 ? L("Chatear con \(selected[0].handle)") : L("Crear grupo (\(selected.count + 1))")).opacity(busy ? 0 : 1)
                        if busy { ProgressView().tint(Theme.onAccent) }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy)
                .padding(.horizontal, 20)
                .padding(.bottom, Theme.navClearance - 24)
            }
        }
        .task { await loadRecents() }
    }

    private func loadRecents() async {
        guard let page = try? await app.api.conversations(.inbox) else { return }
        recents = page.items.flatMap { c -> [ChatPerson] in
            c.isGroup ? c.members.map(ChatPerson.init) : c.otherUser.map { [ChatPerson($0)] } ?? []
        }
    }

    private func create() async {
        busy = true
        defer { busy = false }
        do {
            let conversation = try await app.api.createConversation(userIds: selected.map(\.id), title: selected.count > 1 ? title : nil)
            app.replaceTop(with: .conversation(conversation.id))
        } catch {
            self.error = error.localizedDescription
        }
    }
}

extension AppState {
    /// Cambia la pantalla de arriba de la pestaña actual por otra (Nuevo mensaje → el chat).
    func replaceTop(with route: Route) {
        switch tab {
        case .inicio: if !inicioPath.isEmpty { inicioPath.removeLast() }; inicioPath.append(route)
        case .mapa: if !mapaPath.isEmpty { mapaPath.removeLast() }; mapaPath.append(route)
        case .explorar: if !explorarPath.isEmpty { explorarPath.removeLast() }; explorarPath.append(route)
        case .perfil: if !perfilPath.isEmpty { perfilPath.removeLast() }; perfilPath.append(route)
        }
    }
}
