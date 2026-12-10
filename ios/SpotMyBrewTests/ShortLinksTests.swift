import XCTest
@testable import SpotMyBrew

/// Links cortos spotmybrew.com/s/<code>: la app los reconoce y le pide el destino al API.
final class ShortLinksTests: XCTestCase {
    func testCodeFromURL() {
        func code(_ s: String) -> String? { ShortLinks.code(from: URL(string: s)!) }
        XCTAssertEqual(code("https://spotmybrew.com/s/Xk7pQ2a"), "Xk7pQ2a")
        XCTAssertEqual(code("https://www.spotmybrew.com/s/Xk7pQ2a?utm=x"), "Xk7pQ2a")
        XCTAssertNil(code("https://spotmybrew.com/s/"))
        XCTAssertNil(code("https://spotmybrew.com/s/Xk7pQ2a/extra"))
        XCTAssertNil(code("https://spotmybrew.com/s/no-vale"))
        XCTAssertNil(code("https://evil.com/s/Xk7pQ2a"))
        XCTAssertNil(code("https://spotmybrew.com/u/ana"))
        // No es un DeepLink normal: se resuelve con el API antes.
        XCTAssertNil(DeepLink(url: URL(string: "https://spotmybrew.com/s/Xk7pQ2a")!))
    }

    func testDecodesResponse() throws {
        let json = #"{"code":"Xk7pQ2a","url":"https://spotmybrew.com/s/Xk7pQ2a","path":"/cafeterias/praga-cafe-tijuana?checkin=AbCdEfGhJk"}"#
        let link = try APIDate.decoder().decode(ShortLinkResponse.self, from: Data(json.utf8))
        XCTAssertEqual(link.code, "Xk7pQ2a")
        XCTAssertEqual(URL(string: link.path, relativeTo: PublicLinks.base)?.absoluteURL.absoluteString,
                       "https://spotmybrew.com/cafeterias/praga-cafe-tijuana?checkin=AbCdEfGhJk")
    }
}
