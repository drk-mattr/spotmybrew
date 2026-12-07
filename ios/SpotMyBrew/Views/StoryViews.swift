import AVFoundation
import AVKit
import SwiftUI

/// Lo que abre el visor: los grupos del rail y desde dónde empezar.
struct StorySession: Identifiable {
    let id = UUID()
    let groups: [StoryGroup]
    let start: StoryLogic.Position
    /// Abierto desde el archivo (stories pasadas tuyas).
    var archive = false
    /// v8: abierto desde una destacada (no cuenta como vista ni se contesta).
    var highlight: Highlight? = nil
}

// MARK: - Rail de Inicio

/// Círculos arriba del feed: tú primero (con "+"), luego gente que sigues y de cerca. Anillo naranja = sin ver.
struct StoryRailView: View {
    @Environment(AppState.self) private var app
    @State private var groups: [StoryGroup] = []
    @State private var available = true
    @State private var location = LocationProvider()

    var body: some View {
        if available {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    mine
                    ForEach(shown.filter { $0.user.id != app.userId }) { group in
                        Button { open(group) } label: {
                            StoryCircle(user: group.user, unseen: group.hasUnseen, label: group.user.username ?? "")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(group.hasUnseen ? L("Story de @\(group.user.username ?? ""), sin ver") : L("Story de @\(group.user.username ?? "")"))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 2)
            }
            .task(id: app.storiesVersion) { await load() }
        }
    }

    /// Lo del API con lo que ya viste en esta sesión.
    private var shown: [StoryGroup] {
        var result = StoryLogic.live(groups, me: app.userId)
        for id in app.viewedStories { result = StoryLogic.markViewed(id, in: result, me: app.userId) }
        return result
    }

    private var myGroup: StoryGroup? { shown.first { $0.user.id == app.userId } }

    private var mine: some View {
        let me = CheckinUser(id: app.userId ?? 0, username: app.username, displayName: app.displayName, avatarUrl: app.avatarUrl)
        return ZStack(alignment: .bottomTrailing) {
            Button {
                if let myGroup { open(myGroup) } else { app.composingStory = true }
            } label: {
                StoryCircle(user: me, unseen: false, label: L("Tu story"), own: true, hasStories: myGroup != nil)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(myGroup != nil ? L("Ver tu story") : L("Agregar a tu story"))
            Button { app.composingStory = true } label: {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 24, height: 24)
                    .background(Theme.accent, in: Circle())
                    .overlay(Circle().stroke(Theme.bg, lineWidth: 3))
            }
            .buttonStyle(.plain)
            .offset(x: 2, y: -18)
            .accessibilityLabel("Agregar a tu story")
        }
    }

    private func open(_ group: StoryGroup) {
        let list = shown
        guard let index = list.firstIndex(where: { $0.id == group.id }) else { return }
        app.storyViewer = StorySession(groups: list, start: .init(group: index, story: StoryLogic.startIndex(list[index])))
    }

    private func load() async {
        let here = await location.currentIfAuthorized().map { (lat: $0.latitude, lng: $0.longitude) }
        do {
            groups = try await app.api.storyRail(near: here).items
            available = true
        } catch let e as APIError where e.routeMissing || e.status == 401 {
            // API sin stories (todavía no se despliega): no se muestra el rail.
            available = false
        } catch {
            // Sin red: se queda lo que había.
        }
    }
}

/// Un círculo del rail: foto con anillo (naranja si hay algo sin ver) y el @usuario abajo.
struct StoryCircle: View {
    let user: CheckinUser
    let unseen: Bool
    let label: String
    var own = false
    var hasStories = true
    var size: CGFloat = 64

    var body: some View {
        VStack(spacing: 6) {
            AvatarView(name: user.displayName ?? user.username, url: user.avatarUrl, size: size - 10, style: own ? .me : .friend)
                .padding(5)
                .overlay(
                    Circle().strokeBorder(
                        unseen ? AnyShapeStyle(LinearGradient(colors: [Theme.star, Theme.accent], startPoint: .topTrailing, endPoint: .bottomLeading))
                               : AnyShapeStyle(own && !hasStories ? Color.clear : Theme.line),
                        lineWidth: unseen ? 3 : 2)
                )
            Text(label)
                .font(AppFont.text(11, unseen ? .bold : .semibold))
                .foregroundStyle(unseen || own ? Theme.ink : Theme.muted)
                .lineLimit(1)
                .frame(width: size + 8)
        }
    }
}

