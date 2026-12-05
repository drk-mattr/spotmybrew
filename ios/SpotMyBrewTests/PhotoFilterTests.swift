import CoreImage
import UIKit
import XCTest
@testable import SpotMyBrew

final class PhotoFilterTests: XCTestCase {
    func testFiltersAreDefinedOnceInContractOrder() {
        XCTAssertEqual(PhotoFilter.all.map(\.name), ["Original", "Espresso", "Latte", "Cold Brew", "Lager", "Stout", "Hazy", "Roast"])
        XCTAssertEqual(Set(PhotoFilter.all.map(\.id)).count, PhotoFilter.all.count)
        XCTAssertTrue(PhotoFilter.all[0].isOriginal)
        XCTAssertEqual(PhotoFilter.named("roast").name, "Roast")
        XCTAssertTrue(PhotoFilter.named("nope").isOriginal)
        for filter in PhotoFilter.all {
            XCTAssertEqual(filter.gains.count, 3, filter.id)
            if let effect = filter.effect { XCTAssertNotNil(CIFilter(name: effect), effect) }
        }
    }

    func testIdentityEdit() {
        XCTAssertTrue(PhotoEdit().isIdentity)
        XCTAssertFalse(PhotoEdit(filterId: "latte").isIdentity)
        XCTAssertFalse(PhotoEdit(adjustments: PhotoAdjustments(warmth: 0.2)).isIdentity)
    }

    func testWarmthGains() {
        XCTAssertEqual(PhotoFilterRenderer.channelGains(warmth: 0), [1, 1, 1])
        let warm = PhotoFilterRenderer.channelGains(warmth: 1)
        XCTAssertGreaterThan(warm[0], 1)
        XCTAssertLessThan(warm[2], 1)
        let cold = PhotoFilterRenderer.channelGains(warmth: -1)
        XCTAssertLessThan(cold[0], 1)
        XCTAssertGreaterThan(cold[2], 1)
    }

    /// Promedio de color de una imagen (r, g, b en 0…1).
    private func average(_ image: UIImage) throws -> [Double] {
        let ci = try XCTUnwrap(PhotoFilterRenderer.ciImage(from: image))
        let avg = CIFilter(name: "CIAreaAverage", parameters: [kCIInputImageKey: ci, kCIInputExtentKey: CIVector(cgRect: ci.extent)])!
        var px = [UInt8](repeating: 0, count: 4)
        PhotoFilterRenderer.context.render(avg.outputImage!, toBitmap: &px, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1), format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
        return px.prefix(3).map { Double($0) / 255 }
    }

    private func solid(_ color: UIColor, size: CGSize = CGSize(width: 64, height: 48)) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            color.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
        }
    }

    func testFiltersChangeColorTheWayTheirNameSays() throws {
        let gray = solid(UIColor(white: 0.5, alpha: 1))
        let colored = solid(UIColor(red: 0.7, green: 0.4, blue: 0.2, alpha: 1))
        func render(_ image: UIImage, _ id: String) throws -> [Double] {
            try average(XCTUnwrap(PhotoFilterRenderer.export(image, edit: PhotoEdit(filterId: id))))
        }
        let espresso = try render(gray, "espresso")
        XCTAssertGreaterThan(espresso[0], espresso[2], "Espresso es cálido")
        let cold = try render(gray, "coldbrew")
        XCTAssertGreaterThan(cold[2], cold[0], "Cold Brew es azulado")
        let stout = try render(colored, "stout")
        XCTAssertEqual(stout[0], stout[1], accuracy: 0.02, "Stout es blanco y negro")
        XCTAssertEqual(stout[1], stout[2], accuracy: 0.02)
        let black = try render(solid(.black), "hazy")
        XCTAssertGreaterThan(black[0], 0.05, "Hazy levanta las sombras")
    }

    func testExportKeepsOrientationAndUploadSize() throws {
        // Foto de cámara: pixeles 4000×3000 guardados de lado (.right) → se ve vertical 3000×4000.
        let raw = solid(.brown, size: CGSize(width: 4000, height: 3000))
        let rotated = UIImage(cgImage: try XCTUnwrap(raw.cgImage), scale: 1, orientation: .right)
        XCTAssertEqual(rotated.size, CGSize(width: 3000, height: 4000))

        let out = try XCTUnwrap(PhotoFilterRenderer.export(rotated, edit: PhotoEdit(filterId: "lager")))
        XCTAssertEqual(out.imageOrientation, .up)
        XCTAssertEqual(out.scale, 1)
        XCTAssertEqual(out.size, CGSize(width: 1500, height: 2000))

        // Y el JPEG que se sube sale con esas medidas (PhotoPrep no lo vuelve a tocar).
        let jpeg = try XCTUnwrap(PhotoPrep.jpeg(from: out))
        let decoded = try XCTUnwrap(UIImage(data: jpeg))
        XCTAssertEqual(decoded.size.width * decoded.scale, 1500)
        XCTAssertEqual(decoded.size.height * decoded.scale, 2000)
        XCTAssertEqual(decoded.imageOrientation, .up)
    }

    func testExportNeverUpscalesAndOriginalPassesThrough() throws {
        let small = solid(.orange, size: CGSize(width: 800, height: 600))
        let out = try XCTUnwrap(PhotoFilterRenderer.export(small, edit: PhotoEdit(filterId: "roast")))
        XCTAssertEqual(out.size, CGSize(width: 800, height: 600))
        XCTAssertTrue(PhotoFilterRenderer.export(small, edit: PhotoEdit()) === small)
    }

    func testDownscaledPreviewHasNoTransparentEdge() throws {
        let photo = solid(.white, size: CGSize(width: 3001, height: 1999))
        let base = try XCTUnwrap(PhotoFilterRenderer.downscaled(photo, maxSide: 200))
        XCTAssertEqual(base.extent.size, CGSize(width: 200, height: 133))
    }

    func testAdjustmentSliderLabel() {
        XCTAssertEqual(PhotoFilterEditorLabel.value(0), "0")
        XCTAssertEqual(PhotoFilterEditorLabel.value(0.25), "+25")
        XCTAssertEqual(PhotoFilterEditorLabel.value(-1), "-100")
    }
}
