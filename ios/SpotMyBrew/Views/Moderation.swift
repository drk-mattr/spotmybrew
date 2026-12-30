import SwiftUI

// MARK: - Menú "⋯" de un check-in

/// Botón "⋯" de un check-in con "Reportar" (no en los tuyos) y, si eres admin, "Borrar (admin)".
struct CheckinMenu: View {
    @Environment(AppState.self) private var app
    let checkin: Checkin
    var background: Color = .clear
    var size: CGFloat = 32
    @State private var confirmingDelete = false

    private var mine: Bool { checkin.user.username == app.username }

    var body: some View {
        if app.signedIn {
            Menu {
                // v7: mandarla por chat o compartir el link público.
                Button("Enviar a…", systemImage: "paperplane") { app.sharing = checkin }
                ShareLink(item: PublicLinks.checkin(checkin), subject: Text(checkin.cafe.name)) {
                    Label("Compartir fuera", systemImage: "square.and.arrow.up")
                }
                if mine { Button("Editar", systemImage: "pencil") { app.editingCheckin = checkin } }
                if !mine { Button("Reportar", systemImage: "flag") { app.reporting = .checkin(checkin) } }
                if app.isAdmin {
                    Button("Borrar (admin)", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: size, height: size)
                    .background(background, in: Circle())
                    .contentShape(Circle())
            }
            .menuOrder(.fixed)
            .accessibilityLabel("Más opciones")
            .confirmationDialog("¿Borrar este check-in?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Borrar check-in", role: .destructive) { Task { await delete() } }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Se borra la calificación de \(checkin.user.username.map { "@\($0)" } ?? "esta persona") con su foto y sus likes. No se puede deshacer.")
            }
        }
    }

    private func delete() async {
        do {
            try await app.api.adminDeleteCheckin(checkin.id)
            app.publishes += 1
            app.notice = L("Check-in borrado.")
        } catch {
            app.notice = error.localizedDescription
        }
    }
}

// MARK: - Reportar

/// Hoja de "Reportar": motivo (Spam, Ofensivo, Inapropiado, Otro) y detalles opcionales.
struct ReportSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let target: ReportTarget
    @State private var reason: ReportReason?
    @State private var details = ""
    @State private var busy = false
    @State private var error: String?
    @FocusState private var detailsFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Reportar").display(30, tracking: -0.03, lineHeight: 1)
                            .accessibilityAddTraits(.isHeader)
                        Text("¿Por qué quieres reportar \(target.label)?")
                            .font(AppFont.text(15)).foregroundStyle(Theme.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    CircleIconButton(icon: .close, label: L("Cerrar")) { dismiss() }
                }

                VStack(spacing: 8) {
                    ForEach(ReportReason.allCases) { option in
                        reasonRow(option)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: L("DETALLES (OPCIONAL)"))
                    TextField("Cuéntanos qué viste", text: $details, axis: .vertical)
                        .lineLimit(3...6)
                        .focused($detailsFocused)
                        .font(AppFont.text(16))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 18).padding(.vertical, 16)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.line, lineWidth: 1))
                        .onChange(of: details) { _, new in if new.count > 500 { details = String(new.prefix(500)) } }
                    Text("\(details.count)/500").font(AppFont.text(12)).foregroundStyle(Theme.faint)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }

                if let error { Text(error).font(AppFont.text(13)).foregroundStyle(Theme.danger) }

                Button(busy ? L("Enviando…") : L("Enviar reporte")) { Task { await send() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(reason == nil || busy)
                Text("Nadie más ve tu reporte. Revisamos cada uno en menos de 24 h.")
                    .font(AppFont.text(13)).foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        #if DEBUG
        .onAppear { if reason == nil, let preset = DebugLaunch.presetReason { reason = preset } }
        #endif
    }

    private func reasonRow(_ option: ReportReason) -> some View {
        let on = reason == option
        return Button { reason = option } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title).font(AppFont.text(16, .bold)).foregroundStyle(Theme.ink)
                    Text(option.detail).font(AppFont.text(13)).foregroundStyle(Theme.muted)
                }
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

    private func send() async {
        guard let reason else { return }
        busy = true
        error = nil
        do {
            try await app.api.report(target, reason: reason, details: details)
            dismiss()
            app.notice = L("Gracias. Revisamos los reportes en menos de 24 h.")
        } catch {
            self.error = error.localizedDescription
        }
        busy = false
    }
}

// MARK: - Aviso flotante

/// Píldora arriba de la pantalla con `app.notice`; se va sola a los 3.5 s o al tocarla.
struct NoticeBanner: View {
    @Environment(AppState.self) private var app

    var body: some View {
        Group {
            if let text = app.notice {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent)
                    Text(text).font(AppFont.text(15, .semibold)).foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 18).padding(.vertical, 14)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.line, lineWidth: 1))
                .shadow(color: .black.opacity(0.4), radius: 16, y: 6)
                .padding(.horizontal, 16).padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
                .onTapGesture { app.notice = nil }
                .accessibilityAddTraits(.isStaticText)
                .task(id: text) {
                    UIAccessibility.post(notification: .announcement, argument: text)
                    try? await Task.sleep(for: .seconds(3.5))
                    #if DEBUG
                    if DebugLaunch.enabled && DebugLaunch.flag("stickyNotice") { return }
                    #endif
                    if app.notice == text { app.notice = nil }
                }
            }
        }
        .animation(.spring(duration: 0.35), value: app.notice)
    }
}

