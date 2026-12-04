import SwiftUI

// MARK: - Datos del lugar

/// Descripción, web, Instagram y teléfono del lugar (lo que llena el dueño). Nada si no hay.
struct PlaceInfoSection: View {
    let cafe: Cafe

    var body: some View {
        let about = cafe.description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let web = PlaceLinks.website(cafe.website)
        let insta = PlaceLinks.instagramHandle(cafe.instagram)
        let tel = PlaceLinks.phone(cafe.phone)
        if !about.isEmpty || web != nil || insta != nil || tel != nil {
            VStack(alignment: .leading, spacing: 12) {
                if !about.isEmpty {
                    Text(about).font(AppFont.text(15)).lineSpacing(15 * 0.2).foregroundStyle(Theme.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if web != nil || insta != nil || tel != nil {
                    VStack(spacing: 0) {
                        if let web, let raw = cafe.website {
                            link("globe", PlaceLinks.websiteLabel(raw), web)
                        }
                        if let insta, let url = PlaceLinks.instagram(cafe.instagram) {
                            if web != nil { divider }
                            link("camera", "@\(insta)", url)
                        }
                        if let tel, let phone = cafe.phone {
                            if web != nil || insta != nil { divider }
                            link("phone", phone, tel)
                        }
                    }
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
            }
        }
    }

    private var divider: some View { Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 52) }

    private func link(_ symbol: String, _ title: String, _ url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.muted).frame(width: 24)
                Text(title).font(AppFont.text(15, .semibold)).foregroundStyle(Theme.ink).lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.faint)
            }
            .padding(.horizontal, 16).frame(minHeight: 50)
            .contentShape(Rectangle())
        }
    }
}

// MARK: - Reclamar

/// "¿Es tu lugar?": rol, teléfono y mensaje. Al mandar, muestra la confirmación.
struct ClaimSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let cafe: Cafe
    var onSent: () async -> Void = {}
    @State private var form = ClaimForm()
    @State private var busy = false
    @State private var sent = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(sent ? L("¡Listo!") : L("¿Es tu lugar?")).display(30, tracking: -0.03, lineHeight: 1)
                            .accessibilityAddTraits(.isHeader)
                        Text(sent ? "Recibimos tu solicitud. Te avisamos cuando la revisemos." : "Reclama \(cafe.name) para editar su información y aparecer como dueño verificado.")
                            .font(AppFont.text(15)).foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    CircleIconButton(icon: .close, label: L("Cerrar")) { dismiss() }
                }
                if sent {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 44, weight: .semibold))
                        .foregroundStyle(cafe.kind.color)
                        .frame(maxWidth: .infinity).padding(.vertical, 24)
                    Button("Entendido") { dismiss() }.buttonStyle(PrimaryButtonStyle())
                } else {
                    formBody
                }
            }
            .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
    }

    @ViewBuilder
    private var formBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: L("¿QUIÉN ERES?"))
            HStack(spacing: 8) {
                ForEach(ClaimRole.allCases) { role in
                    let on = form.role == role
                    Button { form.role = role } label: {
                        Text(role.title)
                            .font(AppFont.text(15, .semibold))
                            .foregroundStyle(on ? Theme.onAccent : Theme.ink)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(on ? Theme.accent : Theme.card, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: L("TELÉFONO DE CONTACTO (OPCIONAL)"))
            TextField("664 123 4567", text: $form.phone)
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
                .fieldStyle()
                .onChange(of: form.phone) { _, new in if new.count > ClaimForm.phoneLimit { form.phone = String(new.prefix(ClaimForm.phoneLimit)) } }
            Text("Solo lo usamos para confirmar que el lugar es tuyo.").font(AppFont.text(12)).foregroundStyle(Theme.faint)
        }
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: L("MENSAJE (OPCIONAL)"))
            TextField("Cuéntanos cómo podemos confirmarlo", text: $form.message, axis: .vertical)
                .lineLimit(3...6)
                .font(AppFont.text(16))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 18).padding(.vertical, 16)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.line, lineWidth: 1))
                .onChange(of: form.message) { _, new in if new.count > ClaimForm.messageLimit { form.message = String(new.prefix(ClaimForm.messageLimit)) } }
            Text("\(form.message.count)/\(ClaimForm.messageLimit)").font(AppFont.text(12)).foregroundStyle(Theme.faint)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        if let error { Text(error).font(AppFont.text(13)).foregroundStyle(Theme.danger) }
        Button(busy ? L("Enviando…") : L("Enviar solicitud")) { Task { await send() } }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!form.isValid || busy)
    }

    private func send() async {
        busy = true
        error = nil
        do {
            _ = try await app.api.claim(cafe: cafe.id, form)
            withAnimation(.snappy) { sent = true }
            await onSent()
        } catch {
            self.error = error.localizedDescription
        }
        busy = false
    }
}