// MARK: - Visor

/// Pantalla completa: barras de progreso, tocar a la izquierda/derecha, mantener = pausa, deslizar abajo = cerrar,
/// video con sonido (botón para silenciar), responder (DM), ⋯ reportar/borrar y "Visto por N" en las tuyas.
struct StoryPlayerView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let session: StorySession

    @State private var groups: [StoryGroup]
    @State private var pos: StoryLogic.Position
    @State private var progress: Double = 0
    @State private var holding = false
    @State private var ready = false
    @State private var muted = false
    @State private var drag: CGFloat = 0
    @State private var player: AVPlayer?
    @State private var reply = ""
    @FocusState private var replyFocused: Bool
    @State private var showViewers = false
    @State private var reporting: ReportTarget?
    @State private var confirmDelete = false
    @State private var sending = false
    @State private var pressStart: Date?
    /// v8: "Destacar" esta story y editar la destacada abierta.
    @State private var highlighting: Story?
    @State private var editingHighlight: Highlight?
    @State private var highlight: Highlight?

    init(session: StorySession) {
        self.session = session
        _groups = State(initialValue: session.groups)
        _pos = State(initialValue: session.start)
        _highlight = State(initialValue: session.highlight)
    }

    private var inHighlight: Bool { session.highlight != nil }

    private var group: StoryGroup? { groups.indices.contains(pos.group) ? groups[pos.group] : nil }
    private var story: Story? { group.flatMap { $0.stories.indices.contains(pos.story) ? $0.stories[pos.story] : nil } }
    private var mine: Bool { story?.user.id == app.userId }
    private var paused: Bool { holding || replyFocused || showViewers || reporting != nil || confirmDelete || highlighting != nil || editingHighlight != nil }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let story {
                media(story)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .ignoresSafeArea(edges: .bottom)
                    .gesture(pressGesture)
                overlay(story)
            }
        }
        .offset(y: max(0, drag))
        .opacity(1 - Double(max(0, drag)) / 900)
        .preferredColorScheme(.dark)
        .statusBarHidden()
        .task(id: story?.id) { await storyChanged() }
        .task(id: story?.id) { await tick() }
        .onDisappear { player?.pause() }
        #if DEBUG
        .onAppear { if DebugLaunch.enabled, UserDefaults.standard.string(forKey: "screen") == "storyViewers" { showViewers = true } }
        #endif
        .sheet(isPresented: $showViewers) {
            if let story {
                StoryViewersSheet(story: story)
                    .environment(app)
                    .presentationDetents([.medium, .large])
                    .presentationBackground(Theme.bg)
                    .presentationCornerRadius(32)
            }
        }
        .sheet(item: $reporting) { target in
            ReportSheet(target: target)
                .environment(app)
                .presentationDetents([.large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
        .sheet(item: $highlighting) { story in
            HighlightPickerSheet(story: story)
                .environment(app)
                .presentationDetents([.medium, .large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
        .sheet(item: $editingHighlight) { h in
            HighlightEditSheet(highlight: h, onDeleted: { dismiss() }, onSaved: { highlight = $0 })
                .environment(app)
                .presentationDetents([.large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
        #if DEBUG
        .onAppear { if DebugLaunch.flag("destacar"), let story, mine { highlighting = story } }
        #endif
        .confirmationDialog("¿Borrar esta story?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Borrar story", role: .destructive) { Task { await deleteStory() } }
            Button("Cancelar", role: .cancel) {}
        }
    }

    // MARK: Medios

    @ViewBuilder private func media(_ story: Story) -> some View {
        GeometryReader { geo in
            ZStack {
                Theme.photo
                if story.mediaType == .video, let player {
                    PlayerLayerView(player: player).allowsHitTesting(false)
                    if !ready, let poster = story.posterUrl {
                        RemoteImage(url: poster)
                    }
                } else if let url = story.mediaUrl {
                    RemoteImage(url: url) { ready = true }
                        .id(story.id)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .contentShape(Rectangle())
        }
    }

    /// Un solo gesto: toque corto = avanzar/regresar, mantener = pausa, deslizar abajo = cerrar.
    private var pressGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if pressStart == nil {
                    pressStart = Date()
                    Task {
                        try? await Task.sleep(for: .milliseconds(200))
                        if pressStart != nil { holding = true }
                    }
                }
                if value.translation.height > 0 { drag = value.translation.height }
            }
            .onEnded { value in
                let quick = Date().timeIntervalSince(pressStart ?? Date()) < 0.25
                pressStart = nil
                holding = false
                if value.translation.height > 120 { dismiss(); return }
                withAnimation(.snappy) { drag = 0 }
                guard quick, abs(value.translation.width) < 12, abs(value.translation.height) < 12 else { return }
                if replyFocused { replyFocused = false; return }
                let width = UIScreen.main.bounds.width
                if StoryLogic.tapGoesBack(x: value.location.x, width: width) { goBack() } else { advance() }
            }
    }

    // MARK: Encima

    private func overlay(_ story: Story) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                HStack(spacing: 4) {
                    ForEach(Array(StoryLogic.bars(count: group?.stories.count ?? 0, current: pos.story, fraction: progress).enumerated()), id: \.offset) { _, fill in
                        GeometryReader { g in
                            Capsule().fill(Color.white.opacity(0.3))
                                .overlay(alignment: .leading) { Capsule().fill(Color.white).frame(width: g.size.width * fill) }
                        }
                        .frame(height: 3)
                    }
                }
                .accessibilityHidden(true)
                HStack(spacing: 10) {
                    AvatarView(name: story.user.displayName ?? story.user.username, url: story.user.avatarUrl, size: 34)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(story.user.username.map { "@\($0)" } ?? L("Alguien")).font(AppFont.text(14, .bold)).foregroundStyle(.white)
                        Text(highlight.map { "\($0.title) · \(Format.shortAgo(story.createdAt))" } ?? Format.shortAgo(story.createdAt))
                            .font(AppFont.text(12)).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                    }
                    Spacer()
                    if story.mediaType == .video {
                        Button { muted.toggle(); player?.isMuted = muted } label: {
                            Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                .font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                        }
                        .accessibilityLabel(muted ? L("Activar sonido") : L("Silenciar"))
                    }
                    Menu {
                        if mine, let highlight {
                            Button("Editar destacada", systemImage: "pencil") { editingHighlight = highlight }
                            Button("Quitar de la destacada", systemImage: "minus.circle", role: .destructive) { Task { await removeFromHighlight(story) } }
                        } else if mine {
                            Button("Destacar", systemImage: "star.circle") { highlighting = story }
                            if !session.archive {
                                Button("Archivo de stories", systemImage: "clock.arrow.circlepath") {
                                    dismiss()
                                    app.openStoryArchive()
                                }
                            }
                            Button("Borrar story", systemImage: "trash", role: .destructive) { confirmDelete = true }
                        } else {
                            Button("Reportar", systemImage: "flag") { reporting = .story(story) }
                            if app.isAdmin { Button("Borrar (admin)", systemImage: "trash", role: .destructive) { confirmDelete = true } }
                        }
                    } label: {
                        Image(systemName: "ellipsis").font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 40, height: 40).contentShape(Rectangle())
                    }
                    .accessibilityLabel("Más opciones")
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                    }
                    .accessibilityLabel("Cerrar")
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .background(LinearGradient(colors: [.black.opacity(0.5), .clear], startPoint: .top, endPoint: .bottom).allowsHitTesting(false))

            Spacer(minLength: 0).allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 10) {
                if let caption = story.caption, !caption.isEmpty {
                    Text(caption).font(AppFont.text(17, .semibold)).foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.6), radius: 4)
                }
                if story.cafe != nil || (story.drink?.isEmpty == false) {
                    StoryTag(cafe: story.cafe, drink: story.drink)
                }
                if mine { ownFooter(story) } else if !inHighlight { replyBar(story) }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
            .background(LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false))
        }
    }

    private func ownFooter(_ story: Story) -> some View {
        Button { showViewers = true } label: {
            HStack(spacing: 8) {
                Image(systemName: "eye").font(.system(size: 15, weight: .semibold))
                Text(L("Visto por \(story.viewsCount ?? 0)")).font(AppFont.text(15, .bold))
                Spacer()
                Text(StoryLogic.remaining(story)).font(AppFont.text(13)).foregroundStyle(.white.opacity(0.7))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16).frame(height: 48)
            .background(.black.opacity(0.35), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func replyBar(_ story: Story) -> some View {
        HStack(spacing: 8) {
            TextField("", text: $reply, prompt: Text("Responder a \(story.user.username.map { "@\($0)" } ?? L("Alguien"))…").foregroundStyle(.white.opacity(0.7)))
                .font(AppFont.text(15))
                .foregroundStyle(.white)
                .focused($replyFocused)
                .submitLabel(.send)
                .onSubmit { Task { await sendReply(story) } }
                .padding(.horizontal, 16).frame(height: 46)
                .overlay(Capsule().stroke(.white.opacity(0.6), lineWidth: 1.2))
            if !reply.trimmingCharacters(in: .whitespaces).isEmpty {
                Button { Task { await sendReply(story) } } label: {
                    Image(systemName: "paperplane.fill").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.onAccent)
                        .frame(width: 46, height: 46).background(Theme.accent, in: Circle())
                }
                .disabled(sending)
                .accessibilityLabel("Enviar")
            }
        }
    }

    // MARK: Reloj

    private func storyChanged() async {
        progress = 0
        ready = false
        player?.pause()
        player = nil
        guard let story else { return }
        if story.mediaType == .video, let url = story.mediaUrl {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            let p = AVPlayer(url: url)
            p.isMuted = muted
            player = p
            p.play()
        }
        // Desde una destacada no cuenta como vista.
        if !mine, !inHighlight, !story.viewed, !app.viewedStories.contains(story.id) {
            app.viewedStories.insert(story.id)
            groups = StoryLogic.markViewed(story.id, in: groups, me: app.userId)
            try? await app.api.markStoryViewed(story.id)
        }
    }

    private func tick() async {
        let step = 0.05
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(step))
            guard let story, !Task.isCancelled else { return }
            if let player {
                if player.currentItem?.status == .readyToPlay, !ready { ready = true }
                if paused { if player.rate != 0 { player.pause() }; continue }
                if player.rate == 0, ready { player.play() }
                let t = player.currentTime().seconds
                if t.isFinite { progress = min(1, t / StoryLogic.seconds(story)) }
                if player.currentItem.map({ $0.status == .readyToPlay && $0.currentTime() >= $0.duration && $0.duration.seconds > 0 }) == true { progress = 1 }
            } else {
                guard ready, !paused else { continue }
                progress = min(1, progress + step / StoryLogic.seconds(story))
            }
            if progress >= 1 { advance(); return }
        }
    }

    private func advance() {
        guard let next = StoryLogic.next(pos, groups: groups) else { dismiss(); return }
        pos = next
    }

    private func goBack() {
        let prev = StoryLogic.previous(pos, groups: groups)
        if prev == pos { progress = 0; player?.seek(to: .zero) } else { pos = prev }
    }

    // MARK: Acciones

    private func sendReply(_ story: Story) async {
        let text = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !sending else { return }
        sending = true
        defer { sending = false }
        do {
            _ = try await app.api.replyToStory(story.id, body: text)
            reply = ""
            replyFocused = false
            app.notice = L("Mandaste tu respuesta a \(story.user.username.map { "@\($0)" } ?? L("Alguien")).")
        } catch {
            app.notice = (error as? APIError)?.message ?? L("No se pudo mandar tu respuesta.")
        }
    }

    /// v8: quita la story de la destacada abierta (no la borra).
    private func removeFromHighlight(_ story: Story) async {
        guard let highlight else { return }
        do {
            self.highlight = try await app.api.updateHighlight(highlight.id, HighlightChange(removeStoryIds: [story.id]))
            app.highlightsVersion += 1
            removeCurrent(story)
            app.notice = L("Quitada de “\(highlight.title)”.")
        } catch {
            app.notice = (error as? APIError)?.message ?? L("No se pudo guardar.")
        }
    }

    /// Saca la story actual del visor y sigue con la que toca (o cierra).
    private func removeCurrent(_ story: Story) {
        var g = groups
        g[pos.group].stories.removeAll { $0.id == story.id }
        if g[pos.group].stories.isEmpty {
            g.remove(at: pos.group)
            groups = g
            if groups.indices.contains(pos.group) { pos = .init(group: pos.group, story: StoryLogic.startIndex(groups[pos.group])) } else { dismiss() }
        } else {
            groups = g
            pos = .init(group: pos.group, story: min(pos.story, g[pos.group].stories.count - 1))
        }
    }

    private func deleteStory() async {
        guard let story else { return }
        do {
            try await app.api.deleteStory(story.id)
            app.storiesVersion += 1
            app.deletedStories.insert(story.id)
            app.highlightsVersion += 1
            removeCurrent(story)
            app.notice = L("Story borrada.")
        } catch {
            app.notice = (error as? APIError)?.message ?? L("No se pudo borrar la story.")
        }
    }
}

