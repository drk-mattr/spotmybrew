import SwiftUI

/// Guardar en favoritos (marcador, no corazón: el corazón es para los likes).
struct BookmarkButton: View {
    @Environment(AppState.self) private var app
    let item: APIClient.Favoritable
    let isOn: Bool
    var size: CGFloat = 18
    var background: Color = .clear
    var tint: Color = Theme.accent

    init(cafe: Cafe, isOn: Bool, size: CGFloat = 18, background: Color = .clear) {
        item = .cafe(cafe.id); self.isOn = isOn; self.size = size; self.background = background
        tint = cafe.kind.color
    }

    init(drink: Drink, isOn: Bool, size: CGFloat = 16, background: Color = .clear) {
        item = .drink(drink.id); self.isOn = isOn; self.size = size; self.background = background
        tint = drink.category.color
    }

    var body: some View {
        Button { Task { await app.setFavorite(item, !isOn, was: isOn) } } label: {
            Image(systemName: isOn ? "bookmark.fill" : "bookmark")
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(isOn ? tint : Theme.muted)
                .symbolEffect(.bounce, value: isOn)
                .frame(width: size + 22, height: size + 22)
                .background(background, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOn ? "En favoritos" : "Guardar en favoritos")
        .accessibilityHint(isOn ? "Toca para quitarlo" : "")
    }
}

/// "FAVORITOS" en mi perfil: Lugares · Bebidas.
struct FavoritesSection: View {
    @Environment(AppState.self) private var app
    @State private var drinksTab = false
    @State private var favorites: Favorites?
    @State private var location = LocationProvider()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: L("FAVORITOS"))
            PillToggle(options: [(false, L("Lugares")), (true, L("Bebidas"))], selection: $drinksTab)
            if let favorites {
                if drinksTab { drinks(favorites.drinks) } else { places(favorites.cafes) }
            } else {
                ProgressView().frame(maxWidth: .infinity).padding()
            }
        }
        .task(id: LoadKey(version: app.social.favoritesVersion, publishes: app.publishes)) { await load() }
        #if DEBUG
        .onAppear { if DebugLaunch.flag("favDrinks") { drinksTab = true } }
        #endif
    }

    private struct LoadKey: Hashable { let version: Int; let publishes: Int }

    @ViewBuilder
    private func places(_ cafes: [Cafe]) -> some View {
        if cafes.isEmpty {
            empty(L("Guarda lugares con el marcador y aquí los tienes a la mano."))
        }
        ForEach(cafes) { cafe in
            CafeListRow(
                name: cafe.name,
                subtitle: Format.dot(cafe.checkinsCount > 0 ? Format.ratings(cafe.checkinsCount) : L("Sin calificar"), Format.distance(cafe.distanceM)),
                rating: cafe.ratingAvg,
                ratingSize: 20,
                kind: cafe.kind,
                accessory: AnyView(BookmarkButton(cafe: cafe, isOn: app.social.isFavorite(cafe)))
            )
            .onTapGesture { app.append(.cafe(cafe.id)) }
            .accessibilityAddTraits(.isButton)
        }
    }

    @ViewBuilder
    private func drinks(_ hits: [DrinkHit]) -> some View {
        if hits.isEmpty {
            empty(L("Guarda tus bebidas favoritas desde el menú de cada lugar."))
        }
        ForEach(hits) { hit in
            DrinkHitRow(hit: hit, distance: Format.distance(hit.cafe.distanceM), bookmark: true)
                .onTapGesture { app.append(.cafe(hit.cafe.id)) }
                .accessibilityAddTraits(.isButton)
        }
    }

    private func empty(_ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "bookmark").font(.system(size: 18, weight: .semibold)).foregroundStyle(Theme.accent)
            Text(text).font(AppFont.text(14)).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .rowStyle()
    }

    private func load() async {
        let here = await location.currentIfAuthorized()
        if let loaded = try? await app.api.favorites(lat: here?.latitude, lng: here?.longitude) {
            favorites = loaded
        } else if favorites == nil {
            favorites = Favorites(cafes: [], drinks: [])
        }
    }
}
