import SwiftUI
import UIKit

// MARK: - Solicitudes para seguirte (v10)

/// "Solicitudes": quién pidió seguir tu cuenta privada, con Aceptar / Rechazar en cada fila.
struct FollowRequestsView: View {
    @Environment(AppState.self) private var app
    @State private var items: [FollowRequest] = []
    @State private var nextBefore: Int?
    @State private var loaded = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: L("Solicitudes"))
                LazyVStack(spacing: 0) {
                    if let error { Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger) }
                    if !loaded && error == nil { ProgressView().frame(maxWidth: .infinity).padding() }
                    if loaded && items.isEmpty && error == nil {
                        EmptyNote(icon: "person.badge.clock", text: L("No tienes solicitudes pendientes."))
                    }
                    ForEach(items) { request in
                        FollowRequestRow(request: request)
                            .onAppear { if request == items.last { Task { await load(more: true) } } }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .refreshable { await load() }
        .task { if !loaded { await load() } }
    }

    private func load(more: Bool = false) async {
        if more && nextBefore == nil { return }
        do {
            let page = try await app.api.followRequests(before: more ? nextBefore : nil)
            items = more ? items + page.items.filter { r in !items.contains { $0.id == r.id } } : page.items
            nextBefore = page.nextBefore
            if !more && nextBefore == nil { app.pendingFollowRequests = items.count }
            error = nil
        } catch {
            if !more { self.error = L("No pudimos cargar tus solicitudes.") }
        }
        loaded = true
    }
}

/// Fila de solicitud: avatar, nombre (abre su perfil) y Aceptar / Rechazar.
struct FollowRequestRow: View {
    @Environment(AppState.self) private var app
    let request: FollowRequest

