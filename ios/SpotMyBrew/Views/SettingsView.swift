import SwiftUI
import UIKit
import UserNotifications

/// Configuración (Perfil › engrane): idioma, notificaciones, privacidad, Face ID y cuenta.
struct SettingsView: View {
    @Environment(AppState.self) private var app
    @State private var settings: UserSettings?
    @State private var loadError: String?
    @State private var saving: Set<String> = []
    @State private var permission: UNAuthorizationStatus?
    @State private var deleting = false
    @State private var confirmingLogout = false
    private let language = LanguageStore.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(title: L("Configuración"))
                    .padding(.bottom, 8)

                SectionLabel(text: L("IDIOMA"))
                LanguageList(selection: language.current) { language.set($0) }

                SectionLabel(text: L("NOTIFICACIONES")).padding(.top, 14)
                notifications

                SectionLabel(text: L("PRIVACIDAD")).padding(.top, 14)
                privacy

                if Biometry.current.available {
                    SectionLabel(text: L("SEGURIDAD")).padding(.top, 14)
                    BiometricToggleRow()
                }

                SectionLabel(text: L("CUENTA")).padding(.top, 14)
                Button { confirmingLogout = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "rectangle.portrait.and.arrow.right").font(.system(size: 17)).foregroundStyle(Theme.muted).frame(width: 24)
                        Text("Cerrar sesión").font(AppFont.text(16, .semibold)).foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .rowStyle()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                LegalLinks()
                DeleteAccountZone { deleting = true }
                    .padding(.top, 10)

                VStack(spacing: 8) {
                    BrandLogo(size: 36, decorative: true)
                    Text(appVersion).font(AppFont.text(12)).foregroundStyle(Theme.faint)
                }
                .frame(maxWidth: .infinity).padding(.top, 8)
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .task { await load() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            Task { await checkPermission() }
        }
        .confirmationDialog("¿Cerrar sesión?", isPresented: $confirmingLogout, titleVisibility: .visible) {
            Button("Cerrar sesión", role: .destructive) { Task { await app.logout() } }
            Button("Cancelar", role: .cancel) {}
        }
        .sheet(isPresented: $deleting) {
            DeleteAccountSheet()
                .environment(app)
                .presentationDetents([.large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
        #if DEBUG
        .onAppear {
            if DebugLaunch.flag("deleteConfirm") { deleting = true }
            // `-switchLanguage en`: cambia el idioma con la pantalla abierta (como tocar la fila).
            if DebugLaunch.enabled, let code = UserDefaults.standard.string(forKey: "switchLanguage"), let lang = AppLanguage(code: code) {
                Task { try? await Task.sleep(for: .seconds(1.5)); language.set(lang) }
            }
        }
        #endif
    }

    // MARK: Notificaciones

    @ViewBuilder
    private var notifications: some View {
        if let permission, permission != .authorized && permission != .provisional && permission != .ephemeral {
            permissionRow(permission)
        }
        if let settings {
            VStack(spacing: 8) {
                ForEach(PushPrefs.Kind.allCases) { kind in
                    toggleRow(kind.title, isOn: settings.push[keyPath: kind.keyPath], key: "push.\(kind.rawValue)") { on in
                        self.settings?.push[keyPath: kind.keyPath] = on
                        return .push(kind, on)
                    } revert: { was in
                        self.settings?.push[keyPath: kind.keyPath] = was
                    }
                }
                // v9: solo en el teléfono (monitoreo de regiones); se guarda en `push.nearby`.
                NearbyToggleRow()
            }
        } else {
            placeholder
        }
    }

    /// Sin permiso de iOS los switches no sirven: se ofrece activarlo (o ir a Ajustes si ya dijo que no).
    private func permissionRow(_ status: UNAuthorizationStatus) -> some View {
        Button {
            Task {
                if status == .notDetermined {
                    await PushManager.shared.requestPermission()
                    await checkPermission()
                } else if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                    await UIApplication.shared.open(url)
                }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "bell.badge").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.accent).frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(status == .notDetermined ? "Activar notificaciones" : "Las notificaciones están apagadas")
                        .font(AppFont.text(16, .semibold)).foregroundStyle(Theme.ink)
                    Text(status == .notDetermined ? "Te avisamos cuando te sigan, den like o comenten." : "Actívalas en Ajustes para recibir avisos en tu iPhone.")
                        .font(AppFont.text(13)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: status == .notDetermined ? "chevron.right" : "arrow.up.right")
                    .font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.faint)
            }
            .rowStyle()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Privacidad

    @ViewBuilder
    private var privacy: some View {
        // v10: cuenta privada y cuentas bloqueadas (viven en /v1/me, no en settings).
        PrivateAccountSection()
        if let settings {
            VStack(alignment: .leading, spacing: 8) {
                Text("Comentarios").font(AppFont.text(14, .semibold)).foregroundStyle(Theme.muted)
                    .padding(.leading, 4)
                toggleRow(L("Habilitar comentarios en mis posts"), detail: L("Cualquier persona con cuenta podrá comentar tus calificaciones. Si los apagas, los comentarios que ya hay se pueden seguir leyendo."),
                          isOn: settings.commentsEnabled, key: "comments") { on in
                    self.settings?.commentsEnabled = on
                    return .commentsEnabled(on)
                } revert: { was in
                    self.settings?.commentsEnabled = was
                }
            }
        } else {
            placeholder
        }
    }

