import PhotosUI
import SwiftUI
import UIKit

// MARK: - Preparar y subir

enum PhotoPrep {
    /// Lado más largo que mandamos a R2.
    static let maxSide: CGFloat = 2000
    static let quality: CGFloat = 0.8

    /// Tamaño en pixeles después de reducir (nunca agranda).
    static func targetSize(for pixels: CGSize, maxSide: CGFloat = maxSide) -> CGSize {
        let longest = max(pixels.width, pixels.height)
        guard longest > maxSide, longest > 0 else { return pixels }
        let k = maxSide / longest
        return CGSize(width: (pixels.width * k).rounded(), height: (pixels.height * k).rounded())
    }

    /// Reduce a máximo 2000 px (ya con la orientación aplicada) y codifica a JPEG ~0.8.
    static func jpeg(from image: UIImage) -> Data? {
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let target = targetSize(for: pixels)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let rendered = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return rendered.jpegData(compressionQuality: quality)
    }

    /// Lado de la foto de perfil que mandamos (el server la deja en 400×400).
    static let avatarSide: CGFloat = 800

    /// Cuadro centrado más grande que cabe en la foto.
    static func squareCrop(for pixels: CGSize) -> CGRect {
        let side = min(pixels.width, pixels.height)
        return CGRect(x: ((pixels.width - side) / 2).rounded(.down), y: ((pixels.height - side) / 2).rounded(.down), width: side, height: side)
    }

    /// Foto de perfil: recorte cuadrado al centro, máximo `avatarSide` px, JPEG.
    static func avatarJpeg(from image: UIImage, side maxSide: CGFloat = avatarSide) -> Data? {
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        guard pixels.width > 0, pixels.height > 0 else { return nil }
        let crop = squareCrop(for: pixels)
        let side = min(maxSide, crop.width)
        let k = side / crop.width
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let rendered = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            // Se dibuja la foto entera, corrida para que el cuadro del centro quede en (0, 0).
            image.draw(in: CGRect(x: -crop.minX * k, y: -crop.minY * k, width: pixels.width * k, height: pixels.height * k))
        }
        return rendered.jpegData(compressionQuality: quality)
    }
}

/// La foto de la calificación: vista previa, JPEG listo, progreso de subida y error para reintentar.
@Observable
@MainActor
final class PhotoDraft {
    /// La foto con el filtro ya aplicado (la que se ve y se sube).
    var image: UIImage?
    /// La foto tal como se eligió y el filtro elegido, para volver a abrir el editor sin acumular filtros.
    private(set) var original: UIImage?
    private(set) var edit = PhotoEdit()
    var data: Data?
    var preparing = false
    var progress: Double?
    var error: String?
    /// Si ya se subió, el signed_id para no volver a subirla al reintentar.
    private(set) var signedId: String?

    func set(_ picked: UIImage?, original: UIImage? = nil, edit: PhotoEdit = PhotoEdit()) {
        self.original = original ?? picked
        self.edit = edit
        signedId = nil
        error = nil
        image = picked
        data = nil
        guard let picked else { return }
        preparing = true
        Task.detached(priority: .userInitiated) {
            let jpeg = PhotoPrep.jpeg(from: picked)
            await MainActor.run {
                guard self.image === picked else { return }
                self.data = jpeg
                self.preparing = false
                if jpeg == nil { self.error = L("No pudimos leer esa foto. Prueba con otra.") }
            }
        }
    }

    /// Abre la foto de la galería (para pasarla por el editor de filtros). Nil y `error` si no se pudo.
    func load(_ item: PhotosPickerItem?) async -> UIImage? {
        guard let item else { return nil }
        preparing = true
        defer { preparing = false }
        guard let raw = try? await item.loadTransferable(type: Data.self), let picked = UIImage(data: raw) else {
            error = L("No pudimos abrir esa foto. Prueba con otra.")
            return nil
        }
        error = nil
        return picked
    }

    func clear() { set(nil) }

    /// Sube a R2 con progreso. Regresa nil (y deja `error`) si falla.
    func upload(with api: APIClient) async -> String? {
        if let signedId { return signedId }
        while preparing { try? await Task.sleep(for: .milliseconds(50)) }
        guard let data else { return nil }
        progress = 0
        defer { progress = nil }
        do {
            let id = try await api.upload(jpeg: data) { value in
                Task { @MainActor in if self.progress != nil { self.progress = value } }
            }
            signedId = id
            return id
        } catch {
            self.error = L("No se pudo subir la foto. Revisa tu conexión e intenta de nuevo.")
            return nil
        }
    }
}

