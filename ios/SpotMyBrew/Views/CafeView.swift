import MapKit
import SwiftUI

/// 6 · Lugar (cafetería o cervecería)
struct CafeView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let cafeId: Int
    @State private var cafe: Cafe?
    @State private var checkins: [Checkin] = []
    @State private var menu: [Drink] = []
    @State private var allDrinks = false
    @State private var error: String?
    @State private var location = LocationProvider()

    var body: some View {
        GeometryReader { geo in
            let safeTop = geo.safeAreaInsets.top
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hero(safeTop: safeTop)
                    sheet
                        .padding(.top, -36)
                }
            }
            .ignoresSafeArea(edges: .top)
            .overlay(alignment: .topLeading) {
                CircleIconButton(icon: .back, label: "Regresar", background: Theme.bg) { dismiss() }
                    .padding(.leading, 16)
                    .padding(.top, Theme.top(52))
            }
        }
        .screenBackground()
        #if DEBUG
        .defaultScrollAnchor(DebugLaunch.flag("scrollBottom") ? .bottom : .top)
        #endif
        .task(id: app.publishes) { await load() }
        .refreshable { await load() }
    }

    private func hero(safeTop: CGFloat) -> some View {
        PhotoBlock(url: cafe?.photoUrl ?? checkins.first(where: { $0.photoUrl != nil })?.photoUrl, kind: cafe?.kind, iconSize: 64)
            .frame(height: 300 - 47 + safeTop)
            .overlay(alignment: .topTrailing) {
                if let rank = cafe?.rank {
                    Text("#\(rank) EN TIJUANA")
                        .font(AppFont.text(13, .heavy))
                        .foregroundStyle(Theme.onAccent)
                        .padding(.horizontal, 12).frame(height: 34)
                        .background(Theme.star, in: Capsule())
                        .padding(.trailing, 16)
                        .padding(.top, safeTop + Theme.top(56))
                }
            }
    }

    @ViewBuilder
    private var sheet: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let cafe {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .top, spacing: 8) {
                        VStack(alignment: .leading, spacing: 6) {
                            KindTag(kind: cafe.kind)
                            TightTitle(text: cafe.name, size: 38, lineHeight: 0.95, tracking: -0.035)
                        }
                        BookmarkButton(cafe: cafe, isOn: app.social.isFavorite(cafe), size: 20, background: Theme.card)
                    }
                    let place = Format.dot(cafe.address, cafe.distanceM.map { "a \(Format.distance($0)) de ti" })
                    if !place.isEmpty {
                        Text(place).font(AppFont.text(14)).foregroundStyle(Theme.muted)
                    }
                }

if cafe.ratingAvg == nil {
                    // Recién agregado (p. ej. desde Google Maps): todavía sin número que mostrar.
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sin calificaciones todavía").font(AppFont.text(17, .bold)).foregroundStyle(Theme.ink)
                        Text("Sé el primero en calificarlo.").font(AppFont.text(14)).foregroundStyle(Theme.muted)
                    }
                } else {
                                HStack(spacing: 14) {
                    Text(Format.rating(cafe.ratingAvg))
                        .display(56, tracking: -0.04, lineHeight: 0.9)
                        .foregroundStyle(Theme.star)
                    VStack(alignment: .leading, spacing: 2) {
                        StarsView(value: cafe.ratingAvg, size: 18)
                        Text(Format.ratings(cafe.checkinsCount)).font(AppFont.text(13)).foregroundStyle(Theme.muted)
                    }
                }
                .accessibilityElement(children: .combine)
                }

                GeometryReader { g in
                    let unit = (g.size.width - 10) / 5
                    HStack(spacing: 10) {
                        Button("Calificar aquí") { app.startRating(RateTarget(cafe: cafe)) }
                            .buttonStyle(PrimaryButtonStyle(height: 56, size: 16))
                            .frame(width: unit * 3)
                        Button { openMaps(cafe) } label: {
                            HStack(spacing: 6) {
                                Icon(name: .pin, size: 18)
                                Text("Ir")
                            }
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .frame(width: unit * 2)
                        .accessibilityLabel("Ir: abrir en Mapas")
                    }
                }
                .frame(height: 56)

                PhotoGrid(title: "FOTOS", photos: PhotoItem.from(checkins, place: false))
                    .padding(.top, 4)

                if !menu.isEmpty { drinksSection(cafe.kind) }

                SectionLabel(text: "LO QUE DICE LA GENTE").padding(.top, 4)
                if checkins.isEmpty {
                    Text("Nadie lo ha calificado todavía.").font(AppFont.text(14)).foregroundStyle(Theme.muted)
                }
                ForEach(checkins) { ReviewRow(checkin: $0) }
            } else if let error {
                Text(error).font(AppFont.text(14)).foregroundStyle(.red)
            } else {
                ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, Theme.navClearance)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.bg, in: UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32, style: .continuous))
    }

    /// "BEBIDAS": el menú con la calificación de cada bebida aquí, lo más pedido primero.
    private func drinksSection(_ kind: PlaceKind) -> some View {
        let shown = allDrinks ? menu : Array(menu.prefix(5))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                SectionLabel(text: "BEBIDAS")
                Text("\(menu.count)").font(AppFont.text(13, .bold)).foregroundStyle(Theme.faint)
            }
            VStack(spacing: 0) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, drink in
                    DrinkMenuRow(drink: drink)
                    if index < shown.count - 1 {
                        Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 16)
                    }
                }
                if menu.count > 5 {
                    Rectangle().fill(Theme.line).frame(height: 1)
                    Button { withAnimation(.snappy) { allDrinks.toggle() } } label: {
                        Text(allDrinks ? "Ver menos" : "Ver las \(menu.count) bebidas")
                            .font(AppFont.text(14, .semibold))
                            .foregroundStyle(kind.color)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .padding(.top, 4)
    }

    private func load() async {
        let here = await location.currentIfAuthorized()
        do {
            async let c = app.api.cafe(cafeId, lat: here?.latitude, lng: here?.longitude)
            async let list = app.api.cafeCheckins(cafeId)
            async let drinks = app.api.cafeDrinks(cafeId)
            cafe = try await c
            checkins = try await list.items
            menu = (try? await drinks) ?? []
            error = nil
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
