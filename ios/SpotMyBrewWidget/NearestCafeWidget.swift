import SwiftUI
import WidgetKit

@main
struct SpotMyBrewWidgets: WidgetBundle {
    var body: some Widget { NearestCafeWidget() }
}

/// Cafetería más cercana: pantalla de inicio del iPhone y, con iOS 26, CarPlay.
/// CarPlay solo muestra `systemSmall`, y ahí tocarlo no abre nada porque la app no es app de CarPlay.
struct NearestCafeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NearestCafe", provider: NearestCafeProvider()) { entry in
            NearestCafeView(entry: entry)
        }
        .configurationDisplayName("Café más cercano")
        .description("La cafetería más cercana, su calificación y a qué distancia está.")
        .supportedFamilies([.systemSmall])
        // Los colores son claros sobre oscuro: sin nuestro fondo no se leerían.
        .containerBackgroundRemovable(false)
    }
}

struct NearestCafeEntry: TimelineEntry {
    enum State: Hashable {
        case cafe(NearestCafe)
        case empty
        case noLocation
        case failed
    }

    let date: Date
    let state: State

    static let sample = NearestCafeEntry(
        date: .now,
        state: .cafe(NearestCafe(name: "Café Aurora", slug: nil, ratingAvg: 4.6, checkinsCount: 12, distanceM: 350))
    )
}

struct NearestCafeProvider: TimelineProvider {
    func placeholder(in context: Context) -> NearestCafeEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (NearestCafeEntry) -> Void) {
        if context.isPreview { return completion(.sample) }
        Task { completion(NearestCafeEntry(date: .now, state: await load())) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NearestCafeEntry>) -> Void) {
        Task {
            let state = await load()
            // El sistema decide cuándo refrescar de verdad; esto es lo más pronto que se lo pedimos.
            let minutes: Double = state == .failed ? 5 : 15
            completion(Timeline(entries: [NearestCafeEntry(date: .now, state: state)], policy: .after(.now + minutes * 60)))
        }
    }

    private func load() async -> NearestCafeEntry.State {
        let location = await WidgetLocation()
        guard await location.authorized else { return .noLocation }
        guard let here = await location.current(),
              let base = (Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String).flatMap(URL.init(string:))
        else { return .failed }
        do {
            for radius in NearestCafe.radii {
                guard let request = NearestCafe.request(base: base, lat: here.latitude, lng: here.longitude, radius: radius) else { return .failed }
                let (data, response) = try await URLSession.shared.data(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { return .failed }
                if let cafe = try NearestCafe.nearest(in: data) { return .cafe(cafe) }
            }
            return .empty
        } catch {
            return .failed
        }
    }
}

struct NearestCafeView: View {
    let entry: NearestCafeEntry

    var body: some View {
        Group {
            switch entry.state {
            case .cafe(let cafe): content(cafe).widgetURL(cafe.url)
            case .empty: message("No hay cafeterías cerca")
            case .noLocation: message("Sin permiso de ubicación")
            case .failed: message("Sin conexión por ahora")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(Palette.bg, for: .widget)
    }

    private func content(_ cafe: NearestCafe) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            header
            Spacer(minLength: 0)
            Text(verbatim: cafe.name)
                .font(.custom("BricolageGrotesque24pt-ExtraBold", size: 18))
                .foregroundStyle(Palette.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            if let rating = cafe.rating {
                HStack(spacing: 4) {
                    Image(systemName: "star.fill").foregroundStyle(Palette.star)
                    Text(verbatim: String(format: "%.1f", rating)).foregroundStyle(Palette.ink)
                }
                .font(.custom("Inter-Bold", size: 14))
                .accessibilityElement(children: .combine)
            } else {
                Text("Sin calificar").font(.custom("Inter-SemiBold", size: 13)).foregroundStyle(Palette.muted)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: cafe.distanceLabel)
                    .font(.custom("Inter-Bold", size: 15))
                    .foregroundStyle(Palette.accent)
                Spacer(minLength: 4)
                // La hora del dato: manejando, la distancia envejece rápido.
                Text(entry.date, style: .time)
                    .font(.custom("Inter-SemiBold", size: 11))
                    .foregroundStyle(Palette.muted)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 5) {
            Image(systemName: "cup.and.saucer.fill")
            Text("Café cerca")
        }
        .font(.custom("Inter-Bold", size: 12))
        .foregroundStyle(Palette.accent)
    }

    private func message(_ text: LocalizedStringKey) -> some View {
        VStack(alignment: .leading) {
            header
            Spacer(minLength: 0)
            Text(text).font(.custom("Inter-SemiBold", size: 15)).foregroundStyle(Palette.ink)
        }
    }
}

/// Los tonos "Night Roast" de `Theme` que usa el widget.
private enum Palette {
    static let bg = Color(red: 0x12 / 255, green: 0x0E / 255, blue: 0x0B / 255)
    static let ink = Color(red: 0xF6 / 255, green: 0xEB / 255, blue: 0xDD / 255)
    static let muted = Color(red: 0xB5 / 255, green: 0xA5 / 255, blue: 0x95 / 255)
    static let accent = Color(red: 0xFF / 255, green: 0x6A / 255, blue: 0x2B / 255)
    static let star = Color(red: 0xFF / 255, green: 0xC5 / 255, blue: 0x3D / 255)
}

#Preview(as: .systemSmall) {
    NearestCafeWidget()
} timeline: {
    NearestCafeEntry.sample
    NearestCafeEntry(date: .now, state: .noLocation)
}
