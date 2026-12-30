import AVKit
import PhotosUI
import SwiftUI
import UIKit

/// Una conversación: burbujas por día, "Visto" (direct), "escribiendo…", texto, foto (con filtros), video corto
/// y calificaciones compartidas. Tiempo real por el canal; sin socket se consulta cada 5 s.
struct ChatView: View {
    @Environment(AppState.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    let conversationId: Int

    @State private var conversation: Conversation?
    @State private var messages: [ChatMessage] = []
    @State private var nextBefore: Int?
    @State private var loaded = false
    @State private var loadingOlder = false
    @State private var error: String?
    @State private var gone = false
    @State private var draft = ""
    @State private var listener: UUID?
    @State private var nextTempId = -1
    @State private var lastReadSent = 0
    @State private var deleting: ChatMessage?
    @State private var photoOpen: PhotoItem?
    @State private var videoOpen: VideoItem?
    @State private var attach = ChatAttachments()
    @FocusState private var focused: Bool
    @State private var keyboard: CGRect = .zero
    @State private var bottomEdge: CGFloat = 0

    struct VideoItem: Identifiable { let id = UUID(); let url: URL }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, Theme.top(52))
                .padding(.bottom, 8)
            Divider().overlay(Theme.line)
            if conversation?.folder == .strangers { strangerBanner }
            messageList
            composer
                .padding(.bottom, composerPadding)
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
        .task { await load() }
        .task(id: PollKey(live: app.chat.live, active: scenePhase == .active, loaded: loaded)) { await pollIfOffline() }
        .onAppear {
            withAnimation(.easeOut(duration: 0.2)) { app.navHidden = true }
            app.chat.setOpen(conversationId)
            listener = app.chat.listen { handle($0) }
        }
        .onDisappear {
            app.chat.unlisten(listener)
            if app.chat.openConversation == conversationId { app.chat.setOpen(nil) }
            withAnimation(.easeOut(duration: 0.2)) { app.navHidden = false }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { app.chat.setOpen(conversationId); Task { await refreshLatest() } }
        }
        .confirmationDialog("¿Borrar este mensaje?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            Button("Borrar para todos", role: .destructive) { if let m = deleting { Task { await delete(m) } } }
            Button("Cancelar", role: .cancel) { deleting = nil }
        } message: {
            Text("Quedará como “Mensaje eliminado”.")
        }
        .fullScreenCover(item: $photoOpen) { item in
            PhotoViewer(photos: [item], start: item).environment(app)
        }
        .fullScreenCover(item: $videoOpen) { item in
            FullScreenVideo(url: item.url)
        }
        .chatAttachments(attach) { media in Task { await send(media) } }
    }

    struct PollKey: Hashable { let live: Bool; let active: Bool; let loaded: Bool }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            CircleIconButton(icon: .back, label: L("Regresar")) { dismissChat() }
            NavigationLink(value: Route.chatInfo(conversationId)) {
                HStack(spacing: 10) {
                    if let conversation { ConversationAvatar(conversation: conversation, size: 40) }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(conversation?.displayTitle ?? " ")
                            .font(AppFont.text(17, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                        Text(subtitle)
                            .font(AppFont.text(12, typingText != nil ? .semibold : .regular))
                            .foregroundStyle(typingText != nil ? Theme.accent : Theme.muted)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(conversation == nil)
            .accessibilityHint("Abre la información del chat")
        }
    }

    @Environment(\.dismiss) private var dismiss
    private func dismissChat() { dismiss() }

    private var typingText: String? {
        ChatLogic.typingLabel(app.chat.typingUsers(conversationId), group: conversation?.isGroup == true)
    }

    private var subtitle: String {
        if let typingText { return typingText }
        guard let conversation else { return "" }
        if conversation.isGroup { return L("\(conversation.membersCount ?? conversation.members.count) miembros") }
        if conversation.muted { return L("Silenciada") }
        return conversation.otherUsername.map { "@\($0)" } ?? ""
    }

    // MARK: Desconocidos

    private var strangerBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(conversation?.isGroup == true
                 ? L("Te agregaron a este grupo. Si contestas, pasa a Mensajes.")
                 : L("\(conversation?.displayTitle ?? "") no está entre la gente que sigues. Si contestas, la conversación pasa a Mensajes."))
                .font(AppFont.text(13)).foregroundStyle(Theme.body)
            HStack(spacing: 8) {
                Button("Aceptar") { Task { await accept() } }
                    .buttonStyle(PrimaryButtonStyle(height: 38, size: 14))
                if let name = conversation?.otherUsername {
                    Button("Bloquear") { Task { await block(name) } }
                        .buttonStyle(SecondaryButtonStyle(height: 38, size: 14))
                }
            }
        }
        .padding(14)
        .background(Theme.card)
    }

    // MARK: Lista

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    if nextBefore != nil {
                        ProgressView()
                            .padding(.vertical, 12)
                            .onAppear { Task { await loadOlder() } }
                    }
                    if !loaded && error == nil { ProgressView().padding(.top, 60) }
                    if let error, messages.isEmpty {
                        VStack(spacing: 12) {
                            Text(error).font(AppFont.text(14)).foregroundStyle(Theme.danger).multilineTextAlignment(.center)
                            Button("Reintentar") { Task { await load() } }.buttonStyle(SecondaryButtonStyle(height: 44))
                        }
                        .padding(.top, 40)
                    }
                    if gone {
                        Text("Ya no estás en esta conversación.")
                            .font(AppFont.text(15)).foregroundStyle(Theme.muted).padding(.top, 60)
                    }
                    if loaded && messages.isEmpty && !gone && error == nil {
                        Text("Salúdense 👋").font(AppFont.text(15)).foregroundStyle(Theme.muted).padding(.top, 60)
                    }
                    ForEach(ChatLogic.days(messages)) { section in
                        Text(ChatLogic.dayLabel(section.day))
                            .font(AppFont.text(12, .bold))
                            .foregroundStyle(Theme.faint)
                            .padding(.horizontal, 10).frame(height: 24)
                            .background(Theme.card, in: Capsule())
                            .padding(.vertical, 12)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(Array(section.messages.enumerated()), id: \.element.id) { i, message in
                            let prev = i > 0 ? section.messages[i - 1] : nil
                            let next = i + 1 < section.messages.count ? section.messages[i + 1] : nil
                            MessageRow(
                                message: message,
                                mine: message.isMine(app.userId),
                                group: conversation?.isGroup == true,
                                firstInRun: !sameRun(prev, message),
                                lastInRun: !sameRun(message, next),
                                onOpenPhoto: { url in photoOpen = PhotoItem(id: String(message.id), url: url, caption: "") },
                                onOpenVideo: { url in videoOpen = VideoItem(url: url) },
                                onDelete: { deleting = message },
                                onReport: { app.reporting = .message(message) },
                                onRetry: { retry(message) }
                            )
                            .id(message.id)
                        }
                    }
                    if let conversation, ChatLogic.seen(conversation, messages: messages, me: app.userId) {
                        Text("Visto")
                            .font(AppFont.text(12, .semibold)).foregroundStyle(Theme.faint)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.top, 2)
                    }
                    if let typingText {
                        TypingBubble(label: typingText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 6)
                    }
                    Color.clear.frame(height: 4).id("bottom")
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: messages.last?.id) { _, _ in
                guard !loadingOlder else { return }
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("bottom", anchor: .bottom) }
            }
            .onChange(of: typingText) { _, value in
                if value != nil { withAnimation { proxy.scrollTo("bottom", anchor: .bottom) } }
            }
            .onChange(of: keyboard) { _, _ in
                withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
            }
        }
    }

    /// Mismo remitente y menos de 5 min entre uno y otro: van juntos (sin repetir nombre ni hora).
    private func sameRun(_ a: ChatMessage?, _ b: ChatMessage?) -> Bool {
        guard let a, let b, !a.isSystem, !b.isSystem, a.user?.id == b.user?.id else { return false }
        return b.createdAt.timeIntervalSince(a.createdAt) < 300
    }

    // MARK: Caja de texto

    private var composer: some View {
        VStack(alignment: .leading, spacing: 6) {
            MentionSuggestionsBar(text: $draft)
                .padding(.horizontal, 12)
            composerRow
        }
        .background(Theme.bg)
    }

    private var composerRow: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Menu {
                if attach.hasCamera {
                    Button("Cámara", systemImage: "camera") { attach.openCamera() }
                }
                Button("Foto o video", systemImage: "photo.on.rectangle") { attach.openLibrary() }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Theme.card, in: Circle())
            }
            .disabled(conversation == nil || gone)
            .accessibilityLabel("Adjuntar foto o video")

            TextField("Mensaje…", text: $draft, axis: .vertical)
                .font(AppFont.text(16))
                .foregroundStyle(Theme.ink)
                .lineLimit(1...5)
                .focused($focused)
                .padding(.horizontal, 16).padding(.vertical, 11)
                .frame(minHeight: 44)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .onChange(of: draft) { _, value in
                    if value.count > 2000 { draft = String(value.prefix(2000)) }
                    if !value.isEmpty { app.chat.sendTyping(conversationId) }
                }
                .disabled(gone)

            Button { Task { await sendText() } } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 44, height: 44)
                    .background(canSend ? Theme.accent : Theme.starOff, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .accessibilityLabel("Enviar")
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .background(Theme.bg)
    }

    private var canSend: Bool {
        conversation != nil && !gone && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Sin teclado: arriba del borde seguro; con teclado: justo arriba de él.
    private var composerPadding: CGFloat {
        if keyboard.height > 0, keyboard.minY < bottomEdge + 1 { return max(8, bottomEdge - keyboard.minY + 8) }
        return 8
    }

    // MARK: Cargar

    private func load() async {
        do {
            async let c = app.api.conversation(conversationId)
            async let page = app.api.messages(conversationId)
            let (conv, first) = try await (c, page)
            conversation = conv
            messages = ChatLogic.merge(messages.filter { $0.id < 0 }, first.items)
            nextBefore = first.nextBefore
            error = nil
            loaded = true
            await markRead()
        } catch is CancellationError {
            return
        } catch let e as APIError where e.status == 404 {
            gone = true
            loaded = true
        } catch {
            if (error as? URLError)?.code == .cancelled { return }
            self.error = error.localizedDescription
            loaded = true
        }
    }

    private func loadOlder() async {
        guard let before = nextBefore, !loadingOlder else { return }
        loadingOlder = true
        defer { loadingOlder = false }
        guard let page = try? await app.api.messages(conversationId, before: before) else { return }
        messages = ChatLogic.merge(messages, page.items)
        nextBefore = page.nextBefore
    }

    /// Lo más nuevo (al volver a la app, al reconectar o por polling).
    private func refreshLatest() async {
        guard loaded, !gone else { return }
        if let page = try? await app.api.messages(conversationId) { messages = ChatLogic.merge(messages, page.items) }
        if let conv = try? await app.api.conversation(conversationId) { conversation = conv }
        await markRead()
    }

    /// Respaldo sin WebSocket: cada 5 s mientras la app está al frente.
    private func pollIfOffline() async {
        guard loaded, !app.chat.live, scenePhase == .active else { return }
        #if DEBUG
        if DebugLaunch.enabled { return }
        #endif
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            await refreshLatest()
        }
    }

    private func markRead() async {
        guard let last = messages.last(where: { $0.id > 0 })?.id, last > lastReadSent else { return }
        lastReadSent = last
        if let result = try? await app.api.markConversationRead(conversationId, messageId: last) { app.chat.apply(result) }
    }

    // MARK: Tiempo real

    private func handle(_ event: CableEvent) {
        switch event {
        case .unknown("reconnected"):
            Task { await refreshLatest() }
        case .message(let message, let conv) where message.conversationId == conversationId:
            messages = ChatLogic.merge(messages, [message])
            if let conv { conversation = mergeConversation(conv) }
            Task { await markRead() }
        case .read(let cid, let userId, let messageId) where cid == conversationId:
            if userId != app.userId, var c = conversation, !c.isGroup {
                c.seenMessageId = max(c.seenMessageId ?? 0, messageId ?? 0)
                conversation = c
            }
        case .conversation(let conv) where conv.id == conversationId:
            conversation = mergeConversation(conv)
            Task { await refreshLatest() }
        case .removed(let cid) where cid == conversationId:
            gone = true
        default:
            break
        }
    }

    /// La conversación del evento trae hasta 5 miembros sin mí: se conservan los que ya teníamos.
    private func mergeConversation(_ incoming: Conversation) -> Conversation {
        var c = incoming
        if let current = conversation, incoming.members.count < current.members.count { c.members = current.members }
        return c
    }

    // MARK: Mandar

    private func sendText() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        await post(.text(text), local: ChatMessage(id: takeTempId(), conversationId: conversationId, kind: .text, body: text, user: me, sending: true))
    }

    private func takeTempId() -> Int {
        defer { nextTempId -= 1 }
        return nextTempId
    }

    private var me: CheckinUser? {
        app.userId.map { CheckinUser(id: $0, username: app.username, displayName: app.displayName, avatarUrl: app.avatarUrl) }
    }

    private func post(_ outgoing: APIClient.OutgoingMessage, local: ChatMessage) async {
        messages = ChatLogic.merge(messages, [local])
        do {
            let sent = try await app.api.send(conversationId, outgoing)
            messages = ChatLogic.merge(messages.filter { $0.id != local.id }, [sent])
            if conversation?.folder == .strangers, let c = conversation { conversation = ChatLogic.afterSending(c) }
            await markRead()
        } catch {
            fail(local.id, error)
        }
    }

    private func fail(_ id: Int, _ error: Error) {
        if let i = messages.firstIndex(where: { $0.id == id }) {
            messages[i].sending = false
            messages[i].failed = true
        }
        app.notice = (error as? APIError)?.message ?? L("No se pudo mandar el mensaje.")
    }

    /// Reintentar un texto que no salió.
    private func retry(_ message: ChatMessage) {
        guard message.failed, message.kind == .text, let body = message.body else { return }
        messages.removeAll { $0.id == message.id }
        Task { await post(.text(body), local: ChatMessage(id: takeTempId(), conversationId: conversationId, kind: .text, body: body, user: me, sending: true)) }
    }

    /// Foto (ya con filtro) o video (se comprime a 720p y lleva póster).
    private func send(_ media: ChatAttachments.Media) async {
        let tempId = takeTempId()
        switch media {
        case .photo(let image):
            var local = ChatMessage(id: tempId, conversationId: conversationId, kind: .photo, user: me, sending: true)
            let jpeg = await Task.detached { PhotoPrep.jpeg(from: image) }.value
            local.localImage = jpeg
            messages = ChatLogic.merge(messages, [local])
            guard let jpeg else { fail(tempId, VideoPrep.PrepError.unreadable); return }
            do {
                let id = try await app.api.upload(jpeg: jpeg)
                await post(.photo(signedId: id, caption: nil), local: local)
            } catch {
                fail(tempId, error)
            }
        case .video(let url):
            var local = ChatMessage(id: tempId, conversationId: conversationId, kind: .video, user: me, sending: true)
            local.localImage = await VideoPrep.posterImage(url)?.jpegData(compressionQuality: 0.7)
            messages = ChatLogic.merge(messages, [local])
            do {
                let prepared = try await VideoPrep.prepare(url, maxMs: VideoPrep.chatMaxMs)
                let data = try Data(contentsOf: prepared.mp4)
                let videoId = try await app.api.upload(APIClient.UploadFile(mp4: data))
                var posterId: String?
                if let jpeg = prepared.poster { posterId = try? await app.api.upload(jpeg: jpeg) }
                try? FileManager.default.removeItem(at: prepared.mp4)
                await post(.video(signedId: videoId, poster: posterId, durationMs: prepared.durationMs, caption: nil), local: local)
            } catch {
                fail(tempId, error)
            }
        }
    }

    private func delete(_ message: ChatMessage) async {
        deleting = nil
        let before = messages
        if let i = messages.firstIndex(where: { $0.id == message.id }) {
            messages[i].deleted = true
            messages[i].body = nil
            messages[i].photoUrl = nil
            messages[i].videoUrl = nil
            messages[i].checkin = nil
        }
        do {
            try await app.api.deleteMessage(message.id)
        } catch {
            messages = before
            app.notice = (error as? APIError)?.message ?? L("No se pudo borrar el mensaje.")
        }
    }

    private func accept() async {
        guard let c = try? await app.api.updateConversation(conversationId, .moveToInbox) else {
            app.notice = L("No se pudo mover la conversación.")
            return
        }
        conversation = mergeConversation(c)
        await app.chat.refreshUnread()
    }

    private func block(_ username: String) async {
        do {
            _ = try await app.api.block(username, true)
            app.notice = L("Bloqueaste a @\(username).")
            dismiss()
        } catch {
            app.notice = error.localizedDescription
        }
    }
}

