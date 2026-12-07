import SwiftUI

extension Story {
    /// La imagen para cuadrículas y portadas (el póster si es video).
    var thumbUrl: URL? { mediaType == .video ? posterUrl : mediaUrl }
}

// MARK: - Fila del perfil

/// "Destacadas": círculos fijos bajo los datos del perfil. En el tuyo, "+ Nueva" y mantener para editar.
struct HighlightsRow: View {
    @Environment(AppState.self) private var app
    let username: String
    let isMe: Bool
    @State private var items: [Highlight] = []
    @State private var available = true
    @State private var loaded = false
    @State private var opening: Int?
    @State private var creating = false
    @State private var editing: Highlight?

    var body: some View {
        if available && (isMe || !items.isEmpty) {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: L("DESTACADAS"))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(items) { h in
                            Button { Task { await open(h) } } label: {
                                HighlightCircle(highlight: h, loading: opening == h.id)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L("Destacada \(h.title), \(h.storiesCount) stories"))
                            .contextMenu {
                                if isMe {
                                    Button("Editar destacada", systemImage: "pencil") { editing = h }
                                    if let i = items.firstIndex(of: h) {
                                        if i > 0 { Button("Mover a la izquierda", systemImage: "arrow.left") { Task { await move(i, i - 1) } } }
                                        if i < items.count - 1 { Button("Mover a la derecha", systemImage: "arrow.right") { Task { await move(i, i + 1) } } }
                                    }
                                }
                            }
                        }
                        if isMe { newButton }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 2)
                }
                .padding(.horizontal, -20)
                if isMe && loaded && items.isEmpty {
                    Text("Junta tus mejores stories en tu perfil. Se quedan aunque pasen las 24 h.")
                        .font(AppFont.text(13)).foregroundStyle(Theme.muted)
                }
            }
            .task(id: LoadKey(name: username, version: app.highlightsVersion)) { await load() }
            .sheet(isPresented: $creating) {
                HighlightCreateSheet()
                    .environment(app)
                    .presentationDetents([.large])
                    .presentationBackground(Theme.bg)
                    .presentationCornerRadius(32)
            }
            .sheet(item: $editing) { h in
                HighlightEditSheet(highlight: h)
                    .environment(app)
                    .presentationDetents([.large])
                    .presentationBackground(Theme.bg)
                    .presentationCornerRadius(32)
            }
        } else if available && !loaded {
            Color.clear.frame(height: 0)
                .task(id: LoadKey(name: username, version: app.highlightsVersion)) { await load() }
        }
    }

    private struct LoadKey: Hashable { let name: String; let version: Int }

    private var newButton: some View {
        Button { creating = true } label: {
            VStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 64, height: 64)
                    .overlay(Circle().strokeBorder(Theme.line, style: StrokeStyle(lineWidth: 2, dash: [5, 4])))
                Text("Nueva").font(AppFont.text(11, .semibold)).foregroundStyle(Theme.ink).lineLimit(1)
            }
            .frame(width: 72)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Nueva destacada")
        #if DEBUG
        .onAppear { if DebugLaunch.flag("newHighlight"), !creating { creating = true } }
        #endif
    }

    private func load() async {
        do {
            items = try await app.api.highlights(username)
            available = true
        } catch let e as APIError where e.routeMissing {
            // API sin destacadas todavía: no se muestra la fila.
            available = false
        } catch {
            // Sin red: se queda lo que había.
        }
        loaded = true
        #if DEBUG
        if DebugLaunch.flag("openHighlight"), let first = items.first, app.storyViewer == nil { await open(first) }
        if DebugLaunch.flag("editHighlight"), let first = items.first, editing == nil { editing = first }
        #endif
    }

    private func open(_ h: Highlight) async {
        guard opening == nil else { return }
        opening = h.id
        defer { opening = nil }
        do {
            let detail = try await app.api.highlight(h.id)
            let stories = detail.stories.filter { !app.deletedStories.contains($0.id) }
            guard let user = stories.first?.user else {
                app.notice = isMe ? L("Esta destacada está vacía. Agrégale stories desde tu Archivo.") : L("Esta destacada está vacía.")
                return
            }
            app.storyViewer = StorySession(groups: [StoryGroup(user: user, stories: stories, hasUnseen: false)],
                                           start: .init(group: 0, story: 0), highlight: detail.highlight)
        } catch {
            app.notice = (error as? APIError)?.message ?? L("No se pudo abrir la destacada.")
        }
    }

    private func move(_ from: Int, _ to: Int) async {
        let before = items
        let ids = HighlightLogic.move(items.map(\.id), from: from, to: to)
        withAnimation(.snappy) { items = ids.compactMap { id in before.first { $0.id == id } } }
        do {
            try await app.api.reorderHighlights(ids)
        } catch {
            items = before
            app.notice = L("No se pudo cambiar el orden.")
        }
    }
}