    var body: some View {
        let user = request.user
        HStack(spacing: 12) {
            Button {
                if let name = user.username { app.append(.user(name)) }
            } label: {
                HStack(spacing: 12) {
                    AvatarView(name: user.displayName ?? user.username, url: user.avatarUrl, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(user.displayName ?? user.handle).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                            if user.isPrivate { PrivateBadge() }
                        }
                        Text(user.handle).font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            FollowRequestActions(requestId: request.id, user: user)
        }
        .padding(.vertical, 8)
    }
}

/// Cómo quedó una solicitud que contestaste en esta sesión (id de la solicitud → respuesta).
enum FollowRequestAnswer: Equatable { case accepted, declined }

extension AppState {
    /// Aceptar o rechazar con cambio inmediato; si el API falla se avisa y se puede volver a intentar.
    func answer(followRequest id: Int, user: User, approve: Bool) async -> Bool {
        do {
            try await api.answerFollowRequest(id, approve: approve)
            pendingFollowRequests = max(0, pendingFollowRequests - 1)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            return true
        } catch {
            notice = approve ? L("No pudimos aceptar a \(user.handle).") : L("No pudimos rechazar a \(user.handle).")
            return false
        }
    }
}

/// "Aceptar" (naranja) · "Rechazar" (contorno). Ya contestada: "Seguir también" si la aceptaste, o "Rechazada".
struct FollowRequestActions: View {
    @Environment(AppState.self) private var app
    let requestId: Int?
    let user: User
    @State private var answer: FollowRequestAnswer?
    @State private var busy = false

    var body: some View {
        HStack(spacing: 6) {
            switch answer {
            case .accepted:
                FollowButton(user: user, followBack: true, compact: true)
            case .declined:
                Text("Rechazada").font(AppFont.text(13, .semibold)).foregroundStyle(Theme.muted)
            case nil:
                Button(L("Aceptar")) { Task { await reply(true) } }
                    .font(AppFont.text(13, .bold))
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 12).frame(minHeight: 34)
                    .background(Theme.accent, in: Capsule())
                Button(L("Rechazar")) { Task { await reply(false) } }
                    .font(AppFont.text(13, .bold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 12).frame(minHeight: 34)
                    .overlay(Capsule().stroke(Theme.line, lineWidth: 1.5))
            }
        }
        .buttonStyle(.plain)
        .fixedSize()
        .disabled(busy || requestId == nil)
        .animation(.snappy(duration: 0.2), value: answer)
    }

    private func reply(_ approve: Bool) async {
        guard let requestId else { return }
        busy = true
        defer { busy = false }
        if await app.answer(followRequest: requestId, user: user, approve: approve) {
            answer = approve ? .accepted : .declined
        }
    }
}

/// "Solicitudes (N)" arriba de los avisos.
struct FollowRequestsEntry: View {
    let count: Int

    var body: some View {
        NavigationLink(value: Route.followRequests) {
            HStack(spacing: 12) {
                Image(systemName: "person.badge.clock.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 40, height: 40)
                    .background(Theme.accent, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(PrivacyCopy.requestsEntry(count)).font(AppFont.text(16, .bold)).foregroundStyle(Theme.ink)
                    Text("Aprueba o rechaza quién puede ver tus posts").font(AppFont.text(13)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.faint)
            }
            .rowStyle()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Cuentas bloqueadas (v10)

/// Configuración › Privacidad › Cuentas bloqueadas: la lista con "Desbloquear".
struct BlockedAccountsView: View {
    @Environment(AppState.self) private var app
    @State private var items: [BlockedAccount] = []
    @State private var nextBefore: Int?
    @State private var loaded = false
    @State private var error: String?
    /// Filas que se están desbloqueando (al terminar se quitan de la lista).
    @State private var busy: Set<Int> = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: L("Cuentas bloqueadas"))
                Text("No pueden ver tu perfil ni escribirte, y no ves lo que publican. No les avisamos cuando las bloqueas o desbloqueas.")
                    .font(AppFont.text(14)).lineSpacing(14 * 0.2).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                LazyVStack(spacing: 0) {
                    if let error { Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger) }
                    if !loaded && error == nil { ProgressView().frame(maxWidth: .infinity).padding() }
                    if loaded && items.isEmpty && error == nil {
                        EmptyNote(icon: "hand.raised", text: L("No has bloqueado a nadie."))
                    }
                    ForEach(items) { item in
                        row(item)
                            .onAppear { if item == items.last { Task { await load(more: true) } } }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .refreshable { await load() }
        .task { if !loaded { await load() } }
    }

    private func row(_ item: BlockedAccount) -> some View {
        let user = item.user
        return HStack(spacing: 12) {
            AvatarView(name: user.displayName ?? user.username, url: user.avatarUrl, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(user.displayName ?? user.handle).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(user.handle).font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button(L("Desbloquear")) { Task { await unblock(user) } }
                .font(AppFont.text(13, .bold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 12).frame(minHeight: 34)
                .overlay(Capsule().stroke(Theme.line, lineWidth: 1.5))
                .buttonStyle(.plain)
                .fixedSize()
                .disabled(busy.contains(user.id))
                .accessibilityLabel(L("Desbloquear a \(user.handle)"))
        }
        .padding(.vertical, 8)
    }

    private func load(more: Bool = false) async {
        if more && nextBefore == nil { return }
        do {
            let page = try await app.api.blocks(before: more ? nextBefore : nil)
            items = more ? items + page.items.filter { b in !items.contains { $0.id == b.id } } : page.items
            nextBefore = page.nextBefore
            error = nil
        } catch {
            if !more { self.error = L("No pudimos cargar tus cuentas bloqueadas.") }
        }
        loaded = true
    }

    private func unblock(_ user: User) async {
        guard let name = user.username else { return }
        busy.insert(user.id)
        defer { busy.remove(user.id) }
        do {
            _ = try await app.api.block(name, false)
            withAnimation(.snappy) { items.removeAll { $0.id == user.id } }
            // El feed y los lugares vuelven a traer lo suyo.
            app.publishes += 1
            app.notice = L("Desbloqueaste a @\(name).")
        } catch {
            app.notice = L("No pudimos desbloquear a @\(name).")
        }
    }
}

/// Estado vacío chico: ícono en círculo y una línea.
struct EmptyNote: View {
    let icon: String
    let text: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 52, height: 52)
                .background(Theme.card, in: Circle())
            Text(text).font(AppFont.text(15)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }
}

// MARK: - Configuración › Privacidad (v10)

/// "Cuenta privada" (PATCH /v1/me) y la fila "Cuentas bloqueadas".
struct PrivateAccountSection: View {
    @Environment(AppState.self) private var app
    @State private var saving = false
    @State private var confirmingPublic = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding(get: { app.isPrivate }, set: { on in
                if !on && app.pendingFollowRequests > 0 { confirmingPublic = true } else { Task { await save(on) } }
            })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Cuenta privada").font(AppFont.text(16, .semibold)).foregroundStyle(Theme.ink)
                    Text(PrivacyCopy.privateDetail).font(AppFont.text(13)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Theme.accent)
            .disabled(saving)
            .rowStyle()

            if app.isPrivate && app.pendingFollowRequests > 0 {
                FollowRequestsEntry(count: app.pendingFollowRequests)
            }

            NavigationLink(value: Route.blockedAccounts) {
                HStack(spacing: 12) {
                    Image(systemName: "hand.raised").font(.system(size: 17)).foregroundStyle(Theme.muted).frame(width: 24)
                    Text("Cuentas bloqueadas").font(AppFont.text(16, .semibold)).foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.faint)
                }
                .rowStyle()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .confirmationDialog(L("¿Hacer pública tu cuenta?"), isPresented: $confirmingPublic, titleVisibility: .visible) {
            Button(L("Hacer pública")) { Task { await save(false) } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text(PrivacyCopy.approveAll(app.pendingFollowRequests))
        }
    }

    private func save(_ on: Bool) async {
        let was = app.isPrivate
        app.isPrivate = on
        saving = true
        defer { saving = false }
        do {
            let me = try await app.api.setPrivate(on)
            app.isPrivate = me.private ?? on
            // Al volverla pública el API aprueba las pendientes.
            if !on { app.pendingFollowRequests = me.pendingFollowRequests ?? 0 }
            app.publishes += 1
        } catch {
            app.isPrivate = was
            app.notice = (error as? APIError)?.message ?? L("No se pudo guardar el cambio.")
        }
    }
}
