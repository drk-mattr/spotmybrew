import SwiftUI

// MARK: - Panel

/// Admin › Resumen: los números y la entrada a cada sección.
struct AdminView: View {
    @Environment(AppState.self) private var app
    @State private var summary: AdminSummary?
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenHeader(title: L("Admin"), subtitle: L("Solo lo ven los administradores"))
                if let error { Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger) }
                SectionLabel(text: L("RESUMEN"))
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    tile(summary?.openReports, L("Reportes abiertos"), highlight: (summary?.openReports ?? 0) > 0)
                    tile(summary?.pendingClaims, L("Reclamos pendientes"), highlight: (summary?.pendingClaims ?? 0) > 0)
                    tile(summary?.users, L("Usuarios"))
                    tile(summary?.cafes, L("Lugares"))
                    tile(summary?.checkins, L("Check-ins"))
                    tile(summary?.checkinsToday, L("Check-ins hoy"))
                }
                SectionLabel(text: L("MODERAR")).padding(.top, 6)
                VStack(spacing: 8) {
                    ForEach(AdminSection.allCases, id: \.self) { section in
                        NavigationLink(value: Route.adminSection(section)) { row(section) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .task(id: app.publishes) { await load() }
        .refreshable { await load() }
    }

    private func tile(_ n: Int?, _ label: String, highlight: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(n.map(String.init) ?? "–")
                .display(34, tracking: -0.03, lineHeight: 1)
                .foregroundStyle(highlight ? Theme.accent : Theme.ink)
            Text(label).font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(radius: 22)
        .accessibilityElement(children: .combine)
    }

    private func row(_ section: AdminSection) -> some View {
        let count: Int? = switch section {
        case .reports: summary?.openReports
        case .claims: summary?.pendingClaims
        default: nil
        }
        return HStack(spacing: 12) {
            Image(systemName: section.symbol).font(.system(size: 17)).foregroundStyle(Theme.muted).frame(width: 24)
            Text(section.title).font(AppFont.text(16, .semibold)).foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let count, count > 0 {
                Text("\(count)").font(AppFont.text(12, .heavy)).foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 7).frame(minWidth: 22, minHeight: 22)
                    .background(Theme.accent, in: Capsule())
            }
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.faint)
        }
        .rowStyle()
        .contentShape(Rectangle())
    }

    private func load() async {
        do {
            summary = try await app.api.adminSummary()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct AdminSectionView: View {
    let section: AdminSection

    var body: some View {
        switch section {
        case .reports: AdminReportsView()
        case .claims: AdminClaimsView()
        case .users: AdminUsersView()
        case .places: AdminPlacesView()
        }
    }
}

/// Píldora chica de estado ("Baneado", "Admin", "3 reportes").
struct AdminTag: View {
    let text: String
    var color: Color = Theme.line
    var ink: Color = Theme.ink

    var body: some View {
        Text(text)
            .font(AppFont.text(11, .bold))
            .foregroundStyle(ink)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(color, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .fixedSize()
    }
}

/// Lista vacía o cargando, igual en todas las secciones.
private struct AdminListState: View {
    let loaded: Bool
    let empty: Bool
    let error: String?
    let emptyText: String

    var body: some View {
        if let error {
            Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger)
        } else if !loaded {
            ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
        } else if empty {
            Text(emptyText).font(AppFont.text(15)).foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity).padding(.top, 40)
        }
    }
}

// MARK: - Reportes

struct AdminReportsView: View {
    @Environment(AppState.self) private var app
    @State private var reviewed = false
    @State private var items: [AdminReport] = []
    @State private var nextBefore: Int?
    @State private var loaded = false
    @State private var error: String?
    @State private var pending: Pending?

    struct Pending: Identifiable { let report: AdminReport; let action: ReportAction; var id: String { "\(report.id)-\(action.rawValue)" } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: L("Reportes"))
                PillToggle(options: [(false, L("Abiertos")), (true, L("Revisados"))], selection: $reviewed)
                LazyVStack(spacing: 12) {
                    AdminListState(loaded: loaded, empty: items.isEmpty, error: error,
                                   emptyText: reviewed ? L("No hay reportes revisados.") : L("No hay reportes abiertos. Todo en orden."))
                    ForEach(items) { report in
                        card(report)
                            .onAppear { if report == items.last { Task { await load(more: true) } } }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .task(id: reviewed) { await load() }
        .refreshable { await load() }
        .confirmationDialog(pending.map { confirmTitle($0) } ?? "", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
                            titleVisibility: .visible, presenting: pending) { p in
            Button(p.action.title, role: .destructive) { Task { await review(p.report, p.action) } }
            Button("Cancelar", role: .cancel) {}
        } message: { p in
            Text(p.action == .ban ? L("No podrá entrar y su contenido deja de verse para todos.") : L("Se borra para siempre, con su foto y sus likes."))
        }
    }

    private func confirmTitle(_ p: Pending) -> String {
        switch p.action {
        case .ban: L("¿Banear a \(author(p.report) ?? "esta persona")?")
        case .remove: p.report.targetType == "user" ? L("¿Banear a \(author(p.report) ?? "esta persona")?") : L("¿Borrar este check-in?")
        case .dismiss: L("¿Descartar?")
        }
    }

    private func author(_ report: AdminReport) -> String? {
        switch report.target {
        case .checkin(let c): c.user.username.map { "@\($0)" }
        case .user(let u): u.handle
        case nil: nil
        }
    }

    private func card(_ report: AdminReport) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                AdminTag(text: report.reasonTitle.uppercased(), color: Theme.danger.opacity(0.18), ink: Theme.danger)
                if report.reportsCount > 1 { AdminTag(text: L("\(report.reportsCount) reportes")) }
                Spacer()
                if let date = report.created {
                    Text(Format.shortAgo(date)).font(AppFont.text(12)).foregroundStyle(Theme.muted)
                }
            }
            if let details = report.details, !details.isEmpty {
                Text("“\(details)”").font(AppFont.text(14)).foregroundStyle(Theme.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            target(report)
            if let reporter = report.reporter?.username {
                Text("Reportó @\(reporter)").font(AppFont.text(12)).foregroundStyle(Theme.faint)
            }
            if !report.isReviewed {
                HStack(spacing: 8) {
                    action(L("Descartar"), filled: false) { Task { await review(report, .dismiss) } }
                    if report.target != nil {
                        if report.targetType == "checkin" {
                            action(L("Borrar"), filled: true) { pending = Pending(report: report, action: .remove) }
                        }
                        action(L("Banear"), filled: true) { pending = Pending(report: report, action: .ban) }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(radius: 22)
    }

    @ViewBuilder
    private func target(_ report: AdminReport) -> some View {
        switch report.target {
        case .checkin(let c):
            Button { app.append(.cafe(c.cafe.id)) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(c.user.username.map { "@\($0)" } ?? "Alguien") en \(c.cafe.name)")
                        .font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink)
                    Text(Format.dot("★ \(Format.rating(c.rating))", c.drink)).font(AppFont.text(13)).foregroundStyle(Theme.star)
                    if let note = c.note { Text(note).font(AppFont.text(14)).foregroundStyle(Theme.body).lineLimit(4) }
                    if c.photoUrl != nil {
                        PhotoBlock(url: c.photoUrl).frame(height: 140).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.bg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
        case .user(let u):
            Button { if let name = u.username { app.append(.user(name)) } } label: {
                HStack(spacing: 10) {
                    AvatarView(name: u.displayName ?? u.username, url: u.avatarUrl, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(u.handle).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink)
                            if u.isBanned { AdminTag(text: L("Baneado"), color: Theme.danger.opacity(0.18), ink: Theme.danger) }
                        }
                        if let email = u.email { Text(email).font(AppFont.text(12)).foregroundStyle(Theme.muted).lineLimit(1) }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.bg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
        case nil:
            Text("El contenido ya no existe.").font(AppFont.text(13)).foregroundStyle(Theme.muted)
        }
    }

    private func action(_ title: String, filled: Bool, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(title)
                .font(AppFont.text(14, .bold))
                .foregroundStyle(filled ? Theme.danger : Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(filled ? Theme.danger.opacity(0.14) : Theme.line.opacity(0.6), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func load(more: Bool = false) async {
        if more && nextBefore == nil { return }
        do {
            let page = try await app.api.adminReports(reviewed: reviewed, before: more ? nextBefore : nil)
            items = more ? items + page.items : page.items
            nextBefore = page.nextBefore
            error = nil
        } catch {
            if !more { self.error = error.localizedDescription }
        }
        loaded = true
    }

    private func review(_ report: AdminReport, _ action: ReportAction) async {
        do {
            try await app.api.reviewReport(report.id, action)
            // Se revisan todos los reportes abiertos del mismo contenido.
            withAnimation { items.removeAll { $0.id == report.id || ($0.target != nil && $0.target == report.target) } }
            if action != .dismiss { app.publishes += 1 }
            app.notice = action.done
        } catch {
            app.notice = error.localizedDescription
        }
    }
}

// MARK: - Reclamos

struct AdminClaimsView: View {
    @Environment(AppState.self) private var app
    @State private var status: ClaimStatus = .pending
    @State private var items: [Claim] = []
    @State private var nextBefore: Int?
    @State private var loaded = false
    @State private var error: String?
    @State private var approving: Claim?
    @State private var rejecting: Claim?
    @State private var rejectReason = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: L("Reclamos"))
                PillToggle(options: ClaimStatus.allCases.map { ($0, $0.title) }, selection: $status)
                LazyVStack(spacing: 12) {
                    AdminListState(loaded: loaded, empty: items.isEmpty, error: error, emptyText: L("No hay reclamos \(status.title.lowercased())."))
                    ForEach(items) { claim in
                        card(claim)
                            .onAppear { if claim == items.last { Task { await load(more: true) } } }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .task(id: status) { await load() }
        .refreshable { await load() }
        .confirmationDialog("¿Aprobar a \(approving?.user?.handle ?? "esta persona") como dueño de \(approving?.cafe.name ?? "este lugar")?",
                            isPresented: Binding(get: { approving != nil }, set: { if !$0 { approving = nil } }),
                            titleVisibility: .visible, presenting: approving) { claim in
            Button("Aprobar") { Task { await review(claim, approve: true) } }
            Button("Cancelar", role: .cancel) {}
        } message: { _ in
            Text("Podrá editar el lugar y le avisamos que ya es dueño.")
        }
        .alert("Rechazar reclamo", isPresented: Binding(get: { rejecting != nil }, set: { if !$0 { rejecting = nil } }), presenting: rejecting) { claim in
            TextField("Motivo (opcional)", text: $rejectReason)
            Button("Rechazar", role: .destructive) { Task { await review(claim, approve: false, reason: rejectReason) } }
            Button("Cancelar", role: .cancel) {}
        } message: { claim in
            Text("Le avisamos a \(claim.user?.handle ?? "quien lo pidió") que no pudimos confirmar que \(claim.cafe.name) es suyo.")
        }
    }

    private func card(_ claim: Claim) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Button { app.append(.cafe(claim.cafe.id)) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(claim.cafe.name).font(AppFont.text(17, .bold)).foregroundStyle(Theme.ink)
                        let place = Format.dot(claim.cafe.address, claim.cafe.cityName)
                        if !place.isEmpty { Text(place).font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(2) }
                    }
                }
                .buttonStyle(.plain)
                Spacer()
                if let date = claim.created { Text(Format.shortAgo(date)).font(AppFont.text(12)).foregroundStyle(Theme.muted) }
            }
            if let user = claim.user {
                Button { if let name = user.username { app.append(.user(name)) } } label: {
                    HStack(spacing: 10) {
                        AvatarView(name: user.displayName ?? user.username, url: user.avatarUrl, size: 32)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(user.handle).font(AppFont.text(14, .bold)).foregroundStyle(Theme.ink)
                            if let email = user.email { Text(email).font(AppFont.text(12)).foregroundStyle(Theme.muted).lineLimit(1) }
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 6) {
                if let role = ClaimRole.title(claim.role) { AdminTag(text: role) }
                if let phone = claim.contactPhone, !phone.isEmpty {
                    if let tel = PlaceLinks.phone(phone) {
                        Link(destination: tel) { AdminTag(text: "☎ \(phone)", color: Theme.accent.opacity(0.18), ink: Theme.accent) }
                    } else {
                        AdminTag(text: phone)
                    }
                }
            }
            if let message = claim.message, !message.isEmpty {
                Text(message).font(AppFont.text(14)).foregroundStyle(Theme.body).fixedSize(horizontal: false, vertical: true)
            }
            if claim.claimStatus == .rejected, let reason = claim.rejectReason, !reason.isEmpty {
                Text("Motivo: \(reason)").font(AppFont.text(13)).foregroundStyle(Theme.muted)
            }
            if claim.claimStatus == .pending {
                HStack(spacing: 8) {
                    Button { rejectReason = ""; rejecting = claim } label: {
                        Text("Rechazar").font(AppFont.text(14, .bold)).foregroundStyle(Theme.danger)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(Theme.danger.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    Button { approving = claim } label: {
                        Text("Aprobar").font(AppFont.text(14, .bold)).foregroundStyle(Theme.onAccent)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(Theme.accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            } else if let status = claim.claimStatus {
                AdminTag(text: status.label)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(radius: 22)
    }

    private func load(more: Bool = false) async {
        if more && nextBefore == nil { return }
        do {
            let page = try await app.api.adminClaims(status, before: more ? nextBefore : nil)
            items = more ? items + page.items : page.items
            nextBefore = page.nextBefore
            error = nil
        } catch {
            if !more { self.error = error.localizedDescription }
        }
        loaded = true
    }

    private func review(_ claim: Claim, approve: Bool, reason: String? = nil) async {
        do {
            _ = try await app.api.reviewClaim(claim.id, approve: approve, reason: reason)
            withAnimation { items.removeAll { $0.id == claim.id } }
            app.publishes += 1
            app.notice = approve ? L("Aprobado: \(claim.user?.handle ?? "ya") administra \(claim.cafe.name).") : L("Reclamo rechazado.")
        } catch {
            app.notice = error.localizedDescription
        }
    }
}

// MARK: - Usuarios

struct AdminUsersView: View {
    @Environment(AppState.self) private var app
    @State private var query = ""
    @State private var items: [AdminUser] = []
    @State private var nextBefore: Int?
    @State private var loaded = false
    @State private var error: String?
    @State private var banning: AdminUser?
    @State private var deleting: AdminUser?
    @FocusState private var focused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: L("Usuarios"))
                PeopleSearchField(prompt: L("Buscar por nombre, @usuario o correo"), text: $query, focused: $focused)
                LazyVStack(spacing: 8) {
                    AdminListState(loaded: loaded, empty: items.isEmpty, error: error, emptyText: L("Nadie coincide con “\(query)”."))
                    ForEach(items) { user in
                        row(user)
                            .onAppear { if user == items.last { Task { await load(more: true) } } }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .scrollDismissesKeyboard(.interactively)
        .task(id: query) {
            if !query.isEmpty { try? await Task.sleep(for: .milliseconds(300)) }
            guard !Task.isCancelled else { return }
            await load()
        }
        .refreshable { await load() }
        .confirmationDialog("¿Banear a \(banning?.handle ?? "esta persona")?", isPresented: Binding(get: { banning != nil }, set: { if !$0 { banning = nil } }),
                            titleVisibility: .visible, presenting: banning) { user in
            Button("Banear", role: .destructive) { Task { await setBanned(user, true) } }
            Button("Cancelar", role: .cancel) {}
        } message: { _ in
            Text("No podrá entrar y su contenido deja de verse para todos. Puedes desbanear después.")
        }
        .confirmationDialog("¿Borrar la cuenta de \(deleting?.handle ?? "esta persona")?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { user in
            Button("Borrar cuenta", role: .destructive) { Task { await delete(user) } }
            Button("Cancelar", role: .cancel) {}
        } message: { _ in
            Text("Se borra su perfil, sus calificaciones, fotos y avisos. No se puede deshacer.")
        }
    }

    private func row(_ user: AdminUser) -> some View {
        HStack(spacing: 12) {
            AvatarView(name: user.displayName ?? user.username, url: user.avatarUrl, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(user.handle).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                    if user.isAdmin { AdminTag(text: L("Admin"), color: Theme.accent.opacity(0.18), ink: Theme.accent) }
                    if user.isBanned { AdminTag(text: L("Baneado"), color: Theme.danger.opacity(0.18), ink: Theme.danger) }
                }
                Text(Format.dot(user.displayName, user.email)).font(AppFont.text(12)).foregroundStyle(Theme.muted).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Menu {
                if let name = user.username {
                    Button("Ver perfil", systemImage: "person") { app.append(.user(name)) }
                    if !user.isAdmin && name != app.username {
                        if user.isBanned {
                            Button("Desbanear", systemImage: "checkmark.circle") { Task { await setBanned(user, false) } }
                        } else {
                            Button("Banear", systemImage: "nosign", role: .destructive) { banning = user }
                        }
                        Button("Borrar cuenta", systemImage: "trash", role: .destructive) { deleting = user }
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 36, height: 36)
                    .background(Theme.line.opacity(0.6), in: Circle())
                    .contentShape(Circle())
            }
            .menuOrder(.fixed)
            .accessibilityLabel("Acciones para \(user.handle)")
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func load(more: Bool = false) async {
        if more && nextBefore == nil { return }
        do {
            let page = try await app.api.adminUsers(q: query, before: more ? nextBefore : nil)
            items = more ? items + page.items : page.items
            nextBefore = page.nextBefore
            error = nil
        } catch is CancellationError {
            return
        } catch {
            if !more { self.error = error.localizedDescription }
        }
        loaded = true
    }

    private func setBanned(_ user: AdminUser, _ on: Bool) async {
        guard let name = user.username else { return }
        do {
            try await app.api.ban(name, on)
            if let i = items.firstIndex(of: user) {
                items[i].bannedAt = on ? ISO8601DateFormatter().string(from: .now) : nil
            }
            app.publishes += 1
            app.notice = on ? L("Baneaste a @\(name).") : L("Desbaneaste a @\(name).")
        } catch {
            app.notice = error.localizedDescription
        }
    }

    private func delete(_ user: AdminUser) async {
        guard let name = user.username else { return }
        do {
            try await app.api.adminDeleteUser(name)
            withAnimation { items.removeAll { $0.id == user.id } }
            app.publishes += 1
            app.notice = L("Borraste la cuenta de @\(name).")
        } catch {
            app.notice = error.localizedDescription
        }
    }
}

// MARK: - Lugares

struct AdminPlacesView: View {
    @Environment(AppState.self) private var app
    @State private var query = ""
    @State private var results: [Cafe] = []
    @State private var searched = false
    @State private var error: String?
    @State private var editing: Cafe?
    @State private var deleting: Cafe?
    @FocusState private var focused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: L("Lugares"))
                PeopleSearchField(prompt: L("Buscar un lugar por nombre"), text: $query, focused: $focused)
                LazyVStack(spacing: 8) {
                    if query.trimmingCharacters(in: .whitespaces).isEmpty {
                        Text("Escribe el nombre del lugar para editarlo o borrarlo.")
                            .font(AppFont.text(15)).foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity).padding(.top, 40)
                    } else {
                        AdminListState(loaded: searched, empty: results.isEmpty, error: error, emptyText: L("No hay lugares con “\(query)”."))
                    }
                    ForEach(results) { row($0) }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .scrollDismissesKeyboard(.interactively)
        .onAppear { if query.isEmpty { focused = true } }
        .task(id: SearchKey(q: query, publishes: app.publishes)) {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            await search()
        }
        .sheet(item: $editing) { cafe in
            EditCafeSheet(cafe: cafe, admin: true) { saved in
                if let i = results.firstIndex(where: { $0.id == saved.id }) { results[i] = saved }
            }
            .environment(app)
            .presentationDetents([.large])
            .presentationBackground(Theme.bg)
            .presentationCornerRadius(32)
        }
        .confirmationDialog("¿Borrar \(deleting?.name ?? "este lugar")?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { cafe in
            Button("Borrar lugar", role: .destructive) { Task { await delete(cafe) } }
            Button("Cancelar", role: .cancel) {}
        } message: { _ in
            Text("Se borra el lugar con todas sus calificaciones, bebidas y favoritos. No se puede deshacer.")
        }
    }

    private struct SearchKey: Hashable { let q: String; let publishes: Int }

    private func row(_ cafe: Cafe) -> some View {
        HStack(spacing: 8) {
            Button { app.append(.cafe(cafe.id)) } label: {
                CafeListRow(name: cafe.name, subtitle: Format.dot(cafe.address, cafe.cityName), rating: cafe.ratingAvg,
                            isNew: cafe.ratingAvg == nil, kind: cafe.kind)
            }
            .buttonStyle(.plain)
            Menu {
                Button("Ver lugar", systemImage: "mappin") { app.append(.cafe(cafe.id)) }
                Button("Editar", systemImage: "pencil") { editing = cafe }
                Button("Borrar lugar", systemImage: "trash", role: .destructive) { deleting = cafe }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 40, height: 40)
                    .background(Theme.card, in: Circle())
                    .contentShape(Circle())
            }
            .menuOrder(.fixed)
            .accessibilityLabel("Acciones para \(cafe.name)")
        }
    }

    private func search() async {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { results = []; searched = false; return }
        do {
            // Solo los que ya están en SpotMyBrew (los de Google no se editan).
            results = try await app.api.search(q, lat: nil, lng: nil).compactMap(\.cafe)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
        searched = true
    }

    private func delete(_ cafe: Cafe) async {
        do {
            try await app.api.adminDeleteCafe(cafe.id)
            withAnimation { results.removeAll { $0.id == cafe.id } }
            app.publishes += 1
            app.notice = L("Borraste \(cafe.name).")
        } catch {
            app.notice = error.localizedDescription
        }
    }
}