/// Círculo de una destacada: portada y título abajo.
struct HighlightCircle: View {
    let highlight: Highlight
    var loading = false
    var size: CGFloat = 64

    var body: some View {
        VStack(spacing: 6) {
            HighlightCover(url: highlight.coverUrl, size: size - 10)
                .padding(5)
                .overlay(Circle().strokeBorder(Theme.line, lineWidth: 2))
                .overlay { if loading { ProgressView().tint(Theme.ink) } }
            Text(highlight.title)
                .font(AppFont.text(11, .semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .frame(width: size + 8)
        }
    }
}

/// Portada redonda (estrella si no tiene imagen).
struct HighlightCover: View {
    let url: URL?
    var size: CGFloat = 54

    var body: some View {
        Circle().fill(Theme.photo)
            .overlay {
                if let url {
                    AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Color.clear }
                } else {
                    Image(systemName: "star.fill").font(.system(size: size * 0.32, weight: .bold)).foregroundStyle(Theme.star)
                }
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}

/// Miniatura 9:16 de una story para cuadrículas (con marca de selección, de portada o de video).
struct StoryThumb: View {
    let story: Story
    var number: Int? = nil
    var cover = false
    var dimmed = false

    var body: some View {
        Color.clear
            .aspectRatio(9 / 16, contentMode: .fit)
            .overlay { PhotoBlock(url: story.thumbUrl) }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                if dimmed { RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.black.opacity(0.6)) }
            }
            .overlay {
                if number != nil || cover {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.accent, lineWidth: 3)
                }
            }
            .overlay(alignment: .topTrailing) {
                if let number {
                    Text("\(number)").font(AppFont.text(12, .heavy)).foregroundStyle(Theme.onAccent)
                        .frame(width: 24, height: 24).background(Theme.accent, in: Circle()).padding(6)
                } else if story.mediaType == .video {
                    Image(systemName: "play.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                        .padding(6).background(.black.opacity(0.45), in: Circle()).padding(6)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if cover {
                    Text("Portada").font(AppFont.text(11, .bold)).foregroundStyle(Theme.onAccent)
                        .padding(.horizontal, 8).frame(height: 20).background(Theme.accent, in: Capsule()).padding(6)
                } else {
                    Text(story.createdAt.formatted(.dateTime.day().month(.abbreviated).locale(LanguageStore.shared.locale)))
                        .font(AppFont.text(11, .bold)).foregroundStyle(.white)
                        .padding(.horizontal, 6).frame(height: 20).background(.black.opacity(0.5), in: Capsule()).padding(6)
                }
            }
            .contentShape(Rectangle())
    }
}

// MARK: - Crear

/// "+ Nueva": elegir stories (vivas y del Archivo) → nombre → portada.
struct HighlightCreateSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    /// Desde el visor o el Archivo: la story ya elegida.
    var preselected: Story? = nil
    var onCreated: ((Highlight) -> Void)? = nil

