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
    @State private var claiming = false
    @State private var editing = false
    @State private var confirmingDelete = false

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
                CircleIconButton(icon: .back, label: L("Regresar"), background: Theme.bg) { dismiss() }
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
        .sheet(isPresented: $claiming) {
            if let cafe {
                ClaimSheet(cafe: cafe) { await load() }
                    .environment(app)
                    .presentationDetents([.large])
                    .presentationBackground(Theme.bg)
                    .presentationCornerRadius(32)
            }
        }
        .sheet(isPresented: $editing) {
            if let cafe {
                EditCafeSheet(cafe: cafe, admin: false) { self.cafe = mergeEdited($0) }
                    .environment(app)
                    .presentationDetents([.large])
                    .presentationBackground(Theme.bg)
                    .presentationCornerRadius(32)
            }
        }
        .confirmationDialog("¿Borrar \(cafe?.name ?? "este lugar")?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Borrar lugar", role: .destructive) { Task { await deleteCafe() } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Se borra el lugar con todas sus calificaciones, bebidas y favoritos. No se puede deshacer.")
        }
        #if DEBUG
        .onAppear {
            if DebugLaunch.flag("claim") { Task { try? await Task.sleep(for: .seconds(0.8)); claiming = true } }
            if DebugLaunch.flag("editPlace") { Task { try? await Task.sleep(for: .seconds(0.8)); editing = true } }
        }
        #endif
    }

    /// "Lugar verificado · administrado por @x".
    private func verified(_ owner: CheckinUser, kind: PlaceKind) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.seal.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(kind.color)
            Text("Lugar verificado").font(AppFont.text(13, .semibold)).foregroundStyle(Theme.ink)
            if let name = owner.username {
                Text("·").font(AppFont.text(13)).foregroundStyle(Theme.faint)
                NavigationLink(value: Route.user(name)) {
                    Text("administrado por @\(name)").font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 2)
        .accessibilityElement(children: .combine)
    }

    /// Quien puede editarlo (`can_edit`): "Editar lugar". Si tu solicitud está en revisión, lo dice.
    @ViewBuilder
    private func ownerActions(_ cafe: Cafe) -> some View {
        if cafe.canEdit == true {
            Button { editing = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "pencil").font(.system(size: 15, weight: .bold))
                    Text("Editar lugar")
                }
            }
            .buttonStyle(SecondaryButtonStyle(height: 48, size: 15))
        } else if cafe.myClaim == ClaimStatus.pending.rawValue {
            HStack(spacing: 10) {
                Image(systemName: "hourglass").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.star)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Solicitud en revisión").font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink)
                    Text("Te avisamos cuando la revisemos.").font(AppFont.text(13)).foregroundStyle(Theme.muted)
                }
            }
            .rowStyle()
        }
    }

    /// Botón discreto "¿Es tu lugar? Reclámalo" (sin dueño y sin solicitud tuya en curso).
    @ViewBuilder
    private func claimFooter(_ cafe: Cafe) -> some View {
        // Quien lo dio de alta puede editarlo y también reclamarlo; un admin no lo necesita.
        if app.signedIn, cafe.claimed == false, !app.isAdmin,
           cafe.myClaim == nil || cafe.myClaim == ClaimStatus.rejected.rawValue {
            Button { claiming = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: "storefront").font(.system(size: 13, weight: .semibold))
                    Text("¿Es tu lugar? ").font(AppFont.text(14)).foregroundStyle(Theme.muted)
                        + Text("Reclámalo").font(AppFont.text(14, .bold)).foregroundStyle(cafe.kind.color)
                }
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
        }
    }

    /// Solo admins: borrar el lugar (con confirmación).
    private func adminZone(_ cafe: Cafe) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: L("ADMIN"))
            Button("Borrar lugar (admin)") { confirmingDelete = true }
                .buttonStyle(DangerButtonStyle())
        }
        .padding(.top, 12)
    }

    /// El PATCH regresa el lugar sin distancia: se conserva la que ya teníamos.
    private func mergeEdited(_ edited: Cafe) -> Cafe {
        var merged = edited
        if merged.distanceM == nil, let old = cafe {
            merged = Cafe(id: edited.id, kind: edited.kind, placeId: edited.placeId, name: edited.name, address: edited.address,
                          lat: edited.lat, lng: edited.lng, ratingAvg: edited.ratingAvg, checkinsCount: edited.checkinsCount,
                          distanceM: old.distanceM, rank: edited.rank ?? old.rank, photoUrl: edited.photoUrl ?? old.photoUrl,
                          favorited: edited.favorited ?? old.favorited, cityName: edited.cityName ?? old.cityName,
                          countryCode: edited.countryCode ?? old.countryCode, description: edited.description,
                          website: edited.website, instagram: edited.instagram, phone: edited.phone,
                          claimed: edited.claimed ?? old.claimed, owner: edited.owner ?? old.owner,
                          myClaim: edited.myClaim ?? old.myClaim, canEdit: edited.canEdit ?? old.canEdit)
            merged.slug = edited.slug ?? old.slug
            merged.handle = edited.handle ?? old.handle
        }
        return merged
    }

    private func deleteCafe() async {
        guard let cafe else { return }
        do {
            try await app.api.adminDeleteCafe(cafe.id)
            app.publishes += 1
            app.notice = L("Borraste \(cafe.name).")
            dismiss()
        } catch {
            app.notice = error.localizedDescription
        }
    }

    private func hero(safeTop: CGFloat) -> some View {
        PhotoBlock(url: cafe?.photoUrl ?? checkins.first(where: { $0.photoUrl != nil })?.photoUrl, kind: cafe?.kind, iconSize: 64)
            .frame(height: 300 - 47 + safeTop)
            .overlay(alignment: .topTrailing) {
                if let label = cafe?.rankLabel {
                    Text(label)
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
                            if let handle = cafe.handle {
                                Text(verbatim: "@\(handle)").font(AppFont.text(14, .semibold)).foregroundStyle(Theme.accent)
                            }
                        }
                        BookmarkButton(cafe: cafe, isOn: app.social.isFavorite(cafe), size: 20, background: Theme.card)
                    }
                    let place = Format.dot(cafe.address, cafe.distanceM.map { L("a \(Format.distance($0)) de ti") })
                    if !place.isEmpty {
                        Text(place).font(AppFont.text(14)).foregroundStyle(Theme.muted)
                    }
                    if let owner = cafe.owner { verified(owner, kind: cafe.kind) }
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

                PlaceInfoSection(cafe: cafe)
                ownerActions(cafe)

                PhotoGrid(title: L("FOTOS"), photos: PhotoItem.from(checkins, place: false))
                    .padding(.top, 4)

                if !menu.isEmpty { drinksSection(cafe.kind) }

                SectionLabel(text: L("LO QUE DICE LA GENTE")).padding(.top, 4)
                if checkins.isEmpty {
                    Text("Nadie lo ha calificado todavía.").font(AppFont.text(14)).foregroundStyle(Theme.muted)
                }
                ForEach(checkins) { ReviewRow(checkin: $0, ownerId: cafe.owner?.id) }
                claimFooter(cafe)
                if app.isAdmin { adminZone(cafe) }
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
                SectionLabel(text: L("BEBIDAS"))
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
