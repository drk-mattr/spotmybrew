import SwiftUI

/// 7 · Explorar
struct ExploreView: View {
    @Environment(AppState.self) private var app
    @State private var showTop = true
    @State private var top: [Cafe]?
    @State private var nearby: [Place]?
    @State private var location = LocationProvider()
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Picker("Explorar", selection: $showTop) {
                    Text("Top Tijuana").tag(true)
                    Text("Cerca de ti").tag(false)
                }
                .pickerStyle(.segmented)
                .padding(.bottom, 8)

                if let error { Text(error).foregroundStyle(.red).font(.footnote) }

                if showTop {
                    if top == nil { ProgressView().frame(maxWidth: .infinity).padding() }
                    if top?.isEmpty == true { Text("Todavía no hay cafeterías calificadas.").foregroundStyle(Theme.muted) }
                    ForEach(Array((top ?? []).enumerated()), id: \.element.id) { index, cafe in
                        NavigationLink(value: Route.cafe(cafe.id)) {
                            CafeRow(name: cafe.name, subtitle: "\(cafe.checkinsCount) calificaciones", rating: cafe.ratingAvg, rank: index + 1)
                        }
                    }
                    if top?.isEmpty == false {
                        Text("El ranking pondera el número de calificaciones: una cafetería con una sola de 5 no le gana a una con muchas de 4.6.")
                            .font(.caption).foregroundStyle(Theme.muted).padding(.top, 8)
                    }
                } else {
                    if nearby == nil && error == nil { ProgressView().frame(maxWidth: .infinity).padding() }
                    ForEach(nearby ?? [], id: \.key) { place in
                        NavigationLink(value: place.id.map(Route.cafe) ?? Route.rate(RateTarget(place: place))) {
                            CafeRow(
                                name: place.name,
                                subtitle: [Format.distance(place.distanceM), place.checkinsCount > 0 ? "\(place.checkinsCount) calificaciones" : "Sé el primero en calificarla"].filter { !$0.isEmpty }.joined(separator: " · "),
                                rating: place.ratingAvg
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 20).padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle("Explorar")
        .refreshable { await load() }
        .task(id: showTop) { await load() }
    }

    private func load() async {
        error = nil
        do {
            if showTop {
                top = try await app.api.top()
            } else {
                let c = try await location.current()
                nearby = try await app.api.nearby(lat: c.latitude, lng: c.longitude)
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
