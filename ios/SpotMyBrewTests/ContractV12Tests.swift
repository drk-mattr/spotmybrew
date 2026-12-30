import SwiftUI
import XCTest
@testable import SpotMyBrew

/// Contrato v12: editar comentarios y calificaciones, varias fotos, borrar avisos, foto de perfil grande y traducción.
final class ContractV12Tests: XCTestCase {
    private let decoder = APIDate.decoder()
    private let client = APIClient(baseURL: URL(string: "https://api.example.com")!, token: "tok")

    private func json(_ call: APIClient.Call) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(client.makeRequest(call).httpBody)) as? [String: Any])
    }

    private func checkin(_ extra: String) throws -> Checkin {
        try decoder.decode(Checkin.self, from: Data("""
        {"id":1,"rating":4.5,"drink":"Latte","note":"Rico","created_at":"2026-12-28T18:00:00.000Z"\(extra),
         "user":{"id":7,"username":"ana","display_name":"Ana","avatar_url":null},
         "cafe":{"id":2,"name":"Tostador Norte","kind":"coffee","lat":32.53,"lng":-117.02}}
        """.utf8))
    }

    // MARK: Editar

    func testEditCommentCall() throws {
        let call = APIClient.editCommentCall(9, body: "  hola @ana \n")
        let request = try client.makeRequest(call)
        XCTAssertEqual(request.httpMethod, "PATCH")
        XCTAssertEqual(request.url?.path, "/v1/comments/9")
        XCTAssertEqual(try json(call) as? [String: String], ["body": "hola @ana"])
    }

    func testUpdateCheckinCall() throws {
        let kept = APIClient.updateCheckinCall(5, rating: 3.5, drink: "", note: "x", photos: nil)
        XCTAssertEqual(try client.makeRequest(kept).url?.path, "/v1/checkins/5")
        // Vacío borra la bebida; sin `photos` las fotos no se tocan.
        XCTAssertEqual(try json(kept)["drink"] as? String, "")
        XCTAssertNil(try json(kept)["photos"])
        let emptied = APIClient.updateCheckinCall(5, rating: 3.5, drink: "", note: "", photos: [])
        XCTAssertEqual(try json(emptied)["photos"] as? [String], [])
        let mixed = APIClient.updateCheckinCall(5, rating: 3.5, drink: "", note: "", photos: ["41", "signed"])
        XCTAssertEqual(try json(mixed)["photos"] as? [String], ["41", "signed"])
    }

    // MARK: Fotos

    func testCheckinPhotos() throws {
        let many = try checkin(#","photo_url":"https://x.test/a.jpg","edited_at":"2026-12-28T19:00:00.000Z","photos":[{"id":"41","url":"https://x.test/a.jpg"},{"id":"42","url":"https://x.test/b.jpg"}]"#)
        XCTAssertEqual(many.photos?.map(\.id), ["41", "42"])
        XCTAssertEqual(many.allPhotoUrls.map(\.absoluteString), ["https://x.test/a.jpg", "https://x.test/b.jpg"])
        XCTAssertNotNil(many.editedAt)
        // Un API anterior solo manda `photo_url`.
        let old = try checkin(#","photo_url":"https://x.test/a.jpg""#)
        XCTAssertEqual(old.allPhotoUrls.map(\.absoluteString), ["https://x.test/a.jpg"])
        XCTAssertNil(old.editedAt)
        XCTAssertEqual(try checkin("").allPhotoUrls, [])
    }

    @MainActor
    func testPhotoSetOrderAndLimit() throws {
        let set = PhotoSet([CheckinPhoto(id: "41", url: URL(string: "https://x.test/a.jpg")!), CheckinPhoto(id: "42", url: URL(string: "https://x.test/b.jpg")!)])
        XCTAssertEqual(set.remoteIds, ["41", "42"])
        XCTAssertEqual(set.room, 4)
        set.makeCover(set.drafts[1])
        XCTAssertEqual(set.remoteIds, ["42", "41"])
        set.remove(set.drafts[0])
        XCTAssertEqual(set.remoteIds, ["41"])
        let image = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { _ in }
        for _ in 0..<9 { set.add(image) }
        XCTAssertEqual(set.drafts.count, PhotoSet.max)
        XCTAssertNil(set.remoteIds)
        XCTAssertEqual(set.selected?.id, set.drafts.last?.id)
    }

    /// Una foto que ya estaba no se vuelve a subir: regresa su id.
    @MainActor
    func testRemotePhotosKeepTheirIds() async {
        let ids = await PhotoSet([CheckinPhoto(id: "41", url: URL(string: "https://x.test/a.jpg")!)]).upload(with: client)
        XCTAssertEqual(ids, ["41"])
    }

    // MARK: Traducción

    func testOffersTranslationOnlyForOtherLanguages() {
        let english = "The coffee here is really good and the staff is very friendly"
        let spanish = "El café de aquí está muy rico y la gente es muy amable"
        XCTAssertTrue(TranslationOffer.offers(english, app: .es))
        XCTAssertFalse(TranslationOffer.offers(english, app: .en))
        XCTAssertTrue(TranslationOffer.offers(spanish, app: .en))
        XCTAssertFalse(TranslationOffer.offers(spanish, app: .es))
    }

    func testDoesNotGuessShortTextsMentionsOrLinks() {
        for text in ["Top", "🔥🔥🔥", "@thecoffeelover @bestbrews", "https://example.com/the-best-coffee-in-town"] {
            XCTAssertNil(TranslationOffer.language(of: text), text)
        }
    }

    // MARK: Notch

    func testMissingTopInset() {
        XCTAssertEqual(TopInsetGuard.missing(top: 0, windowInset: 59), 59)
        XCTAssertEqual(TopInsetGuard.missing(top: 59, windowInset: 59), 0)
        XCTAssertEqual(TopInsetGuard.missing(top: 74, windowInset: 59), 0)
    }

    /// Con el área segura perdida (como al volver del carrete) el encabezado baja hasta librar el notch, y no se queda oscilando.
    @MainActor
    func testGuardMovesContentBelowTheNotch() async throws {
        final class Box { var top: CGFloat = -1 }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let key = try XCTUnwrap(scene.windows.first(where: \.isKeyWindow) ?? scene.windows.first)
        let inset = key.safeAreaInsets.top
        try XCTSkipIf(inset == 0, "Este simulador no tiene notch")
        for lost in [true, false] {
            let box = Box()
            let view = VStack(spacing: 0) {
                Color.red.frame(height: 40).background(GeometryReader { geo in
                    Color.clear
                        .onAppear { box.top = geo.frame(in: .global).minY }
                        .onChange(of: geo.frame(in: .global).minY) { _, y in box.top = y }
                })
                Spacer(minLength: 0)
            }
            .topInsetGuard()
            let host = UIHostingController(rootView: view)
            if lost { host.safeAreaRegions = [] }
            let window = UIWindow(windowScene: scene)
            window.rootViewController = host
            window.isHidden = false
            try await Task.sleep(for: .milliseconds(600))
            XCTAssertEqual(box.top, inset, accuracy: 1, "sin área segura: \(lost)")
            window.isHidden = true
        }
    }
}