// MARK: - Elegir o tomar

/// Bloque de foto del paso 2: grande y primero. Cámara o galería; vista previa con progreso; reintentar si falla.
struct PhotoPickerSection: View {
    let draft: PhotoDraft
    let busy: Bool

    @State private var item: PhotosPickerItem?
    @State private var camera = false
    /// Foto recién tomada: el editor se abre cuando la cámara termina de cerrarse.
    @State private var captured: UIImage?
    @State private var editing: FilterSession?
    private let hasCamera = UIImagePickerController.isSourceTypeAvailable(.camera)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let image = draft.image {
                preview(image)
            } else {
                empty
            }
            // Si la subida falla, el aviso con Reintentar vive junto al botón de publicar (PhotoUploadError).
            if let error = draft.error, draft.image == nil {
                Text(error).font(AppFont.text(14, .semibold)).foregroundStyle(Color(hex: 0xFF8A6B))
            }
        }
        .onChange(of: item) { _, picked in
            guard picked != nil else { return }
            Task {
                if let image = await draft.load(picked) { editing = FilterSession(image: image) }
                item = nil
            }
        }
        .fullScreenCover(isPresented: $camera, onDismiss: {
            if let captured { editing = FilterSession(image: captured) }
            captured = nil
        }) {
            CameraPicker { captured = $0 }
                .ignoresSafeArea()
        }
        .fullScreenCover(item: $editing) { session in
            PhotoFilterEditor(image: session.image, edit: session.edit) {
                editing = nil
            } onDone: { rendered, edit in
                draft.set(rendered, original: session.image, edit: edit)
                editing = nil
            }
        }
        #if DEBUG
        .onAppear {
            // `-screen filters`: el editor abierto sobre una foto de ejemplo.
            if DebugLaunch.enabled, UserDefaults.standard.string(forKey: "screen") == "filters", editing == nil, draft.image == nil {
                editing = FilterSession(image: MockPhotos.image(1, beer: UserDefaults.standard.string(forKey: "kind") == "beer", size: CGSize(width: 1200, height: 1600)))
            }
        }
        #endif
    }

    struct FilterSession: Identifiable {
        let id = UUID()
        let image: UIImage
        var edit = PhotoEdit()
    }

    private var empty: some View {
        VStack(spacing: 14) {
            Icon(name: .camera, size: 30, lineWidth: 1.8)
                .foregroundStyle(Theme.accent)
                .frame(width: 60, height: 60)
                .background(Theme.photo, in: Circle())
            VStack(spacing: 3) {
                Text("Agrega una foto").font(AppFont.display(20)).foregroundStyle(Theme.ink)
                Text("Lo que tomaste, el lugar, la barra.").font(AppFont.text(13)).foregroundStyle(Theme.muted)
            }
            HStack(spacing: 10) {
                if hasCamera {
                    Button { camera = true } label: { pill(.camera, L("Cámara")) }
                        .buttonStyle(.plain)
                }
                PhotosPicker(selection: $item, matching: .images, preferredItemEncoding: .compatible) { pill(.photo, L("Galería")) }
                    .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22).padding(.horizontal, 16)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.starOff, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
    }

    private func pill(_ icon: IconName, _ title: String) -> some View {
        HStack(spacing: 8) {
            Icon(name: icon, size: 18)
            Text(title).font(AppFont.text(15, .semibold))
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 18).frame(minHeight: 44)
        .background(Theme.bg, in: Capsule())
        .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
        .contentShape(Capsule())
    }

    private func preview(_ image: UIImage) -> some View {
        Color.clear
            .frame(height: 240)
            .overlay { Image(uiImage: image).resizable().scaledToFill() }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(alignment: .bottom) {
                if let progress = draft.progress {
                    GeometryReader { g in
                        Capsule().fill(Theme.bg.opacity(0.7))
                            .overlay(alignment: .leading) {
                                Capsule().fill(Theme.accent).frame(width: max(8, g.size.width * progress))
                            }
                    }
                    .frame(height: 8)
                    .padding(14)
                    .animation(.linear(duration: 0.15), value: progress)
                    .accessibilityElement()
                    .accessibilityLabel("Subiendo foto")
                    .accessibilityValue("\(Int(progress * 100)) por ciento")
                }
            }
            .overlay(alignment: .topTrailing) {
                if !busy {
                    HStack(spacing: 8) {
                        if hasCamera {
                            Button { camera = true } label: { chip(L("Otra")) }.buttonStyle(.plain)
                        }
                        PhotosPicker(selection: $item, matching: .images, preferredItemEncoding: .compatible) { chip(L("Cambiar")) }
                            .buttonStyle(.plain)
                        Button { item = nil; draft.clear() } label: { chip(L("Quitar")) }
                            .buttonStyle(.plain)
                    }
                    .padding(12)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if !busy, draft.progress == nil, let original = draft.original {
                    Button { editing = FilterSession(image: original, edit: draft.edit) } label: {
                        HStack(spacing: 6) {
                            Icon(name: .sliders, size: 16)
                            Text(draft.edit.isIdentity ? L("Filtros") : draft.edit.filter.isOriginal ? L("Ajustes") : draft.edit.filter.name)
                        }
                        .font(AppFont.text(13, .bold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12).frame(height: 32)
                        .background(Theme.bg.opacity(0.85), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(12)
                    .accessibilityLabel("Filtros")
                }
            }
            .overlay {
                if draft.preparing { ProgressView().tint(Theme.ink) }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Tu foto")
    }

    private func chip(_ title: String) -> some View {
        Text(title)
            .font(AppFont.text(13, .bold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 12).frame(height: 32)
            .background(Theme.bg.opacity(0.85), in: Capsule())
    }
}

/// "No se pudo subir la foto" con Reintentar y Publicar sin foto.
struct PhotoUploadError: View {
    let message: String
    let retry: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(message).font(AppFont.text(14, .semibold)).foregroundStyle(Color(hex: 0xFF8A6B))
            HStack(spacing: 10) {
                Button("Reintentar") { retry(true) }
                    .buttonStyle(PrimaryButtonStyle(height: 44, size: 15))
                Button("Publicar sin foto") { retry(false) }
                    .buttonStyle(SecondaryButtonStyle(height: 44, size: 15))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: 0x2E1A14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}

/// La cámara del sistema.
struct CameraPicker: UIViewControllerRepresentable {
    let onPick: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onPick(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

// MARK: - Ver

struct PhotoItem: Identifiable, Hashable {
    let id: Int
    let url: URL
    let caption: String
    var cafeId: Int?
    /// La calificación de la foto (para el corazón del pie).
    var checkin: Checkin?
}

extension PhotoItem {
    /// Fotos de una lista de check-ins. `place` agrega el nombre del lugar al pie (para el perfil).
    static func from(_ checkins: [Checkin], place: Bool) -> [PhotoItem] {
        checkins.compactMap { c in
            guard let url = c.photoUrl else { return nil }
            let who = place ? c.cafe.name : c.user.username.map { "@\($0)" }
            return PhotoItem(id: c.id, url: url, caption: Format.dot(who, "★ \(Format.rating(c.rating))", c.drink), cafeId: c.cafe.id, checkin: c)
        }
    }
}

/// "FOTOS 12": cuadrícula de 3 columnas (la primera grande) que abre el visor.
struct PhotoGrid: View {
    let title: String
    let photos: [PhotoItem]
    var max = 7

    @Environment(AppState.self) private var app
    @State private var open: PhotoItem?

    var body: some View {
        if !photos.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    SectionLabel(text: title)
                    Text("\(photos.count)").font(AppFont.text(13, .bold)).foregroundStyle(Theme.faint)
                }
                let shown = Array(photos.prefix(max))
                let extra = photos.count - shown.count
                Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                    ForEach(rows(shown), id: \.self) { row in
                        GridRow {
                            ForEach(row) { photo in
                                tile(photo, more: photo == shown.last && extra > 0 ? extra : 0)
                                    .gridCellColumns(shown.count == 1 ? 3 : (photo == shown.first ? 2 : 1))
                            }
                        }
                    }
                }
            }
            #if DEBUG
            .onAppear { if DebugLaunch.enabled, UserDefaults.standard.bool(forKey: "viewer"), open == nil { open = photos.first } }
            #endif
            .fullScreenCover(item: $open) { start in
                PhotoViewer(photos: photos, start: start)
                    .environment(app)
            }
        }
    }

    /// Primera fila: la foto 1 a doble ancho y la 2; después de tres en tres.
    private func rows(_ shown: [PhotoItem]) -> [[PhotoItem]] {
        guard shown.count > 1 else { return [shown] }
        var rows = [Array(shown.prefix(2))]
        var rest = Array(shown.dropFirst(2))
        while !rest.isEmpty {
            rows.append(Array(rest.prefix(3)))
            rest = Array(rest.dropFirst(3))
        }
        return rows
    }

    private func tile(_ photo: PhotoItem, more: Int) -> some View {
        Button { open = photo } label: {
            PhotoBlock(url: photo.url)
                .frame(maxWidth: .infinity)
                .frame(height: photos.count == 1 ? 220 : (photos.prefix(2).contains(photo) ? 170 : 110))
                .overlay {
                    if more > 0 {
                        Theme.bg.opacity(0.6)
                        Text("+\(more)").font(AppFont.display(24)).foregroundStyle(Theme.ink)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ver foto: \(photo.caption)")
    }
}

/// Visor a pantalla completa: deslizar entre fotos, pellizcar para acercar, pie con quién y qué.
struct PhotoViewer: View {
    @Environment(AppState.self) private var app
    let photos: [PhotoItem]
    @State var current: Int
    @State private var likesFor: LikesTarget?

    struct LikesTarget: Identifiable { let id: Int }
    @Environment(\.dismiss) private var dismiss

    init(photos: [PhotoItem], start: PhotoItem) {
        self.photos = photos
        _current = State(initialValue: start.id)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            TabView(selection: $current) {
                ForEach(photos) { photo in
                    ZoomableImage(url: photo.url).tag(photo.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()
        }
        .overlay(alignment: .top) {
            HStack {
                if let i = photos.firstIndex(where: { $0.id == current }), photos.count > 1 {
                    Text("\(i + 1) / \(photos.count)").font(AppFont.text(14, .bold)).foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12).frame(height: 32)
                        .background(Theme.bg.opacity(0.7), in: Capsule())
                }
                Spacer()
                CircleIconButton(icon: .close, label: L("Cerrar"), background: Theme.bg.opacity(0.7)) { dismiss() }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .overlay(alignment: .bottom) {
            if let photo = photos.first(where: { $0.id == current }), !photo.caption.isEmpty || photo.checkin != nil {
                HStack(spacing: 8) {
                    Text(photo.caption)
                        .font(AppFont.text(15, .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let checkin = photo.checkin {
                        LikeButton(checkin: checkin, size: 22, onShowLikes: { likesFor = LikesTarget(id: $0) }, color: Theme.ink)
                    }
                }
                .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 8)
                .background(LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
            }
        }
        .sheet(item: $likesFor) { target in
            LikesSheet(checkinId: target.id)
                .environment(app)
                .presentationDetents([.medium, .large])
            .presentationBackground(Theme.bg)
            .presentationCornerRadius(32)
        }
        .preferredColorScheme(.dark)
        .statusBarHidden()
    }
}

private struct ZoomableImage: View {
    let url: URL
    @State private var scale: CGFloat = 1
    @State private var committed: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image): image.resizable().scaledToFit()
            case .failure: Icon(name: .photo, size: 48, lineWidth: 1.6).foregroundStyle(Theme.faint)
            default: ProgressView().tint(Theme.ink)
            }
        }
        .scaleEffect(scale)
        .offset(offset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .gesture(
            MagnifyGesture()
                .onChanged { scale = min(4, max(1, committed * $0.magnification)) }
                .onEnded { _ in
                    committed = scale
                    if scale == 1 { withAnimation(.snappy) { offset = .zero; lastOffset = .zero } }
                }
        )
        .simultaneousGesture(
            DragGesture()
                .onChanged { value in
                    guard scale > 1 else { return }
                    offset = CGSize(width: lastOffset.width + value.translation.width, height: lastOffset.height + value.translation.height)
                }
                .onEnded { _ in lastOffset = offset },
            including: scale > 1 ? .all : .subviews
        )
        .onTapGesture(count: 2) {
            withAnimation(.snappy) {
                scale = scale > 1 ? 1 : 2.5
                committed = scale
                if scale == 1 { offset = .zero; lastOffset = .zero }
            }
        }
    }
}
