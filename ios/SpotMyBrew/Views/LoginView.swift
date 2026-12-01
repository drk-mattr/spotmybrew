import SwiftUI

struct LoginView: View {
    @Environment(AppState.self) private var app
    @State private var email = ""
    @State private var code = ""
    @State private var sent = false
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 16) {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: 30)).foregroundStyle(Theme.onAccent)
                        .frame(width: 64, height: 64)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 18))
                    Text("SpotMyBrew").font(Theme.display(22)).foregroundStyle(Theme.accent)
                    Text("Califica cada café que te tomas").font(Theme.display(34))
                    Text(sent ? "Te mandamos un código de 6 dígitos a \(email)." : "Entra con tu email. Te mandamos un código, sin contraseñas.")
                        .foregroundStyle(Theme.muted)
                }

                if !sent {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Tu email").font(.subheadline.weight(.semibold))
                        TextField("", text: $email)
                            .keyboardType(.emailAddress).textContentType(.emailAddress)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .fieldStyle()
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Código de 6 dígitos").font(.subheadline.weight(.semibold))
                        TextField("", text: $code)
                            .keyboardType(.numberPad).textContentType(.oneTimeCode)
                            .font(.system(size: 24, weight: .semibold, design: .monospaced))
                            .multilineTextAlignment(.center)
                            .fieldStyle()
                            .onChange(of: code) { _, value in
                                code = String(value.filter(\.isNumber).prefix(6))
                                if code.count == 6 { Task { await verify() } }
                            }
                        Button("Cambiar email o reenviar código") { sent = false; code = "" }
                            .font(.subheadline.weight(.semibold))
                    }
                }

                if let error { Text(error).foregroundStyle(.red).font(.footnote) }

                Button(busy ? "Un momento…" : (sent ? "Entrar" : "Mandarme el código")) {
                    Task {
                        if sent { await verify() } else { await sendCode() }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy || (sent ? code.count != 6 : !email.contains("@")))
            }
            .padding(.horizontal, 28).padding(.top, 72)
        }
        .background(Theme.bg)
    }

    private func sendCode() async {
        await run {
            try await app.api.requestCode(email: email.trimmingCharacters(in: .whitespaces))
            sent = true
        }
    }

    private func verify() async {
        guard !busy else { return }
        await run {
            let me = try await app.api.verify(email: email.trimmingCharacters(in: .whitespaces), code: code)
            app.signedIn(as: me)
        }
    }

    private func run(_ work: () async throws -> Void) async {
        busy = true
        error = nil
        do { try await work() } catch { self.error = error.localizedDescription }
        busy = false
    }
}

struct UsernameView: View {
    @Environment(AppState.self) private var app
    @State private var username = ""
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Elige tu @usuario").font(Theme.display(34))
            Text("Así te van a encontrar tus amigos.").foregroundStyle(Theme.muted)
            TextField("tu_usuario", text: $username)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .fieldStyle()
                .onChange(of: username) { _, value in
                    username = String(value.lowercased().filter { $0.isLetter && $0.isASCII || $0.isNumber || $0 == "_" }.prefix(20))
                }
            Text("De 3 a 20 letras, números o guion bajo.").font(.footnote).foregroundStyle(Theme.muted)
            if let error { Text(error).foregroundStyle(.red).font(.footnote) }
            Spacer()
            Button(busy ? "Guardando…" : "Listo") {
                Task {
                    busy = true
                    do {
                        let me = try await app.api.setUsername(username)
                        app.signedIn(as: me)
                    } catch { self.error = error.localizedDescription }
                    busy = false
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(busy || username.count < 3)
        }
        .padding(28).padding(.top, 48)
        .background(Theme.bg)
    }
}
