import CoreImage
import SwiftUI
import UIKit

/// Editor de filtros reutilizable (calificar hoy; stories y chat en 1.4.0).
/// Recibe la foto original y lo que ya se había elegido; al confirmar entrega la foto final
/// (orientación aplicada, ≤ `maxSide` px) y la edición para poder volver a abrirla.
struct PhotoFilterEditor: View {
    let image: UIImage
    var maxSide: CGFloat = PhotoPrep.maxSide
    let onCancel: () -> Void
    let onDone: (UIImage, PhotoEdit) -> Void

    @State private var edit: PhotoEdit
    @State private var mode: Mode = .filters
    @State private var model = FilterPreviewModel()
    @State private var showOriginal = false
    @State private var exporting = false

    enum Mode: Hashable { case filters, adjust }

    init(image: UIImage, edit: PhotoEdit = PhotoEdit(), maxSide: CGFloat = PhotoPrep.maxSide,
         onCancel: @escaping () -> Void, onDone: @escaping (UIImage, PhotoEdit) -> Void) {
        self.image = image
        self.maxSide = maxSide
        self.onCancel = onCancel
        self.onDone = onDone
        _edit = State(initialValue: edit)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            preview
                .padding(.horizontal, 16)
                .padding(.top, 8)
            PillToggle(options: [(Mode.filters, L("Filtros")), (Mode.adjust, L("Ajustes"))], selection: $mode)
                .padding(.horizontal, 20)
                .padding(.top, 16)
            Group {
                switch mode {
                case .filters: filterStrip
                case .adjust: adjustments
                }
            }
            .frame(height: 190, alignment: .top)
            .padding(.top, 14)
        }
        .topInsetGuard()
        .background(Theme.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task {
            model.prepare(image)
            model.update(edit)
        }
        .onChange(of: edit) { _, value in model.update(value) }
        #if DEBUG
        .onAppear {
            guard DebugLaunch.enabled else { return }
            if let id = UserDefaults.standard.string(forKey: "filter") { edit.filterId = id }
            if UserDefaults.standard.bool(forKey: "adjust") {
                mode = .adjust
                edit.adjustments = PhotoAdjustments(brightness: 0.2, contrast: 0.1, warmth: 0.35, saturation: -0.15)
            }
        }
        #endif
    }

    // MARK: Partes

    private var header: some View {
        HStack {
            Button("Cancelar", action: onCancel)
                .font(AppFont.text(16, .semibold))
                .foregroundStyle(Theme.muted)
                .frame(minHeight: 44)
                .buttonStyle(.plain)
                .disabled(exporting)
            Spacer()
            Text("Edita tu foto").font(AppFont.display(20)).foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button { confirm() } label: {
                ZStack {
                    Text("Listo").opacity(exporting ? 0 : 1)
                    if exporting { ProgressView().tint(Theme.onAccent) }
                }
                .font(AppFont.text(16, .bold))
                .foregroundStyle(Theme.onAccent)
                .padding(.horizontal, 18).frame(minHeight: 40)
                .background(Theme.accent, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(exporting)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var preview: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.card)
                if let shown = showOriginal ? model.original : model.preview ?? model.original {
                    Image(uiImage: shown)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                } else {
                    ProgressView().tint(Theme.ink)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .overlay(alignment: .bottom) {
                if !edit.isIdentity {
                    Text(showOriginal ? L("Original") : L("Mantén presionado para ver el original"))
                        .font(AppFont.text(12, .semibold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12).frame(height: 28)
                        .background(Theme.bg.opacity(0.7), in: Capsule())
                        .padding(12)
                        .allowsHitTesting(false)
                }
            }
            .onLongPressGesture(minimumDuration: 0.15, maximumDistance: 40, perform: {}, onPressingChanged: { showOriginal = $0 })
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Tu foto con el filtro \(edit.filter.name)"))
    }

    private var filterStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(PhotoFilter.all) { filter in
                        FilterTile(filter: filter, thumbnail: model.thumbnails[filter.id], selected: filter.id == edit.filterId) {
                            withAnimation(.snappy(duration: 0.2)) { edit.filterId = filter.id }
                        }
                        .id(filter.id)
                    }
                }
                .padding(.horizontal, 20)
            }
            .onAppear { proxy.scrollTo(edit.filterId, anchor: .center) }
        }
    }

