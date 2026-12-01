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
            VStack(alignment: .leading, spacing: 16) {
                Text("Lo mejor de TJ").display(40, tracking: -0.035, lineHeight: 1)
                    .accessibilityAddTraits(.isHeader)
                PillToggle(options: [(true, "Top Tijuana"), (false, "Cerca de ti")], selection: $showTop)
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(60))

            VStack(alignment: .leading, spacing: 10) {
                if let error { Text(error).font(AppFont.text(13)).foregroundStyle(.red) }
                if showTop { topList } else { nearbyList }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, Theme.navClearance)
        }
        .screenBackground()
        .refreshable { await load() }
        .task(id: showTop) { await load() }
    }

    @ViewBuilder
    private var topList: some View {
        if top == nil && error == nil { ProgressView().frame(maxWidth: .infinity).padding() }
        if top?.isEmpty == true {
            Text("Todavía no hay cafeterías calificadas.").font(AppFont.text(15)).foregroundStyle(Theme.muted)
        }
        ForEach(Array((top ?? []).enumerated()), id: \.element.id) { index, cafe in
            let rank = cafe.rank ?? index + 1
            NavigationLink(value: Route.cafe(cafe.id)) {
                if index == 0 {
                    TopCard(cafe: cafe, rank: rank)
                } else {
                    RankRow(rank: rank, name: cafe.name, subtitle: Format.dot(Format.ratings(cafe.checkinsCount), Format.distance(cafe.distanceM)), rating: cafe.ratingAvg)
                }
            }
            .buttonStyle(.plain)
        }
        if top?.isEmpty == false {
            Text("El ranking pesa cuántas calificaciones tiene cada lugar: una sola de 5 no le gana a muchas de 4.6.")
                .font(AppFont.text(12)).lineSpacing(12 * 0.3).foregroundStyle(Theme.muted)
                .padding(.horizontal, 4).padding(.top, 4)
        }
    }

    @ViewBuilder
    private var nearbyList: some View {
        if nearby == nil && error == nil { ProgressView().frame(maxWidth: .infinity).padding() }
        ForEach(nearby ?? [], id: \.key) { place in
            Button {
                if let id = place.id { app.append(Route.cafe(id)) } else { app.startRating(RateTarget(place: place)) }
            } label: {
                CafeListRow(
                    name: place.name,
                    subtitle: Format.dot(Format.distance(place.distanceM), place.checkinsCount > 0 ? Format.ratings(place.checkinsCount) : "Sé el primero"),
                    rating: place.ratingAvg,
                    isNew: place.checkinsCount == 0,
                    ratingSize: 20
                )
            }
            .buttonStyle(.plain)
        }
    }

    private func load() async {
        error = nil
        do {
            if showTop {
                let here = await location.currentIfAuthorized()
                top = try await app.api.top(lat: here?.latitude, lng: here?.longitude)
            } else {
                let c = try await location.current()
                nearby = try await app.api.nearby(lat: c.latitude, lng: c.longitude)
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// El #1: tarjeta con foto y un "1" grande en naranja.
private struct TopCard: View {
    let cafe: Cafe
    let rank: Int

    var body: some View {
        PhotoBlock(url: cafe.photoUrl)
            .frame(height: 200)
            .overlay(alignment: .topLeading) {
                Text("\(rank)")
                    .display(96, tracking: -0.06, lineHeight: 1)
                    .foregroundStyle(Theme.accent)
                    .padding(.leading, 18).padding(.top, 6)
            }
            .overlay(alignment: .bottom) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(cafe.name).font(AppFont.display(22)).foregroundStyle(Theme.ink).lineLimit(1)
                        Text(Format.dot(Format.ratings(cafe.checkinsCount), Format.distance(cafe.distanceM)))
                            .font(AppFont.text(13)).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    RatingNumber(value: cafe.ratingAvg, size: 28)
                }
                .padding(.horizontal, 18).padding(.vertical, 16)
                .background(Theme.bg)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
    }
}