// MARK: - Burbuja

struct MessageRow: View {
    let message: ChatMessage
    let mine: Bool
    let group: Bool
    let firstInRun: Bool
    let lastInRun: Bool
    var onOpenPhoto: (URL) -> Void = { _ in }
    var onOpenVideo: (URL) -> Void = { _ in }
    var onDelete: () -> Void = {}
    var onReport: () -> Void = {}
    var onRetry: () -> Void = {}

    var body: some View {
        if message.isSystem {
            Text(message.body ?? "")
                .font(AppFont.text(12, .semibold))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        } else {
            HStack(alignment: .bottom, spacing: 8) {
                if mine { Spacer(minLength: 48) }
                if group && !mine {
                    Group {
                        if lastInRun {
                            AvatarView(name: message.user?.displayName ?? message.user?.username, url: message.user?.avatarUrl, size: 28)
                        } else {
                            Color.clear
                        }
                    }
                    .frame(width: 28, height: 28)
                }
                VStack(alignment: mine ? .trailing : .leading, spacing: 3) {
                    if group && !mine && firstInRun {
                        Text(ChatLogic.senderName(message.user))
                            .font(AppFont.text(12, .bold)).foregroundStyle(Theme.muted)
                            .padding(.leading, 6)
                    }
                    content
                        .contextMenu { menu }
                    if lastInRun || message.failed {
                        HStack(spacing: 4) {
                            if message.sending { Text("Enviando…") } else if message.failed {
                                Button("No se mandó · Reintentar", action: onRetry).foregroundStyle(Theme.danger)
                            } else {
                                Text(message.createdAt.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: LanguageStore.shared.locale)))
                            }
                        }
                        .font(AppFont.text(11))
                        .foregroundStyle(Theme.faint)
                        .padding(.horizontal, 6)
                    }
                }
                if !mine { Spacer(minLength: 48) }
            }
            .padding(.top, firstInRun ? 8 : 0)
            .opacity(message.sending ? 0.7 : 1)
        }
    }

    @ViewBuilder private var menu: some View {
        if !message.deleted, let body = message.body, !body.isEmpty {
            Button("Copiar", systemImage: "doc.on.doc") { UIPasteboard.general.string = body }
        }
        if mine && !message.deleted && message.id > 0 {
            Button("Borrar", systemImage: "trash", role: .destructive, action: onDelete)
        }
        if !mine && !message.deleted && message.id > 0 {
            Button("Reportar", systemImage: "flag", action: onReport)
        }
    }

    @ViewBuilder private var content: some View {
        if message.deleted {
            bubble {
                Text(message.user == nil ? L("Usuario eliminado · Mensaje eliminado") : L("Mensaje eliminado"))
                    .italic()
                    .foregroundStyle(Theme.muted)
            }
        } else {
            switch message.kind {
            case .photo: media(url: message.photoUrl, video: false)
            case .video: media(url: message.posterUrl, video: true)
            case .checkin: sharedCheckin
            case .storyReply: storyReply
            default: bubble { MentionText(text: message.body ?? "", mentions: message.mentions, onAccent: mine) }
            }
        }
    }

    private func bubble<C: View>(@ViewBuilder _ inner: () -> C) -> some View {
        inner()
            .font(AppFont.text(16))
            .foregroundStyle(mine ? Theme.onAccent : Theme.ink)
            .textSelection(.enabled)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(mine ? Theme.accent : Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func caption() -> some View {
        Group {
            if let body = message.body?.trimmingCharacters(in: .whitespacesAndNewlines), !body.isEmpty {
                bubble { MentionText(text: body, mentions: message.mentions, onAccent: mine) }
            }
        }
    }

    private func media(url: URL?, video: Bool) -> some View {
        VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
            ZStack {
                    Theme.photo
                    if let data = message.localImage, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else if let url {
                        RemoteImage(url: url).frame(width: 220, height: 280).clipped()
                    }
                    if video {
                        Image(systemName: "play.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 52, height: 52)
                            .background(.black.opacity(0.45), in: Circle())
                    }
                    if message.sending { ProgressView().tint(Theme.ink).padding(8).background(.black.opacity(0.4), in: Circle()) }
                }
                .frame(width: 220, height: 280)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(alignment: .bottomTrailing) {
                    if video, let d = ChatLogic.duration(message.durationMs) {
                        Text(d).font(AppFont.text(12, .bold)).foregroundStyle(Theme.ink)
                            .padding(.horizontal, 8).frame(height: 22)
                            .background(.black.opacity(0.5), in: Capsule())
                            .padding(8)
                    }
                }
            .contentShape(Rectangle())
            .onTapGesture { if video, let v = message.videoUrl { onOpenVideo(v) } else if let url { onOpenPhoto(url) } }
            .accessibilityElement()
            .accessibilityLabel(video ? L("Video") : L("Foto"))
            .accessibilityAddTraits(.isButton)
            caption()
        }
    }

    @ViewBuilder private var sharedCheckin: some View {
        VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
            if let checkin = message.checkin {
                NavigationLink(value: Route.checkin(CheckinLink(id: checkin.id, fallbackCafe: checkin.cafe.id))) {
                    SharedCheckinCard(checkin: checkin)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Abre la calificación")
            } else {
                bubble {
                    Label(message.checkinUnavailable ? L("Post no disponible") : L("Esta calificación ya no está disponible"),
                          systemImage: message.checkinUnavailable ? "lock" : "cup.and.saucer")
                        .font(AppFont.text(14))
                        .foregroundStyle(mine ? Theme.onAccent : Theme.muted)
                }
            }
            caption()
        }
    }

    @ViewBuilder private var storyReply: some View {
        VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
            HStack(spacing: 8) {
                if let url = message.story?.thumbnailUrl {
                    AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Theme.photo }
                        .frame(width: 44, height: 70)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .accessibilityHidden(true)
                }
                Text(mine ? L("Respondiste a su story") : L("Respondió a tu story"))
                    .font(AppFont.text(12, .semibold)).foregroundStyle(Theme.muted)
            }
            caption()
        }
    }
}

