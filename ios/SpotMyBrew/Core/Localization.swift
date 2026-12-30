import Foundation
import Observation

/// Idiomas de la app: la única lista. Agregar un idioma = traducir `Localizable.xcstrings` y agregar un caso aquí.
/// El contenido de los usuarios (notas, nombres, comentarios) va como lo escribieron; ver `TranslatableText`.
enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case es, en

    /// Idioma fuente del catálogo (las llaves están en español).
    static let source: AppLanguage = .es

    var id: String { rawValue }

    /// Nombre en su propio idioma, para el selector ("Español", "English").
    var nativeName: String {
        switch self {
        case .es: "Español"
        case .en: "English"
        }
    }

    /// Locale para fechas y números: el idioma elegido con la región del dispositivo (es-MX, en-US…).
    var locale: Locale {
        let region = Locale.current.region?.identifier
        return Locale(identifier: region.map { "\(rawValue)_\($0)" } ?? rawValue)
    }

    /// Las traducciones de este idioma (`<code>.lproj` dentro del app).
    var bundle: Bundle {
        Bundle.main.path(forResource: rawValue, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
    }

    /// El primero de `identifiers` (p. ej. `Locale.preferredLanguages`) que soportamos; si ninguno, español.
    static func preferred(from identifiers: [String]) -> AppLanguage {
        for id in identifiers {
            let code = Locale(identifier: id).language.languageCode?.identifier ?? String(id.prefix(2))
            if let lang = AppLanguage(rawValue: code.lowercased()) { return lang }
        }
        return source
    }

    /// Lo que mande el API (`"en"`, `"en-US"`) o nil si no lo soportamos.
    init?(code: String?) {
        guard let code, let lang = AppLanguage(rawValue: String(code.prefix(2)).lowercased()) else { return nil }
        self = lang
    }
}

/// El idioma elegido en la app (no necesariamente el del sistema). Cambiarlo vuelve a pintar todo al instante:
/// las vistas leen `current` a través de `L(_:)` y de `.environment(\.locale, …)` en la raíz.
@Observable
final class LanguageStore {
    static let shared = LanguageStore()

    static let key = "appLanguage"

    private let defaults: UserDefaults

    /// Idioma con el que se pinta la app.
    private(set) var current: AppLanguage

    /// Ya eligió idioma (en el primer arranque o en Configuración). Sin elegir se usa el del sistema.
    var chosen: Bool { defaults.string(forKey: Self.key) != nil }

    init(defaults: UserDefaults = .standard, system: [String] = Locale.preferredLanguages) {
        self.defaults = defaults
        current = AppLanguage(code: defaults.string(forKey: Self.key)) ?? AppLanguage.preferred(from: system)
    }

    /// Cambia (y guarda) el idioma de la app. Avisa con `onChange` para sincronizarlo con el API.
    func set(_ language: AppLanguage) {
        defaults.set(language.rawValue, forKey: Self.key)
        guard language != current else { return }
        current = language
        onChange?(language)
    }

    /// Pinta en `language` sin guardarlo ni avisar (pruebas).
    func use(_ language: AppLanguage) { current = language }

    /// Se llama al cambiar de idioma (AppState lo manda a PATCH /v1/me/settings y al registro del dispositivo).
    @ObservationIgnored var onChange: ((AppLanguage) -> Void)?

    var locale: Locale { current.locale }
}

/// Texto traducido al idioma de la app, para lo que no es un `Text("…")` (modelos, avisos, errores, formatos).
/// La llave es el texto en español; las interpolaciones se vuelven `%@`/`%lld` en el catálogo.
func L(_ key: String.LocalizationValue, language: AppLanguage? = nil) -> String {
    let lang = language ?? LanguageStore.shared.current
    return String(localized: key, bundle: lang.bundle, locale: lang.locale)
}
