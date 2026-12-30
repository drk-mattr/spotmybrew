import MapKit
import SwiftUI

extension Cafe {
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lng) }
}

/// Mapa: todos los lugares a un radio de ti (o de donde muevas el mapa), con pines por tipo.
struct MapScreen: View {
    @Environment(AppState.self) private var app
    @State private var position: MapCameraPosition = .region(MapRadius.default.region(center: MapRadius.tijuana))
    @State private var radius: MapRadius = .default
    @State private var kind: PlaceKind?
    @State private var onlyFavorites = false
    /// Dónde buscamos (centro del círculo).
    @State private var searchCenter: CLLocationCoordinate2D?
    /// Dónde está viendo el mapa ahora.
    @State private var cameraCenter: CLLocationCoordinate2D?
    @State private var userCoord: CLLocationCoordinate2D?
    @State private var items: [Cafe] = []
    @State private var loading = false
    @State private var error: String?
    @State private var selected: Int?
    @State private var expanded = false
    @State private var noLocation = false
    @State private var started = false
    @State private var location = LocationProvider()

    private var showSearchHere: Bool {
        guard let s = searchCenter, let c = cameraCenter else { return false }
        return radius.movedEnough(from: s, to: c)
    }

    private var selectedCafe: Cafe? { items.first { $0.id == selected } }

    /// Lo que se pinta: todo o solo mis favoritos.
    private var shown: [Cafe] { onlyFavorites ? items.filter { app.social.isFavorite($0) } : items }

