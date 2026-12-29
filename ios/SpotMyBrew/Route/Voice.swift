import AVFoundation
import OSLog

/// Dice las indicaciones. La sesión de audio solo está activa mientras habla, como pide la guía de CarPlay.
@MainActor
final class Voice: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    /// La sesión de audio la activamos nosotros (y nos toca soltarla).
    private var speaking = false
    /// Cómo tenía el audio la app antes de hablar, para dejárselo igual.
    private var before: (category: AVAudioSession.Category, mode: AVAudioSession.Mode, options: AVAudioSession.CategoryOptions)?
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
        if !speaking { before = (session.category, session.mode, session.categoryOptions) }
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
        // Sin esperar a `didCancel`: no llega si la frase todavía no empezaba.
        release()
    }

    private func release() {
        guard speaking else { return }
        speaking = false
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        if let before { try? session.setCategory(before.category, mode: before.mode, options: before.options) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finished() }
    }

    /// Al callarla a media frase no llega `didFinish`: sin esto la música se quedaría baja.
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finished() }
    }

    /// Si ya empezó otra indicación, el audio sigue siendo nuestro.
    private func finished() {
        if !synthesizer.isSpeaking { release() }
    }
}
