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
final class PhotoDraft: Identifiable {
    let id = UUID()
    /// v12: foto que la calificación ya tenía (al editarla): no se vuelve a subir.
    private(set) var remote: CheckinPhoto?

    init(remote: CheckinPhoto? = nil) { self.remote = remote }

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
        remote = nil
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

    /// Sube a R2 con progreso. Regresa nil (y deja `error`) si falla. La que ya estaba regresa su `id`.
    func upload(with api: APIClient) async -> String? {
        if let remote { return remote.id }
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

/// v12: las fotos de una calificación, hasta `max`; la primera es la portada.
@Observable
@MainActor
final class PhotoSet {
    static let max = 6

    private(set) var drafts: [PhotoDraft]
    /// La que se ve en grande.
    var selectedId: UUID?
    var error: String?
    var loading = false

    init(_ photos: [CheckinPhoto] = []) {
        drafts = photos.map { PhotoDraft(remote: $0) }
        selectedId = drafts.first?.id
    }

    var isEmpty: Bool { drafts.isEmpty }
    var room: Int { Swift.max(0, Self.max - drafts.count) }
    var selected: PhotoDraft? { drafts.first { $0.id == selectedId } ?? drafts.first }
    /// Ids de las que ya tenía la calificación, para saber si algo cambió.
    var remoteIds: [String]? { drafts.contains { $0.remote == nil } ? nil : drafts.compactMap { $0.remote?.id } }
    var uploadError: String? { drafts.compactMap(\.error).first }
    /// Avance de todas juntas, de 0 a 1; nil si no se está subiendo.
    var progress: Double? {
        guard let i = drafts.firstIndex(where: { $0.progress != nil }) else { return nil }
        return (Double(i) + (drafts[i].progress ?? 0)) / Double(drafts.count)
    }

    func add(_ image: UIImage, original: UIImage? = nil, edit: PhotoEdit = PhotoEdit()) {
        guard room > 0 else { return }
        let draft = PhotoDraft()
        draft.set(image, original: original, edit: edit)
        drafts.append(draft)
        selectedId = draft.id
    }

    func remove(_ draft: PhotoDraft) {
        guard let i = drafts.firstIndex(where: { $0.id == draft.id }) else { return }
        drafts.remove(at: i)
        selectedId = drafts.isEmpty ? nil : drafts[min(i, drafts.count - 1)].id
    }

    /// La pasa al principio: es la que sale en el mapa, la lista y el chat.
    func makeCover(_ draft: PhotoDraft) {
        guard let i = drafts.firstIndex(where: { $0.id == draft.id }), i > 0 else { return }
        drafts.insert(drafts.remove(at: i), at: 0)
    }

    /// Las fotos elegidas en la galería que se pudieron abrir.
    func load(_ items: [PhotosPickerItem]) async -> [UIImage] {
        loading = true
        error = nil
        defer { loading = false }
        var images: [UIImage] = []
        for item in items.prefix(room) {
            if let raw = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: raw) { images.append(image) }
        }
        if images.count < min(items.count, room) { error = L("No pudimos abrir esa foto. Prueba con otra.") }
        return images
    }

    /// La foto que reemplaza a otra ("Cambiar"). Nil y `error` si no se pudo abrir.
    func open(_ item: PhotosPickerItem) async -> UIImage? {
        loading = true
        error = nil
        defer { loading = false }
        guard let raw = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: raw) else {
            error = L("No pudimos abrir esa foto. Prueba con otra.")
            return nil
        }
        return image
    }

    func clearErrors() {
        error = nil
        drafts.forEach { $0.error = nil }
    }

    /// Sube las que falten, una por una. Nil si alguna falló (las que sí subieron no se repiten al reintentar).
    func upload(with api: APIClient) async -> [String]? {
        var ids: [String] = []
        for draft in drafts {
            guard let id = await draft.upload(with: api) else { return nil }
            ids.append(id)
        }
        return ids
    }
}

// MARK: - Elegir o tomar

/// Bloque de fotos al calificar y al editar: la elegida en grande, las demás en tira con "+" hasta llegar al máximo.
/// Una foto (de la cámara o la galería) pasa por el editor de filtros; si eliges varias entran directo y cada una
/// se edita con su botón "Filtros".
struct PhotoPickerSection: View {
    let photos: PhotoSet
    let busy: Bool

