import SwiftUI

/// 8 · Perfil (propio si `username` es nil)
struct ProfileView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let username: String?
    @State private var user: User?
    @State private var history: [Checkin] = []
    @State private var nextBefore: Int?
    @State private var nextCursor: String?
    @State private var confirmingBan = false
    @State private var error: String?
    @State private var editing = false
    @State private var confirmingBlock = false

    private var resolved: String? { username ?? app.username }
    private var isMe: Bool { resolved == app.username }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if username != nil {
                    CircleIconButton(icon: .back, label: L("Regresar")) { dismiss() }
                } else {
                    HStack(spacing: 10) {
                        Spacer()
                        NavigationLink(value: Route.people("")) {
                            Image(systemName: "person.badge.plus")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                                .frame(width: 44, height: 44)
                                .background(Theme.card, in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Buscar personas")
                        BellButton()
                        // v7: tus stories pasadas (privado).
                        NavigationLink(value: Route.storyArchive) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                                .frame(width: 44, height: 44)
                                .background(Theme.card, in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Archivo de stories")
                        NavigationLink(value: Route.settings) {
                            Image(systemName: "gearshape")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                                .frame(width: 44, height: 44)
                                .background(Theme.card, in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Configuración")
                    }
                }
                if let user, user.blocked == true {
                    header(user)
                    blockedNotice(user)
                } else if let user {
                    header(user)
                    stats(user)
                    // v8: Destacadas (tu perfil: "+ Nueva").
                    if let name = user.username { HighlightsRow(username: name, isMe: isMe) }
                    if isMe && user.followingCount == 0 { findPeople }
                    PhotoGrid(title: isMe ? L("TUS FOTOS") : L("FOTOS"), photos: PhotoItem.from(history, place: true))
                    if isMe { InviteCard() }
                    if isMe { FavoritesSection().id("favoritos") }
                    if isMe && app.isAdmin { adminRow }
                    SectionLabel(text: isMe ? L("TUS CALIFICACIONES") : L("CALIFICACIONES"))
                    LazyVStack(spacing: 16) {
                        if history.isEmpty {
                            Text(isMe ? L("Aún no calificas ningún lugar.") : L("Aún no tiene check-ins."))
                                .font(AppFont.text(15)).foregroundStyle(Theme.muted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        ForEach(history, id: \.listId) { checkin in
                            CheckinCard(checkin: checkin)
                                .onAppear { if checkin.listId == history.last?.listId { Task { await loadMore() } } }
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
        #if DEBUG
        .task(id: user?.id) {
            guard DebugLaunch.flag("scrollFavorites"), user != nil else { return }
            try? await Task.sleep(for: .seconds(1))
            proxy.scrollTo("favoritos", anchor: .top)
        }
        #endif
        }
        .screenBackground()
        #if DEBUG
        .defaultScrollAnchor(DebugLaunch.flag("scrollBottom") ? .bottom : .top)
        #endif
        .task(id: LoadKey(name: resolved, publishes: app.publishes)) { await load() }
        .refreshable { await load() }
        .confirmationDialog(blockTitle, isPresented: $confirmingBlock, titleVisibility: .visible) {
            Button("Bloquear", role: .destructive) { Task { await setBlocked(true) } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("No verás sus check-ins ni sus avisos, y dejan de seguirse los dos. No le avisamos. Puedes desbloquear cuando quieras.")
        }
        .confirmationDialog("¿Banear a \(user?.handle ?? "esta persona")?", isPresented: $confirmingBan, titleVisibility: .visible) {
            Button("Banear", role: .destructive) { Task { await ban() } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("No podrá entrar y sus calificaciones y su perfil dejan de verse para todos. Se puede deshacer desde Admin › Usuarios.")
        }
        #if DEBUG
        .onAppear {
            if DebugLaunch.flag("edit"), isMe, user == nil { editing = true }
            if DebugLaunch.flag("confirmBlock"), !isMe, user == nil {
                Task { try? await Task.sleep(for: .seconds(0.8)); confirmingBlock = true }
            }
        }
        #endif
        .sheet(isPresented: $editing) {
            EditProfileSheet { await load() }
                .presentationDetents([.large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
    }

    private struct LoadKey: Hashable { let name: String?; let publishes: Int }

    private func header(_ user: User) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                if isMe {
                    // Tu foto: tocarla abre "Editar perfil", donde se cambia (Tomar foto / Fototeca / Quitar).
                    Button { editing = true } label: {
                        AvatarView(name: user.displayName ?? user.username, url: user.avatarUrl ?? app.avatarUrl, size: 76, style: .me)
                            .overlay(alignment: .bottomTrailing) {
                                Image(systemName: "camera.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(Theme.onAccent)
                                    .frame(width: 26, height: 26)
                                    .background(Theme.accent, in: Circle())
                                    .overlay(Circle().stroke(Theme.bg, lineWidth: 2.5))
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Cambiar foto de perfil")
                } else {
                    AvatarView(name: user.displayName ?? user.username, url: user.avatarUrl, size: 76, style: .me)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(user.displayName ?? user.username ?? "")
                        .display(30, tracking: -0.03, lineHeight: 1)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .accessibilityAddTraits(.isHeader)
                    HStack(spacing: 6) {
                        Text(user.handle).font(AppFont.text(15)).foregroundStyle(Theme.muted).lineLimit(1)
                        if !isMe && user.followsYou == true && user.blocked != true { FollowsYouBadge().fixedSize() }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if isMe {
                    pill(L("Editar"), filled: false) { editing = true }
                }
            }
            if !isMe {
                // Acciones en su propia fila para que el nombre no se corte.
                HStack(spacing: 10) {
                    if user.blocked == true {
                        pill(L("Desbloquear"), filled: false) { Task { await setBlocked(false) } }
                    } else {
                        FollowButton(user: user)
                    }
                    Spacer(minLength: 0)
                    moreMenu(user)
                }
            }
        }
    }

    /// v8: "Siguiendo" en 0 → la lista de sugerencias.
    private var findPeople: some View {
        NavigationLink(value: Route.suggestions) {
            HStack(spacing: 10) {
                Image(systemName: "person.2.fill").font(.system(size: 15, weight: .semibold))
                Text("Encuentra gente para seguir")
            }
        }
        .buttonStyle(PrimaryButtonStyle(height: 52, size: 16))
    }

    private var blockTitle: String { L("¿Bloquear a \(user?.handle ?? "esta persona")?") }

    /// "⋯" en el perfil de alguien más: reportar y bloquear.
    private func moreMenu(_ user: User) -> some View {
        Menu {
            if let name = user.username {
                Button("Reportar a @\(name)", systemImage: "flag") { app.reporting = .user(name) }
            }
            if user.blocked == true {
                Button("Desbloquear", systemImage: "hand.raised.slash") { Task { await setBlocked(false) } }
            } else {
                Button("Bloquear", systemImage: "hand.raised", role: .destructive) { confirmingBlock = true }
            }
            if app.isAdmin, user.username != nil {
                Button("Banear (admin)", systemImage: "nosign", role: .destructive) { confirmingBan = true }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 40, height: 40)
                .background(Theme.card, in: Circle())
                .contentShape(Circle())
        }
        .menuOrder(.fixed)
        .accessibilityLabel("Más opciones")
    }

    private func blockedNotice(_ user: User) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Bloqueaste a \(user.handle)").font(AppFont.text(17, .bold)).foregroundStyle(Theme.ink)
            Text("No ves sus check-ins ni sus avisos, y no se siguen. Si lo desbloqueas, puedes volver a seguirlo.")
                .font(AppFont.text(14)).lineSpacing(14 * 0.2).foregroundStyle(Theme.muted)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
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
                stat(user.checkinsCount, L("Check-ins"))
                followStat(user, .following, user.followingCount + followDelta(user, .following))
                followStat(user, .followers, user.followersCount + followDelta(user, .followers))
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

    /// Siguiendo / Seguidores abren la lista.
    private func followStat(_ user: User, _ list: FollowList, _ n: Int) -> some View {
        NavigationLink(value: Route.follows(user.username ?? "", list)) {
            stat(n, list.title).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(user.username == nil)
        .accessibilityHint("Ver la lista")
    }

    /// Si sigues o dejas de seguir aquí, el número de seguidores se ajusta sin recargar.
    private func followDelta(_ user: User, _ list: FollowList) -> Int {
        guard list == .followers, !isMe, let name = user.username, let now = app.social.following[name] else { return 0 }
        let was = user.following == true
        return now == was ? 0 : (now ? 1 : -1)
    }

    private func load() async {
        guard let name = resolved else { return }
        do {
            async let u = app.api.user(name)
            async let h = app.api.userCheckins(name)
            let loaded = try await u
            user = loaded
            let page = try await h
            history = loaded.blocked == true ? [] : page.items
            nextCursor = loaded.blocked == true ? nil : page.nextCursor
            nextBefore = loaded.blocked == true || page.nextCursor != nil ? nil : page.nextBefore
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Siguiente página: con `next_cursor` (v6, mezcla reposts) o con `before` = id (API viejo).
    private func loadMore() async {
        guard let name = resolved, user?.blocked != true, nextCursor != nil || nextBefore != nil else { return }
        let (cursor, before) = (nextCursor, nextBefore)
        nextCursor = nil; nextBefore = nil
        do {
            let page = try await app.api.userCheckins(name, before: before, cursor: cursor)
            let seen = Set(history.map(\.listId))
            history += page.items.filter { !seen.contains($0.listId) }
            nextCursor = page.nextCursor
            nextBefore = page.nextCursor == nil && cursor == nil ? page.nextBefore : nil
        } catch {
            nextCursor = cursor; nextBefore = before
        }
    }

    /// Fila "Admin" en tu perfil (solo si /v1/me dice admin).
    private var adminRow: some View {
        NavigationLink(value: Route.admin) {
            HStack(spacing: 12) {
                Image(systemName: "shield.lefthalf.filled")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 36, height: 36)
                    .background(Theme.accent, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Admin").font(AppFont.text(16, .bold)).foregroundStyle(Theme.ink)
                    Text("Reportes, reclamos, usuarios y lugares").font(AppFont.text(13)).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.faint)
            }
            .rowStyle()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func ban() async {
        guard let name = user?.username else { return }
        do {
            try await app.api.ban(name, true)
            history = []
            app.publishes += 1
            app.notice = L("Baneaste a @\(name).")
        } catch {
            app.notice = error.localizedDescription
        }
    }

    private func setBlocked(_ on: Bool) async {
        guard let name = user?.username else { return }
        do {
            let updated = try await app.api.block(name, on)
            user = updated
            if on { history = []; app.social.following[name] = false }
            // El feed y los lugares se recargan sin sus check-ins (o con ellos de vuelta).
            app.publishes += 1
            app.notice = on ? L("Bloqueaste a @\(name).") : L("Desbloqueaste a @\(name).")
        } catch {
            app.notice = error.localizedDescription
        }
    }
}

/// "Editar": foto y @usuario. Lo demás (sesión, Face ID, legales, eliminar cuenta) vive en Configuración.
struct EditProfileSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    var onSaved: () async -> Void
    @State private var username = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center) {
                    Text("Editar perfil").display(30, tracking: -0.03, lineHeight: 1)
                    Spacer(minLength: 12)
                    // Regresar sin tener que deslizar la hoja hacia abajo.
                    Button { dismiss() } label: {
                        Icon(name: .close, size: 16, lineWidth: 2.4)
                            .foregroundStyle(Theme.ink)
                            .frame(width: 40, height: 40)
                            .background(Theme.card, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Cerrar")
                }
                AvatarEditor { await onSaved() }
                UsernameField(username: $username)
                if let error { Text(error).font(AppFont.text(13)).foregroundStyle(.red) }
                Button(busy ? L("Guardando…") : L("Guardar")) { Task { await save() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(busy || username.count < 3 || username == app.username)
                Text("Idioma, notificaciones, privacidad y la sesión están en Configuración (el engrane de tu perfil).")
                    .font(AppFont.text(13)).foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity).multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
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
