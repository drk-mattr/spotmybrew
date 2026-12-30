import SwiftUI

/// Pestañas del perfil: Posts (check-ins y reposts) · Fotos · Favoritos (solo el tuyo: son privados).
enum ProfileTab: Hashable, CaseIterable {
    case posts, photos, favorites

    var title: String {
        switch self {
        case .posts: L("Posts")
        case .photos: L("Fotos")
        case .favorites: L("Favoritos")
        }
    }

    var icon: String {
        switch self {
        case .posts: "rectangle.grid.1x2"
        case .photos: "square.grid.3x3"
        case .favorites: "bookmark"
        }
    }
}

/// 8 · Perfil (propio si `username` es nil). Una columna como en la web: foto, nombre, @usuario, números
/// (Calificaciones · Lugares · Seguidores · Siguiendo) y acciones; Destacadas; y las pestañas.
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
    /// Foto de perfil abierta en grande.
    @State private var avatarOpen: PhotoItem?
    @State private var confirmingBlock = false
    @State private var tab: ProfileTab = .posts
    @State private var openingChat = false
    /// v10: el API contestó 403 `private_account` a sus posts aunque el perfil no dijera `locked`.
    @State private var lockedByServer = false

    private var resolved: String? { username ?? app.username }
    private var isMe: Bool { resolved == app.username }
    private var tabs: [ProfileTab] { isMe ? ProfileTab.allCases : [.posts, .photos] }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20, pinnedViews: .sectionHeaders) {
                topBar.id(ScrollTop.id)
                if let user, user.blocked == true {
                    header(user)
                    blockedNotice(user)
                } else if let user, isLocked(user) {
                    // v10: cuenta privada que no sigues: encabezado normal y el candado en lugar de las pestañas.
                    header(user)
                    lockedNotice
                } else if let user {
                    header(user)
                    // v8: Destacadas (tu perfil: "+ Nueva"), abajo del encabezado.
                    if let name = user.username { HighlightsRow(username: name, isMe: isMe) }
                    if isMe && app.isAdmin { adminRow }
                    Section {
                        tabContent
                    } header: {
                        tabBar
                    }
                } else if let error {
                    Text(error).font(AppFont.text(14)).foregroundStyle(.red)
                } else {
                    ProfileSkeleton()
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(60))
            .padding(.bottom, Theme.navClearance)
        }
        // v10: solo tu perfil (la raíz de la pestaña); los perfiles empujados se quitan con el primer toque.
        .scrollsToTopOnReselect(username == nil ? .perfil : nil) { await load() }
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
            Text(PrivacyCopy.blockMessage(user?.handle ?? L("Esta persona")))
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
            if DebugLaunch.flag("scrollFavorites") || DebugLaunch.flag("favDrinks"), isMe { tab = .favorites }
            if DebugLaunch.flag("photosTab") { tab = .photos }
        }
        #endif
        .fullScreenCover(item: $avatarOpen) { photo in
            PhotoViewer(photos: [photo], start: photo).environment(app)
        }
        .sheet(isPresented: $editing) {
            EditProfileSheet { await load() }
                .presentationDetents([.large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
    }

    private struct LoadKey: Hashable { let name: String?; let publishes: Int }

    @ViewBuilder private var topBar: some View {
        if username != nil {
            CircleIconButton(icon: .back, label: L("Regresar")) { dismiss() }
        } else {
            HStack(spacing: 10) {
                Spacer()
                topLink(.people(""), icon: "person.badge.plus", label: L("Buscar personas"))
                BellButton()
                // v7: tus stories pasadas (privado).
                topLink(.storyArchive, icon: "clock.arrow.circlepath", label: L("Archivo de stories"))
                topLink(.settings, icon: "gearshape", label: L("Configuración"))
            }
        }
    }

    private func topLink(_ route: Route, icon: String, label: String) -> some View {
        NavigationLink(value: route) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .background(Theme.card, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: Encabezado

    private func header(_ user: User) -> some View {
        VStack(spacing: 14) {
            avatar(user)
            VStack(spacing: 4) {
                Text(user.displayName ?? user.username ?? "")
                    .display(28, tracking: -0.03, lineHeight: 1)
                    .multilineTextAlignment(.center)
                    .lineLimit(2).minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 6) {
                    if user.isPrivate { PrivateBadge(size: 12) }
                    Text(user.handle).font(AppFont.text(15)).foregroundStyle(Theme.muted).lineLimit(1)
                    if !isMe && user.followsYou == true && user.blocked != true { FollowsYouBadge().fixedSize() }
                }
            }
            if user.blocked != true { stats(user) }
            actions(user)
            if isMe && user.followingCount == 0 { findPeople }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private func avatar(_ user: User) -> some View {
        if isMe {
            // Tu foto: tocarla abre "Editar perfil", donde se cambia (Tomar foto / Fototeca / Quitar). Dejarla presionada la abre en grande.
            let url = user.avatarUrl ?? app.avatarUrl
            Button { editing = true } label: {
                AvatarView(name: user.displayName ?? user.username, url: url, size: 92, style: .me)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Theme.onAccent)
                            .frame(width: 28, height: 28)
                            .background(Theme.accent, in: Circle())
                            .overlay(Circle().stroke(Theme.bg, lineWidth: 2.5))
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cambiar foto de perfil")
            .contextMenu {
                if let url {
                    Button("Ver foto de perfil", systemImage: "person.crop.circle") { openAvatar(user, url) }
                }
            }
        } else {
            bigAvatarButton(user, url: user.avatarUrl)
        }
    }

    private func openAvatar(_ user: User, _ url: URL) {
        avatarOpen = PhotoItem(id: "avatar-\(user.id)", url: user.avatarFullUrl ?? url, caption: user.handle)
    }

    /// La foto de otra persona: tocarla la abre en grande (si tiene).
    @ViewBuilder private func bigAvatarButton(_ user: User, url: URL?) -> some View {
        let avatar = AvatarView(name: user.displayName ?? user.username, url: url, size: 92, style: .me)
        if let url {
            Button { openAvatar(user, url) } label: { avatar }
                .buttonStyle(.plain)
                .accessibilityLabel("Ver foto de perfil")
        } else {
            avatar
        }
    }

    /// Calificaciones · Lugares · Seguidores · Siguiendo (los dos últimos abren la lista).
    private func stats(_ user: User) -> some View {
        HStack(alignment: .top, spacing: 4) {
            stat(user.checkinsCount, user.checkinsCount == 1 ? L("Calificación") : L("Calificaciones"))
            stat(user.cafesCount, user.cafesCount == 1 ? L("Lugar") : L("Lugares"))
            followStat(user, .followers, user.followersCount + followDelta(user, .followers))
            followStat(user, .following, user.followingCount + followDelta(user, .following))
        }
        .frame(maxWidth: 420)
    }

    private func stat(_ n: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(n)").font(AppFont.display(22))
            Text(label).font(AppFont.text(12)).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    /// Con la cuenta privada bloqueada (v10) los números se ven pero las listas no se abren.
    @ViewBuilder private func followStat(_ user: User, _ list: FollowList, _ n: Int) -> some View {
        if isLocked(user) {
            stat(n, list.title)
        } else {
            NavigationLink(value: Route.follows(user.username ?? "", list)) {
                stat(n, list.title).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(user.username == nil)
            .accessibilityHint("Ver la lista")
        }
    }

    /// Tuyo: Editar perfil + Invitar. De alguien más: Seguir + Mensaje + ⋯ (o Desbloquear si lo bloqueaste).
    @ViewBuilder private func actions(_ user: User) -> some View {
        HStack(spacing: 8) {
            if isMe {
                Button(L("Editar perfil")) { editing = true }
                    .buttonStyle(SecondaryButtonStyle(height: 40, size: 14))
                if let url = Invite.url(app.inviteUrl, username: app.username) {
                    ShortURLReader(url: url) { url in
                        ShareLink(item: Invite.text(url), preview: SharePreview(Text(verbatim: "SpotMyBrew"), image: Image("BrandLogo"))) {
                            Text("Invitar")
                        }
                        .buttonStyle(SecondaryButtonStyle(height: 40, size: 14))
                    }
                }
            } else if user.blocked == true {
                Button(L("Desbloquear")) { Task { await setBlocked(false) } }
                    .buttonStyle(SecondaryButtonStyle(height: 40, size: 14))
                moreMenu(user)
            } else {
                FollowButton(user: user, fill: true)
                Button(openingChat ? L("Abriendo…") : L("Mensaje")) { Task { await message(user) } }
                    .buttonStyle(SecondaryButtonStyle(height: 40, size: 14))
                    .disabled(openingChat)
                moreMenu(user)
            }
        }
        .frame(maxWidth: 420)
    }

    /// v8: "Siguiendo" en 0 → la lista de sugerencias.
    private var findPeople: some View {
        NavigationLink(value: Route.suggestions) {
            Label("Encuentra gente para seguir", systemImage: "person.2.fill")
                .font(AppFont.text(14, .bold))
                .foregroundStyle(Theme.accent)
        }
        .buttonStyle(.plain)
    }

    private var blockTitle: String { PrivacyCopy.blockTitle(user?.handle ?? L("esta persona")) }

    /// v10: privada y no la sigues (o el API ya dijo 403 `private_account`). Tú siempre ves tu perfil.
    private func isLocked(_ user: User) -> Bool {
        guard !isMe else { return false }
        // Si te aprueban mientras ves el perfil, se ve hasta recargar (lo que diga el API manda).
        return user.isLocked || lockedByServer
    }

    /// v10: "Esta cuenta es privada · Síguela para ver sus posts".
    private var lockedNotice: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 52, height: 52)
                .background(Theme.card, in: Circle())
                .overlay(Circle().stroke(Theme.line, lineWidth: 1))
            VStack(spacing: 4) {
                Text(PrivacyCopy.lockedTitle).font(AppFont.text(17, .bold)).foregroundStyle(Theme.ink)
                Text(PrivacyCopy.lockedDetail).font(AppFont.text(14)).foregroundStyle(Theme.muted)
            }
            .multilineTextAlignment(.center)
        }
        .padding(.vertical, 32).padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1).padding(.horizontal, -20) }
        .accessibilityElement(children: .combine)
    }

    /// "⋯" en el perfil de alguien más: reportar y bloquear.
    private func moreMenu(_ user: User) -> some View {
        Menu {
            if user.blocked == true {
                Button("Desbloquear", systemImage: "hand.raised.slash") { Task { await setBlocked(false) } }
            } else {
                Button("Bloquear", systemImage: "hand.raised", role: .destructive) { confirmingBlock = true }
            }
            if let name = user.username {
                Button("Reportar a @\(name)", systemImage: "flag") { app.reporting = .user(name) }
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

    // MARK: Pestañas

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.self) { t in
                let on = t == tab
                Button { withAnimation(.snappy(duration: 0.2)) { tab = t } } label: {
                    HStack(spacing: 7) {
                        Image(systemName: t.icon).font(.system(size: 14, weight: .semibold))
                        Text(t.title).font(AppFont.text(14, .bold))
                    }
                    .foregroundStyle(on ? Theme.ink : Theme.muted)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(on ? Theme.accent : .clear).frame(height: 2)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
        .padding(.horizontal, -20)
        .background(Theme.bg.padding(.horizontal, -20))
    }

    @ViewBuilder private var tabContent: some View {
        switch tab {
        case .posts: posts
        case .photos: photos
        case .favorites: FavoritesSection()
        }
    }

    /// Sus check-ins y reposts (ya mezclados por fecha); cada repost con "↻ @x reposteó" arriba de la tarjeta.
    @ViewBuilder private var posts: some View {
        if history.isEmpty {
            empty(icon: ProfileTab.posts.icon,
                  text: isMe ? L("Aún no calificas ningún lugar. Tus calificaciones y reposts salen aquí.") : L("Todavía no tiene calificaciones ni reposts."),
                  rate: isMe)
        }
        ForEach(history, id: \.listId) { checkin in
            CheckinCard(checkin: checkin, repostAbove: true)
                .onAppear { if checkin.listId == history.last?.listId { Task { await loadMore() } } }
        }
    }

    /// Fotos de SUS check-ins (no las de reposts): cuadrícula de 3 cuadradas, 2 pt entre ellas; tocar abre la calificación.
    @ViewBuilder private var photos: some View {
        let shots = history.filter { $0.repostedBy == nil && $0.photoUrl != nil }
        if shots.isEmpty {
            empty(icon: ProfileTab.photos.icon,
                  text: isMe ? L("Las fotos de tus calificaciones salen aquí.") : L("Todavía no tiene fotos."),
                  rate: isMe)
                .onAppear { Task { await loadMore() } }
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 3), spacing: 2) {
                ForEach(shots, id: \.listId) { c in
                    NavigationLink(value: Route.checkin(CheckinLink(id: c.id, fallbackCafe: c.cafe.id))) {
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .overlay { PhotoBlock(url: c.photoUrl) }
                            .clipped()
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Ver foto: \(Format.dot(c.cafe.name, "★ \(Format.rating(c.rating))", c.drink))"))
                    .onAppear { if c.listId == shots.last?.listId { Task { await loadMore() } } }
                }
            }
            .padding(.horizontal, -20)
        }
    }

    private func empty(icon: String, text: String, rate: Bool) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 52, height: 52)
                .background(Theme.card, in: Circle())
            Text(text)
                .font(AppFont.text(15)).foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if rate {
                Button(L("Calificar un lugar")) { app.startRating() }
                    .buttonStyle(PrimaryButtonStyle(height: 44, size: 15))
                    .frame(maxWidth: 220)
            }
        }
        .padding(.vertical, 32).padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.line, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
    }

    // MARK: Datos

    /// Si sigues o dejas de seguir aquí, el número de seguidores se ajusta sin recargar.
    private func followDelta(_ user: User, _ list: FollowList) -> Int {
        guard list == .followers, !isMe, let name = user.username, let now = app.social.following[name] else { return 0 }
        let was = user.following == true
        return now == was ? 0 : (now ? 1 : -1)
    }

    private func load() async {
        guard let name = resolved else { return }
        do {
            let loaded = try await app.api.user(name)
            user = loaded
            // v10: si no puedes ver sus posts (bloqueo o cuenta privada) ni se piden.
            guard loaded.blocked != true, isMe || !loaded.isLocked else {
                clearHistory()
                lockedByServer = false
                error = nil
                return
            }
            let page = try await app.api.userCheckins(name)
            lockedByServer = false
            history = page.items
            nextCursor = page.nextCursor
            nextBefore = page.nextCursor != nil ? nil : page.nextBefore
            error = nil
        } catch let failure as APIError where failure.isPrivateAccount {
            lockedByServer = true
            clearHistory()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func clearHistory() {
        history = []
        nextCursor = nil
        nextBefore = nil
    }

    /// Siguiente página: con `next_cursor` (v6, mezcla reposts) o con `before` = id (API viejo).
    private func loadMore() async {
        guard let name = resolved, user?.blocked != true, !lockedByServer, nextCursor != nil || nextBefore != nil else { return }
        let (cursor, before) = (nextCursor, nextBefore)
        nextCursor = nil; nextBefore = nil
        do {
            let page = try await app.api.userCheckins(name, before: before, cursor: cursor)
            let seen = Set(history.map(\.listId))
            history += page.items.filter { !seen.contains($0.listId) }
            nextCursor = page.nextCursor
            nextBefore = page.nextCursor == nil && cursor == nil ? page.nextBefore : nil
        } catch let failure as APIError where failure.isPrivateAccount {
            lockedByServer = true
            clearHistory()
        } catch {
            nextCursor = cursor; nextBefore = before
        }
    }

    /// "Mensaje": abre la conversación directa (si ya existe, el API regresa esa).
    private func message(_ user: User) async {
        openingChat = true
        defer { openingChat = false }
        do {
            let conversation = try await app.api.createConversation(userIds: [user.id], title: nil)
            app.append(.conversation(conversation.id))
        } catch {
            app.notice = error.localizedDescription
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
            if on { history = []; app.social.set(name, .none) }
            // El feed y los lugares se recargan sin sus check-ins (o con ellos de vuelta).
            app.publishes += 1
            app.notice = on ? L("Bloqueaste a @\(name).") : L("Desbloqueaste a @\(name).")
        } catch {
            app.notice = error.localizedDescription
        }
    }
}

/// Mientras carga el perfil: los mismos bloques (foto, nombre, números, acciones y una tarjeta) en el tono de las tarjetas.
struct ProfileSkeleton: View {
    @State private var dim = false

    var body: some View {
        VStack(spacing: 14) {
            Circle().fill(Theme.card).frame(width: 92, height: 92)
            RoundedRectangle(cornerRadius: 8).fill(Theme.card).frame(width: 170, height: 24)
            RoundedRectangle(cornerRadius: 6).fill(Theme.card).frame(width: 100, height: 14)
            HStack(spacing: 4) {
                ForEach(0..<4, id: \.self) { _ in
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 6).fill(Theme.card).frame(width: 30, height: 20)
                        RoundedRectangle(cornerRadius: 5).fill(Theme.card).frame(width: 60, height: 10)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            HStack(spacing: 8) {
                Capsule().fill(Theme.card).frame(height: 40)
                Capsule().fill(Theme.card).frame(height: 40)
            }
            RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.card).frame(height: 260).padding(.top, 20)
        }
        .frame(maxWidth: .infinity)
        .opacity(dim ? 0.55 : 1)
        .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: dim)
        .onAppear { dim = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Cargando…")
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
