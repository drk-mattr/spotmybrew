import SwiftUI
import UIKit

/// Una calificación sola (desde un push o un aviso): la tarjeta arriba y sus comentarios abajo, con la caja
/// para escribir si el autor los tiene habilitados. `GET /v1/checkins/:id`; si ya no existe, un aviso amable.
struct CheckinDetailView: View {
    @Environment(AppState.self) private var app
    let link: CheckinLink
    @State private var state: LoadState = .loading
    @State private var thread: CommentThread
    @State private var scrolledToComments = false
    @FocusState private var composerFocused: Bool
    /// Teclado (coordenadas de pantalla) y el borde de abajo de esta pantalla: las pestañas ignoran el teclado,
    /// así que la caja se sube a mano para que no quede tapada.
    @State private var keyboard: CGRect = .zero
    @State private var bottomEdge: CGFloat = 0

    enum LoadState: Equatable {
        case loading
        case loaded(Checkin)
        /// 404 del API: se borró, hay bloqueo o su autor fue baneado.
        case gone
        /// El API todavía no tiene `GET /v1/checkins/:id`: como antes (el lugar del aviso o los comentarios).
        case fallback
        case failed(String)
    }

    /// Qué hacer con el resultado de `GET /v1/checkins/:id`.
    static func state(for result: Result<Checkin, Error>) -> LoadState {
        switch result {
        case .success(let checkin): return .loaded(checkin)
        case .failure(let error as APIError) where error.status == 404:
            return error.routeMissing ? .fallback : .gone
        case .failure(let error): return .failed((error as? APIError)?.message ?? L("No pudimos cargar la calificación."))
        }
    }

    init(link: CheckinLink) {
        self.link = link
        _thread = State(initialValue: CommentThread(checkinId: link.id))
    }

    var body: some View {
        Group {
            switch state {
            case .fallback:
                if let cafe = link.fallbackCafe {
                    CafeView(cafeId: cafe)
                } else {
                    content(nil)
                }
            default:
                content(state.checkin)
            }
        }
        .task { if state == .loading { await load() } }
        // Se editó (o se publicó algo): vuelve a pedirla sin quitar lo que se ve.
        .onChange(of: app.publishes) { Task { await refresh() } }
    }

    private func content(_ checkin: Checkin?) -> some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        ScreenHeader(title: state == .fallback ? L("Comentarios") : L("Calificación"))
                        switch state {
                        case .loading:
                            ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
                        case .gone:
                            unavailable
                        case .failed(let message):
                            VStack(spacing: 14) {
                                Text(message).font(AppFont.text(15)).foregroundStyle(Theme.danger).multilineTextAlignment(.center)
                                Button("Reintentar") { Task { await load() } }.buttonStyle(SecondaryButtonStyle())
                            }
                            .frame(maxWidth: .infinity).padding(.top, 40)
                        case .loaded, .fallback:
                            if let checkin {
                                CheckinCard(checkin: checkin)
                                    .environment(\.showComments) { _ in withAnimation { proxy.scrollTo("comments", anchor: .top) } }
                            }
                            if showsComments(checkin) {
                                LazyVStack(alignment: .leading, spacing: 14) {
                                    if checkin != nil {
                                        SectionLabel(text: L("COMENTARIOS"))
                                            .accessibilityAddTraits(.isHeader)
                                            .padding(.top, 6)
                                    }
                                    CommentList(thread: thread) { app.reporting = .comment($0) }
                                }
                                .id("comments")
                            }
                            Color.clear.frame(height: 1).id("bottom")
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, Theme.top(56))
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: thread.loaded) { _, loaded in
                    // Desde un aviso de comentario: baja a los comentarios una vez cargados.
                    guard loaded, link.comments, !scrolledToComments, showsComments(checkin) else { return }
                    scrolledToComments = true
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(150))
                        withAnimation { proxy.scrollTo(checkin == nil ? "bottom" : "comments", anchor: checkin == nil ? .bottom : .top) }
                    }
                }
                .onChange(of: thread.items.last?.id) { old, new in
                    // Al publicar uno nuevo se baja a él.
                    guard old != nil, new != nil, !thread.loadingOlder else { return }
                    withAnimation(.easeOut) { proxy.scrollTo("bottom", anchor: .bottom) }
                }
            }
            if showsFooter(checkin) {
                CommentFooter(thread: thread, mine: checkin.map(app.isMine) ?? false, focused: $composerFocused)
                    .padding(.bottom, footerPadding)
                    #if DEBUG
                    .task { if DebugLaunch.flag("focusComposer") { try? await Task.sleep(for: .seconds(1)); composerFocused = true } }
                    #endif
            }
        }
        .background(GeometryReader { geo in
            Color.clear
                .onAppear { bottomEdge = geo.frame(in: .global).maxY }
                .onChange(of: geo.frame(in: .global).maxY) { _, y in bottomEdge = y }
        })
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            let frame = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect) ?? .zero
            withAnimation(.easeOut(duration: 0.25)) { keyboard = frame }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.25)) { keyboard = .zero }
        }
        .screenBackground()
        .commentDeleteConfirmation(thread)
    }

    /// Arriba de la barra flotante; con teclado, justo arriba del teclado.
    private var footerPadding: CGFloat {
        if keyboard.height > 0, keyboard.minY < bottomEdge + 1 { return max(8, bottomEdge - keyboard.minY + 8) }
        return Theme.navClearance - 24
    }

    /// "Esta calificación ya no está disponible".
    private var unavailable: some View {
        VStack(spacing: 12) {
            Image(systemName: "cup.and.saucer")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Theme.faint)
                .accessibilityHidden(true)
            Text("Esta calificación ya no está disponible")
                .font(AppFont.text(17, .bold)).foregroundStyle(Theme.ink)
            Text("Puede que la hayan borrado o que ya no puedas verla.")
                .font(AppFont.text(14)).foregroundStyle(Theme.muted)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
        .padding(.horizontal, 12)
    }

    /// Comentarios: si el autor los habilitó o ya hay; sin el check-in (modo de antes) siempre.
    private func showsComments(_ checkin: Checkin?) -> Bool {
        guard let checkin else { return state == .fallback }
        return checkin.showsComments || app.social.commentCount(checkin) > 0
    }

    private func showsFooter(_ checkin: Checkin?) -> Bool {
        guard showsComments(checkin), !thread.gone else { return false }
        return thread.enabled != false || !thread.items.isEmpty
    }

    private func refresh() async {
        guard case .loaded = state, let checkin = try? await app.api.checkin(link.id) else { return }
        thread.checkin = checkin
        state = .loaded(checkin)
    }

    private func load() async {
        state = .loading
        let result: Result<Checkin, Error>
        do { result = .success(try await app.api.checkin(link.id)) } catch { result = .failure(error) }
        if case .failure(let error) = result, error is CancellationError || (error as? URLError)?.code == .cancelled { return }
        let next = Self.state(for: result)
        if case .loaded(let checkin) = next {
            thread.checkin = checkin
            thread.enabled = checkin.commentsEnabled
        }
        state = next
        switch next {
        case .loaded(let checkin) where showsComments(checkin): await thread.load(api: app.api)
        case .fallback where link.fallbackCafe == nil: await thread.load(api: app.api)
        default: break
        }
        if thread.gone { state = .gone }
    }
}

extension CheckinDetailView.LoadState {
    var checkin: Checkin? {
        if case .loaded(let checkin) = self { return checkin }
        return nil
    }
}