/// La calificación compartida dentro del chat: foto, lugar, bebida y estrellas. Abre la calificación.
struct SharedCheckinCard: View {
    let checkin: Checkin

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let url = checkin.photoUrl {
                PhotoBlock(url: url).frame(width: 240, height: 140)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    AvatarView(name: checkin.user.displayName ?? checkin.user.username, url: checkin.user.avatarUrl, size: 20)
                    Text(checkin.user.username.map { "@\($0)" } ?? L("Alguien"))
                        .font(AppFont.text(12, .bold)).foregroundStyle(Theme.muted).lineLimit(1)
                }
                Text(checkin.cafe.name).font(AppFont.display(17)).foregroundStyle(Theme.ink).lineLimit(2)
                HStack(spacing: 6) {
                    KindIcon(kind: checkin.cafe.kind, size: 13, lineWidth: 2.4).foregroundStyle(checkin.cafe.kind.color)
                    Text(checkin.drink ?? checkin.cafe.kind.label).font(AppFont.text(13, .semibold)).foregroundStyle(Theme.muted).lineLimit(1)
                    Spacer(minLength: 4)
                    Text("★ \(Format.rating(checkin.rating))").font(AppFont.text(14, .heavy)).foregroundStyle(Theme.star)
                }
            }
            .padding(12)
        }
        .frame(width: 240, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// "escribiendo…" con tres puntos.
struct TypingBubble: View {
    let label: String
    @State private var phase = 0.0

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(0..<3) { i in
                    Circle().fill(Theme.muted).frame(width: 7, height: 7)
                        .opacity(0.35 + 0.65 * max(0, sin(phase + Double(i) * 0.9)))
                }
            }
            .padding(.horizontal, 14).frame(height: 36)
            .background(Theme.card, in: Capsule())
            Text(label).font(AppFont.text(12)).foregroundStyle(Theme.muted)
        }
        .onAppear { withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) { phase = .pi * 2 } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

