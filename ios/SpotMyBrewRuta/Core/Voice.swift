import AVFoundation
import OSLog

/// Dice las indicaciones. La sesión de audio solo está activa mientras habla, como pide la guía de CarPlay.
@MainActor
final class Voice: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private let log = Logger(subsystem: "com.spotmybrew.ruta", category: "voz")
    var muted = UserDefaults.standard.bool(forKey: "voiceMuted") {
        didSet {
            UserDefaults.standard.set(muted, forKey: "voiceMuted")
            if muted { stop() }
        }
    }

    override init() {
        super.init()
        synthesizer.delegate = self
        // Baja la música y se mezcla con lo demás; interrumpe podcasts y audiolibros.
        try? AVAudioSession.sharedInstance().setCategory(
            .playback, mode: .voicePrompt, options: [.interruptSpokenAudioAndMixWithOthers, .duckOthers]
        )
    }

    func say(_ text: String) {
        guard !muted else { return }
        log.info("\(text, privacy: .private)")
        // Una indicación nueva hace vieja a la anterior.
        synthesizer.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setActive(true)
        let utterance = AVSpeechUtterance(string: text)
        let language = Bundle.main.preferredLocalizations.first ?? "es"
        utterance.voice = AVSpeechSynthesisVoice(language: language.hasPrefix("en") ? "en-US" : "es-MX")
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        release()
    }

    private func release() {
        guard !synthesizer.isSpeaking else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.release() }
    }

    /// Al callarla a media frase no llega `didFinish`: sin esto la música se quedaría baja.
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.release() }
    }
}
