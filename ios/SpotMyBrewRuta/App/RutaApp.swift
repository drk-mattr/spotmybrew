import SwiftUI

@main
struct RutaApp: App {
    @Environment(\.scenePhase) private var scenePhase
    private let nav = Navigator.shared

    var body: some Scene {
        WindowGroup { RootView() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { nav.start() }
                // Con CarPlay conectado la app sigue activa ahí aunque el iPhone esté bloqueado.
                if phase == .background, nav.onEvent == nil { nav.pauseIfIdle() }
            }
    }
}
