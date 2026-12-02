import UIKit
import XCTest
@testable import SpotMyBrew

final class PhotoTests: XCTestCase {
    func testTargetSizeKeepsAspectAndNeverUpscales() {
        XCTAssertEqual(PhotoPrep.targetSize(for: CGSize(width: 4032, height: 3024)), CGSize(width: 2000, height: 1500))
        XCTAssertEqual(PhotoPrep.targetSize(for: CGSize(width: 3024, height: 4032)), CGSize(width: 1500, height: 2000))
        XCTAssertEqual(PhotoPrep.targetSize(for: CGSize(width: 1200, height: 800)), CGSize(width: 1200, height: 800))
    }

    func testJpegIsResizedInPixelsNotPoints() throws {
        // Una imagen @3x de 1000×600 pt son 3000×1800 px: debe salir de 2000×1200 px.
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let big = UIGraphicsImageRenderer(size: CGSize(width: 1000, height: 600), format: format).image { ctx in
            UIColor.brown.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 1000, height: 600))
        }
        let data = try XCTUnwrap(PhotoPrep.jpeg(from: big))
        let decoded = try XCTUnwrap(UIImage(data: data))
        XCTAssertEqual(decoded.size.width * decoded.scale, 2000)
        XCTAssertEqual(decoded.size.height * decoded.scale, 1200)
    }

    func testPhotoItemsFromCheckins() throws {
        let json = """
        {"items":[{"id":1,"rating":4.5,"drink":"IPA","note":null,"photo_url":"https://example.com/a.jpg","created_at":"2026-12-01T10:00:00Z",
                   "user":{"id":2,"username":"ana","display_name":null,"avatar_url":null},"cafe":{"id":7,"kind":"beer","name":"Mamut","rating_avg":4.6}},
                  {"id":2,"rating":4,"drink":null,"note":null,"photo_url":null,"created_at":"2026-12-01T10:00:00Z",
                   "user":{"id":3,"username":"luis","display_name":null,"avatar_url":null},"cafe":{"id":7,"kind":"beer","name":"Mamut","rating_avg":4.6}}],
         "next_before":null}
        """
        let checkins = try JSONDecoder.api.decode(Page<Checkin>.self, from: Data(json.utf8)).items
        let photos = PhotoItem.from(checkins, place: false)
        XCTAssertEqual(photos.count, 1)
        XCTAssertEqual(photos.first?.caption, "@ana · ★ 4.5 · IPA")
        XCTAssertEqual(PhotoItem.from(checkins, place: true).first?.caption, "Mamut · ★ 4.5 · IPA")
    }
}
