import CoreLocation
import MapKit
import SwiftUI

/// "¿No está? Agrégala": solo con ubicación. El lugar se guarda donde dejes el pin (máximo 150 m de ti)
/// y mandamos tu posición para que el API confirme que estás ahí.
struct AddPlaceView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    private enum Stage: Equatable {
        case checking
        case needsPermission(denied: Bool)
        case failed(String)
        case ready(me: CLLocationCoordinate2D)

        static func == (a: Stage, b: Stage) -> Bool {
            switch (a, b) {
            case (.checking, .checking): true
            case let (.needsPermission(x), .needsPermission(y)): x == y
            case let (.failed(x), .failed(y)): x == y
            case let (.ready(x), .ready(y)): x.latitude == y.latitude && x.longitude == y.longitude
            default: false
            }
        }
    }

    @State private var location = LocationProvider()
    @State private var stage: Stage = .checking
    @State private var spot: CLLocationCoordinate2D?
    @State private var name = ""
    @State private var kind: PlaceKind = .coffee
    @State private var busy = false
    @State private var error: String?
    @FocusState private var nameFocused: Bool

    private var canSubmit: Bool { name.trimmingCharacters(in: .whitespaces).count >= 2 && !busy && spot != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    CircleIconButton(icon: .back, label: L("Regresar")) { dismiss() }
                    Spacer()
                }
                Text("Agrega un lugar").display(40, tracking: -0.035, lineHeight: 1)
                    .accessibilityAddTraits(.isHeader)

                switch stage {
                case .checking:
                    ProgressView("Buscando tu ubicación…")
                        .font(AppFont.text(14)).foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity).padding(.vertical, 40)
                case .needsPermission(let denied):
                    permissionCard(denied: denied)
                case .failed(let message):
                    failedCard(message)
                case .ready(let me):
                    form(me: me)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.top(56))
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            if case .ready = stage {
                VStack(spacing: 8) {
                    if let error {
                        Text(error).font(AppFont.text(14, .semibold)).foregroundStyle(Color(hex: 0xFF8A6B))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                    Button(busy ? L("Agregando…") : L("Agregar y calificar")) { Task { await submit() } }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!canSubmit)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .background(Theme.bg)
            }
        }
        .screenBackground()
        .task { await check() }
        .onChange(of: scenePhase) { _, phase in
            // Al regresar de Ajustes volvemos a revisar el permiso.
            if phase == .active, case .needsPermission = stage { Task { await check() } }
        }
        #if DEBUG
        .onAppear {
            if DebugLaunch.enabled, let preset = UserDefaults.standard.string(forKey: "placeName") {
                name = preset; kind = DebugLaunch.kind ?? .coffee
            }
        }
        #endif
    }

    // MARK: - Permiso

    private func permissionCard(denied: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Icon(name: .pin, size: 30, lineWidth: 2.2)
                .foregroundStyle(Theme.accent)
                .frame(width: 60, height: 60)
                .background(Theme.photo, in: Circle())
            Text("Necesitamos tu ubicación").display(24, tracking: -0.02)
            Text("Para dar de alta un lugar necesitamos tu ubicación — así sabemos que estás ahí.")
                .font(AppFont.text(16)).lineSpacing(16 * 0.3).foregroundStyle(Theme.body)
                .fixedSize(horizontal: false, vertical: true)
            if denied {
                VStack(alignment: .leading, spacing: 8) {
                    step(1, L("Toca “Abrir Ajustes”."))
                    step(2, L("En Ubicación, elige “Al usar la app”."))
                    step(3, L("Regresa aquí: seguimos solos."))
                }
                .padding(.top, 2)
            }
            Button(denied ? "Abrir Ajustes" : "Permitir ubicación") {
                if denied {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } else {
                    Task {
                        _ = await location.requestAuthorization()
                        await check()
                    }
                }
            }
            .buttonStyle(PrimaryButtonStyle(height: 56, size: 16))
            .padding(.top, 4)
            Button("Ahora no") { dismiss() }
                .buttonStyle(SecondaryButtonStyle())
        }
        .padding(20)
        .cardStyle()
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(n)").font(AppFont.text(13, .heavy)).foregroundStyle(Theme.onAccent)
                .frame(width: 22, height: 22).background(Theme.muted, in: Circle())
            Text(text).font(AppFont.text(14)).foregroundStyle(Theme.muted)
        }
    }

    private func failedCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("No pudimos ubicarte").display(24, tracking: -0.02)
            Text(message).font(AppFont.text(15)).foregroundStyle(Theme.muted)
            Button("Intentar de nuevo") { Task { await check() } }
                .buttonStyle(PrimaryButtonStyle(height: 56, size: 16))
        }
        .padding(20)
        .cardStyle()
    }

    // MARK: - Formulario

    private func form(me: CLLocationCoordinate2D) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            label(L("¿Qué es?")) {
                KindChips(selection: Binding(get: { kind }, set: { kind = $0 ?? kind }), all: false)
            }
            label(L("Nombre del lugar")) {
                TextField("", text: $name, prompt: Text(kind == .beer ? "p. ej. Bodega 664" : "p. ej. Café de la Esquina").foregroundStyle(Theme.faint))
                    .focused($nameFocused)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .onChange(of: name) { _, value in if value.count > 120 { name = String(value.prefix(120)) } }
                    .fieldStyle()
            }
            label(L("¿Dónde está?")) {
                PinPicker(me: me, spot: Binding(get: { spot ?? me }, set: { spot = $0 }), color: kind.color)
                    .frame(height: 300)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                HStack(alignment: .firstTextBaseline) {
                    Text("Arrastra el pin a la entrada. Puede quedar hasta a \(Int(Geo.addRadius)) m de ti.")
                        .font(AppFont.text(13)).foregroundStyle(Theme.muted)
                    Spacer(minLength: 8)
                    if let spot {
                        Text("a \(Int(Geo.distance(me, spot).rounded())) m")
                            .font(AppFont.text(13, .bold)).foregroundStyle(kind.color)
                            .monospacedDigit()
                    }
                }
            }
        }
    }

    private func label<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(AppFont.text(14, .semibold)).foregroundStyle(Theme.ink)
            content()
        }
    }

    // MARK: - Acciones

    private func check() async {
        switch location.status {
        case .notDetermined: stage = .needsPermission(denied: false)
        case .denied, .restricted: stage = .needsPermission(denied: true)
        default:
            if case .ready = stage { return }
            stage = .checking
            do {
                let me = try await location.current()
                spot = me
                stage = .ready(me: me)
            } catch {
                stage = location.authorized ? .failed(error.localizedDescription) : .needsPermission(denied: true)
            }
        }
    }

    private func submit() async {
        guard case .ready = stage, let spot else { return }
        busy = true
        error = nil
        nameFocused = false
        do {
            // Ubicación fresca: es la prueba de que estás ahí.
            let me = (try? await location.current()) ?? {
                if case .ready(let me) = stage { return me }
                return spot
            }()
            let cafe = try await app.api.addCafe(
                name: name.trimmingCharacters(in: .whitespaces), kind: kind,
                at: (spot.latitude, spot.longitude), user: (me.latitude, me.longitude)
            )
            if !app.calificarPath.isEmpty { app.calificarPath.removeLast() }
            app.calificarPath.append(Route.rate(RateTarget(cafe: cafe)))
        } catch {
            // El API manda el motivo en español ("El lugar tiene que estar a menos de 300 m de ti…").
            self.error = error.localizedDescription
        }
        busy = false
    }
}

