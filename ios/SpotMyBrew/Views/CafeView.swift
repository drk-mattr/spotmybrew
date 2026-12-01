import MapKit
import SwiftUI

/// 6 · Cafetería
struct CafeView: View {
    @Environment(AppState.self) private var app
    let cafeId: Int
    @State private var cafe: Cafe?
    @State private var checkins: [Checkin] = []
    @State private var error: String?

    var body: some View {
        ScrollView {
            if let cafe {
                VStack(alignment: .leading, spacing: 18) {
                    ZStack {
                        Theme.tint
                        if let url = checkins.first(where: { $0.photoUrl != nil })?.photoUrl {
                            AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Color.clear }
                        }
                    }
                    .frame(height: 200).clipped()
                    .padding(.horizontal, -20)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(cafe.name).font(Theme.display(30))
                        if let address = cafe.address { Text(address).font(.footnote).foregroundStyle(Theme.muted) }
                    }

                    HStack(spacing: 12) {
                        Text(Format.rating(cafe.ratingAvg)).font(Theme.display(40))
                        VStack(alignment: .leading, spacing: 2) {
                            StarsView(value: cafe.ratingAvg)
                            Text("\(cafe.checkinsCount) calificaciones").font(.footnote).foregroundStyle(Theme.muted)
                        }
                    }

                    HStack(spacing: 10) {
                        NavigationLink("Calificar aquí", value: Route.rate(RateTarget(cafe: cafe)))
                            .buttonStyle(PrimaryButtonStyle())
                        Button("Cómo llegar") { openMaps(cafe) }
                            .buttonStyle(PrimaryButtonStyle(secondary: true))
                    }

                    Text("CHECK-INS RECIENTES").font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
                    if checkins.isEmpty {
                        Text("Nadie la ha calificado todavía.").foregroundStyle(Theme.muted)
                    }
                    ForEach(checkins) { CheckinCard(checkin: $0, showCafe: false) }
                }
                .padding(.horizontal, 20).padding(.bottom, 24)
            } else if let error {
                Text(error).foregroundStyle(.red).padding()
            } else {
                ProgressView().padding(.top, 80)
            }
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            async let c = app.api.cafe(cafeId)
            async let list = app.api.cafeCheckins(cafeId)
            cafe = try await c
            checkins = try await list.items
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func openMaps(_ cafe: Cafe) {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: cafe.lat, longitude: cafe.lng)))
        item.name = cafe.name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault])
    }
}