// MARK: - Editar lugar

/// Editar lugar. Dueño (o admin desde la ficha): nombre, dirección, descripción, web, Instagram y teléfono.
/// Desde el panel de admin (`admin: true`): nombre, dirección y tipo.
struct EditCafeSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let cafe: Cafe
    let admin: Bool
    var onSaved: (Cafe) -> Void = { _ in }
    @State private var edit = CafeEdit()
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    Text("Editar lugar").display(30, tracking: -0.03, lineHeight: 1)
                        .accessibilityAddTraits(.isHeader)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    CircleIconButton(icon: .close, label: L("Cerrar")) { dismiss() }
                }
                field(L("NOMBRE"), L("Nombre del lugar"), $edit.name)
                field(L("DIRECCIÓN"), L("Calle, número, colonia"), $edit.address)
                if admin {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: L("TIPO"))
                        PillToggle(options: PlaceKind.allCases.map { ($0, $0.label) }, selection: $edit.kind)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: L("DESCRIPCIÓN"))
                        TextField("Qué hace especial a tu lugar", text: $edit.description, axis: .vertical)
                            .lineLimit(3...6)
                            .font(AppFont.text(16)).foregroundStyle(Theme.ink)
                            .padding(.horizontal, 18).padding(.vertical, 16)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.line, lineWidth: 1))
                            .onChange(of: edit.description) { _, new in
                                if new.count > CafeEdit.descriptionLimit { edit.description = String(new.prefix(CafeEdit.descriptionLimit)) }
                            }
                        Text("\(edit.description.count)/\(CafeEdit.descriptionLimit)").font(AppFont.text(12)).foregroundStyle(Theme.faint)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    field(L("SITIO WEB"), "tulugar.com", $edit.website, keyboard: .URL)
                    field(L("INSTAGRAM"), L("@tulugar"), $edit.instagram, keyboard: .twitter)
                    field(L("TELÉFONO"), "664 123 4567", $edit.phone, keyboard: .phonePad)
                }
                if let error { Text(error).font(AppFont.text(13)).foregroundStyle(Theme.danger) }
                Button(busy ? L("Guardando…") : L("Guardar")) { Task { await save() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!edit.isValid || busy || edit == CafeEdit(cafe: cafe))
            }
            .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        .onAppear { edit = CafeEdit(cafe: cafe) }
    }

    private func field(_ label: String, _ prompt: String, _ text: Binding<String>, keyboard: UIKeyboardType = .default) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: label)
            TextField(prompt, text: text)
                .keyboardType(keyboard)
                .textInputAutocapitalization(keyboard == .default ? .sentences : .never)
                .autocorrectionDisabled(keyboard != .default)
                .fieldStyle()
        }
    }

    private func save() async {
        busy = true
        error = nil
        do {
            let saved = admin ? try await app.api.adminUpdateCafe(cafe.id, edit) : try await app.api.updateCafe(cafe.id, edit)
            onSaved(saved)
            app.publishes += 1
            app.notice = L("Guardamos los cambios de \(saved.name).")
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
        busy = false
    }
}
