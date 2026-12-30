import SwiftUI

/// v12: editar una calificación tuya: estrellas, fotos, bebida y nota. El lugar no cambia.
struct EditCheckinSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let checkin: Checkin

    @State private var value: Double
    @State private var drink: String
    @State private var note: String
    @State private var photos: PhotoSet
    @State private var busy = false
    @State private var error: String?

    static let noteLimit = 500

    init(checkin: Checkin) {
        self.checkin = checkin
        _value = State(initialValue: checkin.rating)
        _drink = State(initialValue: checkin.drink ?? "")
        _note = State(initialValue: checkin.note ?? "")
        _photos = State(initialValue: PhotoSet(checkin.photos ?? []))
    }

    private var trimmedDrink: String { drink.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedNote: String { note.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var photosChanged: Bool { photos.remoteIds != (checkin.photos ?? []).map(\.id) }
    private var changed: Bool {
        value != checkin.rating || trimmedDrink != (checkin.drink ?? "") || trimmedNote != (checkin.note ?? "") || photosChanged
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Editar calificación").display(30, tracking: -0.03, lineHeight: 1)
                            .accessibilityAddTraits(.isHeader)
                        Text(checkin.cafe.name).font(AppFont.text(15)).foregroundStyle(Theme.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    CircleIconButton(icon: .close, label: L("Cerrar")) { dismiss() }
                }

                VStack(spacing: 8) {
                    Text(Format.rating(value)).display(56, tracking: -0.04, lineHeight: 0.9).foregroundStyle(Theme.star)
                    StarPicker(value: $value, box: 52)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .cardStyle(radius: 28)

                PhotoPickerSection(photos: photos, busy: busy)

                DrinkPicker(kind: checkin.cafe.kind, cafeId: checkin.cafe.id, text: $drink)

                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: L("NOTA"))
                    TextField("¿Qué te gustó?", text: $note, axis: .vertical)
                        .font(AppFont.text(16)).foregroundStyle(Theme.ink)
                        .lineLimit(3...8)
                        .padding(16)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.line, lineWidth: 1))
                        .onChange(of: note) { _, new in if new.count > Self.noteLimit { note = String(new.prefix(Self.noteLimit)) } }
                    MentionSuggestionsBar(text: $note)
                }
            }
            .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                if let message = photos.uploadError ?? error, !busy {
                    Text(message).font(AppFont.text(13)).foregroundStyle(Theme.danger)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button(title) { Task { await save() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!changed || value == 0 || busy)
            }
            .padding(.horizontal, 20).padding(.vertical, 8)
            .background(Theme.bg)
        }
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        .interactiveDismissDisabled(busy)
    }

    private var title: String {
        if let progress = photos.progress { return L("Subiendo foto… \(Int(progress * 100))%") }
        return busy ? L("Guardando…") : L("Guardar")
    }

    private func save() async {
        busy = true
        error = nil
        photos.clearErrors()
        defer { busy = false }
        var ids: [String]?
        if photosChanged {
            guard let uploaded = await photos.upload(with: app.api) else { return }
            ids = uploaded
        }
        do {
            _ = try await app.api.updateCheckin(checkin.id, rating: value, drink: String(trimmedDrink.prefix(60)), note: trimmedNote, photos: ids)
            app.publishes += 1
            app.notice = L("Guardamos tu calificación.")
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