    enum Step { case pick, name, cover }

    @State private var step: Step = .pick
    @State private var live: [Story] = []
    @State private var archive: [Story] = []
    @State private var nextBefore: Int?
    @State private var loaded = false
    @State private var selection: [Int] = []
    @State private var title = ""
    @State private var cover: Int?
    @State private var busy = false
    @State private var error: String?
    @FocusState private var titleFocused: Bool

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)
    private var all: [Story] { HighlightLogic.pickable(live: live + (preselected.map { [$0] } ?? []), archive: archive).filter { !app.deletedStories.contains($0.id) } }
    private var chosen: [Story] { selection.compactMap { id in all.first { $0.id == id } } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 12)
            switch step {
            case .pick: pick
            case .name: name
            case .cover: coverStep
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .task { await load() }
        .onAppear {
            if let preselected, selection.isEmpty { selection = [preselected.id] }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            if step != .pick {
                CircleIconButton(icon: .back, label: L("Regresar")) { withAnimation(.snappy) { step = step == .cover ? .name : .pick } }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Nueva destacada").display(26, tracking: -0.03, lineHeight: 1)
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle).font(AppFont.text(13)).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            CircleIconButton(icon: .close, label: L("Cerrar")) { dismiss() }
        }
    }

    private var subtitle: String {
        switch step {
        case .pick: selection.isEmpty ? L("Elige tus stories") : L("\(selection.count) elegidas")
        case .name: L("Ponle nombre")
        case .cover: L("Elige la portada")
        }
    }

    // Paso 1
    private var pick: some View {
        VStack(spacing: 0) {
            ScrollView {
                if !loaded { ProgressView().frame(maxWidth: .infinity).padding(.top, 60) }
                if loaded && all.isEmpty {
                    VStack(spacing: 12) {
                        Text("Todavía no tienes stories").font(AppFont.text(17, .bold)).foregroundStyle(Theme.ink)
                        Text("Sube una story y después agrégala a una destacada.").font(AppFont.text(14)).foregroundStyle(Theme.muted)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).padding(.top, 48)
                }
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(all) { story in
                        let index = selection.firstIndex(of: story.id)
                        Button { selection = HighlightLogic.toggle(story.id, in: selection) } label: {
                            StoryThumb(story: story, number: index.map { $0 + 1 })
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L("Story del \(story.createdAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: LanguageStore.shared.locale)))"))
                        .accessibilityAddTraits(index != nil ? .isSelected : [])
                        .onAppear { if story.id == all.last?.id { Task { await loadMore() } } }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
            footer(L("Siguiente"), enabled: !selection.isEmpty) {
                withAnimation(.snappy) { step = .name }
                titleFocused = true
            }
        }
    }

    // Paso 2
    private var name: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Spacer()
                HighlightCover(url: chosen.first { $0.id == HighlightLogic.cover(cover, selection: selection) }?.thumbUrl, size: 96)
                    .padding(6).overlay(Circle().strokeBorder(Theme.line, lineWidth: 2))
                Spacer()
            }
            .padding(.top, 8)
            TextField("", text: $title, prompt: Text("Nombre (p. ej. Cafés de Tijuana)").foregroundStyle(Theme.muted))
                .focused($titleFocused)
                .submitLabel(.next)
                .onSubmit { if HighlightLogic.canSave(title: title) { step = .cover } }
                .onChange(of: title) { _, new in if new.count > HighlightLogic.maxTitle { title = String(new.prefix(HighlightLogic.maxTitle)) } }
                .fieldStyle()
            Text("\(title.count)/\(HighlightLogic.maxTitle)").font(AppFont.text(12)).foregroundStyle(Theme.faint)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Spacer()
            footer(L("Siguiente"), enabled: HighlightLogic.canSave(title: title)) {
                titleFocused = false
                withAnimation(.snappy) { step = .cover }
            }
            .padding(.horizontal, -20)
        }
        .padding(.horizontal, 20)
    }

    // Paso 3
    private var coverStep: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 8) {
                        HighlightCover(url: chosen.first { $0.id == HighlightLogic.cover(cover, selection: selection) }?.thumbUrl, size: 96)
                            .padding(6).overlay(Circle().strokeBorder(Theme.line, lineWidth: 2))
                        Text(HighlightLogic.clean(title)).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink)
                    }
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(chosen) { story in
                            Button { cover = story.id } label: {
                                StoryThumb(story: story, cover: story.id == HighlightLogic.cover(cover, selection: selection))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Usar de portada")
                        }
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 16)
            }
            if let error { Text(error).font(AppFont.text(13)).foregroundStyle(Theme.danger).padding(.horizontal, 20) }
            footer(busy ? L("Guardando…") : L("Crear destacada"), enabled: !busy) { Task { await create() } }
        }
    }

    private func footer(_ title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(PrimaryButtonStyle(height: 54, size: 16))
            .disabled(!enabled)
            .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 16)
            .background(Theme.bg)
    }

    private func load() async {
        guard !loaded, let me = app.username else { return }
        async let l = try? app.api.userStories(me)
        async let a = try? app.api.storyArchive()
        live = await l ?? []
        if let page = await a { archive = page.items; nextBefore = page.nextBefore }
        loaded = true
    }

    private func loadMore() async {
        guard let before = nextBefore else { return }
        nextBefore = nil
        if let page = try? await app.api.storyArchive(before: before) {
            archive += page.items
            nextBefore = page.nextBefore
        } else {
            nextBefore = before
        }
    }

    private func create() async {
        busy = true
        error = nil
        defer { busy = false }
        do {
            let h = try await app.api.createHighlight(title: title, storyIds: selection, cover: HighlightLogic.cover(cover, selection: selection))
            app.highlightsVersion += 1
            app.notice = L("Destacada “\(h.title)” creada.")
            onCreated?(h)
            dismiss()
        } catch {
            self.error = (error as? APIError)?.message ?? L("No se pudo crear la destacada.")
        }
    }
}

