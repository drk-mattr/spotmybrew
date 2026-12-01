import CoreLocation
import PhotosUI
import SwiftUI

/// 3 · ¿Dónde estás?
struct WhereView: View {
    @Environment(AppState.self) private var app
    @State private var location = LocationProvider()
    @State private var coordinate: CLLocationCoordinate2D?
    @State private var places: [Place]?
    @State private var query = ""
    @State private var error: String?
    @State private var adding = false
    @State private var newName = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(query.count >= 2 ? "RESULTADOS" : "CERCA DE TI")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
                if let error { Text(error).foregroundStyle(.red).font(.footnote) }
                if places == nil && error == nil { ProgressView("Buscando cafeterías cerca…").padding() }

                ForEach(Array((places ?? []).enumerated()), id: \.element.key) { index, place in
                    NavigationLink(value: Route.rate(RateTarget(place: place))) {
                        CafeRow(
                            name: place.name,
                            subtitle: subtitle(place),
                            rating: nil,
                            featured: index == 0 && query.isEmpty
                        )
                    }
                }

                Button("¿No está? Agrégala") { adding = true }
                    .buttonStyle(PrimaryButtonStyle(secondary: true))
                    .padding(.top, 4)
            }
            .padding(.horizontal, 20).padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle("¿Dónde estás?")
        .searchable(text: $query, prompt: "Buscar cafetería")
        .task { await loadNearby() }
        .task(id: query) {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            if query.count >= 2 {
                do { places = try await app.api.search(query, lat: coordinate?.latitude, lng: coordinate?.longitude) } catch { self.error = error.localizedDescription }
            } else if coordinate != nil {
                await loadNearby()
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

    private func subtitle(_ place: Place) -> String {
        let rating = place.checkinsCount > 0 ? "★ \(Format.rating(place.ratingAvg)) · \(place.checkinsCount) calificaciones" : "Sin calificaciones aún"
        return [Format.distance(place.distanceM), rating].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func loadNearby() async {
        do {
            let c = try await location.current()
            coordinate = c
            places = try await app.api.nearby(lat: c.latitude, lng: c.longitude)
            error = nil
        } catch {
            self.error = error.localizedDescription
            places = places ?? []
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

/// 4 · Estrellas
struct RateView: View {
    @Environment(AppState.self) private var app
    let target: RateTarget

    @State private var value: Double = 0
    @State private var drink: String?
    @State private var extras = false
    @State private var note = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var photo: Data?
    @State private var busy = false
    @State private var error: String?
    @State private var done: CheckinResult?

    private let drinks = ["Americano", "Latte", "Cappuccino", "Cold brew", "Otro"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(target.name).font(Theme.display(30))
                    if let address = target.address { Text(address).font(.footnote).foregroundStyle(Theme.muted) }
                }

                VStack(spacing: 12) {
                    Text("¿Qué tal estuvo?").font(.system(size: 17, weight: .semibold))
                    StarPicker(value: $value)
                    Text(value > 0 ? Format.rating(value) : "—").font(Theme.display(28))
                    Text("Toca o arrastra. Se vale media estrella.").font(.footnote).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity)
                .cardStyle()

                VStack(alignment: .leading, spacing: 10) {
                    (Text("¿Qué tomaste? ").fontWeight(.semibold) + Text("(opcional)").foregroundColor(Theme.muted))
                        .font(.subheadline)
                    FlowChips(options: drinks, selected: $drink)
                }

                if extras {
                    VStack(alignment: .leading, spacing: 12) {
                        TextField("¿Qué te gustó?", text: $note, axis: .vertical)
                            .lineLimit(3...6).padding(12)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.field, lineWidth: 1.5))
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Label(photo == nil ? "Agregar foto" : "Foto lista ✓", systemImage: "photo")
                        }
                    }
                } else {
                    Button("+ Agregar nota o foto") { extras = true }.fontWeight(.semibold)
                }

                if let error { Text(error).foregroundStyle(.red).font(.footnote) }

                Button(busy ? "Publicando…" : "Publicar") { Task { await publish() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(value == 0 || busy)
            }
            .padding(20)
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: photoItem) { _, item in
            Task {
                guard let data = try? await item?.loadTransferable(type: Data.self), let image = UIImage(data: data) else { return }
                photo = image.resized(maxSide: 1600).jpegData(compressionQuality: 0.8)
            }
        }
        .navigationDestination(item: $done) { result in
            DoneView(cafeId: result.checkin.cafe.id, count: result.cafesCount)
        }
    }

    private func publish() async {
        busy = true
        error = nil
        do {
            done = try await app.api.createCheckin(target: target, rating: value, drink: drink, note: extras ? note : nil, photo: photo)
        } catch {
            self.error = error.localizedDescription
        }
        busy = false
    }
}

/// 5 · Listo
struct DoneView: View {
    @Environment(AppState.self) private var app
    let cafeId: Int
    let count: Int
    @State private var cafe: Cafe?

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark")
                .font(.system(size: 44, weight: .bold)).foregroundStyle(Theme.onAccent)
                .frame(width: 96, height: 96).background(Theme.accent, in: Circle())
                .padding(.top, 60)
            Text("¡Listo!").font(Theme.display(34))
            (Text("Calificaste tu cafetería número ") + Text("\(count)").bold())
                .foregroundStyle(Theme.muted)

            if let cafe {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(cafe.name).font(.system(size: 17, weight: .semibold))
                        Text("Promedio de \(cafe.checkinsCount) calificaciones").font(.footnote).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Label(Format.rating(cafe.ratingAvg), systemImage: "star.fill").labelStyle(StarLabelStyle()).font(Theme.display(24))
                }
                .cardStyle()
            }

            Spacer()

            VStack(spacing: 12) {
                NavigationLink("Ver cafetería", value: Route.cafe(cafeId)).buttonStyle(PrimaryButtonStyle())
                if let cafe {
                    ShareLink(item: URL(string: "https://spotmybrew.com/cafeterias/\(cafe.id)")!, subject: Text(cafe.name), message: Text("Califiqué \(cafe.name) en SpotMyBrew")) {
                        Text("Compartir")
                    }
                    .buttonStyle(PrimaryButtonStyle(secondary: true))
                }
                Button("Volver al inicio") { app.finishRating(goHome: true) }.fontWeight(.semibold)
            }
        }
        .padding(.horizontal, 24).padding(.bottom, 24)
        .background(Theme.bg)
        .navigationBarBackButtonHidden()
        .task { cafe = try? await app.api.cafe(cafeId) }
    }
}

struct FlowChips: View {
    let options: [String]
    @Binding var selected: String?

    var body: some View {
        let columns = [GridItem(.adaptive(minimum: 104), spacing: 8)]
        LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            ForEach(options, id: \.self) { option in
                let on = selected == option
                Button(option) { selected = on ? nil : option }
                    .font(.system(size: 15, weight: .medium))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(on ? Theme.onAccent : Theme.ink)
                    .background(on ? Theme.accent : Theme.card, in: Capsule())
                    .overlay(Capsule().stroke(on ? Theme.accent : Theme.field, lineWidth: 1.5))
                    .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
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
