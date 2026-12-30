import AVFoundation
import XCTest
@testable import SpotMyBrew

@MainActor
final class VoiceTests: XCTestCase {
    /// Después de una indicación, los videos de la app conservan su configuración de audio.
    func testAudioGoesBackToHowTheAppHadIt() async throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        let voice = Voice()
        let muted = voice.muted
        voice.muted = false
        defer { voice.muted = muted }
        voice.say("Gira a la derecha")
        XCTAssertEqual(session.mode, .voicePrompt)
        voice.stop()
        for _ in 0..<50 where session.mode != .default { try await Task.sleep(for: .milliseconds(100)) }
        XCTAssertEqual(session.category, .playback)
        XCTAssertEqual(session.mode, .default)
        XCTAssertEqual(session.categoryOptions, [.mixWithOthers])
    }
}
