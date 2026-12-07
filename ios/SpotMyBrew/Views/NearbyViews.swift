import SwiftUI
import UIKit

/// v9: Configuración › Notificaciones › "Lugares cerca de ti". Apagado por defecto; al prender pide ubicación
/// "Siempre" y permiso de notificaciones. Si no da "Siempre", se queda apagado y se explica cómo darlo en Ajustes.
struct NearbyToggleRow: View {
    @Environment(AppState.self) private var app
    @State private var busy = false
    @State private var explain: NearbyMonitor.EnableResult?
    private let monitor = NearbyMonitor.shared

    var body: some View {
        Toggle(isOn: Binding(get: { monitor.enabled }, set: { on in Task { await set(on) } })) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Lugares cerca de ti").font(AppFont.text(16, .semibold)).foregroundStyle(Theme.ink)
                Text("Te avisamos cuando pases cerca de tus favoritos, de donde calificaron tus amigos o de lo mejor de la zona. Máximo 1 aviso al día.")
                    .font(AppFont.text(13)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(Theme.accent)
        .disabled(busy)
        .rowStyle()
        .alert(explain == .needsNotifications ? L("Activa las notificaciones") : L("Permite tu ubicación \"Siempre\""),
               isPresented: Binding(get: { explain != nil }, set: { if !$0 { explain = nil } })) {
            Button("Abrir Ajustes") {
                if let url = URL(string: explain == .needsNotifications ? UIApplication.openNotificationSettingsURLString : UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
                explain = nil
            }
            Button("Ahora no", role: .cancel) { explain = nil }
        } message: {
            if explain == .needsNotifications {
                Text("Para avisarte de lugares cerca, SpotMyBrew necesita poder mandarte notificaciones. Actívalas en Ajustes › SpotMyBrew › Notificaciones.")
            } else {
                Text("Para avisarte aunque la app esté cerrada, ve a Ajustes › SpotMyBrew › Ubicación y elige \"Siempre\". Tu ubicación no se guarda.")
            }
        }
    }

    private func set(_ on: Bool) async {
        busy = true
        defer { busy = false }
        #if DEBUG
        if DebugLaunch.enabled && !DebugLaunch.flag("nearbyReal") {
            if on, DebugLaunch.flag("nearbyDenied") { explain = .needsAlways; return }
            monitor.mockSetEnabled(on)
            _ = try? await app.api.updateSettings(.nearby(on))
            return
        }
        #endif
        if on {
            let result = await monitor.enable()
            guard result == .enabled else {
                explain = result
                return
            }
            do {
                _ = try await app.api.updateSettings(.nearby(true))
            } catch {
                await monitor.disable()
                app.notice = (error as? APIError)?.message ?? L("No se pudo guardar el cambio.")
            }
        } else {
            await monitor.disable()
            do {
                _ = try await app.api.updateSettings(.nearby(false))
            } catch {
                app.notice = (error as? APIError)?.message ?? L("No se pudo guardar el cambio.")
            }
        }
    }
}
