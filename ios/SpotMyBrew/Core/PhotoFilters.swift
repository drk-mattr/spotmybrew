import CoreImage
import CoreImage.CIFilterBuiltins
import Metal
import UIKit

// MARK: - Definiciones (datos)

/// Un filtro de foto descrito como datos: los mismos pasos de Core Image, distintos números.
/// Los nombres son iguales en todos los idiomas (contrato v7 §1), por eso no van al catálogo.
/// Se usa al calificar y, en 1.4.0, en stories y chat.
struct PhotoFilter: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    /// Efecto de Core Image que va primero (`CIPhotoEffectNoir`…), si hay.
    var effect: String?
    /// 0…1: mezcla de `CISepiaTone`.
    var sepia: Double = 0
    /// Multiplicadores de `CIColorControls` (1 = igual).
    var saturation: Double = 1
    var contrast: Double = 1
    /// Suma de `CIColorControls` (−1…1; 0 = igual).
    var brightness: Double = 0
    /// −1 (frío/azul) … 1 (cálido/naranja).
    var warmth: Double = 0
    /// Ganancia por canal (r, g, b) después de la calidez.
    var gains: [Double] = [1, 1, 1]
    /// 0…0.3: levanta las sombras y baja los blancos (look desvanecido).
    var fade: Double = 0

    var isOriginal: Bool { id == PhotoFilter.original.id }
}

extension PhotoFilter {
    static let original = PhotoFilter(id: "original", name: "Original")

    /// El orden es el de la tira. Agregar un filtro = agregar una línea aquí.
    static let all: [PhotoFilter] = [
        original,
        PhotoFilter(id: "espresso", name: "Espresso", saturation: 1.1, contrast: 1.22, brightness: -0.02, warmth: 0.45),
        PhotoFilter(id: "latte", name: "Latte", saturation: 0.82, contrast: 0.9, brightness: 0.05, warmth: 0.2, gains: [1.02, 1.0, 0.96], fade: 0.06),
        PhotoFilter(id: "coldbrew", name: "Cold Brew", saturation: 0.92, contrast: 1.06, warmth: -0.6, gains: [0.96, 1.0, 1.06]),
        PhotoFilter(id: "lager", name: "Lager", saturation: 1.18, contrast: 1.04, brightness: 0.07, warmth: 0.35, gains: [1.05, 1.02, 0.9]),
        PhotoFilter(id: "stout", name: "Stout", effect: "CIPhotoEffectNoir", contrast: 1.18, brightness: -0.02),
        PhotoFilter(id: "hazy", name: "Hazy", saturation: 0.85, contrast: 0.86, brightness: 0.03, warmth: 0.1, fade: 0.16),
        PhotoFilter(id: "roast", name: "Roast", sepia: 0.85, saturation: 1.1, contrast: 1.12, brightness: -0.04, warmth: 0.25),
    ]

    static func named(_ id: String?) -> PhotoFilter { all.first { $0.id == id } ?? original }
}

/// Los "Ajustes" que el usuario mueve encima del filtro. Todos van de −1 a 1 (0 = sin cambio).
struct PhotoAdjustments: Hashable, Sendable {
    var brightness: Double = 0
    var contrast: Double = 0
    var warmth: Double = 0
    var saturation: Double = 0

    static let zero = PhotoAdjustments()
    var isZero: Bool { self == .zero }

    /// Rango que cubre cada slider en las unidades de Core Image.
    static let brightnessRange = 0.15
    static let contrastRange = 0.3
    static let warmthRange = 0.6
    static let saturationRange = 0.6

    static func clamp(_ v: Double) -> Double { min(1, max(-1, v)) }
}

/// Lo que se eligió en el editor: filtro + ajustes. Se guarda junto al original para volver a editar.
struct PhotoEdit: Hashable, Sendable {
    var filterId = PhotoFilter.original.id
    var adjustments = PhotoAdjustments()

    var filter: PhotoFilter { PhotoFilter.named(filterId) }
    /// Sin filtro ni ajustes: la foto sale igual.
    var isIdentity: Bool { filter.isOriginal && adjustments.isZero }
}

// MARK: - Render

/// Aplica filtros con Core Image en la GPU (un solo `CIContext` sobre Metal para toda la app).
enum PhotoFilterRenderer {
    static let context: CIContext = {
        let options: [CIContextOption: Any] = [.cacheIntermediates: false, .name: "PhotoFilters"]
        if let device = MTLCreateSystemDefaultDevice() { return CIContext(mtlDevice: device, options: options) }
        return CIContext(options: options)
    }()