    @State private var items: [PhotosPickerItem] = []
    @State private var camera = false
    /// Foto recién tomada: el editor se abre cuando la cámara termina de cerrarse.
    @State private var captured: UIImage?
    @State private var editing: FilterSession?
    /// La que se está editando; nil = foto nueva.
    @State private var editingDraft: PhotoDraft?
    /// "Cambiar" (galería) y "Otra" (cámara): la foto nueva toma el lugar de esta.
    @State private var replacement: PhotosPickerItem?
    @State private var replacing: PhotoDraft?
    private let hasCamera = UIImagePickerController.isSourceTypeAvailable(.camera)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let draft = photos.selected {
                preview(draft)
                strip
            } else {
                empty
            }
            // Si la subida falla, el aviso con Reintentar vive junto al botón de publicar (PhotoUploadError).
            if let error = photos.error {
                Text(error).font(AppFont.text(14, .semibold)).foregroundStyle(Color(hex: 0xFF8A6B))
            }
        }
        .onChange(of: items) { _, picked in
            guard !picked.isEmpty else { return }
            items = []
            Task {
                let images = await photos.load(picked)
                if images.count == 1 {
                    editingDraft = nil
                    editing = FilterSession(image: images[0])
                } else {
                    images.forEach { photos.add($0) }
                }
            }
        }
        .onChange(of: replacement) { _, picked in
            guard let picked, let draft = photos.selected else { return }
            replacement = nil
            Task {
                if let image = await photos.open(picked) { editingDraft = draft; editing = FilterSession(image: image) }
            }
        }
        .fullScreenCover(isPresented: $camera, onDismiss: {
            if let captured { editingDraft = replacing; editing = FilterSession(image: captured) }
            captured = nil
            replacing = nil
        }) {
            CameraPicker { captured = $0 }
                .ignoresSafeArea()
        }
        .fullScreenCover(item: $editing) { session in
            PhotoFilterEditor(image: session.image, edit: session.edit) {
                editing = nil
            } onDone: { rendered, edit in
                if let editingDraft {
                    editingDraft.set(rendered, original: session.image, edit: edit)
                } else {
                    photos.add(rendered, original: session.image, edit: edit)
                }
                editing = nil
            }
        }
        #if DEBUG
        .onAppear {
            // `-screen filters`: el editor abierto sobre una foto de ejemplo.
            if DebugLaunch.enabled, UserDefaults.standard.string(forKey: "screen") == "filters", editing == nil, photos.isEmpty {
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

    private func gallery<Label: View>(@ViewBuilder _ label: () -> Label) -> some View {
        PhotosPicker(selection: $items, maxSelectionCount: photos.room, selectionBehavior: .ordered, matching: .images,
                     preferredItemEncoding: .compatible, label: label)
            .buttonStyle(.plain)
    }

    /// Miniaturas y, si caben más, cámara y galería.
    private var strip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(photos.drafts) { draft in
                    let on = draft.id == photos.selected?.id
                    let number = (photos.drafts.firstIndex { $0.id == draft.id } ?? 0) + 1
                    Button { photos.selectedId = draft.id } label: {
                        Color.clear.frame(width: 64, height: 64)
                            .overlay { DraftImage(draft: draft) }
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(on ? Theme.accent : Theme.line, lineWidth: on ? 3 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Foto \(number)")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
                if photos.room > 0, !busy {
                    if hasCamera {
                        Button { camera = true } label: { addTile(.camera) }.buttonStyle(.plain).accessibilityLabel("Cámara")
                    }
                    gallery { addTile(.plus) }.accessibilityLabel("Agregar más fotos")
                }
                if photos.loading { ProgressView().tint(Theme.ink).frame(width: 44) }
            }
        }
    }

    private func addTile(_ icon: IconName) -> some View {
        Icon(name: icon, size: 22)
            .foregroundStyle(Theme.accent)
            .frame(width: 64, height: 64)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.starOff, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
            .contentShape(Rectangle())
    }

    private var empty: some View {
        VStack(spacing: 14) {
            Icon(name: .camera, size: 30, lineWidth: 1.8)
                .foregroundStyle(Theme.accent)
                .frame(width: 60, height: 60)
                .background(Theme.photo, in: Circle())
            VStack(spacing: 3) {
                Text("Agrega una foto").font(AppFont.display(20)).foregroundStyle(Theme.ink)
                Text("Lo que tomaste, el lugar, la barra. Hasta \(PhotoSet.max).").font(AppFont.text(13)).foregroundStyle(Theme.muted)
            }
            HStack(spacing: 10) {
                if hasCamera {
                    Button { camera = true } label: { pill(.camera, L("Cámara")) }
                        .buttonStyle(.plain)
                }
                gallery { pill(.photo, L("Galería")) }
            }
            if photos.loading { ProgressView().tint(Theme.ink) }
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

    private func preview(_ draft: PhotoDraft) -> some View {
        Color.clear
            .frame(height: 240)
            .overlay { DraftImage(draft: draft) }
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
                            Button { replacing = draft; camera = true } label: { chip(L("Otra")) }.buttonStyle(.plain)
                        }
                        PhotosPicker(selection: $replacement, matching: .images, preferredItemEncoding: .compatible) { chip(L("Cambiar")) }
                            .buttonStyle(.plain)
                        Button { withAnimation(.snappy) { photos.remove(draft) } } label: { chip(L("Quitar")) }
                            .buttonStyle(.plain)
                    }
                    .padding(12)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if !busy, draft.progress == nil, let original = draft.original {
                    Button { editingDraft = draft; editing = FilterSession(image: original, edit: draft.edit) } label: {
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
            .overlay(alignment: .bottomTrailing) {
                if !busy, draft.progress == nil, draft.id != photos.drafts.first?.id {
                    Button { withAnimation(.snappy) { photos.makeCover(draft) } } label: { chip(L("Hacer portada")) }
                        .buttonStyle(.plain)
                        .padding(12)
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

/// La foto de un borrador: la que elegiste o la que la calificación ya tenía.
private struct DraftImage: View {
    let draft: PhotoDraft

    var body: some View {
        if let image = draft.image {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            PhotoBlock(url: draft.remote?.url)
        }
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
    let id: String
    let url: URL
    let caption: String
    var cafeId: Int?
    /// La calificación de la foto (para el corazón del pie).
    var checkin: Checkin?
}

extension PhotoItem {
    /// Fotos de una lista de check-ins. `place` agrega el nombre del lugar al pie (para el perfil).
    static func from(_ checkins: [Checkin], place: Bool) -> [PhotoItem] {
        checkins.flatMap { c in
            let who = place ? c.cafe.name : c.user.username.map { "@\($0)" }
            return c.allPhotoUrls.enumerated().map { i, url in
                PhotoItem(id: "\(c.id)-\(i)", url: url, caption: Format.dot(who, "★ \(Format.rating(c.rating))", c.drink), cafeId: c.cafe.id, checkin: c)
            }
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
    @State var current: String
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
