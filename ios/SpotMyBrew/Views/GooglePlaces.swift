import SwiftUI

/// Mínimo de letras para preguntarle a Google (con menos solo buscamos en nuestra base).
enum GoogleSearch {
    static let minQuery = 3

    static func shouldQuery(_ q: String) -> Bool {
        q.trimmingCharacters(in: .whitespaces).count >= minQuery
    }

    static func toast(_ name: String) -> String { L("Agregamos \(name) a SpotMyBrew") }
}

/// Encabezado "EN GOOGLE MAPS".
struct GoogleSectionLabel: View {
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "map").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.muted)
            SectionLabel(text: L("EN GOOGLE MAPS"))
        }
    }
}

/// Resultado de Google que no tenemos: ícono del tipo, nombre, dirección y "+ Agregar".
struct GooglePlaceRow: View {
    let place: Place
    var busy = false
    var actionLabel = L("Agregar")

    var body: some View {
        HStack(spacing: 12) {
            KindIcon(kind: place.kind, size: 22, lineWidth: 2)
                .foregroundStyle(place.kind.color)
                .frame(width: 44, height: 44)
                .background(Theme.photo, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(place.name).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(Format.dot(place.address, Format.distance(place.distanceM)))
                    .font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Group {
                if busy {
                    ProgressView().tint(Theme.accent)
                } else {
                    HStack(spacing: 4) {
                        Icon(name: .plus, size: 13, lineWidth: 2.8)
                        Text(actionLabel).font(AppFont.text(13, .bold))
                    }
                    .foregroundStyle(Theme.accent)
                }
            }
            .padding(.horizontal, 12).frame(minHeight: 32)
            .overlay(Capsule().stroke(busy ? .clear : Theme.accent.opacity(0.6), lineWidth: 1))
        }
        .padding(.horizontal, 10).padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(place.name), en Google Maps. \(actionLabel) a SpotMyBrew")
    }
}

/// "¿No está? Agrégalo": alta manual (con tu ubicación, a menos de 300 m).
struct AddManuallyButton: View {
    var body: some View {
        HStack(spacing: 8) {
            Icon(name: .plus, size: 18, lineWidth: 2.2)
            Text("¿No está? Agrégalo").font(AppFont.text(15, .semibold))
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, minHeight: 52)
        .overlay(Capsule().strokeBorder(Theme.starOff, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
        .contentShape(Capsule())
    }
}

extension AppState {
    /// Agrega el lugar de Google a nuestra base. nil (con aviso) si falla, p. ej. "no es cafetería ni cervecería".
    func addFromGoogle(_ place: Place) async -> Cafe? {
        guard let placeId = place.placeId else { return nil }
        do {
            let cafe = try await api.addFromGoogle(placeId: placeId)
            notice = GoogleSearch.toast(cafe.name)
            return cafe
        } catch {
            notice = (error as? APIError)?.message ?? L("No pudimos agregar \(place.name). Intenta de nuevo.")
            return nil
        }
    }
}
