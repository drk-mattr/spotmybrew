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

/// Comentarios de una calificación: lista, más viejos, publicar y borrar. Lo usan la hoja de comentarios y
/// la pantalla de la calificación.
@Observable
@MainActor
final class CommentThread {
    let checkinId: Int
    /// El check-in si se conoce (para el conteo de la tarjeta).
    var checkin: Checkin?
    var items: [Comment] = []
    var olderBefore: Int?
    var loaded = false
    var loadingOlder = false
    var error: String?
    var draft = ""
    var sending = false
    var sendError: String?
    /// nil = no sabemos (llegó de un push): se muestra la caja y el API decide.
    var enabled: Bool?
    /// v12: comentario tuyo que estás editando; la caja trae su texto y `unsent` guarda lo que ibas escribiendo.
    private(set) var editing: Comment?
    @ObservationIgnored private var unsent = ""
    /// Comentario por borrar (confirmación).
    var deleting: Comment?
    /// La ruta de este check-in no existe (404 del API): ya no está disponible.
    var gone = false

    static let limit = 500

    init(checkinId: Int, checkin: Checkin? = nil) {
        self.checkinId = checkinId
        self.checkin = checkin
        enabled = checkin?.commentsEnabled
    }

    var canSend: Bool { !sending && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func load(api: APIClient) async {
        do {
            let page = try await api.comments(checkinId)
            items = page.items
            olderBefore = page.nextBefore
            error = nil
        } catch {
            if let api = error as? APIError, api.status == 404, !api.routeMissing { gone = true }
            self.error = L("No pudimos cargar los comentarios.")
        }
        loaded = true
    }

    func loadOlder(_ app: AppState) async {
        guard let before = olderBefore, !loadingOlder else { return }
        loadingOlder = true
        defer { loadingOlder = false }
        do {
            let page = try await app.api.comments(checkinId, before: before)
            let seen = Set(items.map(\.id))
            items = page.items.filter { !seen.contains($0.id) } + items
            olderBefore = page.nextBefore
        } catch {
            app.notice = L("No pudimos cargar los comentarios.")
        }
    }

    func startEditing(_ comment: Comment) {
        if editing == nil { unsent = draft }
        editing = comment
        draft = comment.body
        sendError = nil
    }

    func cancelEditing() {
        guard editing != nil else { return }
        editing = nil
        draft = unsent
        unsent = ""
        sendError = nil
    }

    /// true si se publicó (o se guardó el que estabas editando).
    @discardableResult
    func send(_ app: AppState) async -> Bool {
        let body = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return false }
        sending = true
        sendError = nil
        defer { sending = false }
        if let editing { return await save(editing, body: body, app) }
        do {
            let comment = try await app.api.addComment(checkinId, body: body)
            draft = ""
            items.append(comment)
            bumpCount(+1, app)
            enabled = true
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            return true
        } catch let error as APIError where error.status == 422 {
            // El autor los apagó o hay bloqueo: el API dice por qué (en tu idioma).
            sendError = error.message
        } catch {
            sendError = L("No se pudo publicar tu comentario.")
        }
        return false
    }

    private func save(_ comment: Comment, body: String, _ app: AppState) async -> Bool {
        do {
            let saved = body == comment.body ? comment : try await app.api.editComment(comment.id, body: body)
            if let i = items.firstIndex(where: { $0.id == comment.id }) { items[i] = saved }
            cancelEditing()
            return true
        } catch {
            sendError = (error as? APIError)?.message ?? L("No se pudo guardar tu comentario.")
            return false
        }
    }

    func delete(_ comment: Comment, _ app: AppState) async {
        deleting = nil
        if editing?.id == comment.id { cancelEditing() }
        do {
            try await app.api.deleteComment(comment.id)
            withAnimation { items.removeAll { $0.id == comment.id } }
            bumpCount(-1, app)
        } catch {
            app.notice = (error as? APIError)?.message ?? L("No se pudo borrar el comentario.")
        }
    }

    private func bumpCount(_ delta: Int, _ app: AppState) {
        let base = app.social.commentCounts[checkinId] ?? checkin?.commentsCount ?? items.count - max(delta, 0)
        app.social.commentCounts[checkinId] = max(0, base + delta)
    }
}

