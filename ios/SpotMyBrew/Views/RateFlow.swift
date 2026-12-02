import CoreLocation
import PhotosUI
import SwiftUI

/// 3 · ¿Dónde estás? (paso 1 de 2)
struct WhereView: View {
    @Environment(AppState.self) private var app
    @State private var location = LocationProvider()
    @State private var coordinate: CLLocationCoordinate2D?
    @State private var nearby: [Place]?
    @State private var results: [Place]?
    @State private var query = ""
    @State private var error: String?
    @State private var adding = false
    @State private var newName = ""

    private var searching: Bool { query.trimmingCharacters(in: .whitespaces).count >= 2 }
    private var places: [Place] { (searching ? results : nearby) ?? [] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                StepHeader(step: 1, icon: .close, label: "Cerrar") { app.finishRating(goHome: false) }
                Text("¿Dónde estás?").display(40, tracking: -0.035, lineHeight: 1)
                    .accessibilityAddTraits(.isHeader)
                searchField
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))

            MiniMap(user: coordinate, places: nearby ?? [])
                .frame(height: 120)
                .padding(.horizontal, 20)
                .padding(.top, 18)

            VStack(alignment: .leading, spacing: 10) {
                if let error { Text(error).font(AppFont.text(13)).foregroundStyle(.red) }
                if (searching ? results : nearby) == nil && error == nil {
                    ProgressView("Buscando lugares cerca…")
                        .font(AppFont.text(14)).foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity).padding()
                }

                ForEach(Array(places.enumerated()), id: \.element.key) { index, place in
                    NavigationLink(value: Route.rate(RateTarget(place: place))) {
                        if index == 0 && !searching {
                            NearestCard(place: place)
                        } else {
                            CafeListRow(
                                name: place.name,
                                subtitle: Format.dot(Format.distance(place.distanceM), place.checkinsCount > 0 ? Format.ratings(place.checkinsCount) : "Sé el primero"),
                                rating: place.ratingAvg,
                                isNew: place.checkinsCount == 0,
                                kind: place.kind
                            )
                        }
                    }
                    .buttonStyle(.plain)
                }

                Button { adding = true } label: {
                    HStack(spacing: 8) {
                        Icon(name: .plus, size: 18, lineWidth: 2.2)
                        Text("¿No está? Agrégala").font(AppFont.text(15, .semibold))
                    }
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .overlay(Capsule().strokeBorder(Theme.starOff, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .task { await loadNearby() }
        .task(id: query) {
            guard searching else { results = nil; return }
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            do {
                results = try await app.api.search(query, lat: coordinate?.latitude, lng: coordinate?.longitude)
                error = nil
            } catch {
                self.error = error.localizedDescription
            }
        }
        .alert("Agregar cafetería", isPresented: $adding) {
            TextField("Nombre", text: $newName)
            Button("Agregar y calificar") { Task { await addCafe() } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("La guardamos en tu ubicación actual.")
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Icon(name: .search, size: 20).foregroundStyle(Theme.muted)
            TextField("", text: $query, prompt: Text("Buscar café o cerveza").foregroundStyle(Theme.muted))
                .font(AppFont.text(16))
                .foregroundStyle(Theme.ink)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .accessibilityLabel("Buscar café o cerveza")
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 52)
        .background(Theme.card, in: Capsule())
        .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
    }

    private func loadNearby() async {
        do {
            let c = try await location.current()
            coordinate = c
            nearby = try await app.api.nearby(lat: c.latitude, lng: c.longitude)
            error = nil
        } catch {
            self.error = error.localizedDescription
            nearby = nearby ?? []
        }
    }

    private func addCafe() async {
        guard let c = coordinate, newName.trimmingCharacters(in: .whitespaces).count >= 2 else { return }
        do {
            let cafe = try await app.api.addCafe(name: newName, lat: c.latitude, lng: c.longitude)
            newName = ""
            app.calificarPath.append(Route.rate(RateTarget(cafe: cafe)))
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// El lugar más cercano: tarjeta sólida en el color del tipo.
private struct NearestCard: View {
    let place: Place

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    KindIcon(kind: place.kind, size: 13, lineWidth: 2.6)
                    Text(Format.dot("MÁS CERCA", place.kind.label.uppercased(), Format.distance(place.distanceM).uppercased()))
                        .eyebrow(11, weight: .heavy)
                }
                Text(place.name).display(24, tracking: -0.02).lineLimit(2)
                Text(place.checkinsCount > 0 ? "★ \(Format.rating(place.ratingAvg)) · \(Format.ratings(place.checkinsCount))" : "Sé el primero")
                    .font(AppFont.text(13, .semibold))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Icon(name: .arrow, size: 20, lineWidth: 2.4)
                .foregroundStyle(place.kind.color)
                .frame(width: 44, height: 44)
                .background(Theme.onAccent, in: Circle())
        }
        .foregroundStyle(Theme.onAccent)
        .padding(18)
        .background(place.kind.color, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .contentShape(Rectangle())
    }
}

/// Mini mapa ilustrado: calles, tú al centro y los lugares alrededor.
struct MiniMap: View {
    let user: CLLocationCoordinate2D?
    let places: [Place]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let sx = w / 350, sy = h / 120
            let center = CGPoint(x: 175 * sx, y: 62 * sy)
            ZStack(alignment: .topLeading) {
                Theme.map
                Path { p in
                    for y in [40.0, 92.0] { p.move(to: CGPoint(x: 0, y: y * sy)); p.addLine(to: CGPoint(x: w, y: y * sy)) }
                    for x in [70.0, 190.0, 290.0] { p.move(to: CGPoint(x: x * sx, y: 0)); p.addLine(to: CGPoint(x: x * sx, y: h)) }
                    p.move(to: CGPoint(x: 0, y: 120 * sy)); p.addLine(to: CGPoint(x: 140 * sx, y: 0))
                }
                .stroke(Theme.mapRoad, lineWidth: 10)

                ForEach(Array(points(center: center, size: geo.size).enumerated()), id: \.offset) { index, point in
                    Circle().fill(index == 0 ? Theme.star : (places[index].kind == .beer ? Theme.beer : Theme.ink))
                        .frame(width: 12, height: 12)
                        .position(point)
                }

                Circle().fill(Theme.accent.opacity(0.18)).frame(width: 44, height: 44).position(center)
                Circle().fill(Theme.accent)
                    .overlay(Circle().stroke(Theme.bg, lineWidth: 3))
                    .frame(width: 16, height: 16)
                    .position(center)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement()
        .accessibilityLabel("Mapa con tu ubicación y lugares cercanos")
    }

    /// Proyección equirectangular centrada en el usuario, escalada para que quepan todas.
    private func points(center: CGPoint, size: CGSize) -> [CGPoint] {
        guard let user else { return [] }
        let k = cos(user.latitude * .pi / 180)
        let offsets = places.prefix(8).map { place in
            CGPoint(x: (place.lng - user.longitude) * 111_320 * k, y: -(place.lat - user.latitude) * 110_540)
        }
        let maxX = offsets.map { abs($0.x) }.max() ?? 1
        let maxY = offsets.map { abs($0.y) }.max() ?? 1
        let roomX = min(center.x, size.width - center.x) - 12
        let roomY = min(center.y, size.height - center.y) - 10
        let scale = min(roomX / max(maxX, 1), roomY / max(maxY, 1))
        return offsets.map { o in
            var d = CGPoint(x: o.x * scale, y: o.y * scale)
            // Nada encima de tu punto: lo muy cercano se empuja fuera del halo.
            let r = (d.x * d.x + d.y * d.y).squareRoot()
            let minR: CGFloat = 30
            if r < minR { d = r > 0.5 ? CGPoint(x: d.x / r * minR, y: d.y / r * minR) : CGPoint(x: minR * 0.8, y: -minR * 0.6) }
            return CGPoint(x: center.x + d.x, y: center.y + d.y)
        }
    }
}

/// 4 · Estrellas (paso 2 de 2)
struct RateView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let target: RateTarget

    @State private var value: Double = 0
    @State private var drink: String?
    @State private var writing = false
    @State private var note = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var photo: Data?
    @State private var busy = false
    @State private var error: String?
    @FocusState private var noteFocused: Bool

    private var drinks: [String] { target.kind.drinks }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                StepHeader(step: 2, icon: .back, label: "Cambiar lugar") { dismiss() }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text("Estás en").font(AppFont.text(14)).foregroundStyle(Theme.muted)
                        KindTag(kind: target.kind)
                    }
                    Text(target.name).display(34, tracking: -0.03, lineHeight: 1)
                        .accessibilityAddTraits(.isHeader)
                }

                ratingCard

                VStack(alignment: .leading, spacing: 10) {
                    (Text("¿Qué tomaste? ").font(AppFont.text(14, .semibold)) + Text("opcional").font(AppFont.text(14)).foregroundColor(Theme.muted))
                    FlowLayout(spacing: 8) {
                        ForEach(drinks, id: \.self) { option in
                            let on = drink == option
                            Button { drink = on ? nil : option } label: {
                                Text(option)
                                    .font(AppFont.text(15, .semibold))
                                    .foregroundStyle(on ? Theme.onAccent : Theme.ink)
                                    .padding(.horizontal, 16).frame(minHeight: 44)
                                    .background(on ? Theme.accent : Theme.card, in: Capsule())
                                    .overlay(Capsule().stroke(on ? Theme.accent : Theme.line, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                }

                HStack(spacing: 10) {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        extraLabel(.camera, "Foto", active: photo != nil)
                    }
                    .buttonStyle(.plain)
                    .accessibilityValue(photo != nil ? "Foto agregada" : "")
                    Button {
                        writing.toggle()
                        noteFocused = writing
                    } label: {
                        extraLabel(.pencil, "Nota", active: writing || !note.isEmpty)
                    }
                    .buttonStyle(.plain)
                }

                if writing {
                    TextField("¿Qué te gustó?", text: $note, axis: .vertical)
                        .font(AppFont.text(15))
                        .lineLimit(3...6)
                        .focused($noteFocused)
                        .padding(16)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.line, lineWidth: 1))
                }

                if let error { Text(error).font(AppFont.text(13)).foregroundStyle(.red) }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, 22)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            Button(busy ? "Publicando…" : "Publicar calificación") { Task { await publish() } }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(value == 0 || busy)
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .background(Theme.bg)
        }
        .screenBackground()
        .onChange(of: photoItem) { _, item in
            Task {
                guard let data = try? await item?.loadTransferable(type: Data.self), let image = UIImage(data: data) else { return }
                photo = image.resized(maxSide: 1600).jpegData(compressionQuality: 0.8)
            }
        }
        #if DEBUG
        .onAppear { if value == 0, let preset = DebugLaunch.presetRating { value = preset; drink = "Latte" } }
        #endif
    }

    private var ratingCard: some View {
        VStack(spacing: 10) {
            // El número y la palabra aparecen al tocar una estrella; mientras, guardan su lugar.
            VStack(spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(Format.rating(max(value, 0.5)))
                        .display(96, tracking: -0.05, lineHeight: 0.9)
                        .foregroundStyle(Theme.star)
                    Text("/ 5").font(AppFont.displaySemibold(22)).foregroundStyle(Theme.muted)
                }
                Text(Format.ratingWord(value)).display(24, tracking: -0.02)
            }
            .opacity(value > 0 ? 1 : 0)
            .accessibilityHidden(value == 0)

            StarPicker(value: $value)
                .padding(.top, 6)
            Text("Toca o arrastra. Se vale media estrella.")
                .font(AppFont.text(12)).foregroundStyle(Theme.muted)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16).padding(.top, 26).padding(.bottom, 22)
        .cardStyle(radius: 32)
    }

    private func extraLabel(_ icon: IconName, _ title: String, active: Bool) -> some View {
        HStack(spacing: 8) {
            Icon(name: icon, size: 20)
            Text(title).font(AppFont.text(15, .semibold))
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(active ? Theme.accent : Theme.line, lineWidth: 1))
        .contentShape(Rectangle())
    }

    private func publish() async {
        busy = true
        error = nil
        do {
            let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
            let result = try await app.api.createCheckin(target: target, rating: value, drink: drink, note: trimmed.isEmpty ? nil : trimmed, photo: photo)
            app.publishes += 1
            app.calificarPath.append(Route.done(DoneInfo(result: result)))
        } catch {
            self.error = error.localizedDescription
        }
        busy = false
    }
}

