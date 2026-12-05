import PhotosUI
import SwiftUI

/// Info del chat. Grupo: foto, nombre, miembros (admins agregan, quitan, renombran y cambian la foto),
/// silenciar y salir. Direct: perfil, silenciar, bloquear, reportar y quitar de tu lista.
struct ChatInfoView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let conversationId: Int

    @State private var conversation: Conversation?
    @State private var error: String?
    @State private var renaming = false
    @State private var newTitle = ""
    @State private var adding = false
    @State private var confirmLeave = false
    @State private var confirmBlock = false
    @State private var removing: ChatMember?
    @State private var busy = false
    @State private var avatarItem: PhotosPickerItem?
    @State private var avatarEditing: PhotoPickerSection.FilterSession?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenHeader(title: conversation?.isGroup == true ? L("Info del grupo") : L("Info del chat"))
                if let conversation {
                    top(conversation)
                    actions(conversation)
                    if conversation.isGroup { members(conversation) }
                    danger(conversation)
                } else if let error {
                    Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger)
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .task { await load() }
        .alert("Nombre del grupo", isPresented: $renaming) {
            TextField("Nombre", text: $newTitle)
            Button("Guardar") { Task { await update(.title(newTitle)) } }
            Button("Cancelar", role: .cancel) {}
        }
        .confirmationDialog("¿Salir del grupo?", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button(conversation?.isGroup == true ? L("Salir del grupo") : L("Quitar de mi lista"), role: .destructive) { Task { await leave() } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text(conversation?.isGroup == true ? L("Ya no verás los mensajes nuevos.") : L("La conversación vuelve a aparecer si te escriben."))
        }
        .confirmationDialog("¿Bloquear a \(conversation?.otherUsername.map { "@\($0)" } ?? "")?", isPresented: $confirmBlock, titleVisibility: .visible) {
            Button("Bloquear", role: .destructive) { Task { await block() } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("No podrá escribirte ni ver tus calificaciones. Puedes desbloquearlo desde su perfil.")
        }
        .confirmationDialog("¿Quitar a \(removing?.handle ?? "") del grupo?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
            Button("Quitar", role: .destructive) { if let m = removing { Task { await remove(m) } } }
            Button("Cancelar", role: .cancel) { removing = nil }
        }
        .sheet(isPresented: $adding) {
            AddMembersSheet(conversation: conversation) { updated in conversation = updated }
                .environment(app)
                .presentationDetents([.large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
        .onChange(of: avatarItem) { _, item in
            guard let item else { return }
            avatarItem = nil
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    avatarEditing = .init(image: image)
                }
            }
        }
        .fullScreenCover(item: $avatarEditing) { session in
            PhotoFilterEditor(image: session.image, edit: session.edit) { avatarEditing = nil } onDone: { rendered, _ in
                avatarEditing = nil
                Task { await uploadAvatar(rendered) }
            }
        }
    }

    // MARK: Partes

    private func top(_ c: Conversation) -> some View {
        VStack(spacing: 10) {
            ZStack(alignment: .bottomTrailing) {
                ConversationAvatar(conversation: c, size: 96)
                if c.isGroup && c.isAdmin {
                    PhotosPicker(selection: $avatarItem, matching: .images, preferredItemEncoding: .compatible) {
                        Icon(name: .camera, size: 16).foregroundStyle(Theme.onAccent)
                            .frame(width: 34, height: 34).background(Theme.accent, in: Circle())
                            .overlay(Circle().stroke(Theme.bg, lineWidth: 3))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Cambiar foto del grupo")
                }
            }
            HStack(spacing: 6) {
                Text(c.displayTitle).font(AppFont.display(24)).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                if c.isGroup && c.isAdmin {
                    Button { newTitle = c.title ?? ""; renaming = true } label: {
                        Icon(name: .pencil, size: 16).foregroundStyle(Theme.muted).frame(width: 32, height: 32)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Cambiar nombre")
                }
            }
            Text(c.isGroup ? L("\(c.membersCount ?? c.members.count) miembros") : (c.otherUsername.map { "@\($0)" } ?? ""))
                .font(AppFont.text(14)).foregroundStyle(Theme.muted)
            if busy { ProgressView() }
        }
        .frame(maxWidth: .infinity)
    }

    private func actions(_ c: Conversation) -> some View {
        VStack(spacing: 8) {
            if let name = c.otherUsername {
                NavigationLink(value: Route.user(name)) { row(icon: "person.crop.circle", title: L("Ver perfil")) }
                    .buttonStyle(.plain)
            }
            Toggle(isOn: Binding(get: { conversation?.muted ?? false }, set: { on in Task { await update(.muted(on)) } })) {
                HStack(spacing: 12) {
                    Image(systemName: "bell.slash").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink).frame(width: 24)
                    Text("Silenciar").font(AppFont.text(16, .semibold)).foregroundStyle(Theme.ink)
                }
            }
            .tint(Theme.accent)
            .rowStyle()
            if c.folder == .strangers {
                Button { Task { await update(.moveToInbox) } } label: { row(icon: "tray.and.arrow.down", title: L("Mover a Mensajes")) }
                    .buttonStyle(.plain)
            }
        }
    }

    private func members(_ c: Conversation) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionLabel(text: L("MIEMBROS"))
                Spacer()
                if c.isAdmin {
                    Button { adding = true } label: {
                        Label("Agregar", systemImage: "person.badge.plus").font(AppFont.text(14, .bold)).foregroundStyle(Theme.accent)
                    }
                    .buttonStyle(.plain)
                }
            }
            ForEach(c.members) { m in
                HStack(spacing: 12) {
                    AvatarView(name: m.displayName ?? m.username, url: m.avatarUrl, size: 40)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(m.id == app.userId ? L("\(m.handle) (tú)") : m.handle).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                        if let name = m.displayName, !name.isEmpty {
                            Text(name).font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if m.isAdmin {
                        Text("Admin").font(AppFont.text(11, .bold)).foregroundStyle(Theme.onAccent)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Theme.star, in: Capsule())
                    }
                    if c.isAdmin && m.id != app.userId {
                        Menu {
                            if let name = m.username {
                                NavigationLink(value: Route.user(name)) { Label("Ver perfil", systemImage: "person") }
                            }
                            Button("Quitar del grupo", systemImage: "person.badge.minus", role: .destructive) { removing = m }
                        } label: {
                            Image(systemName: "ellipsis").font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.muted)
                                .frame(width: 36, height: 36).contentShape(Rectangle())
                        }
                        .accessibilityLabel(L("Opciones de \(m.handle)"))
                    }
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
        }
    }

    private func danger(_ c: Conversation) -> some View {
        VStack(spacing: 8) {
            if let name = c.otherUsername {
                Button { app.reporting = .user(name) } label: { row(icon: "flag", title: L("Reportar a @\(name)"), color: Theme.danger) }
                    .buttonStyle(.plain)
                Button { confirmBlock = true } label: { row(icon: "hand.raised", title: L("Bloquear a @\(name)"), color: Theme.danger) }
                    .buttonStyle(.plain)
            }
            Button { confirmLeave = true } label: {
                row(icon: c.isGroup ? "rectangle.portrait.and.arrow.right" : "trash", title: c.isGroup ? L("Salir del grupo") : L("Quitar de mi lista"), color: Theme.danger)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 8)
    }

    private func row(icon: String, title: String, color: Color = Theme.ink) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 17, weight: .semibold)).frame(width: 24)
            Text(title).font(AppFont.text(16, .semibold))
            Spacer()
        }
        .foregroundStyle(color)
        .rowStyle()
        .contentShape(Rectangle())
    }

    // MARK: Acciones

    private func load() async {
        do {
            conversation = try await app.api.conversation(conversationId)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func update(_ change: APIClient.ConversationChange) async {
        busy = true
        defer { busy = false }
        do {
            conversation = try await app.api.updateConversation(conversationId, change)
            if change == .moveToInbox { await app.chat.refreshUnread() }
        } catch {
            app.notice = (error as? APIError)?.message ?? L("No se pudo guardar.")
        }
    }

    private func uploadAvatar(_ image: UIImage) async {
        busy = true
        defer { busy = false }
        guard let jpeg = PhotoPrep.avatarJpeg(from: image) else { return }
        do {
            let id = try await app.api.upload(jpeg: jpeg)
            conversation = try await app.api.updateConversation(conversationId, .avatar(id))
        } catch {
            app.notice = (error as? APIError)?.message ?? L("No se pudo cambiar la foto.")
        }
    }

    private func remove(_ m: ChatMember) async {
        removing = nil
        guard let name = m.username else { return }
        do {
            try await app.api.removeMember(conversationId, username: name)
            await load()
        } catch {
            app.notice = (error as? APIError)?.message ?? L("No se pudo quitar.")
        }
    }

    private func leave() async {
        guard let me = app.username else { return }
        do {
            try await app.api.removeMember(conversationId, username: me)
            await app.chat.refreshUnread()
            // Regresa a la bandeja (quita la info y el chat).
            app.popChat()
        } catch {
            app.notice = (error as? APIError)?.message ?? L("No se pudo salir.")
        }
    }

    private func block() async {
        guard let name = conversation?.otherUsername else { return }
        do {
            _ = try await app.api.block(name, true)
            app.notice = L("Bloqueaste a @\(name).")
            app.popChat()
        } catch {
            app.notice = error.localizedDescription
        }
    }
}

extension AppState {
    /// Sale del chat y de su info (regresa a la bandeja).
    func popChat() {
        switch tab {
        case .inicio: inicioPath.removeLast(min(2, inicioPath.count))
        case .mapa: mapaPath.removeLast(min(2, mapaPath.count))
        case .explorar: explorarPath.removeLast(min(2, explorarPath.count))
        case .perfil: perfilPath.removeLast(min(2, perfilPath.count))
        }
    }
}

/// Agregar personas al grupo (solo admins).
struct AddMembersSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let conversation: Conversation?
    let onAdded: (Conversation) -> Void
    @State private var selected: [ChatPerson] = []
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Agregar al grupo").display(28, tracking: -0.03, lineHeight: 1)
                    Spacer()
                    CircleIconButton(icon: .close, label: L("Cerrar")) { dismiss() }
                }
                PeoplePicker(selected: $selected, excluded: Set(conversation?.members.map(\.id) ?? []),
                             limit: max(1, 50 - (conversation?.membersCount ?? 0)))
                if let error { Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger) }
            }
            .padding(20)
        }
        .safeAreaInset(edge: .bottom) {
            if !selected.isEmpty {
                Button { Task { await add() } } label: {
                    ZStack {
                        Text(L("Agregar (\(selected.count))")).opacity(busy ? 0 : 1)
                        if busy { ProgressView().tint(Theme.onAccent) }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy)
                .padding(20)
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func add() async {
        guard let conversation else { return }
        busy = true
        defer { busy = false }
        do {
            onAdded(try await app.api.addMembers(conversation.id, userIds: selected.map(\.id)))
            dismiss()
        } catch {
            self.error = (error as? APIError)?.message ?? error.localizedDescription
        }
    }
}