/// Mapa oscuro con tu posición, el círculo de 150 m y un pin que se arrastra (o se pone tocando el mapa).
struct PinPicker: View {
    let me: CLLocationCoordinate2D
    @Binding var spot: CLLocationCoordinate2D
    var color: Color = Theme.accent

    @State private var camera: MapCameraPosition
    @State private var cameraTick = 0
    @State private var dragStart: CGPoint?

    init(me: CLLocationCoordinate2D, spot: Binding<CLLocationCoordinate2D>, color: Color = Theme.accent) {
        self.me = me
        _spot = spot
        self.color = color
        _camera = State(initialValue: .region(MKCoordinateRegion(center: me, latitudinalMeters: 420, longitudinalMeters: 420)))
    }

    var body: some View {
        MapReader { proxy in
            Map(position: $camera, interactionModes: [.pan, .zoom]) {
                MapCircle(center: me, radius: Geo.addRadius)
                    .foregroundStyle(color.opacity(0.10))
                    .stroke(color.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                Annotation(L("Tú"), coordinate: me, anchor: .center) {
                    Circle().fill(Color(hex: 0x4DA3FF))
                        .overlay(Circle().stroke(.white, lineWidth: 2.5))
                        .frame(width: 16, height: 16)
                        .shadow(color: .black.opacity(0.4), radius: 3)
                }
                .annotationTitles(.hidden)
            }
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            .environment(\.colorScheme, .dark)
            .mapControls { MapCompass().mapControlVisibility(.hidden) }
            .onMapCameraChange(frequency: .continuous) { cameraTick &+= 1 }
            .onTapGesture { point in
                if let c = proxy.convert(point, from: .local) { move(to: c) }
            }
            .overlay {
                GeometryReader { _ in
                    let _ = cameraTick
                    if let point = proxy.convert(spot, to: .local) {
                        pin
                            .position(x: point.x, y: point.y - 22)
                            .gesture(
                                DragGesture(minimumDistance: 0, coordinateSpace: .named("pin-map"))
                                    .onChanged { value in
                                        let start = dragStart ?? point
                                        if dragStart == nil { dragStart = point }
                                        let target = CGPoint(x: start.x + value.translation.width, y: start.y + value.translation.height)
                                        if let c = proxy.convert(target, from: .named("pin-map")) { move(to: c) }
                                    }
                                    .onEnded { _ in dragStart = nil }
                            )
                    }
                }
                .coordinateSpace(name: "pin-map")
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mapa para poner el pin del lugar")
        .accessibilityValue("A \(Int(Geo.distance(me, spot).rounded())) metros de ti")
        .accessibilityAdjustableAction { direction in
            // Con VoiceOver: mover el pin 10 m al norte o al sur.
            let step = 10.0 / 111_320 * (direction == .increment ? 1 : -1)
            move(to: CLLocationCoordinate2D(latitude: spot.latitude + step, longitude: spot.longitude))
        }
    }

    private var pin: some View {
        ZStack {
            Icon(name: .pin, size: 44, lineWidth: 0.1)
            IconShape(name: .pin).fill(color, style: FillStyle(eoFill: true)).frame(width: 44, height: 44)
        }
        .shadow(color: .black.opacity(0.5), radius: 4, y: 2)
        .frame(width: 60, height: 60)
        .contentShape(Rectangle())
    }

    private func move(to c: CLLocationCoordinate2D) {
        let clamped = Geo.clamp(c, around: me)
        if Geo.distance(clamped, c) > 0.5, Geo.distance(spot, clamped) > 0.5 {
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.5)
        }
        spot = clamped
    }
}