    @ViewBuilder
    private var placeholder: some View {
        if let loadError {
            Text(loadError).font(AppFont.text(14)).foregroundStyle(Theme.danger)
        } else {
            ProgressView().frame(maxWidth: .infinity, minHeight: 56)
        }
    }

    /// Switch que se pinta al instante, manda el PATCH parcial y regresa si falla.
    private func toggleRow(_ title: String, detail: String? = nil, isOn: Bool, key: String,
                           apply: @escaping (Bool) -> APIClient.SettingsChange, revert: @escaping (Bool) -> Void) -> some View {
        Toggle(isOn: Binding(get: { isOn }, set: { on in
            let change = apply(on)
            Task { await save(change, key: key) { revert(!on) } }
        })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(AppFont.text(16, .semibold)).foregroundStyle(Theme.ink)
                if let detail {
                    Text(detail).font(AppFont.text(13)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(Theme.accent)
        .disabled(saving.contains(key))
        .rowStyle()
    }

    // MARK: Datos

    private func load() async {
        await checkPermission()
        do {
            let loaded = try await app.api.settings()
            settings = loaded
            loadError = nil
        } catch {
            if settings == nil { loadError = L("No pudimos cargar tu configuración.") }
        }
    }

    private func checkPermission() async {
        #if DEBUG
        if DebugLaunch.enabled {
            permission = UserDefaults.standard.string(forKey: "pushPermission") == "denied" ? .denied : .authorized
            return
        }
        #endif
        permission = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    private func save(_ change: APIClient.SettingsChange, key: String, revert: @escaping () -> Void) async {
        saving.insert(key)
        defer { saving.remove(key) }
        do {
            _ = try await app.api.updateSettings(change)
        } catch {
            revert()
            app.notice = (error as? APIError)?.message ?? L("No se pudo guardar el cambio.")
        }
    }

    private var appVersion: String { "SpotMyBrew \(DeviceRegistration.currentAppVersion)" }
}

/// Lista de idiomas (en su propio idioma) con palomita en el elegido.
struct LanguageList: View {
    let selection: AppLanguage
    let onSelect: (AppLanguage) -> Void

    var body: some View {
        VStack(spacing: 8) {
            ForEach(AppLanguage.allCases) { lang in
                let on = lang == selection
                Button { onSelect(lang) } label: {
                    HStack(spacing: 12) {
                        Text(lang.nativeName).font(AppFont.text(16, .semibold)).foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: on ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22))
                            .foregroundStyle(on ? Theme.accent : Theme.line)
                    }
                    .rowStyle()
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(on ? Theme.accent : .clear, lineWidth: 1.5))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// Primer arranque: elegir idioma antes del correo (preseleccionado el del sistema si lo soportamos).
struct LanguagePickerView: View {
    let onDone: () -> Void
    private let language = LanguageStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BrandHeader()
            .padding(.top, Theme.top(64))

            Spacer(minLength: 32)

            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: "globe")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 64, height: 64)
                    .background(Theme.photo, in: Circle())
                Text("Elige tu idioma").display(40, tracking: -0.035, lineHeight: 1)
                    .accessibilityAddTraits(.isHeader)
                Text("Puedes cambiarlo cuando quieras en Configuración.")
                    .font(AppFont.text(16)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, 24)

            LanguageList(selection: language.current) { language.set($0) }

            Button { language.set(language.current); onDone() } label: {
                HStack(spacing: 10) {
                    Text("Continuar")
                    Icon(name: .arrow, size: 20, lineWidth: 2.4)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 28)
            .padding(.bottom, 40)
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.bg.ignoresSafeArea())
    }
}

/// Pantalla previa al permiso de iOS: se muestra una vez después de entrar, nunca al abrir en frío.
struct PushPromptSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var busy = false

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 38, weight: .regular))
                .foregroundStyle(Theme.accent)
                .frame(width: 88, height: 88)
                .background(Theme.photo, in: Circle())
                .padding(.top, 8)
            VStack(spacing: 8) {
                Text("¿Te avisamos?")
                    .display(28, tracking: -0.03, lineHeight: 1.1)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text("Te avisamos cuando te sigan, den like o comenten, y cuando tus amigos califiquen algo nuevo.")
                    .font(AppFont.text(15)).lineSpacing(15 * 0.25)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Elige qué avisos recibir en Perfil › Configuración.")
                    .font(AppFont.text(13)).foregroundStyle(Theme.faint)
                    .multilineTextAlignment(.center)
            }
            Spacer(minLength: 0)
            VStack(spacing: 10) {
                Button(busy ? L("Un momento…") : L("Activar notificaciones")) {
                    Task {
                        busy = true
                        #if DEBUG
                        if DebugLaunch.enabled { PushManager.shared.markPromptShown(); dismiss(); return }
                        #endif
                        await PushManager.shared.requestPermission()
                        busy = false
                        dismiss()
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy)
                Button("Ahora no") {
                    PushManager.shared.markPromptShown()
                    dismiss()
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(.horizontal, 24).padding(.top, 28).padding(.bottom, 20)
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        .interactiveDismissDisabled(busy)
        .onDisappear { PushManager.shared.markPromptShown() }
    }
}
