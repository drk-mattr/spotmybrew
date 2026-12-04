import CoreLocation
import SwiftUI

/// "Buscar lugar o bebida": lugares (global, con /v1/places/search) y bebidas con /v1/drinks/search.
struct SearchView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var kind: PlaceKind?
    @State private var drinks: [DrinkHit]?
    @State private var people: [User] = []
    /// Lugares de Google Maps que no tenemos (q ≥ 3).
    @State private var google: [Place] = []
    @State private var adding: String?
    @State private var allPlaces: [Cafe] = []
    /// Nuestros lugares que dio /v1/places/search en cualquier ciudad, ya por distancia, y para qué búsqueda.
    @State private var ours: (key: SearchKey, items: [Cafe])?
    @State private var popular: [DrinkSuggestion] = []
    @State private var here: CLLocationCoordinate2D?
    @State private var location = LocationProvider()
    @State private var error: String?
    @FocusState private var focused: Bool

    private var q: String { query.trimmingCharacters(in: .whitespaces) }
    private var searching: Bool { q.count >= 2 }

    private var key: SearchKey { SearchKey(q: q, kind: kind, located: here != nil) }

    /// Los del API (global) primero; mientras llegan, los cercanos ya cargados que coinciden por nombre.
    private var places: [Cafe] {
        let remote = ours?.key == key ? ours?.items ?? [] : []
        return PlaceSearch.merge(remote: remote, local: PlaceSearch.matching(q, in: allPlaces, kind: kind))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    CircleIconButton(icon: .back, label: L("Regresar")) { dismiss() }
                    field
                }
                KindChips(selection: $kind)
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))

            VStack(alignment: .leading, spacing: 10) {
                if let error { Text(error).font(AppFont.text(13)).foregroundStyle(.red) }
                if searching { results } else { idle }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, Theme.navClearance)
        }
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .onAppear {
            if query.isEmpty { focused = true }
            #if DEBUG
            if query.isEmpty, let preset = UserDefaults.standard.string(forKey: "q"), DebugLaunch.enabled { query = preset; focused = false }
            #endif
        }
        .task {
            here = await location.currentIfAuthorized()
            // Filtro instantáneo al escribir con los de 20 km; la búsqueda global llega de /v1/places/search.
            if let here {
                allPlaces = (try? await app.api.map(lat: here.latitude, lng: here.longitude, radius: 20_000, kind: nil).items) ?? []
            } else {
                allPlaces = (try? await app.api.map()) ?? []
            }
        }
        .task(id: kind) { popular = (try? await app.api.suggestDrinks("", kind: kind)) ?? [] }
        .task(id: key) {
            guard searching else { drinks = nil; return }
            let key = key
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            async let found = try? app.api.searchUsers(q, limit: 3)
            // Siempre: nuestros lugares coinciden en cualquier ciudad; Google solo con q ≥ 3.
            async let maps = try? app.api.search(q, lat: here?.latitude, lng: here?.longitude, kind: kind)
            do {
                drinks = try await app.api.searchDrinks(q, kind: kind, lat: here?.latitude, lng: here?.longitude)
                people = await found ?? []
                let hits = await maps ?? []
                ours = (key, hits.compactMap(\.cafe))
                google = GoogleSearch.shouldQuery(q) ? hits.filter(\.isGoogle) : []
                #if DEBUG
                if DebugLaunch.enabled, UserDefaults.standard.bool(forKey: "autoAdd"), let first = google.first { await add(first) }
                #endif
                error = nil
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }

    private struct SearchKey: Hashable { let q: String; let kind: PlaceKind?; let located: Bool }

    private var field: some View {
        HStack(spacing: 10) {
            Icon(name: .search, size: 20).foregroundStyle(Theme.muted)
            TextField("", text: $query, prompt: Text("Buscar lugar o bebida").foregroundStyle(Theme.muted))
                .font(AppFont.text(16))
                .foregroundStyle(Theme.ink)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($focused)
                .accessibilityLabel("Buscar lugar o bebida")
            if !query.isEmpty {
                Button { query = ""; focused = true } label: {
                    Icon(name: .close, size: 16, lineWidth: 2.4).foregroundStyle(Theme.muted).frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Borrar búsqueda")
            }
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 52)
        .background(Theme.card, in: Capsule())
        .overlay(Capsule().stroke(focused ? Theme.accent : Theme.line, lineWidth: 1))
    }

    @ViewBuilder
    private var idle: some View {
        Text("¿Dónde hay Honey Cinnamon Latte? ¿Quién tiene la mejor Hazy IPA? Busca una bebida y te decimos dónde la sirven y qué tan buena es.")
            .font(AppFont.text(15)).lineSpacing(15 * 0.25).foregroundStyle(Theme.muted)
        if !popular.isEmpty {
            SectionLabel(text: L("LO MÁS PEDIDO")).padding(.top, 10)
            FlowLayout(spacing: 8) {
                ForEach(popular, id: \.name) { s in
                    Button { query = s.name; focused = false } label: {
                        Text(s.name)
                            .font(AppFont.text(15, .semibold))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 16).frame(minHeight: 40)
                            .background(Theme.card, in: Capsule())
                            .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var results: some View {
        let places = places
        if !places.isEmpty {
            SectionLabel(text: L("LUGARES"))
            ForEach(places) { cafe in
                NavigationLink(value: Route.cafe(cafe.id)) {
                    CafeListRow(
                        name: cafe.name,
                        subtitle: Format.dot(Format.ratings(cafe.checkinsCount), distance(to: cafe)),
                        rating: cafe.ratingAvg,
                        kind: cafe.kind
                    )
                }
                .buttonStyle(.plain)
            }
        }
        if let drinks {
            if !drinks.isEmpty {
                SectionLabel(text: L("BEBIDAS")).padding(.top, places.isEmpty ? 0 : 12)
                ForEach(drinks) { hit in
                    DrinkHitRow(hit: hit, distance: distance(to: hit.cafe))
                        .onTapGesture { app.append(.cafe(hit.cafe.id)) }
                        .accessibilityAddTraits(.isButton)
                }
            } else if places.isEmpty && people.isEmpty && google.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Nada con “\(q)” todavía.").font(AppFont.text(16, .semibold)).foregroundStyle(Theme.ink)
                    Text("Si la pruebas en algún lugar, califícala y escribe su nombre: así aparece aquí para todos.")
                        .font(AppFont.text(14)).lineSpacing(14 * 0.25).foregroundStyle(Theme.muted)
                }
                .padding(.top, 8)
            }
            if !people.isEmpty {
                HStack {
                    SectionLabel(text: L("PERSONAS"))
                    Spacer()
                    NavigationLink(value: Route.people(q)) {
                        Text("Ver más").font(AppFont.text(14, .semibold)).foregroundStyle(Theme.accent)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, places.isEmpty && drinks.isEmpty ? 0 : 12)
                VStack(spacing: 0) {
                    ForEach(people) { user in
                        PersonRow(user: user) { removed in people.removeAll { $0.id == removed.id } }
                    }
                }
                .padding(.horizontal, 14).padding(.vertical, 4)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            if !google.isEmpty {
                GoogleSectionLabel().padding(.top, 12)
                ForEach(google, id: \.key) { place in
                    Button { Task { await add(place) } } label: {
                        GooglePlaceRow(place: place, busy: adding == place.key)
                    }
                    .buttonStyle(.plain)
                    .disabled(adding != nil)
                }
            }
            Button {
                app.startRating()
                app.calificarPath.append(Route.addPlace)
            } label: { AddManuallyButton() }
                .buttonStyle(.plain)
                .padding(.top, 12)
        } else {
            ProgressView().frame(maxWidth: .infinity).padding()
        }
    }

    /// Toca un resultado de Google: lo agregamos y abrimos su ficha.
    private func add(_ place: Place) async {
        adding = place.key
        defer { adding = nil }
        guard let cafe = await app.addFromGoogle(place) else { return }
        google.removeAll { $0.key == place.key }
        app.append(.cafe(cafe.id))
    }

    private func distance(to cafe: Cafe) -> String {
        if let m = cafe.distanceM { return Format.distance(m) }
        guard let here else { return "" }
        return Format.distance(Int(Geo.distance(here, CLLocationCoordinate2D(latitude: cafe.lat, longitude: cafe.lng))))
    }
}

/// Lugares de "Buscar lugar o bebida".
enum PlaceSearch {
    static let limit = 5

    /// Lugares cuyo nombre tiene todas las palabras de la búsqueda, sin importar acentos.
    static func matching(_ q: String, in cafes: [Cafe], kind: PlaceKind?) -> [Cafe] {
        let words = DrinkName.normalize(q).split(separator: " ")
        return cafes
            .filter { kind == nil || $0.kind == kind }
            .filter { cafe in
                let name = DrinkName.normalize(cafe.name)
                return words.allSatisfy { name.contains($0) }
            }
    }

    /// Une los del API con los locales sin repetir id; el orden y la distancia del API ganan.
    static func merge(remote: [Cafe], local: [Cafe], limit: Int = limit) -> [Cafe] {
        var seen = Set<Int>()
        return (remote + local).filter { seen.insert($0.id).inserted }.prefix(limit).map { $0 }
    }
}

/// Resultado de bebida: nombre, su calificación en ese lugar y el lugar.
struct DrinkHitRow: View {
    @Environment(AppState.self) private var app
    let hit: DrinkHit
    let distance: String
    var bookmark = true

    var body: some View {
        HStack(spacing: 14) {
            KindIcon(kind: hit.cafe.kind, size: 24, lineWidth: 2)
                .foregroundStyle(hit.cafe.kind.color)
                .frame(width: 48, height: 48)
                .background(Theme.photo, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(hit.drink.name).font(AppFont.text(16, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(Format.dot(hit.cafe.name, hit.cafe.kind.label, distance))
                    .font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 1) {
                RatingNumber(value: hit.drink.ratingAvg, size: 20)
                Text(hit.drink.checkinsCount == 1 ? "1 calif." : "\(hit.drink.checkinsCount) calif.")
                    .font(AppFont.text(11)).foregroundStyle(Theme.muted)
            }
            if bookmark {
                BookmarkButton(drink: hit.drink, isOn: app.social.isFavorite(hit.drink))
                    .padding(.trailing, -10)
            }
        }
        .padding(.leading, 10).padding(.trailing, 16).padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
    }
}

/// Renglón del menú en la ficha del lugar.
struct DrinkMenuRow: View {
    @Environment(AppState.self) private var app
    let drink: Drink

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(drink.name).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(drink.checkinsCount == 0 ? L("Sin calificar") : Format.ratings(drink.checkinsCount))
                    .font(AppFont.text(13)).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if drink.ratingAvg != nil {
                HStack(spacing: 4) {
                    StarShape().fill(Theme.star).frame(width: 14, height: 14)
                    RatingNumber(value: drink.ratingAvg, size: 18)
                }
            }
            BookmarkButton(drink: drink, isOn: app.social.isFavorite(drink))
                .padding(.trailing, -10)
        }
        .padding(.leading, 16).padding(.trailing, 12).padding(.vertical, 6)
        .accessibilityElement(children: .contain)
    }
}
