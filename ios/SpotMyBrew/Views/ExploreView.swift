import CoreLocation
import SwiftUI

/// 7 · Explorar
struct ExploreView: View {
    @Environment(AppState.self) private var app
    @State private var showTop = true
    @State private var kind: PlaceKind?
    @State private var top: [PlaceKind: [Cafe]] = [:]
    @State private var nearby: [Place]?
    @State private var location = LocationProvider()
    @State private var loading = false
    @State private var error: String?
    /// "Phoenix", del ranking; nil mientras no se sabe.
    @State private var areaName: String?
    @State private var located = true

    /// Con "Todo" el ranking se ve en dos secciones, una por tipo: cada tipo tiene su #1.
    private var kinds: [PlaceKind] { kind.map { [$0] } ?? PlaceKind.allCases }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(Area.bestTitle(areaName)).display(40, tracking: -0.035, lineHeight: 1)
                    .lineLimit(2).minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 10) {
                    SearchButton()
                    NavigationLink(value: Route.people("")) {
                        Image(systemName: "person.2")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 52, height: 52)
                            .background(Theme.card, in: Circle())
                            .overlay(Circle().stroke(Theme.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Buscar personas")
                }
                PillToggle(options: [(true, Area.clean(areaName).map { L("Top \($0)") } ?? L("Ranking")), (false, L("Cerca de ti"))], selection: $showTop)
                if !located { LocationHint(location: location) { await load() } }
                KindChips(selection: $kind)
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(60))
            .id(ScrollTop.id)

            VStack(alignment: .leading, spacing: 10) {
                if let error { Text(error).font(AppFont.text(13)).foregroundStyle(.red) }
                if showTop { topSections } else { nearbyList }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, Theme.navClearance)
        }
        .scrollsToTopOnReselect(.explorar)
        .screenBackground()
        .refreshable { await load() }
        .task(id: LoadKey(top: showTop, kind: kind)) { await load() }
        #if DEBUG
        .onAppear { if let preset = DebugLaunch.kind, kind == nil { kind = preset } }
        #endif
    }

    private struct LoadKey: Hashable { let top: Bool; let kind: PlaceKind? }

    @ViewBuilder
    private var topSections: some View {
        let lists = kinds.compactMap { k in top[k].map { (k, $0) } }
        if lists.count < kinds.count && error == nil { ProgressView().frame(maxWidth: .infinity).padding() }
        if lists.count == kinds.count && lists.allSatisfy({ $0.1.isEmpty }) {
            Text("Todavía no hay lugares calificados.").font(AppFont.text(15)).foregroundStyle(Theme.muted)
        }
        ForEach(lists, id: \.0) { k, cafes in
            if !cafes.isEmpty {
                if kind == nil { sectionHeader(k, more: cafes.count > 5).padding(.top, k == lists.first?.0 ? 0 : 14) }
                ranking(k, Array(cafes.prefix(kind == nil ? 5 : cafes.count)))
            }
        }
        if lists.contains(where: { !$0.1.isEmpty }) {
            Text("El ranking pesa cuántas calificaciones tiene cada lugar: una sola de 5 no le gana a muchas de 4.6.")
                .font(AppFont.text(12)).lineSpacing(12 * 0.3).foregroundStyle(Theme.muted)
                .padding(.horizontal, 4).padding(.top, 4)
        }
    }

    private func sectionHeader(_ k: PlaceKind, more: Bool) -> some View {
        HStack(spacing: 8) {
            KindIcon(kind: k, size: 18).foregroundStyle(k.color)
            Text(k == .beer ? "CERVEZA" : "CAFÉ").eyebrow().foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if more {
                Button { kind = k } label: {
                    HStack(spacing: 4) {
                        Text("Ver todo").font(AppFont.text(14, .semibold))
                        Icon(name: .arrow, size: 14, lineWidth: 2.4)
                    }
                    .foregroundStyle(k.color)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 4)
    }

    @ViewBuilder
    private func ranking(_ k: PlaceKind, _ cafes: [Cafe]) -> some View {
        ForEach(Array(cafes.enumerated()), id: \.element.id) { index, cafe in
            let rank = cafe.rank ?? index + 1
            NavigationLink(value: Route.cafe(cafe.id)) {
                if index == 0 {
                    TopCard(cafe: cafe, rank: rank)
                } else {
                    RankRow(rank: rank, name: cafe.name, subtitle: Format.dot(Format.ratings(cafe.checkinsCount), Format.distance(cafe.distanceM)), rating: cafe.ratingAvg, kind: k)
                }
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var nearbyList: some View {
        if nearby == nil && error == nil { ProgressView().frame(maxWidth: .infinity).padding() }
        if nearby?.isEmpty == true {
            Text("No encontramos lugares cerca.").font(AppFont.text(15)).foregroundStyle(Theme.muted)
        }
        ForEach(nearby ?? [], id: \.key) { place in
            Button {
                if let id = place.id { app.append(Route.cafe(id)) } else { app.startRating(RateTarget(place: place)) }
            } label: {
                CafeListRow(
                    name: place.name,
                    subtitle: Format.dot(Format.distance(place.distanceM), place.checkinsCount > 0 ? Format.ratings(place.checkinsCount) : L("Sé el primero")),
                    rating: place.ratingAvg,
                    isNew: place.checkinsCount == 0,
                    ratingSize: 20,
                    kind: place.kind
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
                located = here != nil
                try await withThrowingTaskGroup(of: (PlaceKind, Ranking).self) { group in
                    for k in kinds {
                        group.addTask { [api = app.api] in (k, try await api.top(kind: k, lat: here?.latitude, lng: here?.longitude)) }
                    }
                    for try await (k, ranking) in group {
                        top[k] = ranking.items
                        if let name = Area.clean(ranking.areaName) { areaName = name }
                    }
                }
            } else {
                nearby = nil
                let c = try await location.current()
                nearby = try await app.api.nearby(lat: c.latitude, lng: c.longitude, kind: kind)
            }
        } catch is CancellationError {
        } catch {
            if (error as? URLError)?.code == .cancelled { return }
            self.error = error.localizedDescription
        }
    }
}

/// El #1: tarjeta con foto (o el ícono del tipo) y un número grande.
struct TopCard: View {
    let cafe: Cafe
    let rank: Int

    var body: some View {
        PhotoBlock(url: cafe.photoUrl, kind: cafe.kind)
            .frame(height: 200)
            .overlay(alignment: .topLeading) {
                Text("\(rank)")
                    .display(96, tracking: -0.06, lineHeight: 1)
                    .foregroundStyle(cafe.kind.color)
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

/// Campo de búsqueda falso que abre "Buscar lugar o bebida".
struct SearchButton: View {
    var body: some View {
        NavigationLink(value: Route.search) {
            HStack(spacing: 10) {
                Icon(name: .search, size: 20).foregroundStyle(Theme.muted)
                Text("Buscar lugar o bebida").font(AppFont.text(16)).foregroundStyle(Theme.muted)
                Spacer()
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 52)
            .background(Theme.card, in: Capsule())
            .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Buscar lugar o bebida")
    }
}

/// Qué hace "Activa tu ubicación": pedir el permiso si nunca se ha pedido; si ya lo negó, mandar a Ajustes.
enum LocationAction: Equatable {
    case request, openSettings, none

    static func `for`(_ status: CLAuthorizationStatus) -> LocationAction {
        switch status {
        case .notDetermined: .request
        case .denied, .restricted: .openSettings
        default: .none
        }
    }
}

/// Sin ubicación: "Activa tu ubicación para ver lo que hay cerca de ti" (y mostramos Tijuana).
struct LocationHint: View {
    let location: LocationProvider
    /// Después de dar permiso (para recargar).
    var onAuthorized: () async -> Void = {}

    var body: some View {
        Button {
            Task {
                switch LocationAction.for(location.status) {
                case .request:
                    if await location.requestAuthorization() { await onAuthorized() }
                case .openSettings:
                    if let url = URL(string: UIApplication.openSettingsURLString) { await UIApplication.shared.open(url) }
                case .none:
                    await onAuthorized()
                }
            }
        } label: {
            HStack(spacing: 10) {
                Icon(name: .pin, size: 18).foregroundStyle(Theme.accent)
                Text("Activa tu ubicación para ver lo que hay cerca de ti")
                    .font(AppFont.text(13, .semibold)).foregroundStyle(Theme.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.faint)
            }
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint(LocationAction.for(location.status) == .openSettings ? "Abre Ajustes" : "Pide permiso de ubicación")
    }
}
