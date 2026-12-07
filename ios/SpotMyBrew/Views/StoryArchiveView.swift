import SwiftUI

/// Archivo de stories: las tuyas que ya pasaron sus 24 h (solo tú las ves), en cuadrícula por día.
/// Tocar una abre el visor (con "Visto por N" y borrar).
struct StoryArchiveView: View {
    @Environment(AppState.self) private var app
    @State private var stories: [Story] = []
    @State private var nextBefore: Int?
    @State private var loaded = false
    @State private var loadingMore = false
    @State private var error: String?
    /// v8: "Destacar" (mantener una story) y "Nueva destacada" (estrella arriba).
    @State private var highlighting: Story?
    @State private var creating = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: L("Archivo de stories"), subtitle: L("Solo tú lo ves")) {
                    Button { creating = true } label: {
                        Image(systemName: "star.circle")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 44, height: 44)
                            .background(Theme.card, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Nueva destacada")
                }
                if !loaded { ProgressView().frame(maxWidth: .infinity).padding(.top, 60) }
                if let error, stories.isEmpty {
                    Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger)
                }
                if loaded && shown.isEmpty && error == nil { empty }
                ForEach(StoryLogic.archiveDays(shown), id: \.day) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: ChatLogic.dayLabel(section.day).uppercased())
                        LazyVGrid(columns: columns, spacing: 6) {
                            ForEach(section.stories) { story in
                                Button { open(story) } label: { tile(story) }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button("Destacar", systemImage: "star.circle") { highlighting = story }
                                    }
                                    .onAppear { if story.id == shown.last?.id { Task { await load(more: true) } } }
                            }
                        }
                    }
                }
                if loadingMore { ProgressView().frame(maxWidth: .infinity) }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .refreshable { await load() }
        .task(id: app.storiesVersion) { await load() }
        .sheet(item: $highlighting) { story in
            HighlightPickerSheet(story: story)
                .environment(app)
                .presentationDetents([.medium, .large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
        .sheet(isPresented: $creating) {
            HighlightCreateSheet()
                .environment(app)
                .presentationDetents([.large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
    }

    private var shown: [Story] { stories.filter { !app.deletedStories.contains($0.id) } }

    private var empty: some View {
        VStack(spacing: 12) {
            Image(systemName: "clock.arrow.circlepath").font(.system(size: 32, weight: .semibold)).foregroundStyle(Theme.faint)
                .accessibilityHidden(true)
            Text("Aquí se guardan tus stories").font(AppFont.text(17, .bold)).foregroundStyle(Theme.ink)
            Text("Después de 24 h salen del rail y se quedan aquí, con quién las vio. Solo tú las ves.")
                .font(AppFont.text(14)).foregroundStyle(Theme.muted)
            Button("Subir una story") { app.composingStory = true }
                .buttonStyle(PrimaryButtonStyle(height: 48, size: 16))
                .frame(maxWidth: 240)
                .padding(.top, 4)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
    }

    private func tile(_ story: Story) -> some View {
        Color.clear
            .aspectRatio(9 / 16, contentMode: .fit)
            .overlay { PhotoBlock(url: story.mediaType == .video ? story.posterUrl : story.mediaUrl) }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(alignment: .topTrailing) {
                if story.mediaType == .video {
                    Image(systemName: "play.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                        .padding(6).background(.black.opacity(0.45), in: Circle()).padding(6)
                }
            }
            .overlay(alignment: .bottomLeading) {
                HStack(spacing: 3) {
                    Image(systemName: "eye").font(.system(size: 10, weight: .bold))
                    Text("\(story.viewsCount ?? 0)").font(AppFont.text(11, .bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 6).frame(height: 20)
                .background(.black.opacity(0.5), in: Capsule())
                .padding(6)
            }
            .contentShape(Rectangle())
            .accessibilityElement()
            .accessibilityLabel(L("Story del \(story.createdAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: LanguageStore.shared.locale))), vista por \(story.viewsCount ?? 0)"))
    }

    private func open(_ story: Story) {
        guard let index = shown.firstIndex(of: story) else { return }
        let group = StoryGroup(user: story.user, stories: shown, hasUnseen: false)
        app.storyViewer = StorySession(groups: [group], start: .init(group: 0, story: index), archive: true)
    }

    private func load(more: Bool = false) async {
        if more {
            guard let before = nextBefore, !loadingMore else { return }
            loadingMore = true
            defer { loadingMore = false }
            if let page = try? await app.api.storyArchive(before: before) {
                stories += page.items
                nextBefore = page.nextBefore
            }
            return
        }
        do {
            let page = try await app.api.storyArchive()
            stories = page.items
            nextBefore = page.nextBefore
            error = nil
        } catch let e as APIError where e.status == 404 {
            // El API todavía no tiene el archivo: se ve vacío.
            stories = []
        } catch is CancellationError {
            return
        } catch {
            if stories.isEmpty { self.error = error.localizedDescription }
        }
        loaded = true
    }
}