    /// La receta: efecto → sepia → color → calidez/ganancias → desvanecido. Sin cambios regresa la misma imagen.
    static func apply(_ edit: PhotoEdit, to input: CIImage) -> CIImage {
        let f = edit.filter, a = edit.adjustments
        let extent = input.extent
        var image = input

        if let name = f.effect, let effect = CIFilter(name: name) {
            effect.setValue(image, forKey: kCIInputImageKey)
            if let out = effect.outputImage { image = out }
        }
        if f.sepia > 0 {
            let sepia = CIFilter.sepiaTone()
            sepia.inputImage = image
            sepia.intensity = Float(f.sepia)
            if let out = sepia.outputImage { image = out }
        }

        // El resto se calcula en sRGB (como lo ve la gente), no en el espacio lineal de Core Image:
        // así 0.5 es gris medio y los mismos números se ven igual en la web.
        let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!
        if let out = image.matchedFromWorkingSpace(to: sRGB) { image = out }

        let saturation = f.saturation * (1 + a.saturation * PhotoAdjustments.saturationRange)
        if saturation != 1 {
            let controls = CIFilter.colorControls()
            controls.inputImage = image
            controls.saturation = Float(max(0, saturation))
            if let out = controls.outputImage { image = out }
        }

        // Contraste (pivote en gris medio), brillo y calidez en una sola matriz:
        // canal = ganancia × ((x − 0.5) × contraste + 0.5 + brillo).
        let contrast = max(0.25, f.contrast * (1 + a.contrast * PhotoAdjustments.contrastRange))
        let brightness = f.brightness + a.brightness * PhotoAdjustments.brightnessRange
        let gains = channelGains(warmth: f.warmth + a.warmth * PhotoAdjustments.warmthRange, base: f.gains)
        if contrast != 1 || brightness != 0 || gains != [1, 1, 1] {
            let offset = 0.5 * (1 - contrast) + brightness
            let matrix = CIFilter.colorMatrix()
            matrix.inputImage = image
            matrix.rVector = CIVector(x: gains[0] * contrast, y: 0, z: 0, w: 0)
            matrix.gVector = CIVector(x: 0, y: gains[1] * contrast, z: 0, w: 0)
            matrix.bVector = CIVector(x: 0, y: 0, z: gains[2] * contrast, w: 0)
            matrix.biasVector = CIVector(x: gains[0] * offset, y: gains[1] * offset, z: gains[2] * offset, w: 0)
            if let out = matrix.outputImage { image = out }
        }

        if f.fade > 0 {
            let curve = CIFilter.toneCurve()
            curve.inputImage = image
            curve.point0 = CGPoint(x: 0, y: f.fade)
            curve.point1 = CGPoint(x: 0.25, y: 0.25 + f.fade * 0.55)
            curve.point2 = CGPoint(x: 0.5, y: 0.5 + f.fade * 0.15)
            curve.point3 = CGPoint(x: 0.75, y: 0.75 - f.fade * 0.05)
            curve.point4 = CGPoint(x: 1, y: 1 - f.fade * 0.35)
            if let out = curve.outputImage { image = out }
        }
        if let out = image.matchedToWorkingSpace(from: sRGB) { image = out }
        return image.cropped(to: extent)
    }

    /// Calidez como ganancias de canal: cálido sube rojo y baja azul; frío al revés.
    static func channelGains(warmth: Double, base: [Double] = [1, 1, 1]) -> [Double] {
        let w = max(-1.5, min(1.5, warmth))
        let warm = [1 + 0.12 * w, 1 + 0.02 * w, 1 - 0.16 * w]
        return zip(base, warm).map { $0 * $1 }
    }

    /// La foto con la orientación ya aplicada (lo que se ve), reducida a `maxSide` px en su lado largo.
    static func ciImage(from image: UIImage, maxSide: CGFloat? = nil) -> CIImage? {
        var ci: CIImage
        if let cg = image.cgImage {
            ci = CIImage(cgImage: cg)
        } else if let existing = image.ciImage {
            ci = existing
        } else {
            return nil
        }
        ci = ci.oriented(CGImagePropertyOrientation(image.imageOrientation))
        ci = ci.transformed(by: CGAffineTransform(translationX: -ci.extent.minX, y: -ci.extent.minY))
        if let maxSide {
            let longest = max(ci.extent.width, ci.extent.height)
            if longest > maxSide, longest > 0 {
                let scale = maxSide / longest
                let lanczos = CIFilter.lanczosScaleTransform()
                lanczos.inputImage = ci
                lanczos.scale = Float(scale)
                lanczos.aspectRatio = 1
                if let out = lanczos.outputImage {
                    let target = PhotoPrep.targetSize(for: ci.extent.size, maxSide: maxSide)
                    // Se repite la orilla para que el redondeo no deje un borde transparente.
                    ci = out.clampedToExtent().cropped(to: CGRect(origin: .zero, size: target))
                }
            }
        }
        return ci
    }

    /// Pinta a un `UIImage` de escala 1 y orientación `.up`.
    static func render(_ image: CIImage) -> UIImage? {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let cg = context.createCGImage(image, from: image.extent, format: .RGBA8, colorSpace: colorSpace) else { return nil }
        return UIImage(cgImage: cg, scale: 1, orientation: .up)
    }

    /// Versión pequeña de la foto (vista previa o miniaturas); se reduce una vez y se filtra muchas.
    static func downscaled(_ image: UIImage, maxSide: CGFloat) -> CIImage? {
        guard let ci = ciImage(from: image, maxSide: maxSide) else { return nil }
        // Se pinta una vez para que cada filtro no vuelva a reducir el original.
        guard let small = render(ci), let cg = small.cgImage else { return ci }
        return CIImage(cgImage: cg)
    }

    /// Lo que se sube: la foto en tamaño de subida (≤ `PhotoPrep.maxSide`), orientación aplicada y el filtro encima.
    /// Sin edición regresa el original (PhotoPrep lo reduce igual que siempre).
    static func export(_ image: UIImage, edit: PhotoEdit, maxSide: CGFloat = PhotoPrep.maxSide) -> UIImage? {
        if edit.isIdentity { return image }
        guard let base = ciImage(from: image, maxSide: maxSide) else { return nil }
        return render(apply(edit, to: base))
    }
}

extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
