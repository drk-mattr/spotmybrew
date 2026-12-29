import AVFoundation
import OSLog

/// Dice las indicaciones. La sesión de audio solo está activa mientras habla, como pide la guía de CarPlay.
@MainActor
final class Voice: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    /// La sesión de audio la activamos nosotros (y nos toca soltarla).
    private var speaking = false
    private let log = Logger(subsystem: "com.spotmybrew.app", category: "voz")
    var muted = UserDefaults.standard.bool(forKey: "voiceMuted") {
        didSet {
            UserDefaults.standard.set(muted, forKey: "voiceMuted")
            if muted { stop() }
        }
    }

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func say(_ text: String) {
        guard !muted else { return }
        log.info("\(text, privacy: .private)")
        // Una indicación nueva hace vieja a la anterior.
        synthesizer.stopSpeaking(at: .immediate)
        let session = AVAudioSession.sharedInstance()
        // Al hablar y no antes, para no cambiarle el audio a los videos de la app. Baja la música y se mezcla con
        // lo demás; interrumpe podcasts y audiolibros.
        try? session.setCategory(.playback, mode: .voicePrompt, options: [.interruptSpokenAudioAndMixWithOthers, .duckOthers])
        try? session.setActive(true)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: routeLanguage == .en ? "en-US" : "es-MX")
        speaking = true
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        release()
    }

    private func release() {
        guard speaking, !synthesizer.isSpeaking else { return }
        speaking = false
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