/// Hoja de comentarios de una calificación: lista (más viejos arriba), caja para escribir si están
/// habilitados, borrar (si `can_delete`) y reportar.
struct CommentsSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let target: CommentsTarget
    @State private var path = NavigationPath()
    @State private var thread: CommentThread
    @State private var reporting: ReportTarget?

    init(target: CommentsTarget) {
        self.target = target
        _thread = State(initialValue: CommentThread(checkinId: target.checkinId, checkin: target.checkin))
    }

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                header
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            if let checkin = target.checkin { summary(checkin) }
                            CommentList(thread: thread) { reporting = .comment($0) }
                            Color.clear.frame(height: 1).id("bottom")
                        }
                        .padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 16)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: thread.items.last?.id) { old, new in
                        // Al publicar (o al cargar la primera vez) se baja al más nuevo.
                        guard new != nil, !thread.loadingOlder else { return }
                        withAnimation(old == nil ? nil : .easeOut) { proxy.scrollTo("bottom", anchor: .bottom) }
                    }
                }
                CommentFooter(thread: thread, mine: target.checkin.map(app.isMine) ?? false)
            }
            .background(Theme.bg.ignoresSafeArea())
            .appDestinations()
        }
        .environment(\.openRoute) { path.append($0) }
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        .task { if !thread.loaded { await thread.load(api: app.api) } }
        .sheet(item: $reporting) { target in
            ReportSheet(target: target)
                .environment(app)
                .presentationDetents([.large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
        .commentDeleteConfirmation(thread)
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
}

extension View {
    /// "¿Borrar este comentario?" para el comentario en `thread.deleting`.
    func commentDeleteConfirmation(_ thread: CommentThread) -> some View {
        modifier(CommentDeleteConfirmation(thread: thread))
    }
}

private struct CommentDeleteConfirmation: ViewModifier {
    @Environment(AppState.self) private var app
    let thread: CommentThread

    func body(content: Content) -> some View {
        content.confirmationDialog("¿Borrar este comentario?", isPresented: Binding(get: { thread.deleting != nil }, set: { if !$0 { thread.deleting = nil } }), titleVisibility: .visible) {
            Button("Borrar", role: .destructive) {
                if let comment = thread.deleting { Task { await thread.delete(comment, app) } }
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("No se puede deshacer.")
        }
    }
}

/// "Ver comentarios anteriores", estados (cargando, error, vacío) y los comentarios.
struct CommentList: View {
    @Environment(AppState.self) private var app
    let thread: CommentThread
    let report: (Comment) -> Void

    var body: some View {
        if thread.olderBefore != nil {
            Button { Task { await thread.loadOlder(app) } } label: {
                HStack(spacing: 8) {
                    if thread.loadingOlder { ProgressView().controlSize(.small) }
                    Text("Ver comentarios anteriores").font(AppFont.text(14, .semibold))
                }
                .foregroundStyle(Theme.accent)
                .frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(.plain)
            .disabled(thread.loadingOlder)
        }
        if let error = thread.error { Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger) }
        if !thread.loaded && thread.error == nil { ProgressView().frame(maxWidth: .infinity).padding(.top, 40) }
        if thread.loaded && thread.items.isEmpty && thread.error == nil && thread.enabled != false {
            Text("Todavía no hay comentarios. ¡Sé el primero!")
                .font(AppFont.text(15)).foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity).multilineTextAlignment(.center)
                .padding(.top, 32)
        }
        ForEach(thread.items) { comment in
            CommentRow(comment: comment, report: { report(comment) }, edit: { thread.startEditing(comment) }, delete: { thread.deleting = comment })
                .id(comment.id)
        }
    }
}

/// Un comentario: foto y @usuario (abren su perfil), hace cuánto, texto y ⋯ (reportar / borrar).
struct CommentRow: View {
    @Environment(AppState.self) private var app
    let comment: Comment
    let report: () -> Void
    let edit: () -> Void
    let delete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            userLink {
                AvatarView(name: comment.user.displayName ?? comment.user.username, url: comment.user.avatarUrl, size: 34)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    userLink {
                        Text(comment.user.username.map { "@\($0)" } ?? L("Alguien"))
                            .font(AppFont.text(14, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                    }
                    Text(Format.shortAgo(comment.createdAt)).font(AppFont.text(12)).foregroundStyle(Theme.muted)
                        .lineLimit(1).fixedSize()
                    if comment.editedAt != nil { EditedLabel() }
                }
                TranslatableText(text: comment.body, mentions: comment.mentions, enabled: !mine) {
                    $0.font(AppFont.text(15)).lineSpacing(15 * 0.15).foregroundStyle(Theme.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            menu
        }
        .accessibilityElement(children: .contain)
    }

    private var mine: Bool { comment.user.id == app.userId || (comment.user.username != nil && comment.user.username == app.username) }

    @ViewBuilder
    private func userLink<Label: View>(@ViewBuilder _ label: () -> Label) -> some View {
        if let name = comment.user.username {
            NavigationLink(value: Route.user(name)) { label() }.buttonStyle(.plain)
        } else {
            label()
        }
    }

    @ViewBuilder
    private var menu: some View {
        let canReport = app.signedIn && !mine
        if canReport || comment.canDelete == true || comment.canEdit == true {
            Menu {
                if canReport {
                    Button("Reportar", systemImage: "flag") { report() }
                }
                if comment.canEdit == true {
                    Button("Editar", systemImage: "pencil") { edit() }
                }
                if comment.canDelete == true {
                    Button("Borrar", systemImage: "trash", role: .destructive) { delete() }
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
}

/// Abajo: la caja para escribir o "Los comentarios están desactivados".
struct CommentFooter: View {
    @Environment(AppState.self) private var app
    @Bindable var thread: CommentThread
    /// El check-in es mío (para decir dónde se activan).
    var mine = false
    var focused: FocusState<Bool>.Binding? = nil
    var onSent: () -> Void = {}
    @FocusState private var ownFocus: Bool

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Theme.line).frame(height: 1)
            // Lo tuyo se puede corregir aunque ya no se acepten comentarios nuevos.
            if thread.enabled == false, thread.editing == nil {
                VStack(spacing: 4) {
                    Text("Los comentarios están desactivados")
                        .font(AppFont.text(14, .semibold)).foregroundStyle(Theme.muted)
                    if mine {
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
            MentionSuggestionsBar(text: $thread.draft)
            if thread.editing != nil {
                HStack(spacing: 8) {
                    Image(systemName: "pencil").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.accent)
                    Text("Editando tu comentario").font(AppFont.text(13, .semibold)).foregroundStyle(Theme.muted)
                    Spacer(minLength: 0)
                    Button("Cancelar") { thread.cancelEditing() }
                        .font(AppFont.text(13, .bold)).foregroundStyle(Theme.accent)
                        .buttonStyle(.plain)
                        .frame(minHeight: 32)
                }
            }
            if let sendError = thread.sendError {
                Text(sendError).font(AppFont.text(13)).foregroundStyle(Theme.danger)
            }
            HStack(alignment: .bottom, spacing: 10) {
                field
                Button { Task { if await thread.send(app) { onSent() } } } label: {
                    Group {
                        if thread.sending { ProgressView().tint(Theme.onAccent) } else { Image(systemName: thread.editing == nil ? "arrow.up" : "checkmark").font(.system(size: 17, weight: .bold)) }
                    }
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 46, height: 46)
                    .background(thread.canSend ? Theme.accent : Theme.accent.opacity(0.35), in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(!thread.canSend)
                .accessibilityLabel(thread.editing == nil ? "Publicar comentario" : "Guardar comentario")
            }
            if thread.draft.count > CommentThread.limit - 50 {
                Text("\(thread.draft.count)/\(CommentThread.limit)").font(AppFont.text(12)).foregroundStyle(Theme.faint)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 10)
    }

    @ViewBuilder
    private var field: some View {
        let base = TextField("", text: $thread.draft, prompt: Text("Escribe un comentario…").foregroundStyle(Theme.faint), axis: .vertical)
            .lineLimit(1...5)
        Group {
            base.focused(focused ?? $ownFocus)
        }
        // Al tocar "Editar": el teclado abierto en la caja.
        .onChange(of: thread.editing?.id, initial: true) { _, id in if id != nil { (focused ?? $ownFocus).wrappedValue = true } }
        .font(AppFont.text(16))
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Theme.line, lineWidth: 1))
        .onChange(of: thread.draft) { _, new in if new.count > CommentThread.limit { thread.draft = String(new.prefix(CommentThread.limit)) } }
        .accessibilityLabel("Escribe un comentario…")
    }
}

// MARK: - Acciones de la tarjeta

private struct ShowCommentsKey: EnvironmentKey {
    static let defaultValue: ((Checkin) -> Void)? = nil
}

extension EnvironmentValues {
    /// En la pantalla de la calificación la burbuja baja a los comentarios en vez de abrir la hoja.
    var showComments: ((Checkin) -> Void)? {
        get { self[ShowCommentsKey.self] }
        set { self[ShowCommentsKey.self] = newValue }
    }
}

/// Burbuja con el número de comentarios; abre la hoja.
struct CommentButton: View {
    @Environment(AppState.self) private var app
    @Environment(\.showComments) private var showComments
    let checkin: Checkin
    var size: CGFloat = 20

    var body: some View {
        let count = app.social.commentCount(checkin)
        Button { if let showComments { showComments(checkin) } else { app.comments = CommentsTarget(checkin) } } label: {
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

/// "↻ @ana reposteó": `classic` = dentro de la tarjeta como antes de 1.5.0 (Inicio); si no, arriba y fuera
/// de ella, con el ícono en color y "Reposteaste" si es tuyo (Posts del perfil).
struct RepostBanner: View {
    @Environment(AppState.self) private var app
    let user: CheckinUser
    var classic = false

    var body: some View {
        let mine = !classic && user.username != nil && user.username == app.username
        let label = HStack(spacing: 6) {
            Image(systemName: "arrow.2.squarepath").font(.system(size: 12, weight: .bold))
                .foregroundStyle(classic ? Theme.muted : Theme.repost)
            Text(mine ? L("Reposteaste") : L("@\(user.username ?? "") reposteó")).font(AppFont.text(13, .semibold)).lineLimit(1)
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
