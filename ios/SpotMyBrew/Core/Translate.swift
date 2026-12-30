import NaturalLanguage
import SwiftUI
import Translation

/// v12: cuándo ofrecer "Traducir". El idioma se detecta en el teléfono; nada sale de él para saberlo.
enum TranslationOffer {
    /// Menos letras que esto no alcanzan para adivinar el idioma ("Brutal.", "Top").
    static let minLetters = 8
    static let minConfidence = 0.6
    private static let cache = NSCache<NSString, NSString>()

    /// Idioma del texto ("en", "es", "pt"…) sin @menciones ni links, o nil si no se puede saber.
    static func language(of text: String) -> String? {
        if let known = cache.object(forKey: text as NSString) { return known.length == 0 ? nil : known as String }
        let clean = text.replacingOccurrences(of: #"(https?://\S+)|(@[A-Za-z0-9_-]+)"#, with: " ", options: .regularExpression)
        var found: String?
        if clean.filter(\.isLetter).count >= minLetters {
            let recognizer = NLLanguageRecognizer()
            recognizer.processString(clean)
            if let best = recognizer.languageHypotheses(withMaximum: 1).first, best.value >= minConfidence { found = best.key.rawValue }
        }
        cache.setObject((found ?? "") as NSString, forKey: text as NSString)
        return found
    }

    /// Solo si está en otro idioma que el de la app.
    static func offers(_ text: String, app language: AppLanguage) -> Bool {
        guard let found = Self.language(of: text) else { return false }
        return found.prefix(2) != language.rawValue.prefix(2)
    }
}

/// Texto con @menciones y, si está en otro idioma, "Traducir" abajo. Usa la traducción del iPhone: en iOS 18 cambia
/// el texto ahí mismo; en 17.4 abre la hoja del sistema; antes de eso no hay y el botón no sale.
struct TranslatableText<Styled: View>: View {
    let text: String
    let mentions: [Mention]?
    /// Falso en lo que escribiste tú.
    var enabled = true
    @ViewBuilder let style: (MentionText) -> Styled

    @State private var translated: String?
    @State private var showing = false
    @State private var working = false
    @State private var failed = false
    @State private var request = 0
    @State private var sheet = false

    private var offers: Bool {
        guard enabled, #available(iOS 17.4, *) else { return false }
        return TranslationOffer.offers(text, app: LanguageStore.shared.current)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            style(MentionText(text: showing ? translated ?? text : text, mentions: mentions))
            if offers {
                Button(action: tap) {
                    HStack(spacing: 5) {
                        if working { ProgressView().controlSize(.mini) } else { Image(systemName: "translate").font(.system(size: 11, weight: .bold)) }
                        Text(label).font(AppFont.text(13, .semibold))
                    }
                    .foregroundStyle(Theme.muted)
                    .frame(minHeight: 30)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(working)
            }
        }
        .modifier(TranslationRunner(text: text, request: request, sheet: $sheet) { result in
            working = false
            translated = result
            showing = result != nil
            failed = result == nil
        })
        .onChange(of: text) { translated = nil; showing = false; failed = false }
    }

    private var label: String {
        if working { return L("Traduciendo…") }
        if showing { return L("Ver original") }
        return failed ? L("No se pudo traducir. Reintentar") : L("Traducir")
    }

    private func tap() {
        if showing { showing = false; return }
        if translated != nil { showing = true; return }
        if #available(iOS 18.0, *) {
            failed = false
            working = true
            request += 1
        } else {
            sheet = true
        }
    }
}

/// Pide la traducción al sistema cada vez que sube `request` (iOS 18) o abre su hoja (iOS 17.4).
private struct TranslationRunner: ViewModifier {
    let text: String
    let request: Int
    @Binding var sheet: Bool
    let done: (String?) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.modifier(InlineTranslation(text: text, request: request, done: done))
        } else if #available(iOS 17.4, *) {
            content.translationPresentation(isPresented: $sheet, text: text)
        } else {
            content
        }
    }
}

@available(iOS 18.0, *)
private struct InlineTranslation: ViewModifier {
    let text: String
    let request: Int
    let done: (String?) -> Void
    @State private var configuration: TranslationSession.Configuration?

    func body(content: Content) -> some View {
        content
            .onChange(of: request) {
                if configuration == nil {
                    configuration = .init(source: TranslationOffer.language(of: text).map { Locale.Language(identifier: $0) },
                                          target: Locale.Language(identifier: LanguageStore.shared.current.rawValue))
                } else {
                    configuration?.invalidate()
                }
            }
            .translationTask(configuration) { session in
                let result = try? await session.translate(text).targetText
                await MainActor.run { done(result) }
            }
    }
}
