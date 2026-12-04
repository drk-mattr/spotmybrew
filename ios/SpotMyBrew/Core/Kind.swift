import SwiftUI

/// Tipo de lugar (`kind` en el API). Todo lo que cambia entre café y cerveza vive aquí.
enum PlaceKind: String, Codable, CaseIterable, Hashable {
    case coffee, beer

    /// Cualquier valor desconocido cuenta como café.
    init(from decoder: Decoder) throws {
        let raw = try? decoder.singleValueContainer().decode(String.self)
        self = raw == "beer" ? .beer : .coffee
    }

    var label: String { self == .beer ? L("Cerveza") : L("Café") }
    var noun: String { self == .beer ? L("cervecería") : L("cafetería") }
    var color: Color { self == .beer ? Theme.beer : Theme.coffee }

    /// Chips de "¿Qué tomaste?". `drink` es texto libre; esto solo son atajos.
    var drinks: [String] {
        switch self {
        case .coffee: ["Americano", "Latte", "Cappuccino", "Cold brew", "Otro"]
        case .beer: ["IPA", "Lager", "Stout", "Pale Ale", "Sour", "Otro"]
        }
    }
}

extension KeyedDecodingContainer {
    /// `kind` ausente o null (respuestas viejas) también cuenta como café.
    func decode(_ type: PlaceKind.Type, forKey key: Key) throws -> PlaceKind {
        try decodeIfPresent(type, forKey: key) ?? .coffee
    }
}

/// Taza o tarro, en el color del tipo si no se pide otro.
struct KindIcon: View {
    let kind: PlaceKind
    var size: CGFloat = 16
    var lineWidth: CGFloat = 2.2

    var body: some View {
        Icon(name: kind == .beer ? .beer : .coffee, size: size, lineWidth: lineWidth)
    }
}

/// Etiqueta chica "☕ Café" / "🍺 Cerveza" en el color del tipo.
struct KindTag: View {
    let kind: PlaceKind
    var size: CGFloat = 12

    var body: some View {
        HStack(spacing: 4) {
            KindIcon(kind: kind, size: size + 1, lineWidth: 2.4)
            Text(kind.label).font(AppFont.text(size, .bold))
        }
        .foregroundStyle(kind.color)
        .accessibilityElement(children: .combine)
    }
}

/// Chips de tipo: "Todo · Café · Cerveza" (o solo los dos tipos con `all: false`).
struct KindChips: View {
    @Binding var selection: PlaceKind?
    var all = true

    var body: some View {
        HStack(spacing: 8) {
            if all { chip(nil, L("Todo")) }
            ForEach(PlaceKind.allCases, id: \.self) { chip($0, $0.label) }
            Spacer(minLength: 0)
        }
    }

    private func chip(_ kind: PlaceKind?, _ label: String) -> some View {
        let on = selection == kind
        let tint = kind?.color ?? Theme.ink
        return Button { selection = kind } label: {
            HStack(spacing: 6) {
                if let kind { KindIcon(kind: kind, size: 15) }
                Text(label).font(AppFont.text(14, .semibold))
            }
            .foregroundStyle(on ? Theme.onAccent : (kind == nil ? Theme.ink : tint))
            .padding(.horizontal, 14).frame(minHeight: 38)
            .background(on ? tint : Theme.card, in: Capsule())
            .overlay(Capsule().stroke(on ? tint : Theme.line, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