/// Video a pantalla completa.
struct FullScreenVideo: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            if let player { VideoPlayer(player: player).ignoresSafeArea() }
            CircleIconButton(icon: .close, label: L("Cerrar"), background: Theme.bg.opacity(0.7)) { dismiss() }
                .padding(16)
        }
        .onAppear {
            let p = AVPlayer(url: url)
            player = p
            p.play()
        }
        .onDisappear { player?.pause() }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Adjuntar (cámara o galería, con filtros para fotos)

/// Estado de adjuntar en el chat (y en el grupo para la foto): cámara del sistema (foto o video ≤ 60 s),
/// galería (fotos y videos) y el editor de filtros para las fotos.
@Observable
@MainActor
final class ChatAttachments {
    enum Media { case photo(UIImage), video(URL) }

    var camera = false
    var library = false
    var item: PhotosPickerItem?
    var editing: PhotoPickerSection.FilterSession?
    var captured: CameraMedia?
    var loading = false
    let hasCamera = UIImagePickerController.isSourceTypeAvailable(.camera)
    /// Solo fotos (foto del grupo).
    var photosOnly = false
    var maxVideoSeconds: Double = Double(VideoPrep.chatMaxMs) / 1000

    func openCamera() { camera = true }
    func openLibrary() { library = true }
}

