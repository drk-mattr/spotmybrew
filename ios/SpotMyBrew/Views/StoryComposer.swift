import AVFoundation
import PhotosUI
import SwiftUI

/// Publicar una story: cámara (tocar = foto, mantener = video ≤ 30 s) o galería → filtros (fotos) →
/// texto, lugar y bebida → publicar. Dura 24 h.
struct StoryComposer: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    enum Draft {
        case photo(UIImage, original: UIImage, edit: PhotoEdit)
        case video(URL)
    }

    @State private var draft: Draft?
    @State private var editing: PhotoPickerSection.FilterSession?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let draft {
                StoryComposeView(draft: draft, onBack: { self.draft = nil }, onFilters: {
                    if case .photo(_, let original, let edit) = draft { editing = .init(image: original, edit: edit) }
                }, onPublished: { dismiss() })
            } else {
                StoryCameraView(onClose: { dismiss() }, onPhoto: { editing = .init(image: $0) }, onVideo: { draft = .video($0) })
            }
        }
        .preferredColorScheme(.dark)
        .statusBarHidden()
        .fullScreenCover(item: $editing) { session in
            PhotoFilterEditor(image: session.image, edit: session.edit, maxSide: 1920) {
                editing = nil
            } onDone: { rendered, edit in
                editing = nil
                draft = .photo(rendered, original: session.image, edit: edit)
            }
        }
        #if DEBUG
        .onAppear {
            guard DebugLaunch.enabled, draft == nil, UserDefaults.standard.string(forKey: "screen") == "storyEditor" else { return }
            let image = MockPhotos.image(2, beer: false, size: CGSize(width: 1080, height: 1920))
            draft = .photo(image, original: image, edit: PhotoEdit())
        }
        #endif
    }
}

// MARK: - Cámara

@Observable
final class StoryCameraModel: NSObject, AVCapturePhotoCaptureDelegate, AVCaptureFileOutputRecordingDelegate {
    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let movieOutput = AVCaptureMovieFileOutput()
    private let queue = DispatchQueue(label: "com.spotmybrew.storycamera")
    private var videoInput: AVCaptureDeviceInput?
    private var configured = false

    /// nil = todavía no se sabe; false = sin permiso o sin cámara.
    var available: Bool?
    var recording = false
    var recordStart: Date?
    var position: AVCaptureDevice.Position = .back

    @ObservationIgnored var onPhoto: ((UIImage) -> Void)?
    @ObservationIgnored var onVideo: ((URL) -> Void)?

    static var hasCamera: Bool { AVCaptureDevice.default(for: .video) != nil }

    func start() async {
        guard Self.hasCamera else { available = false; return }
        let video = await AVCaptureDevice.requestAccess(for: .video)
        guard video else { available = false; return }
        // Sin micrófono el video sale sin sonido.
        let audio = await AVCaptureDevice.requestAccess(for: .audio)
        queue.async { [self] in
            if !configured { configure(audio: audio) }
            if !session.isRunning { session.startRunning() }
            let ok = videoInput != nil
            DispatchQueue.main.async { self.available = ok }
        }
    }

    func stop() {
        queue.async { [self] in if session.isRunning { session.stopRunning() } }
    }

    private func configure(audio: Bool) {
        session.beginConfiguration()
        session.sessionPreset = .high
        if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
           let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) {
            session.addInput(input)
            videoInput = input
        }
        if audio, let mic = AVCaptureDevice.default(for: .audio), let input = try? AVCaptureDeviceInput(device: mic), session.canAddInput(input) {
            session.addInput(input)
        }
        if session.canAddOutput(photoOutput) { session.addOutput(photoOutput) }
        if session.canAddOutput(movieOutput) {
            session.addOutput(movieOutput)
            movieOutput.maxRecordedDuration = CMTime(value: CMTimeValue(VideoPrep.storyMaxMs), timescale: 1000)
        }
        session.commitConfiguration()
        configured = true
    }

    func flip() {
        queue.async { [self] in
            let next: AVCaptureDevice.Position = position == .back ? .front : .back
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: next),
                  let input = try? AVCaptureDeviceInput(device: device) else { return }
            session.beginConfiguration()
            if let videoInput { session.removeInput(videoInput) }
            if session.canAddInput(input) { session.addInput(input); videoInput = input } else if let videoInput { session.addInput(videoInput) }
            session.commitConfiguration()
            DispatchQueue.main.async { self.position = next }
        }
    }

    func takePhoto() {
        queue.async { [self] in
            guard session.isRunning else { return }
            photoOutput.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
        }
    }

    func startRecording() {
        queue.async { [self] in
            guard session.isRunning, !movieOutput.isRecording else { return }
            if let connection = movieOutput.connection(with: .video), connection.isVideoMirroringSupported {
                connection.isVideoMirrored = position == .front
            }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("story-\(UUID().uuidString).mov")
            movieOutput.startRecording(to: url, recordingDelegate: self)
            DispatchQueue.main.async { self.recording = true; self.recordStart = Date() }
        }
    }

    func stopRecording() {
        queue.async { [self] in if movieOutput.isRecording { movieOutput.stopRecording() } }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard let data = photo.fileDataRepresentation(), var image = UIImage(data: data) else { return }
        if position == .front, let cg = image.cgImage { image = UIImage(cgImage: cg, scale: image.scale, orientation: .leftMirrored) }
        DispatchQueue.main.async { self.onPhoto?(image) }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo url: URL, from connections: [AVCaptureConnection], error: Error?) {
        // Al llegar a los 30 s también "falla", pero el archivo sirve.
        let finished = error == nil || ((error as NSError?)?.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool) == true
        DispatchQueue.main.async {
            self.recording = false
            self.recordStart = nil
            if finished { self.onVideo?(url) }
        }
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override static var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.preview.session = session
        view.preview.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}
}

