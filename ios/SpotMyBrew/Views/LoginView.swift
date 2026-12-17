import SwiftUI

/// 1 · Entrar
struct LoginView: View {
    @Environment(AppState.self) private var app
    @State private var email = ""
    @State private var code = ""
    @State private var sent = false
    @State private var busy = false
    @State private var error: String?
    @FocusState private var focus: Field?

    private enum Field { case email, code }

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    BrandHeader()
                    .padding(.top, Theme.top(64))

                    Spacer(minLength: 32)

                    VStack(alignment: .leading, spacing: 24) {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("THE BREW SOCIAL NETWORK").eyebrow(12, weight: .heavy, tracking: 0.12)
                                .foregroundStyle(Theme.accent)
                            TightTitle(text: L("Tu próximo lugar favorito está a la vuelta."), size: 52, lineHeight: 0.95, tracking: -0.035)
                            Text("Califica cada café y cada cerveza. Descubre lo mejor cerca de ti.")
                                .font(AppFont.text(16)).lineSpacing(16 * 0.3)
                                .foregroundStyle(Theme.muted)
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            if let invitedBy = app.inviteRef {
                                HStack(spacing: 8) {
                                    Image(systemName: "party.popper.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.star)
                                    Text("Te invitó @\(invitedBy)").font(AppFont.text(14, .bold)).foregroundStyle(Theme.ink)
                                }
                                .padding(.horizontal, 14).frame(height: 34)
                                .background(Theme.card, in: Capsule())
                                .accessibilityElement(children: .combine)
                            }
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Tu email").font(AppFont.text(13, .semibold)).foregroundStyle(Theme.muted)
                                TextField("", text: $email)
                                    .keyboardType(.emailAddress).textContentType(.emailAddress)
                                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                                    .submitLabel(.send)
                                    .focused($focus, equals: .email)
                                    .onSubmit { Task { await primary() } }
                                    .fieldStyle()
                                    .accessibilityLabel("Tu email")
                                    .onChange(of: email) { _, _ in
                                        // Cambiar el email invalida el código que ya mandamos.
                                        if sent { sent = false; code = "" }
                                    }
                            }
                            if sent { codeBoxes }
                        }

                        if let error { Text(error).font(AppFont.text(13)).foregroundStyle(.red) }

                        Button { Task { await primary() } } label: {
                            HStack(spacing: 10) {
                                Text(busy ? L("Un momento…") : L("Entrar"))
                                if !busy { Icon(name: .arrow, size: 20, lineWidth: 2.4) }
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(busy || (sent ? code.count != 6 : !email.contains("@")))

                        Text("Sin contraseñas. Te mandamos un código al correo.")
                            .font(AppFont.text(13)).foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.bottom, 40)
                }
                .padding(.horizontal, 28)
                .frame(minHeight: geo.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .background {
            // Latte art: 440×440 a −190 arriba y −150 a la derecha, medido desde el borde de la pantalla.
            ZStack(alignment: .topTrailing) {
                Theme.bg
                LatteArt()
                    .frame(width: 440, height: 440)
                    .offset(x: 150, y: -190)
            }
            .ignoresSafeArea()
        }
    }

    /// 6 cuadros; el TextField de verdad va invisible encima para pegar el código del correo.
    private var codeBoxes: some View {
        let digits = Array(code)
        return ZStack {
            HStack(spacing: 8) {
                ForEach(0..<6, id: \.self) { i in
                    let filled = i < digits.count
                    Text(filled ? String(digits[i]) : "")
                        .font(AppFont.text(22, .bold))
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(filled ? Theme.accent : Theme.line, lineWidth: filled ? 1.5 : 1)
                        )
                }
            }
            .accessibilityHidden(true)
            TextField("", text: $code)
                .keyboardType(.numberPad).textContentType(.oneTimeCode)
                .focused($focus, equals: .code)
                .foregroundStyle(.clear).tint(.clear)
                .frame(maxWidth: .infinity, minHeight: 56)
                .accessibilityLabel("Código de 6 dígitos")
                .onChange(of: code) { _, value in
                    let clean = String(value.filter(\.isNumber).prefix(6))
                    if clean != value { code = clean }
                    if clean.count == 6 { Task { await verify() } }
                }
        }
    }

    private func primary() async {
        if sent { await verify() } else { await sendCode() }
    }

    private func sendCode() async {
        guard email.contains("@") else { return }
        await run {
            try await app.api.requestCode(email: email.trimmingCharacters(in: .whitespaces))
            sent = true
            focus = .code
        }
    }

    private func verify() async {
        guard !busy, code.count == 6 else { return }
        await run {
            let me = try await app.api.verify(email: email.trimmingCharacters(in: .whitespaces), code: code, ref: app.inviteRef)
            app.inviteRef = nil
            InviteRef.clear()
            app.signedIn(as: me)
            app.offerBiometricsIfAvailable()
        }
    }

    private func run(_ work: () async throws -> Void) async {
        busy = true
        error = nil
        do { try await work() } catch { self.error = error.localizedDescription }
        busy = false
    }
}

/// La primera vez: elegir @usuario.
struct UsernameView: View {
    @Environment(AppState.self) private var app
    @State private var username = ""
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Elige tu @usuario").display(40, tracking: -0.035, lineHeight: 1)
            Text("Así te van a encontrar tus amigos.").font(AppFont.text(16)).foregroundStyle(Theme.muted)
            UsernameField(username: $username)
                // Sugerencia: el @usuario automático que el API le puso al crear la cuenta.
                .onAppear { if username.isEmpty { username = app.username ?? "" } }
            if let error { Text(error).font(AppFont.text(13)).foregroundStyle(.red) }
            Spacer()
            Button(busy ? L("Guardando…") : L("Listo")) {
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
        .padding(.horizontal, 28).padding(.top, Theme.top(64)).padding(.bottom, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.bg.ignoresSafeArea())
    }
}

/// Campo de @usuario con las reglas del API (3–20, minúsculas, números y guion bajo).
struct UsernameField: View {
    @Binding var username: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 2) {
                Text("@").foregroundStyle(Theme.muted)
                TextField("tu_usuario", text: $username)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .onChange(of: username) { _, value in
                        let clean = String(value.lowercased().filter { ($0.isLetter && $0.isASCII) || $0.isNumber || $0 == "_" }.prefix(20))
                        if clean != value { username = clean }
                    }
            }
            .fieldStyle()
            Text("De 3 a 20 letras, números o guion bajo.").font(AppFont.text(13)).foregroundStyle(Theme.muted)
        }
    }
}
