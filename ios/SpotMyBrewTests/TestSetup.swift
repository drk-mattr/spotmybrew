import Foundation
@testable import SpotMyBrew

/// Clase principal del bundle de pruebas: todas corren en español (el idioma fuente),
/// sin importar el idioma del simulador ni el que se haya elegido en la app.
@objc(TestSetup)
final class TestSetup: NSObject {
    override init() {
        super.init()
        LanguageStore.shared.use(.es)
    }
}