    var body: some View {
        map
            .overlay(alignment: .top) { topControls }
            .overlay(alignment: .bottom) { bottomPanel }
            // Las pestañas viven siempre: no pedimos ubicación hasta que abres el Mapa.
            .task(id: app.tab) { if app.tab == .mapa { await start() } }
            .onChange(of: kind) { _, _ in Task { await load() } }
            .onChange(of: radius) { _, new in
                if let c = searchCenter { withAnimation(.snappy) { position = .region(new.region(center: c)) } }
                Task { await load() }
            }
            .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: Mapa

    private var map: some View {
        Map(position: $position) {
            if let c = searchCenter {
                MapCircle(center: c, radius: CLLocationDistance(radius.meters))
                    .foregroundStyle(Theme.accent.opacity(0.07))
                    .stroke(Theme.accent.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
            }
            if let me = userCoord {
                Annotation(L("Tú"), coordinate: me, anchor: .center) { UserDot() }
                    .annotationTitles(.hidden)
            }
            ForEach(shown) { cafe in
                Annotation(cafe.name, coordinate: cafe.coordinate, anchor: .center) {
                    PlacePin(cafe: cafe, selected: selected == cafe.id)
                        .onTapGesture {
                            withAnimation(.snappy) { selected = cafe.id; expanded = false }
                        }
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .mapControls {}
        .onMapCameraChange(frequency: .onEnd) { context in
            cameraCenter = MapRadius.focus(of: context.region)
        }
        .ignoresSafeArea()
    }

    // MARK: Arriba: tipo y radio

    private var topControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    KindChips(selection: $kind)
                    favoritesChip
                }
            }
            .scrollClipDisabled()
            RadiusPicker(selection: $radius)
            if noLocation { permissionNote }
            if showSearchHere {
                Button { Task { await searchHere() } } label: {
                    HStack(spacing: 8) {
                        Icon(name: .search, size: 16, lineWidth: 2.4)
                        Text("Buscar en esta zona").font(AppFont.text(15, .bold))
                    }
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 18).frame(height: 42)
                    .background(Theme.accent, in: Capsule())
                    .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .animation(.snappy, value: showSearchHere)
    }

    /// "Mis favoritos": deja solo los lugares que guardaste.
    private var favoritesChip: some View {
        Button { withAnimation(.snappy) { onlyFavorites.toggle(); selected = nil } } label: {
            HStack(spacing: 6) {
                Image(systemName: onlyFavorites ? "bookmark.fill" : "bookmark").font(.system(size: 13, weight: .bold))
                Text("Mis favoritos").font(AppFont.text(14, .semibold))
            }
            .foregroundStyle(onlyFavorites ? Theme.onAccent : Theme.ink)
            .padding(.horizontal, 14).frame(minHeight: 38)
            .background(onlyFavorites ? Theme.accent : Theme.card, in: Capsule())
            .overlay(Capsule().stroke(onlyFavorites ? Theme.accent : Theme.line, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(onlyFavorites ? .isSelected : [])
    }

    private var permissionNote: some View {
        HStack(alignment: .top, spacing: 12) {
            Icon(name: .pin, size: 20).foregroundStyle(Theme.accent)
            VStack(alignment: .leading, spacing: 8) {
                Text("Activa tu ubicación para ver lo que hay cerca de ti.")
                    .font(AppFont.text(13)).foregroundStyle(Theme.body)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Activar ubicación") { Task { await enableLocation() } }
                    .font(AppFont.text(13, .bold)).foregroundStyle(Theme.accent)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.bg.opacity(0.92), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.line, lineWidth: 1))
    }

    // MARK: Abajo: lista o tarjeta

    private var bottomPanel: some View {
        VStack(alignment: .trailing, spacing: 10) {
            driveButton
            locateButton
            Group {
                if let cafe = selectedCafe {
                    MapPlaceCard(cafe: cafe) { withAnimation(.snappy) { selected = nil } }
                } else {
                    listPanel
                }
            }
            .background(Theme.bg, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Theme.line, lineWidth: 1))
            .shadow(color: .black.opacity(0.4), radius: 18, y: 6)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 108)
        .ignoresSafeArea(edges: .bottom)
    }

    /// Abre la navegación: el mapa te sigue y van saliendo lugares.
    private var driveButton: some View {
        Button { app.drive() } label: {
            Image(systemName: "car.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 46, height: 46)
                .background(Theme.accent, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Manejar con el mapa")
    }

    private var locateButton: some View {
        Button { Task { await recenter() } } label: {
            Image(systemName: noLocation ? "location.slash" : "location.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(noLocation ? Theme.muted : Theme.accent)
                .frame(width: 46, height: 46)
                .background(Theme.bg, in: Circle())
                .overlay(Circle().stroke(Theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Centrar en mi ubicación")
    }

    private var listPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(.snappy) { expanded.toggle() } } label: {
                VStack(spacing: 10) {
                    Capsule().fill(Theme.line).frame(width: 40, height: 5)
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(onlyFavorites ? L("\(shown.count == 1 ? "1 favorito" : "\(shown.count) favoritos") en \(radius.label)") : radius.countLabel(shown.count)).font(AppFont.display(20)).foregroundStyle(Theme.ink)
                            Text(error ?? (shown.isEmpty ? (onlyFavorites ? L("No tienes favoritos en esta zona.") : L("Nada por aquí. Prueba con un radio más grande.")) : L("Más cercanos primero")))
                                .font(AppFont.text(13)).foregroundStyle(error == nil ? Theme.muted : Theme.danger)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if loading { ProgressView().tint(Theme.muted) }
                        Image(systemName: "chevron.up")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Theme.muted)
                            .rotationEffect(.degrees(expanded ? 180 : 0))
                    }
                }
                .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(radius.countLabel(shown.count))
            .accessibilityHint(expanded ? "Ocultar la lista" : "Ver la lista")

            if !shown.isEmpty {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(expanded ? shown : Array(shown.prefix(1))) { cafe in
                            Button { withAnimation(.snappy) { selected = cafe.id; focus(cafe) } } label: {
                                MapListRow(cafe: cafe)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 10).padding(.bottom, 10)
                    .id(ScrollTop.id)
                }
                .scrollsToTopOnReselect(.mapa)
                .frame(height: expanded ? min(330, CGFloat(shown.count) * 66 + 10) : 76)
                .scrollDisabled(!expanded)
            }
        }
        .gesture(DragGesture(minimumDistance: 20).onEnded { g in
            withAnimation(.snappy) {
                if g.translation.height < -30 { expanded = true } else if g.translation.height > 30 { expanded = false }
            }
        })
    }

    // MARK: Datos

    private func start() async {
        guard !started else { return }
        started = true
        #if DEBUG
        if let preset = DebugLaunch.kind { kind = preset }
        #endif
        if location.status == .notDetermined { _ = await location.requestAuthorization() }
        let here = await location.currentIfAuthorized()
        userCoord = here
        noLocation = here == nil
        let center = here ?? MapRadius.tijuana
        searchCenter = center
        cameraCenter = center
        position = .region(radius.region(center: center))
        await load()
        #if DEBUG
        if DebugLaunch.flag("mapList") { expanded = true }
        if DebugLaunch.flag("mapFavorites") { onlyFavorites = true }
        if DebugLaunch.flag("mapCard") { selected = items.first(where: { $0.ratingAvg != nil })?.id }
        if DebugLaunch.flag("mapMoved"), let c = searchCenter {
            cameraCenter = CLLocationCoordinate2D(latitude: c.latitude + 0.012, longitude: c.longitude + 0.008)
        }
        #endif
    }

    private func load() async {
        guard let c = searchCenter else { return }
        loading = true
        defer { loading = false }
        do {
            let res = try await app.api.map(lat: c.latitude, lng: c.longitude, radius: radius.meters, kind: kind)
            items = res.items.sorted { ($0.distanceM ?? .max) < ($1.distanceM ?? .max) }
            if let s = selected, !items.contains(where: { $0.id == s }) { selected = nil }
            error = nil
        } catch is CancellationError {
        } catch {
            if (error as? URLError)?.code == .cancelled { return }
            self.error = L("No se pudo cargar el mapa.")
        }
    }

    private func searchHere() async {
        guard let c = cameraCenter else { return }
        searchCenter = c
        selected = nil
        await load()
    }

    private func recenter() async {
        guard let here = await location.currentIfAuthorized() else {
            await enableLocation()
            return
        }
        userCoord = here
        noLocation = false
        searchCenter = here
        cameraCenter = here
        withAnimation(.snappy) { position = .region(radius.region(center: here)) }
        await load()
    }

    private func enableLocation() async {
        if location.status == .notDetermined {
            if await location.requestAuthorization() { await recenter() }
        } else if let url = URL(string: UIApplication.openSettingsURLString) {
            await UIApplication.shared.open(url)
        }
    }

    private func focus(_ cafe: Cafe) {
        // Mueve poco: deja el pin a la vista sin cambiar el zoom del radio.
        guard let c = searchCenter, Geo.distance(c, cafe.coordinate) > Double(radius.meters) * 0.6 else { return }
        position = .region(MKCoordinateRegion(center: cafe.coordinate, latitudinalMeters: Double(radius.meters) * 2, longitudinalMeters: Double(radius.meters) * 2))
    }
}

/// "500 m · 1 km · 2 km · 5 km · 10 km".
struct RadiusPicker: View {
    @Binding var selection: MapRadius

    var body: some View {
        HStack(spacing: 2) {
            ForEach(MapRadius.allCases) { r in
                let on = r == selection
                Button { selection = r } label: {
                    Text(r.label)
                        .font(AppFont.text(13, on ? .bold : .semibold))
                        .foregroundStyle(on ? Theme.onAccent : Theme.body)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(on ? Theme.accent : .clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Radio de \(r.label)")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Theme.bg.opacity(0.92), in: Capsule())
        .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
    }
}

/// Pin: círculo del color del tipo con la taza o el tarro, y la calificación abajo. Sin calificar: neutro.
struct PlacePin: View {
    let cafe: Cafe
    let selected: Bool

    var body: some View {
        let rated = cafe.ratingAvg != nil
        let size: CGFloat = selected ? 42 : 32
        KindIcon(kind: cafe.kind, size: size * 0.52, lineWidth: 2.4)
            .foregroundStyle(rated ? Theme.onAccent : cafe.kind.color)
            .frame(width: size, height: size)
            .background(rated ? cafe.kind.color : Theme.card, in: Circle())
            .overlay(Circle().stroke(selected ? Theme.ink : (rated ? Theme.bg : cafe.kind.color.opacity(0.6)), lineWidth: selected ? 2.5 : 1.5))
            .shadow(color: .black.opacity(0.45), radius: 4, y: 2)
            .overlay(alignment: .bottom) {
                if let avg = cafe.ratingAvg {
                    Text(Format.rating(avg))
                        .font(AppFont.text(11, .heavy))
                        .foregroundStyle(Theme.star)
                        .padding(.horizontal, 6).frame(height: 18)
                        .background(Theme.bg.opacity(0.92), in: Capsule())
                        .fixedSize()
                        .offset(y: 20)
                }
            }
            .animation(.snappy, value: selected)
            .contentShape(Circle())
            .accessibilityElement()
            .accessibilityLabel("\(cafe.name), \(cafe.ratingAvg.map { "\(Format.rating($0)) estrellas" } ?? "sin calificaciones")")
            .accessibilityAddTraits(.isButton)
    }
}

/// Tu ubicación: punto naranja con halo.
private struct UserDot: View {
    var body: some View {
        Circle().fill(Theme.ink)
            .frame(width: 18, height: 18)
            .overlay(Circle().fill(Color(hex: 0x3B82F6)).padding(3))
            .background(Circle().fill(Color(hex: 0x3B82F6).opacity(0.25)).frame(width: 40, height: 40))
            .accessibilityLabel("Tú")
    }
}

/// Fila de la lista del mapa: ícono del tipo, nombre, distancia y calificación.
struct MapListRow: View {
    let cafe: Cafe

    var body: some View {
        HStack(spacing: 12) {
            KindIcon(kind: cafe.kind, size: 22, lineWidth: 2)
                .foregroundStyle(cafe.kind.color)
                .frame(width: 44, height: 44)
                .background(Theme.photo, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(cafe.name).font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(Format.dot(Format.distance(cafe.distanceM), cafe.checkinsCount > 0 ? Format.ratings(cafe.checkinsCount) : L("Sin calificar")))
                    .font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if cafe.ratingAvg != nil { RatingNumber(value: cafe.ratingAvg, size: 18) }
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Tarjeta del lugar elegido en el mapa → pantalla del lugar.
struct MapPlaceCard: View {
    @Environment(AppState.self) private var app
    let cafe: Cafe
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                PhotoBlock(url: cafe.photoUrl, kind: cafe.kind, iconSize: 30)
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    KindTag(kind: cafe.kind)
                    Text(cafe.name).font(AppFont.display(20)).foregroundStyle(Theme.ink).lineLimit(2)
                    Text(Format.dot(Format.distance(cafe.distanceM), cafe.address))
                        .font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                BookmarkButton(cafe: cafe, isOn: app.social.isFavorite(cafe), size: 16, background: Theme.card)
                    .padding(.top, -5)
                Button(action: onClose) {
                    Icon(name: .close, size: 16, lineWidth: 2.4)
                        .foregroundStyle(Theme.muted)
                        .frame(width: 32, height: 32)
                        .background(Theme.card, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cerrar")
            }
            HStack(spacing: 12) {
                if let avg = cafe.ratingAvg {
                    HStack(spacing: 8) {
                        RatingNumber(value: avg, size: 26)
                        VStack(alignment: .leading, spacing: 1) {
                            StarsView(value: avg, size: 13)
                            Text(Format.ratings(cafe.checkinsCount)).font(AppFont.text(12)).foregroundStyle(Theme.muted)
                        }
                    }
                    .fixedSize()
                } else {
                    Text("Nadie lo ha calificado todavía").font(AppFont.text(13)).foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
                Button { app.append(.cafe(cafe.id)) } label: {
                    HStack(spacing: 6) {
                        Text("Ver lugar")
                        Icon(name: .arrow, size: 15, lineWidth: 2.4)
                    }
                }
                .buttonStyle(PrimaryButtonStyle(height: 46, size: 15))
                .frame(width: 132)
            }
        }
        .padding(16)
    }
}