/// Etiqueta de lugar y bebida en la story.
struct StoryTag: View {
    let cafe: StoryCafe?
    let drink: String?

    var body: some View {
        HStack(spacing: 6) {
            Icon(name: .pin, size: 14, lineWidth: 2.2)
            Text(Format.dot(cafe?.name, drink)).font(AppFont.text(14, .bold)).lineLimit(1)
        }
        .foregroundStyle(Theme.onAccent)
        .padding(.horizontal, 12).frame(height: 32)
        .background(Theme.star, in: Capsule())
    }
}

/// AVPlayer en una capa (llena la pantalla).
struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer
    var gravity: AVLayerVideoGravity = .resizeAspectFill

    final class PlayerUIView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }

    func makeUIView(context: Context) -> PlayerUIView {
        let view = PlayerUIView()
        view.playerLayer.videoGravity = gravity
        view.playerLayer.player = player
        return view
    }

    func updateUIView(_ view: PlayerUIView, context: Context) {
        if view.playerLayer.player !== player { view.playerLayer.player = player }
    }
}

// MARK: - Quién la vio

struct StoryViewersSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let story: Story
    @State private var items: [StoryViewer] = []
    @State private var nextBefore: Int?
    @State private var count: Int?
    @State private var loaded = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("Visto por \(count ?? story.viewsCount ?? 0)")).display(26, tracking: -0.03, lineHeight: 1)
                        .accessibilityAddTraits(.isHeader)
                    Text(StoryLogic.remaining(story)).font(AppFont.text(13)).foregroundStyle(Theme.muted)
                }
                Spacer()
                CircleIconButton(icon: .close, label: L("Cerrar")) { dismiss() }
            }
            .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 12)
            ScrollView {
                LazyVStack(spacing: 4) {
                    if !loaded { ProgressView().padding(.top, 40) }
                    if let error { Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger).padding(.top, 20) }
                    if loaded && items.isEmpty && error == nil {
                        Text("Todavía nadie la ve.").font(AppFont.text(15)).foregroundStyle(Theme.muted).padding(.top, 30)
                    }
                    ForEach(items) { v in
                        HStack(spacing: 12) {
                            AvatarView(name: v.user.displayName ?? v.user.username, url: v.user.avatarUrl, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(v.user.username.map { "@\($0)" } ?? L("Alguien")).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink)
                                if let name = v.user.displayName, !name.isEmpty {
                                    Text(name).font(AppFont.text(13)).foregroundStyle(Theme.muted)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text(v.viewedAt.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: LanguageStore.shared.locale)))
                                .font(AppFont.text(13, .semibold)).foregroundStyle(Theme.muted)
                        }
                        .padding(.vertical, 6)
                        .onAppear { if v.id == items.last?.id { Task { await load(more: true) } } }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 24)
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task { await load() }
    }

    private func load(more: Bool = false) async {
        if more && nextBefore == nil { return }
        do {
            let page = try await app.api.storyViewers(story.id, before: more ? nextBefore : nil)
            items = more ? items + page.items : page.items
            nextBefore = page.nextBefore
            count = page.viewsCount ?? count
        } catch {
            if !more { self.error = error.localizedDescription }
        }
        loaded = true
    }
}