/// Lo que regresa la cámara del sistema.
enum CameraMedia { case photo(UIImage), video(URL) }

extension View {
    func chatAttachments(_ attach: ChatAttachments, onMedia: @escaping (ChatAttachments.Media) -> Void) -> some View {
        modifier(ChatAttachmentsModifier(attach: attach, onMedia: onMedia))
    }
}

private struct ChatAttachmentsModifier: ViewModifier {
    @Bindable var attach: ChatAttachments
    let onMedia: (ChatAttachments.Media) -> Void

    func body(content: Content) -> some View {
        content
            .photosPicker(isPresented: $attach.library, selection: $attach.item,
                          matching: attach.photosOnly ? .images : .any(of: [.images, .videos]), preferredItemEncoding: .compatible)
            .onChange(of: attach.item) { _, item in
                guard let item else { return }
                attach.item = nil
                Task { await load(item) }
            }
            .fullScreenCover(isPresented: $attach.camera, onDismiss: {
                switch attach.captured {
                case .photo(let image): attach.editing = .init(image: image)
                case .video(let url): onMedia(.video(url))
                case nil: break
                }
                attach.captured = nil
            }) {
                MediaCameraPicker(allowsVideo: !attach.photosOnly, maxSeconds: attach.maxVideoSeconds) { attach.captured = $0 }
                    .ignoresSafeArea()
            }
            .fullScreenCover(item: $attach.editing) { session in
                PhotoFilterEditor(image: session.image, edit: session.edit) {
                    attach.editing = nil
                } onDone: { rendered, _ in
                    attach.editing = nil
                    onMedia(.photo(rendered))
                }
            }
            .overlay {
                if attach.loading {
                    ProgressView().tint(Theme.ink).padding(18).background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
                }
            }
    }