struct StoryCameraView: View {
    let onClose: () -> Void
    let onPhoto: (UIImage) -> Void
    let onVideo: (URL) -> Void

    @State private var camera = StoryCameraModel()
    @State private var item: PhotosPickerItem?
    @State private var pressing = false
    @State private var pressStart: Date?
    @State private var now = Date()
    @State private var loading = false

    var body: some View {
        ZStack {
            preview
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .ignoresSafeArea(edges: .bottom)
            VStack {
                HStack {
                    CircleIconButton(icon: .close, label: L("Cerrar"), background: .black.opacity(0.45), action: onClose)
                    Spacer()
                    if camera.recording, let start = camera.recordStart {
                        Text(String(format: "0:%02d", min(30, Int(now.timeIntervalSince(start)))))
                            .font(AppFont.text(15, .bold).monospacedDigit()).foregroundStyle(.white)
                            .padding(.horizontal, 12).frame(height: 32)
                            .background(Theme.danger, in: Capsule())
                    }
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                .padding(.horizontal, 16).padding(.top, 8)
                Spacer()
                Text(camera.available == false ? L("Elige una foto o un video de tu galería.") : L("Toca para foto · mantén para video (30 s)"))
                    .font(AppFont.text(13, .semibold)).foregroundStyle(.white.opacity(0.85))
                    .shadow(color: .black.opacity(0.6), radius: 3)
                    .padding(.bottom, 14)
                HStack {
                    PhotosPicker(selection: $item, matching: .any(of: [.images, .videos]), preferredItemEncoding: .compatible) {
                        Image(systemName: "photo.on.rectangle")
                            .font(.system(size: 20, weight: .semibold)).foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                            .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .accessibilityLabel("Galería")
                    Spacer()
                    shutter
                    Spacer()
                    Button { camera.flip() } label: {
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                            .font(.system(size: 20, weight: .semibold)).foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                            .background(.black.opacity(0.45), in: Circle())
                    }
                    .disabled(camera.available != true || camera.recording)
                    .accessibilityLabel("Cambiar de cámara")
                }
                .padding(.horizontal, 28).padding(.bottom, 24)
            }
            if loading { ProgressView().tint(.white).padding(20).background(.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 16)) }
        }
        .task {
            camera.onPhoto = onPhoto
            camera.onVideo = onVideo
            #if DEBUG
            if DebugLaunch.enabled { camera.available = true; return }
            #endif
            await camera.start()
        }
        .task(id: camera.recording) {
            while camera.recording && !Task.isCancelled {
                now = Date()
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
        .onDisappear { camera.stop() }
        .onChange(of: item) { _, picked in
            guard let picked else { return }
            item = nil
            Task { await load(picked) }
        }
    }

    @ViewBuilder private var preview: some View {
        #if DEBUG
        if DebugLaunch.enabled {
            Image(uiImage: MockPhotos.image(4, beer: true, size: CGSize(width: 900, height: 1600))).resizable().scaledToFill()
        } else { livePreview }
        #else
        livePreview
        #endif
    }

    @ViewBuilder private var livePreview: some View {
        if camera.available == true {
            CameraPreview(session: camera.session)
        } else {
            ZStack {
                Theme.photo
                if camera.available == false {
                    VStack(spacing: 10) {
                        Icon(name: .camera, size: 40, lineWidth: 1.6).foregroundStyle(Theme.faint)
                        Text("La cámara no está disponible").font(AppFont.text(15, .semibold)).foregroundStyle(Theme.muted)
                    }
                }
            }
        }
    }

    /// Tocar = foto; mantener = grabar hasta soltar (o 30 s).
    private var shutter: some View {
        let fraction = camera.recordStart.map { min(1, now.timeIntervalSince($0) / (Double(VideoPrep.storyMaxMs) / 1000)) } ?? 0
        return ZStack {
            Circle().stroke(.white, lineWidth: 5).frame(width: 82, height: 82)
            Circle().trim(from: 0, to: fraction).stroke(Theme.danger, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90)).frame(width: 82, height: 82)
            Circle().fill(camera.recording ? Theme.danger : .white).frame(width: camera.recording ? 40 : 66, height: camera.recording ? 40 : 66)
                .animation(.snappy(duration: 0.2), value: camera.recording)
        }
        .contentShape(Circle())
        .opacity(camera.available == true ? 1 : 0.4)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard camera.available == true, pressStart == nil else { return }
                    pressStart = Date()
                    Task {
                        try? await Task.sleep(for: .milliseconds(300))
                        if pressStart != nil { camera.startRecording() }
                    }
                }
                .onEnded { _ in
                    guard camera.available == true else { return }
                    let held = Date().timeIntervalSince(pressStart ?? Date()) >= 0.3
                    pressStart = nil
                    if held || camera.recording { camera.stopRecording() } else { camera.takePhoto() }
                }
        )
        .accessibilityElement()
        .accessibilityLabel("Tomar foto")
        .accessibilityHint("Mantén presionado para grabar un video")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { camera.takePhoto() }
    }