    private var adjustments: some View {
        VStack(spacing: 4) {
            AdjustSlider(title: L("Brillo"), value: $edit.adjustments.brightness)
            AdjustSlider(title: L("Contraste"), value: $edit.adjustments.contrast)
            AdjustSlider(title: L("Calidez"), value: $edit.adjustments.warmth)
            AdjustSlider(title: L("Saturación"), value: $edit.adjustments.saturation)
            HStack {
                Spacer()
                Button("Restablecer") { withAnimation(.snappy) { edit.adjustments = .zero } }
                    .font(AppFont.text(14, .semibold))
                    .foregroundStyle(edit.adjustments.isZero ? Theme.faint : Theme.accent)
                    .buttonStyle(.plain)
                    .disabled(edit.adjustments.isZero)
            }
        }
        .padding(.horizontal, 20)
    }

    /// El render a tamaño de subida solo pasa aquí, fuera del hilo principal.
    private func confirm() {
        exporting = true
        let image = image, edit = edit, maxSide = maxSide
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                PhotoFilterRenderer.export(image, edit: edit, maxSide: maxSide)
            }.value
            exporting = false
            onDone(result ?? image, edit)
        }
    }
}

// MARK: - Piezas

private struct FilterTile: View {
    let filter: PhotoFilter
    let thumbnail: UIImage?
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Color.clear
                    .frame(width: 76, height: 76)
                    .overlay {
                        if let thumbnail {
                            Image(uiImage: thumbnail).resizable().scaledToFill()
                        } else {
                            Theme.photo
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(selected ? Theme.accent : Theme.line, lineWidth: selected ? 3 : 1)
                    )
                Text(verbatim: filter.name)
                    .font(AppFont.text(12, selected ? .bold : .semibold))
                    .foregroundStyle(selected ? Theme.accent : Theme.muted)
                    .lineLimit(1)
                    .fixedSize()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: filter.name))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct AdjustSlider: View {
    let title: String
    @Binding var value: Double

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(AppFont.text(14, .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 92, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Slider(value: $value, in: -1...1)
                .tint(Theme.accent)
            Text(PhotoFilterEditorLabel.value(value))
                .font(AppFont.text(13, .bold).monospacedDigit())
                .foregroundStyle(value == 0 ? Theme.faint : Theme.ink)
                .frame(width: 40, alignment: .trailing)
        }
        .frame(minHeight: 36)
        .contentShape(Rectangle())
        // Doble toque regresa a 0.
        .onTapGesture(count: 2) { withAnimation(.snappy) { value = 0 } }
        .accessibilityElement(children: .combine)
    }
}

/// El número junto a cada slider de Ajustes (−100…+100).
enum PhotoFilterEditorLabel {
    static func value(_ value: Double) -> String {
        let n = Int((value * 100).rounded())
        return n > 0 ? "+\(n)" : "\(n)"
    }
}

// MARK: - Vista previa rápida

/// Vista previa en vivo: reduce la foto una vez (pantalla y miniaturas) y vuelve a filtrar solo esa copia.
/// Si llegan cambios mientras pinta, se queda con el último (sin cola).
@Observable
@MainActor
final class FilterPreviewModel {
    private(set) var original: UIImage?
    private(set) var preview: UIImage?
    private(set) var thumbnails: [String: UIImage] = [:]

    /// Lado largo de la vista previa (≈ ancho de pantalla en pixeles) y de las miniaturas.
    static let previewSide: CGFloat = 1280
    static let thumbnailSide: CGFloat = 200

    @ObservationIgnored private var base: CIImage?
    @ObservationIgnored private var rendering = false
    @ObservationIgnored private var pending: PhotoEdit?

    func prepare(_ image: UIImage) {
        guard base == nil else { return }
        let ready = Task.detached(priority: .userInitiated) { () -> (CIImage?, UIImage?, [String: UIImage]) in
            let base = PhotoFilterRenderer.downscaled(image, maxSide: Self.previewSide)
            let shown = base.flatMap(PhotoFilterRenderer.render)
            var thumbs: [String: UIImage] = [:]
            if let small = PhotoFilterRenderer.downscaled(image, maxSide: Self.thumbnailSide) {
                for filter in PhotoFilter.all {
                    thumbs[filter.id] = PhotoFilterRenderer.render(PhotoFilterRenderer.apply(PhotoEdit(filterId: filter.id), to: small))
                }
            }
            return (base, shown, thumbs)
        }
        Task {
            let (base, shown, thumbs) = await ready.value
            self.base = base
            self.original = shown
            self.thumbnails = thumbs
            if let pending { self.pending = nil; update(pending) }
        }
    }

    func update(_ edit: PhotoEdit) {
        guard let base, !rendering else { pending = edit; return }
        if edit.isIdentity { preview = original; return }
        rendering = true
        Task {
            let image = await Task.detached(priority: .userInitiated) {
                PhotoFilterRenderer.render(PhotoFilterRenderer.apply(edit, to: base))
            }.value
            preview = image
            rendering = false
            if let next = pending { pending = nil; update(next) }
        }
    }
}
