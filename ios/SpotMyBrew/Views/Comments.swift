import SwiftUI
import UIKit

/// Qué hoja de comentarios abrir. Desde un push solo llega el id; desde una tarjeta, el check-in completo.
struct CommentsTarget: Identifiable, Hashable {
    let checkinId: Int
    var checkin: Checkin?

    var id: Int { checkinId }

    init(checkinId: Int, checkin: Checkin? = nil) {
        self.checkinId = checkinId
        self.checkin = checkin
    }

    init(_ checkin: Checkin) { self.init(checkinId: checkin.id, checkin: checkin) }
}

/// Hoja de comentarios de una calificación: lista (más viejos arriba), caja para escribir si están
/// habilitados, borrar (si `can_delete`) y reportar.
struct CommentsSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let target: CommentsTarget
    @State private var path = NavigationPath()
    @State private var items: [Comment] = []
    @State private var olderBefore: Int?
    @State private var loaded = false
    @State private var loadingOlder = false
    @State private var error: String?
    @State private var draft = ""
    @State private var sending = false
    @State private var sendError: String?
    /// nil = no sabemos (llegó de un push): se muestra la caja y el API decide.
    @State private var enabled: Bool?
    @State private var reporting: ReportTarget?
    @State private var deleting: Comment?
    @FocusState private var composerFocused: Bool

    private static let limit = 500

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                header
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            if let checkin = target.checkin { summary(checkin) }
                            if olderBefore != nil {
                                Button { Task { await loadOlder() } } label: {
                                    HStack(spacing: 8) {
                                        if loadingOlder { ProgressView().controlSize(.small) }
                                        Text("Ver comentarios anteriores").font(AppFont.text(14, .semibold))
                                    }
                                    .foregroundStyle(Theme.accent)
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                }
                                .buttonStyle(.plain)
                                .disabled(loadingOlder)
                            }
                            if let error { Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger) }
                            if !loaded && error == nil { ProgressView().frame(maxWidth: .infinity).padding(.top, 40) }
                            if loaded && items.isEmpty && error == nil && enabled != false {
                                Text("Todavía no hay comentarios. ¡Sé el primero!")
                                    .font(AppFont.text(15)).foregroundStyle(Theme.muted)
                                    .frame(maxWidth: .infinity).multilineTextAlignment(.center)
                                    .padding(.top, 32)
                            }
                            ForEach(items) { comment in
                                row(comment).id(comment.id)
                            }
                            Color.clear.frame(height: 1).id("bottom")
                        }
                        .padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 16)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: items.last?.id) { old, new in
                        // Al publicar (o al cargar la primera vez) se baja al más nuevo.
                        guard new != nil, !loadingOlder else { return }
                        withAnimation(old == nil ? nil : .easeOut) { proxy.scrollTo("bottom", anchor: .bottom) }
                    }
                }
                footer
            }
            .background(Theme.bg.ignoresSafeArea())
            .appDestinations()
        }
        .environment(\.openRoute) { path.append($0) }
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        .task {
            if enabled == nil { enabled = target.checkin?.commentsEnabled }
            if !loaded { await load() }
        }
        .sheet(item: $reporting) { target in
            ReportSheet(target: target)
                .environment(app)
                .presentationDetents([.large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
        .confirmationDialog("¿Borrar este comentario?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            Button("Borrar", role: .destructive) {
                if let comment = deleting { Task { await delete(comment) } }
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("No se puede deshacer.")
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            Text("Comentarios").display(26, tracking: -0.03, lineHeight: 1.05)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            CircleIconButton(icon: .close, label: L("Cerrar")) { dismiss() }
        }
        .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 12)
    }

    /// Resumen del post arriba: quién, dónde y cuánto.
    private func summary(_ checkin: Checkin) -> some View {
        HStack(spacing: 12) {
            AvatarView(name: checkin.user.displayName ?? checkin.user.username, url: checkin.user.avatarUrl, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(checkin.user.username.map { "@\($0)" } ?? L("Alguien"))
                    .font(AppFont.text(14, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(Format.dot(checkin.drink, checkin.cafe.name))
                    .font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("★ \(Format.rating(checkin.rating))").font(AppFont.text(14, .bold)).foregroundStyle(Theme.star)
        }
        .rowStyle()
    }

    private func row(_ comment: Comment) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Button { openUser(comment) } label: {
                AvatarView(name: comment.user.displayName ?? comment.user.username, url: comment.user.avatarUrl, size: 34)
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Button { openUser(comment) } label: {
                        Text(comment.user.username.map { "@\($0)" } ?? L("Alguien"))
                            .font(AppFont.text(14, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                    }
                    .buttonStyle(.plain)
                    Text(Format.shortAgo(comment.createdAt)).font(AppFont.text(12)).foregroundStyle(Theme.muted)
                        .lineLimit(1).fixedSize()
                }
                Text(comment.body)
                    .font(AppFont.text(15)).lineSpacing(15 * 0.15).foregroundStyle(Theme.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            menu(comment)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func menu(_ comment: Comment) -> some View {
        let mine = comment.user.id == app.userId || (comment.user.username != nil && comment.user.username == app.username)
        let canReport = app.signedIn && !mine
        if canReport || comment.canDelete == true {
            Menu {
                if canReport {
                    Button("Reportar", systemImage: "flag") { reporting = .comment(comment) }
                }
                if comment.canDelete == true {
                    Button("Borrar", systemImage: "trash", role: .destructive) { deleting = comment }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .menuOrder(.fixed)
            .accessibilityLabel("Más opciones")
        }
    }

    @ViewBuilder
    private var footer: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Theme.line).frame(height: 1)
            if enabled == false {
                VStack(spacing: 4) {
                    Text("Los comentarios están desactivados")
                        .font(AppFont.text(14, .semibold)).foregroundStyle(Theme.muted)
                    if let checkin = target.checkin, app.isMine(checkin) {
                        Text("Actívalos en Perfil › Configuración › Privacidad.")
                            .font(AppFont.text(12)).foregroundStyle(Theme.faint)
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 20).padding(.vertical, 16)
            } else if app.signedIn {
                composer
            }
        }
        .background(Theme.bg)
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let sendError {
                Text(sendError).font(AppFont.text(13)).foregroundStyle(Theme.danger)
            }
            HStack(alignment: .bottom, spacing: 10) {
                TextField("", text: $draft, prompt: Text("Escribe un comentario…").foregroundStyle(Theme.faint), axis: .vertical)
                    .lineLimit(1...5)
                    .focused($composerFocused)
                    .font(AppFont.text(16))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Theme.line, lineWidth: 1))
                    .onChange(of: draft) { _, new in if new.count > Self.limit { draft = String(new.prefix(Self.limit)) } }
                    .accessibilityLabel("Escribe un comentario…")
                Button { Task { await send() } } label: {
                    Group {
                        if sending { ProgressView().tint(Theme.onAccent) } else { Image(systemName: "arrow.up").font(.system(size: 17, weight: .bold)) }
                    }
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 46, height: 46)
                    .background(canSend ? Theme.accent : Theme.accent.opacity(0.35), in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(!canSend)
                .accessibilityLabel("Publicar comentario")
            }
            if draft.count > Self.limit - 50 {
                Text("\(draft.count)/\(Self.limit)").font(AppFont.text(12)).foregroundStyle(Theme.faint)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 10)
    }

    private var canSend: Bool { !sending && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func openUser(_ comment: Comment) {
        guard let name = comment.user.username else { return }
        path.append(Route.user(name))
    }

    // MARK: Datos

    private func load() async {
        do {
            let page = try await app.api.comments(target.checkinId)
            items = page.items
            olderBefore = page.nextBefore
            error = nil
        } catch {
            self.error = L("No pudimos cargar los comentarios.")
        }
        loaded = true
    }

    private func loadOlder() async {
        guard let before = olderBefore, !loadingOlder else { return }
        loadingOlder = true
        defer { loadingOlder = false }
        do {
            let page = try await app.api.comments(target.checkinId, before: before)
            let seen = Set(items.map(\.id))
            items = page.items.filter { !seen.contains($0.id) } + items
            olderBefore = page.nextBefore
        } catch {
            app.notice = L("No pudimos cargar los comentarios.")
        }
    }

    private func send() async {
        let body = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return }
        sending = true
        sendError = nil
        defer { sending = false }
        do {
            let comment = try await app.api.addComment(target.checkinId, body: body)
            draft = ""
            items.append(comment)
            bumpCount(+1)
            enabled = true
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } catch let error as APIError where error.status == 422 {
            // El autor los apagó o hay bloqueo: el API dice por qué (en tu idioma).
            sendError = error.message
        } catch {
            sendError = L("No se pudo publicar tu comentario.")
        }
    }

    private func delete(_ comment: Comment) async {
        deleting = nil
        do {
            try await app.api.deleteComment(comment.id)
            withAnimation { items.removeAll { $0.id == comment.id } }
            bumpCount(-1)
        } catch {
            app.notice = (error as? APIError)?.message ?? L("No se pudo borrar el comentario.")
        }
    }

    private func bumpCount(_ delta: Int) {
        let base = app.social.commentCounts[target.checkinId] ?? target.checkin?.commentsCount ?? items.count - max(delta, 0)
        app.social.commentCounts[target.checkinId] = max(0, base + delta)
    }
}

// MARK: - Acciones de la tarjeta

/// Burbuja con el número de comentarios; abre la hoja.
struct CommentButton: View {
    @Environment(AppState.self) private var app
    let checkin: Checkin
    var size: CGFloat = 20

    var body: some View {
        let count = app.social.commentCount(checkin)
        Button { app.comments = CommentsTarget(checkin) } label: {
            HStack(spacing: 5) {
                Image(systemName: "bubble.right")
                    .font(.system(size: size * 0.92, weight: .semibold))
                if count > 0 {
                    Text("\(count)").font(AppFont.text(size * 0.78, .bold)).monospacedDigit()
                }
            }
            .foregroundStyle(Theme.muted)
            .padding(.horizontal, 8)
            .frame(minWidth: size + 18, minHeight: size + 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Comentarios")
        .accessibilityValue("\(count)")
    }
}

/// Repostear (compartir con tus seguidores). No aparece en lo tuyo.
struct RepostButton: View {
    @Environment(AppState.self) private var app
    let checkin: Checkin
    var size: CGFloat = 20

    var body: some View {
        let state = app.social.repost(checkin)
        Button { Task { await app.toggleRepost(checkin) } } label: {
            HStack(spacing: 5) {
                Image(systemName: "arrow.2.squarepath")
                    .font(.system(size: size * 0.92, weight: .semibold))
                    .symbolEffect(.bounce, value: state.reposted)
                if state.count > 0 {
                    Text("\(state.count)").font(AppFont.text(size * 0.78, .bold)).monospacedDigit()
                        .contentTransition(.numericText(value: Double(state.count)))
                }
            }
            .foregroundStyle(state.reposted ? Theme.repost : Theme.muted)
            .padding(.horizontal, 8)
            .frame(minWidth: size + 18, minHeight: size + 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: state)
        .accessibilityLabel(state.reposted ? "Quitar repost" : "Repostear")
        .accessibilityValue("\(state.count)")
    }
}

/// "↻ @ana reposteó" arriba de la tarjeta.
struct RepostBanner: View {
    let user: CheckinUser

    var body: some View {
        let label = HStack(spacing: 6) {
            Image(systemName: "arrow.2.squarepath").font(.system(size: 12, weight: .bold))
            Text("@\(user.username ?? "") reposteó").font(AppFont.text(13, .semibold)).lineLimit(1)
        }
        .foregroundStyle(Theme.muted)
        if let name = user.username {
            NavigationLink(value: Route.user(name)) { label }
                .buttonStyle(.plain)
                .accessibilityHint("Abre su perfil")
        } else {
            label
        }
    }
}