/// 5 · ¡Listo!
struct DoneView: View {
    @Environment(AppState.self) private var app
    let info: DoneInfo
    @State private var cafe: Cafe?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("CALIFICACIÓN PUBLICADA").eyebrow(13, weight: .heavy, tracking: 0.1)
            Text("¡Listo!").display(88, tracking: -0.05, lineHeight: 0.85)
                .accessibilityAddTraits(.isHeader)
            Text("Ya llevas \(Format.places(info.count)) en Tijuana.")
                .font(AppFont.text(20, .semibold)).lineSpacing(20 * 0.15)
                .frame(maxWidth: 200, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)

            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(cafe?.name ?? info.cafeName).font(AppFont.display(22)).lineLimit(2)
                    Text(Format.dot("Tu \(Format.rating(info.myRating))", cafe.map { "promedio de \(Format.ratings($0.checkinsCount))" }))
                        .font(AppFont.text(13)).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(Format.rating(cafe?.ratingAvg)).font(AppFont.display(34)).foregroundStyle(Theme.star)
            }
            .foregroundStyle(Theme.ink)
            .padding(20)
            .background(Theme.bg, in: RoundedRectangle(cornerRadius: 28, style: .continuous))

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Button("Ver lugar") { app.finishRating(goHome: false, cafe: info.cafeId) }
                        .font(AppFont.text(16, .bold))
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 58)
                        .background(Theme.bg, in: Capsule())
                        .buttonStyle(.plain)
                    ShareLink(
                        item: URL(string: "https://spotmybrew.com/cafeterias/\(info.cafeId)")!,
                        subject: Text(cafe?.name ?? info.cafeName),
                        message: Text("Califiqué \(cafe?.name ?? info.cafeName) en SpotMyBrew")
                    ) {
                        Text("Compartir")
                            .font(AppFont.text(16, .bold))
                            .foregroundStyle(Theme.onAccent)
                            .frame(maxWidth: .infinity, minHeight: 58)
                            .overlay(Capsule().strokeBorder(Theme.onAccent, lineWidth: 2))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Button { app.finishRating(goHome: true) } label: {
                    Text("Volver al inicio").font(AppFont.text(15, .bold)).underline().padding(10)
                }
                .buttonStyle(.plain)
                .padding(.top, 24)
            }
        }
        .foregroundStyle(Theme.onAccent)
        .padding(.horizontal, 24)
        .padding(.top, Theme.top(72))
        .padding(.bottom, 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(alignment: .topTrailing) {
            stamp
                .offset(x: 60, y: Theme.top(270))
        }
        .background(Theme.accent.ignoresSafeArea())
        .task { cafe = try? await app.api.cafe(info.cafeId) }
    }

    /// Sello punteado girado −12° con el número de lugares.
    private var stamp: some View {
        VStack(spacing: 0) {
            Text("#\(info.count)").display(96, tracking: -0.05, lineHeight: 0.9)
            Text(info.count == 1 ? "LUGAR" : "LUGARES").eyebrow(13, weight: .heavy, tracking: 0.12)
        }
        .foregroundStyle(Theme.onAccent)
        .frame(width: 260, height: 260)
        .overlay(Circle().strokeBorder(Theme.onAccent, style: StrokeStyle(lineWidth: 3, dash: [9, 6])))
        .rotationEffect(.degrees(-12))
        .accessibilityHidden(true)
    }
}

/// Acomoda chips en renglones (flex-wrap).
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.items {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var items: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for (index, view) in subviews.enumerated() {
            let size = view.sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].items.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + extra > width, !rows[rows.count - 1].items.isEmpty {
                rows.append(Row())
            }
            let gap = rows[rows.count - 1].items.isEmpty ? 0 : spacing
            rows[rows.count - 1].items.append(index)
            rows[rows.count - 1].width += size.width + gap
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows
    }
}

extension UIImage {
    func resized(maxSide: CGFloat) -> UIImage {
        let scale = min(1, maxSide / max(size.width, size.height))
        guard scale < 1 else { return self }
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        return UIGraphicsImageRenderer(size: target).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
    }
}