// MARK: - Destacar (desde el visor o el Archivo)

/// "Destacar": agrega (o quita) la story de tus destacadas, o crea una nueva con ella de portada.
struct HighlightPickerSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let story: Story
    @State private var items: [Highlight] = []
    @State private var inside: Set<Int> = []
    @State private var loaded = false
    @State private var busy: Int?
    @State private var newTitle = ""
    @State private var creatingNew = false
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                StoryThumb(story: story).frame(width: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Destacar").display(26, tracking: -0.03, lineHeight: 1).accessibilityAddTraits(.isHeader)
                    Text("Se queda en tu perfil aunque pasen las 24 h").font(AppFont.text(13)).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                CircleIconButton(icon: .close, label: L("Cerrar")) { dismiss() }
            }
            .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 12)
            ScrollView {
                VStack(spacing: 8) {
                    newRow
                    if !loaded { ProgressView().padding(.top, 20) }
                    ForEach(items) { h in
                        Button { Task { await toggle(h) } } label: {
                            HStack(spacing: 12) {
                                HighlightCover(url: h.coverUrl, size: 44)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(h.title).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                                    Text(L("\(h.storiesCount) stories")).font(AppFont.text(13)).foregroundStyle(Theme.muted)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                if busy == h.id {
                                    ProgressView()
                                } else {
                                    Image(systemName: inside.contains(h.id) ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 22, weight: .semibold))
                                        .foregroundStyle(inside.contains(h.id) ? Theme.accent : Theme.faint)
                                }
                            }
                            .rowStyle()
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(busy != nil)
                        .accessibilityAddTraits(inside.contains(h.id) ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 24)
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task { await load() }
    }

    @ViewBuilder private var newRow: some View {
        if creatingNew {
            VStack(alignment: .leading, spacing: 10) {
                TextField("", text: $newTitle, prompt: Text("Nombre de la destacada").foregroundStyle(Theme.muted))
                    .focused($titleFocused)
                    .submitLabel(.done)
                    .onSubmit { Task { await createNew() } }
                    .onChange(of: newTitle) { _, new in if new.count > HighlightLogic.maxTitle { newTitle = String(new.prefix(HighlightLogic.maxTitle)) } }
                    .fieldStyle()
                Button(busy == -1 ? L("Guardando…") : L("Crear destacada")) { Task { await createNew() } }
                    .buttonStyle(PrimaryButtonStyle(height: 50, size: 16))
                    .disabled(busy != nil || !HighlightLogic.canSave(title: newTitle))
            }
            .padding(14)
            .cardStyle(radius: 20)
        } else {
            Button {
                creatingNew = true
                titleFocused = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "plus").font(.system(size: 18, weight: .bold)).foregroundStyle(Theme.ink)
                        .frame(width: 44, height: 44)
                        .overlay(Circle().strokeBorder(Theme.line, style: StrokeStyle(lineWidth: 2, dash: [5, 4])))
                    Text("Nueva destacada").font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .rowStyle()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func load() async {
        guard let me = app.username else { return }
        inside = Set(story.highlightIds ?? [])
        do {
            items = try await app.api.highlights(me)
            if items.isEmpty { creatingNew = true; titleFocused = true }
        } catch {
            app.notice = (error as? APIError)?.message ?? L("No se pudieron cargar tus destacadas.")
        }
        loaded = true
    }

    private func toggle(_ h: Highlight) async {
        let adding = !inside.contains(h.id)
        busy = h.id
        defer { busy = nil }
        do {
            let change = adding ? HighlightChange(addStoryIds: [story.id]) : HighlightChange(removeStoryIds: [story.id])
            let updated = try await app.api.updateHighlight(h.id, change)
            if adding { inside.insert(h.id) } else { inside.remove(h.id) }
            if let i = items.firstIndex(where: { $0.id == h.id }) { items[i] = updated }
            app.highlightsVersion += 1
            app.notice = adding ? L("Agregada a “\(h.title)”.") : L("Quitada de “\(h.title)”.")
        } catch {
            app.notice = (error as? APIError)?.message ?? L("No se pudo guardar.")
        }
    }

    private func createNew() async {
        guard HighlightLogic.canSave(title: newTitle), busy == nil else { return }
        busy = -1
        defer { busy = nil }
        do {
            let h = try await app.api.createHighlight(title: newTitle, storyIds: [story.id], cover: story.id)
            app.highlightsVersion += 1
            app.notice = L("Destacada “\(h.title)” creada.")
            dismiss()
        } catch {
            app.notice = (error as? APIError)?.message ?? L("No se pudo crear la destacada.")
        }
    }
}

// MARK: - Editar

/// Editar destacada: nombre, portada (tocar una story), quitar stories (✕) y borrar.
struct HighlightEditSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let highlight: Highlight
    var onDeleted: (() -> Void)? = nil
    var onSaved: ((Highlight) -> Void)? = nil

    @State private var stories: [Story] = []
    @State private var original: Highlight?
    @State private var title = ""
    @State private var cover: Int?
    @State private var removed: Set<Int> = []
    @State private var loaded = false
    @State private var busy = false
    @State private var error: String?
    @State private var confirmDelete = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)
    private var remaining: [Int] { stories.map(\.id).filter { !removed.contains($0) } }
    private var shownCover: Int? { HighlightLogic.cover(cover, selection: remaining) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Editar destacada").display(26, tracking: -0.03, lineHeight: 1).accessibilityAddTraits(.isHeader)
                    Text("Toca una story para la portada").font(AppFont.text(13)).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                CircleIconButton(icon: .close, label: L("Cerrar")) { dismiss() }
            }
            .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        HighlightCover(url: stories.first { $0.id == shownCover }?.thumbUrl ?? (loaded ? nil : highlight.coverUrl), size: 64)
                        VStack(alignment: .leading, spacing: 6) {
                            TextField("", text: $title, prompt: Text("Nombre").foregroundStyle(Theme.muted))
                                .onChange(of: title) { _, new in if new.count > HighlightLogic.maxTitle { title = String(new.prefix(HighlightLogic.maxTitle)) } }
                                .fieldStyle()
                        }
                    }
                    if !loaded { ProgressView().frame(maxWidth: .infinity).padding(.top, 30) }
                    if loaded && stories.isEmpty {
                        Text("Esta destacada está vacía. Agrégale stories desde tu Archivo o el visor (⋯ › Destacar).")
                            .font(AppFont.text(14)).foregroundStyle(Theme.muted)
                    }
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(stories) { story in
                            let out = removed.contains(story.id)
                            Button { if !out { cover = story.id } } label: {
                                StoryThumb(story: story, cover: !out && story.id == shownCover, dimmed: out)
                            }
                            .buttonStyle(.plain)
                            .overlay(alignment: .topLeading) {
                                Button {
                                    if out { removed.remove(story.id) } else { removed.insert(story.id) }
                                } label: {
                                    Image(systemName: out ? "arrow.uturn.backward" : "xmark")
                                        .font(.system(size: 11, weight: .heavy)).foregroundStyle(.white)
                                        .frame(width: 26, height: 26).background(.black.opacity(0.6), in: Circle())
                                        .padding(6)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(out ? L("Volver a poner") : L("Quitar de la destacada"))
                            }
                            .accessibilityLabel("Usar de portada")
                        }
                    }
                    if let error { Text(error).font(AppFont.text(13)).foregroundStyle(Theme.danger) }
                    Button("Borrar destacada", role: .destructive) { confirmDelete = true }
                        .font(AppFont.text(15, .bold))
                        .foregroundStyle(Theme.danger)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 20).padding(.bottom, 16)
            }
            Button(busy ? L("Guardando…") : L("Guardar")) { Task { await save() } }
                .buttonStyle(PrimaryButtonStyle(height: 54, size: 16))
                .disabled(busy || !loaded || !HighlightLogic.canSave(title: title))
                .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 16)
        }
        .background(Theme.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task { await load() }
        .confirmationDialog("¿Borrar “\(highlight.title)”?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Borrar destacada", role: .destructive) { Task { await delete() } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Las stories no se borran: siguen en tu Archivo.")
        }
    }

    private func load() async {
        title = highlight.title
        do {
            let detail = try await app.api.highlight(highlight.id)
            original = detail.highlight
            stories = detail.stories.filter { !app.deletedStories.contains($0.id) }
            cover = detail.highlight.coverStoryId
        } catch {
            self.error = (error as? APIError)?.message ?? L("No se pudo abrir la destacada.")
        }
        loaded = true
    }

    private func save() async {
        let change = HighlightLogic.change(original: original ?? highlight, stories: stories, title: title, cover: cover, removed: removed)
        guard !change.isEmpty else { dismiss(); return }
        busy = true
        error = nil
        defer { busy = false }
        do {
            let updated = try await app.api.updateHighlight(highlight.id, change)
            app.highlightsVersion += 1
            app.notice = L("Destacada guardada.")
            onSaved?(updated)
            dismiss()
        } catch {
            self.error = (error as? APIError)?.message ?? L("No se pudo guardar.")
        }
    }

    private func delete() async {
        busy = true
        defer { busy = false }
        do {
            try await app.api.deleteHighlight(highlight.id)
            app.highlightsVersion += 1
            app.notice = L("Borraste la destacada.")
            dismiss()
            onDeleted?()
        } catch {
            self.error = (error as? APIError)?.message ?? L("No se pudo borrar la destacada.")
        }
    }
}