    private func load(_ item: PhotosPickerItem) async {
        attach.loading = true
        defer { attach.loading = false }
        let isMovie = item.supportedContentTypes.contains { $0.conforms(to: .movie) }
        if isMovie, !attach.photosOnly {
            if let movie = try? await item.loadTransferable(type: PickedMovie.self) { onMedia(.video(movie.url)) }
            return
        }
        if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
            attach.editing = .init(image: image)
        }
    }
}

/// La cámara del sistema en modo foto y video (el video se limita a `maxSeconds`).
struct MediaCameraPicker: UIViewControllerRepresentable {
    var allowsVideo = true
    var maxSeconds: Double = 60
    let onPick: (CameraMedia) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.mediaTypes = allowsVideo ? ["public.image", "public.movie"] : ["public.image"]
        picker.videoMaximumDuration = maxSeconds
        picker.videoQuality = .typeHigh
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: MediaCameraPicker
        init(_ parent: MediaCameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let url = info[.mediaURL] as? URL {
                parent.onPick(.video(url))
            } else if let image = info[.originalImage] as? UIImage {
                parent.onPick(.photo(image))
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

/// Imagen remota con su propia carga (en el chat AsyncImage se cancela al re-pintar la lista y se queda en error).
struct RemoteImage: View {
    let url: URL
    /// Se llama cuando ya hay imagen (o falló), p. ej. para arrancar el reloj de una story.
    var onReady: (() -> Void)? = nil
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        ZStack {
            Theme.photo
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else if failed {
                Icon(name: .photo, size: 36, lineWidth: 1.6).foregroundStyle(Theme.faint)
            } else {
                ProgressView().tint(Theme.ink)
            }
        }
        .task(id: url) { await load() }
    }

    private func load() async {
        failed = false
        for attempt in 0..<3 {
            if let (data, _) = try? await URLSession.shared.data(from: url), let ui = UIImage(data: data) {
                image = ui
                onReady?()
                return
            }
            if Task.isCancelled { return }
            try? await Task.sleep(for: .seconds(Double(attempt + 1)))
        }
        failed = true
        onReady?()
    }
}
