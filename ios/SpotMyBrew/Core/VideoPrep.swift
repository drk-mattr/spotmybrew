import AVFoundation
import CoreTransferable
import UIKit
import UniformTypeIdentifiers

/// Video corto para stories (≤ 30 s) y chat (≤ 60 s): se recorta, se comprime a H.264 720p MP4 y se saca
/// un póster JPEG. El API confía en `duration_ms` del cliente, así que aquí se respeta el máximo.
enum VideoPrep {
    static let storyMaxMs = 30_000
    static let chatMaxMs = 60_000
    /// Lo que acepta el API (50 MB).
    static let maxBytes = 50 * 1024 * 1024

    /// Ajustes de exportación (en un solo lugar para probarlos).
    struct ExportSettings: Equatable {
        /// H.264 a 1280×720 como máximo (respeta la orientación).
        var preset = AVAssetExportPreset1280x720
        var fileType: AVFileType = .mp4
        var optimizeForNetwork = true
        /// Lado largo del póster.
        var posterMaxSide: CGFloat = 1280
        var posterQuality: CGFloat = 0.8
    }

    static let settings = ExportSettings()

    /// Rango a exportar: desde 0 hasta `maxMs` (o lo que dure si es menos).
    static func timeRange(duration: CMTime, maxMs: Int) -> CMTimeRange {
        let limit = CMTime(value: CMTimeValue(maxMs), timescale: 1000)
        let length = duration.isValid && !duration.isIndefinite && CMTimeCompare(duration, limit) < 0 ? duration : limit
        return CMTimeRange(start: .zero, duration: length)
    }

    /// Duración en ms que se manda al API (recortada al máximo, al menos 1).
    static func durationMs(_ seconds: Double, maxMs: Int) -> Int {
        guard seconds.isFinite, seconds > 0 else { return 1 }
        return min(maxMs, max(1, Int((seconds * 1000).rounded())))
    }

    struct Prepared: Equatable {
        let mp4: URL
        let poster: Data?
        let durationMs: Int
    }

    enum PrepError: LocalizedError {
        case unreadable, exportFailed, tooLarge
        var errorDescription: String? {
            switch self {
            case .unreadable: L("No pudimos abrir ese video. Prueba con otro.")
            case .exportFailed: L("No pudimos preparar el video. Prueba con otro.")
            case .tooLarge: L("El video pesa demasiado. Prueba con uno más corto.")
            }
        }
    }

    /// Recorta a `maxMs`, comprime a 720p MP4 y genera el póster.
    static func prepare(_ source: URL, maxMs: Int, settings: ExportSettings = settings) async throws -> Prepared {
        let asset = AVURLAsset(url: source)
        let duration = (try? await asset.load(.duration)) ?? .invalid
        guard duration.isValid, duration.seconds > 0 else { throw PrepError.unreadable }
        let range = timeRange(duration: duration, maxMs: maxMs)

        let out = FileManager.default.temporaryDirectory.appendingPathComponent("smb-\(UUID().uuidString).mp4")
        guard let export = AVAssetExportSession(asset: asset, presetName: settings.preset) else { throw PrepError.exportFailed }
        export.outputURL = out
        export.outputFileType = settings.fileType
        export.shouldOptimizeForNetworkUse = settings.optimizeForNetwork
        export.timeRange = range
        await export.export()
        guard export.status == .completed else { throw PrepError.exportFailed }

        let size = (try? FileManager.default.attributesOfItem(atPath: out.path)[.size] as? Int) ?? 0
        guard size > 0, size <= maxBytes else { throw size > maxBytes ? PrepError.tooLarge : PrepError.exportFailed }

        let poster = await posterJPEG(asset, settings: settings)
        return Prepared(mp4: out, poster: poster, durationMs: durationMs(range.duration.seconds, maxMs: maxMs))
    }

    /// El primer cuadro (ya rotado) como JPEG.
    static func posterJPEG(_ asset: AVAsset, settings: ExportSettings = settings) async -> Data? {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: settings.posterMaxSide, height: settings.posterMaxSide)
        let time = CMTime(value: 1, timescale: 10)
        guard let cg = try? await generator.image(at: time).image else { return nil }
        return UIImage(cgImage: cg).jpegData(compressionQuality: settings.posterQuality)
    }

    /// El póster de un video ya en disco (vista previa antes de exportar).
    static func posterImage(_ url: URL) async -> UIImage? {
        guard let data = await posterJPEG(AVURLAsset(url: url)) else { return nil }
        return UIImage(data: data)
    }
}

/// Video local elegido o grabado (para pasarlo por PhotosPicker como archivo).
struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent("pick-\(UUID().uuidString).\(received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension)")
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedMovie(url: copy)
        }
    }
}
