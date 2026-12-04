import SwiftUI

/// "¿Qué tomaste?": chips del tipo de lugar + lo más pedido de su menú, y un campo libre con autocompletar.
struct DrinkPicker: View {
    @Environment(AppState.self) private var app
    let kind: PlaceKind
    let cafeId: Int?
    @Binding var text: String

    @State private var menu: [Drink] = []
    @State private var suggestions: [DrinkSuggestion] = []
    @FocusState private var focused: Bool

    private var chips: [String] { DrinkName.chips(kind: kind, menu: menu) }
    private var current: String { DrinkName.normalize(text) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            (Text("¿Qué tomaste? ").font(AppFont.text(14, .semibold)) + Text("opcional").font(AppFont.text(14)).foregroundColor(Theme.muted))
            FlowLayout(spacing: 8) {
                ForEach(chips, id: \.self) { option in
                    let on = option != "Otro" && DrinkName.normalize(option) == current
                    let fromMenu = !kind.drinks.contains(option)
                    Button {
                        if option == "Otro" {
                            text = ""
                            focused = true
                        } else {
                            text = on ? "" : option
                            focused = false
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if fromMenu && !on {
                                Circle().fill(kind.color).frame(width: 6, height: 6)
                            }
                            Text(option == "Otro" ? L("Otro") : option).font(AppFont.text(15, .semibold))
                        }
                        .foregroundStyle(on ? Theme.onAccent : Theme.ink)
                        .padding(.horizontal, 16).frame(minHeight: 44)
                        .background(on ? Theme.accent : Theme.card, in: Capsule())
                        .overlay(Capsule().stroke(on ? Theme.accent : Theme.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityHint(fromMenu ? "Del menú de este lugar" : "")
                }
            }

            field
            if focused && !suggestions.isEmpty { suggestionList }
        }
        .task(id: cafeId) {
            guard let cafeId else { return }
            menu = (try? await app.api.cafeDrinks(cafeId)) ?? []
        }
        .task(id: SuggestKey(text: text, focused: focused)) {
            guard focused else { suggestions = []; return }
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            let q = text.trimmingCharacters(in: .whitespaces)
            let found = (try? await app.api.suggestDrinks(q, kind: kind)) ?? []
            guard !Task.isCancelled else { return }
            // Lo que ya escribiste tal cual no se sugiere.
            suggestions = Array(found.filter { DrinkName.normalize($0.name) != current }.prefix(5))
        }
    }

    private struct SuggestKey: Hashable { let text: String; let focused: Bool }

    private var field: some View {
        HStack(spacing: 10) {
            KindIcon(kind: kind, size: 18).foregroundStyle(Theme.muted)
            TextField("", text: $text, prompt: Text(kind == .beer ? "Otra cerveza, p. ej. Hazy IPA" : "Otra bebida, p. ej. Honey Latte").foregroundStyle(Theme.faint))
                .font(AppFont.text(16))
                .foregroundStyle(Theme.ink)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit { focused = false }
                .onChange(of: text) { _, value in if value.count > 60 { text = String(value.prefix(60)) } }
                .accessibilityLabel("¿Qué tomaste?")
            if !text.isEmpty {
                Button { text = "" } label: {
                    Icon(name: .close, size: 16, lineWidth: 2.4).foregroundStyle(Theme.muted)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Borrar bebida")
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(focused ? Theme.accent : Theme.line, lineWidth: 1))
    }

    private var suggestionList: some View {
        VStack(spacing: 0) {
            ForEach(Array(suggestions.enumerated()), id: \.element.name) { index, s in
                Button {
                    text = s.name
                    focused = false
                } label: {
                    HStack {
                        Text(s.name).font(AppFont.text(15, .semibold)).foregroundStyle(Theme.ink).lineLimit(1)
                        Spacer()
                        Text(s.placesCount == 1 ? "1 lugar" : "\(s.placesCount) lugares")
                            .font(AppFont.text(13)).foregroundStyle(Theme.muted)
                    }
                    .padding(.horizontal, 16).frame(minHeight: 46)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if index < suggestions.count - 1 {
                    Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 16)
                }
            }
        }
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.line, lineWidth: 1))
    }
}
