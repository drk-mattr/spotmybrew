import SwiftUI

/// Pantalla de bloqueo con Face ID: al abrir la app o al volver después de 5 min.
struct LockView: View {
    @Environment(AppState.self) private var app
    @State private var tried = false
    private let biometry = Biometry.current

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Circle().fill(Theme.accent).frame(width: 12, height: 12)
                Text("SpotMyBrew").display(20, tracking: -0.02)
            }
            .padding(.top, Theme.top(64))

            Spacer(minLength: 24)

            LatteArt()
                .frame(width: 168)
                .frame(maxWidth: .infinity)

            Spacer(minLength: 24)

            VStack(alignment: .leading, spacing: 10) {
                Text("Hola de nuevo").display(44, tracking: -0.035, lineHeight: 1)
                    .accessibilityAddTraits(.isHeader)
                Text(tried && !app.unlocking
                     ? "No pudimos confirmar que eres tú. Intenta otra vez o entra con tu correo."
                     : "Tu sesión está protegida con \(biometry.available ? biometry.name : "Face ID").")
                    .font(AppFont.text(16)).lineSpacing(16 * 0.3)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 12) {
                Button { Task { await unlock() } } label: {
                    HStack(spacing: 10) {
                        if app.unlocking {
                            ProgressView().tint(Theme.onAccent)
                        } else {
                            Image(systemName: biometry.symbol).font(.system(size: 20, weight: .semibold))
                        }
                        Text((biometry.available ? biometry : .faceID).signInLabel)
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(app.unlocking)

                Button("Usar mi correo") { app.useEmailInstead() }
                    .font(AppFont.text(16, .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .padding(.top, 28)
            .padding(.bottom, 16)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.bg.ignoresSafeArea())
        .task {
            // Al aparecer pide Face ID una vez; si cancela, quedan los dos botones.
            #if DEBUG
            if DebugLaunch.flag("lockIdle") { return }
            #endif
            await unlock()
        }
    }

    private func unlock() async {
        await app.unlock()
        tried = true
    }
}

/// "¿Entrar con Face ID la próxima vez?" (Activar / Ahora no), una vez después de entrar con el código.
struct BiometricOfferSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var busy = false
    private let biometry = Biometry.current

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: biometry.symbol)
                .font(.system(size: 40, weight: .regular))
                .foregroundStyle(Theme.accent)
                .frame(width: 88, height: 88)
                .background(Theme.photo, in: Circle())
                .padding(.top, 8)
            VStack(spacing: 8) {
                Text("¿Entrar con \(biometry.name) la próxima vez?")
                    .display(26, tracking: -0.03, lineHeight: 1.1)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("Así no tienes que escribir el código cada vez. Puedes cambiarlo cuando quieras en Perfil › Configuración.")
                    .font(AppFont.text(15)).lineSpacing(15 * 0.25)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            VStack(spacing: 10) {
                Button(busy ? L("Un momento…") : L("Activar")) {
                    Task {
                        busy = true
                        if await app.enableBiometrics() {
                            app.notice = L("Listo. La próxima vez entras con \(biometry.name).")
                            dismiss()
                        }
                        busy = false
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy)
                Button("Ahora no") {
                    BiometricSettings.declined = true
                    dismiss()
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(.horizontal, 24).padding(.top, 28).padding(.bottom, 20)
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
    }
}

/// Fila de "Entrar con Face ID" en Editar (no aparece si el dispositivo no tiene biometría).
struct BiometricToggleRow: View {
    @Environment(AppState.self) private var app
    @State private var busy = false
    private let biometry = Biometry.current

    var body: some View {
        if biometry.available {
            Toggle(isOn: Binding(get: { app.biometricEnabled }, set: { on in Task { await set(on) } })) {
                HStack(spacing: 12) {
                    Image(systemName: biometry.symbol).font(.system(size: 18)).foregroundStyle(Theme.muted).frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(biometry.signInLabel).font(AppFont.text(16, .semibold)).foregroundStyle(Theme.ink)
                        Text("Sin escribir el código cada vez.").font(AppFont.text(13)).foregroundStyle(Theme.muted)
                    }
                }
            }
            .tint(Theme.accent)
            .disabled(busy)
            .rowStyle()
        }
    }

    private func set(_ on: Bool) async {
        busy = true
        defer { busy = false }
        if on {
            BiometricSettings.declined = false
            await app.enableBiometrics()
        } else {
            app.disableBiometrics()
        }
    }
}