// MARK: - Acerca de

enum Legal {
    static let privacy = URL(string: "https://spotmybrew.com/privacidad")!
    static let terms = URL(string: "https://spotmybrew.com/terminos")!
    static let support = URL(string: "https://spotmybrew.com/soporte")!
}

/// Filas de Privacidad, Términos y Soporte (abren la página web).
struct LegalLinks: View {
    var body: some View {
        VStack(spacing: 8) {
            row(L("Privacidad"), "hand.raised", Legal.privacy)
            row(L("Términos"), "doc.text", Legal.terms)
            row(L("Soporte"), "questionmark.circle", Legal.support)
        }
    }

    private func row(_ title: String, _ symbol: String, _ url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 17)).foregroundStyle(Theme.muted).frame(width: 24)
                Text(title).font(AppFont.text(16, .semibold)).foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "arrow.up.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.faint)
            }
            .rowStyle()
            .contentShape(Rectangle())
        }
        .accessibilityHint("Abre la página en el navegador")
    }
}

// MARK: - Eliminar cuenta

/// Zona de peligro del "Editar": explica qué se borra y abre la confirmación.
struct DeleteAccountZone: View {
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Eliminar mi cuenta").font(AppFont.text(17, .bold)).foregroundStyle(Theme.danger)
            Text(DeleteAccountCopy.summary)
                .font(AppFont.text(14)).lineSpacing(14 * 0.2).foregroundStyle(Theme.body)
            Button("Eliminar mi cuenta", action: onDelete)
                .buttonStyle(DangerButtonStyle())
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.danger.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Theme.danger.opacity(0.45), lineWidth: 1))
    }
}

enum DeleteAccountCopy {
    static let confirmWord = "ELIMINAR"
    static let summary = L("Se borra tu perfil, tus calificaciones, tus fotos, a quién sigues y quién te sigue, y tus avisos. Los lugares que diste de alta se quedan, pero sin tu nombre. No se puede deshacer.")
    static let items = [
        L("Tu perfil y tu @usuario"),
        L("Todas tus calificaciones y notas"),
        L("Tus fotos"),
        L("A quién sigues y quién te sigue"),
        L("Tus avisos"),
    ]
}

/// Confirmación: hay que escribir ELIMINAR (exacto) para habilitar el botón.
struct DeleteAccountSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var typed = ""
    @State private var busy = false
    @State private var error: String?
    @FocusState private var focused: Bool

    private var confirmed: Bool { typed == DeleteAccountCopy.confirmWord }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    Text("¿Eliminar tu cuenta?").display(30, tracking: -0.03, lineHeight: 1)
                        .accessibilityAddTraits(.isHeader)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    CircleIconButton(icon: .close, label: L("Cerrar")) { dismiss() }
                }
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(text: L("SE BORRA PARA SIEMPRE"))
                    ForEach(DeleteAccountCopy.items, id: \.self) { item in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.danger)
                            Text(item).font(AppFont.text(15)).foregroundStyle(Theme.body)
                        }
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: "mappin").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.muted)
                        Text("Los lugares que diste de alta se quedan, sin tu nombre.").font(AppFont.text(15)).foregroundStyle(Theme.muted)
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle(radius: 22)

                VStack(alignment: .leading, spacing: 8) {
                    Text("No se puede deshacer. Para confirmar, escribe **\(DeleteAccountCopy.confirmWord)**.")
                        .font(AppFont.text(15)).foregroundStyle(Theme.ink)
                    TextField(DeleteAccountCopy.confirmWord, text: $typed)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .focused($focused)
                        .fieldStyle()
                        .accessibilityLabel("Escribe \(DeleteAccountCopy.confirmWord) para confirmar")
                }

                if let error { Text(error).font(AppFont.text(13)).foregroundStyle(Theme.danger) }

                Button(busy ? L("Eliminando…") : L("Eliminar mi cuenta para siempre")) { Task { await delete() } }
                    .buttonStyle(DangerButtonStyle(filled: true))
                    .disabled(!confirmed || busy)
                Button("Cancelar") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .interactiveDismissDisabled(busy)
        #if DEBUG
        .onAppear { if let preset = UserDefaults.standard.string(forKey: "deleteTyped") { typed = preset } }
        #endif
    }

    private func delete() async {
        busy = true
        error = nil
        do {
            try await app.deleteAccount()
        } catch {
            self.error = error.localizedDescription
            busy = false
        }
    }
}

/// Botón rojo para acciones destructivas: contorno o relleno.
struct DangerButtonStyle: ButtonStyle {
    var filled = false

    func makeBody(configuration: Configuration) -> some View {
        DangerBody(configuration: configuration, filled: filled)
    }

    private struct DangerBody: View {
        @Environment(\.isEnabled) private var enabled
        let configuration: Configuration
        let filled: Bool

        var body: some View {
            configuration.label
                .font(AppFont.text(16, .bold))
                .frame(maxWidth: .infinity, minHeight: filled ? 60 : 48)
                .foregroundStyle(filled ? Theme.onAccent : Theme.danger)
                .background(filled ? Theme.danger : .clear, in: Capsule())
                .overlay(Capsule().stroke(Theme.danger, lineWidth: filled ? 0 : 1.5))
                .opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
        }
    }
}