    private func load(_ picked: PhotosPickerItem) async {
        loading = true
        defer { loading = false }
        if picked.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
            if let movie = try? await picked.loadTransferable(type: PickedMovie.self) { onVideo(movie.url) }
            return
        }
        if let data = try? await picked.loadTransferable(type: Data.self), let image = UIImage(data: data) { onPhoto(image) }
    }
}

// MARK: - Texto, lugar y publicar

struct StoryComposeView: View {
    @Environment(AppState.self) private var app
    let draft: StoryComposer.Draft
    let onBack: () -> Void
    let onFilters: () -> Void
    let onPublished: () -> Void

    @State private var caption = ""
    @State private var cafe: StoryCafe?
    @State private var drink = ""
    @State private var pickingPlace = false
    @State private var editingDrink = false
    @State private var busy = false
    @State private var error: String?
    @State private var player: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?
    @FocusState private var captionFocused: Bool

    var body: some View {
        ZStack {
            media
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .ignoresSafeArea(edges: .bottom)
                .onTapGesture { captionFocused = false }
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    CircleIconButton(icon: .back, label: L("Regresar"), background: .black.opacity(0.45), action: onBack)
                    Spacer()
                    if case .photo = draft {
                        chip(icon: "camera.filters", title: L("Filtros"), action: onFilters)
                    }
                    chip(icon: "mappin", title: cafe?.name ?? L("Lugar")) { pickingPlace = true }
                    chip(icon: "cup.and.saucer", title: drink.isEmpty ? L("Bebida") : drink) { editingDrink = true }
                }
                .padding(.horizontal, 16).padding(.top, 8)
                Spacer()
                if cafe != nil || !drink.isEmpty {
                    StoryTag(cafe: cafe, drink: drink.isEmpty ? nil : drink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                }
                TextField("", text: $caption, prompt: Text("Escribe algo…").foregroundStyle(.white.opacity(0.7)), axis: .vertical)
                    .lineLimit(1...4)
                    .font(AppFont.text(18, .semibold))
                    .foregroundStyle(.white)
                    .focused($captionFocused)
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(.black.opacity(0.4), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal, 16)
                    .onChange(of: caption) { _, v in if v.count > 200 { caption = String(v.prefix(200)) } }
                if let error {
                    Text(error).font(AppFont.text(13, .semibold)).foregroundStyle(.white)
                        .padding(10).background(Theme.danger.opacity(0.9), in: RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal, 16)
                }
                Button { Task { await publish() } } label: {
                    ZStack {
                        Text("Compartir story").opacity(busy ? 0 : 1)
                        if busy { ProgressView().tint(Theme.onAccent) }
                    }
                }
                .buttonStyle(PrimaryButtonStyle(height: 54))
                .disabled(busy)
                .padding(.horizontal, 16)
                Text("Sale 24 h en Inicio y luego queda en tu archivo. Ves quién la vio.")
                    .font(AppFont.text(12)).foregroundStyle(.white.opacity(0.7))
                    .padding(.bottom, 10)
            }
        }
        .onAppear { startVideo() }
        .onDisappear { player?.pause() }
        .sheet(isPresented: $pickingPlace) {
            StoryPlacePicker(selected: $cafe)
                .environment(app)
                .presentationDetents([.medium, .large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
        .alert("¿Qué tomas?", isPresented: $editingDrink) {
            TextField("Latte, IPA…", text: $drink)
            Button("Listo") { drink = String(drink.trimmingCharacters(in: .whitespaces).prefix(60)) }
            Button("Quitar", role: .destructive) { drink = "" }
        }
    }

    @ViewBuilder private var media: some View {
        switch draft {
        case .photo(let image, _, _):
            Color.black.overlay { Image(uiImage: image).resizable().scaledToFill() }.clipped()
        case .video:
            if let player { PlayerLayerView(player: player) } else { Theme.photo }
        }
    }

    private func chip(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 13, weight: .bold))
                Text(title).font(AppFont.text(13, .bold)).lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12).frame(height: 36)
            .frame(maxWidth: 130)
            .background(.black.opacity(0.45), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func startVideo() {
        guard case .video(let url) = draft, player == nil else { return }
        let item = AVPlayerItem(url: url)
        let queue = AVQueuePlayer()
        looper = AVPlayerLooper(player: queue, templateItem: item)
        player = queue
        queue.play()
    }

    private func publish() async {
        busy = true
        error = nil
        defer { busy = false }
        do {
            var upload: StoryUpload
            switch draft {
            case .photo(let image, _, _):
                guard let jpeg = await Task.detached(operation: { PhotoPrep.jpeg(from: image) }).value else { throw VideoPrep.PrepError.unreadable }
                upload = StoryUpload(media: try await app.api.upload(jpeg: jpeg), mediaType: .photo)
            case .video(let url):
                let prepared = try await VideoPrep.prepare(url, maxMs: VideoPrep.storyMaxMs)
                let data = try Data(contentsOf: prepared.mp4)
                let media = try await app.api.upload(APIClient.UploadFile(mp4: data))
                var poster: String?
                if let jpeg = prepared.poster { poster = try? await app.api.upload(jpeg: jpeg) }
                try? FileManager.default.removeItem(at: prepared.mp4)
                upload = StoryUpload(media: media, mediaType: .video, poster: poster, durationMs: prepared.durationMs)
            }
            upload.caption = caption
            upload.cafeId = cafe?.id
            upload.drink = drink
            _ = try await app.api.createStory(upload)
            app.storiesVersion += 1
            app.notice = L("Listo. Tu story dura 24 h.")
            onPublished()
        } catch {
            self.error = (error as? APIError)?.message ?? error.localizedDescription
        }
    }
}

/// Etiquetar un lugar: los de cerca o buscar.
struct StoryPlacePicker: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Binding var selected: StoryCafe?
    @State private var query = ""
    @State private var places: [Place] = []
    @State private var location = LocationProvider()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Etiquetar lugar").display(26, tracking: -0.03, lineHeight: 1)
                Spacer()
                CircleIconButton(icon: .close, label: L("Cerrar")) { dismiss() }
            }
            TextField("Buscar lugar", text: $query).fieldStyle()
            ScrollView {
                LazyVStack(spacing: 8) {
                    if selected != nil {
                        Button { selected = nil; dismiss() } label: {
                            Text("Quitar lugar").font(AppFont.text(15, .semibold)).foregroundStyle(Theme.danger).rowStyle()
                        }
                        .buttonStyle(.plain)
                    }
                    ForEach(places.filter { $0.id != nil && !$0.isGoogle }, id: \.key) { place in
                        Button {
                            selected = StoryCafe(id: place.id!, name: place.name, kind: place.kind)
                            dismiss()
                        } label: {
                            CafeListRow(name: place.name, subtitle: Format.distance(place.distanceM), rating: place.ratingAvg, kind: place.kind)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(20)
        .background(Theme.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task(id: query) { await load() }
    }

    private func load() async {
        let q = query.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty { try? await Task.sleep(for: .milliseconds(250)) }
        guard !Task.isCancelled else { return }
        let here = await location.currentIfAuthorized()
        if q.isEmpty {
            guard let here else { return }
            places = (try? await app.api.nearby(lat: here.latitude, lng: here.longitude)) ?? []
        } else {
            places = (try? await app.api.search(q, lat: here?.latitude, lng: here?.longitude)) ?? []
        }
    }
}
