import MapKit
import SwiftUI

/// Navegación a pantalla completa: el mapa va contigo, salen cafeterías y cervecerías, y te lleva a la que elijas.
struct RouteScreen: View {
    @AppStorage(Navigator.noticeKey) private var accepted = false
    @Environment(\.scenePhase) private var scenePhase
    let close: () -> Void
    private let nav = Navigator.shared

    var body: some View {
        Group {
            if accepted { RouteMapView(nav: nav, close: close) } else { NoticeView(accept: { accepted = true }, close: close) }
        }
        .background(Theme.bg.ignoresSafeArea())
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { nav.start() }
            if phase == .background { nav.pauseIfIdle() }
        }
        .onAppear { nav.onPhone = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            nav.onPhone = false
            nav.closed()
        }
    }
}

/// Aviso que Apple exige a toda app con ruta en tiempo real (contrato de desarrollador, 3.3.3 F iii).
struct NoticeView: View {
    let accept: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            CircleIconButton(icon: .close, label: L("Cerrar el mapa"), action: close)
            Spacer()
            Image(systemName: "location.north.circle.fill").font(.system(size: 56)).foregroundStyle(Theme.accent)
            Text("Antes de manejar").font(AppFont.display(34)).foregroundStyle(Theme.ink)
            Group {
                Text("El uso de esta app de ruta en tiempo real es bajo tu propio riesgo. Los datos de ubicación pueden no ser exactos.")
                Text("Respeta las señales y no uses el teléfono mientras manejas. Si vas a tomar alcohol, no manejes.")
            }
            .font(AppFont.text(17)).foregroundStyle(Theme.body)
            Spacer()
            Button("Entendido", action: accept).buttonStyle(PrimaryButtonStyle())
        }
        .padding(24)
    }
}

private struct RouteMapView: View {
    @Bindable var nav: Navigator
    let close: () -> Void
    @Environment(\.openURL) private var openURL
    @State private var following = true
    @State private var recenter = 0

    var body: some View {
        MapRepresentable(nav: nav, following: $following, recenter: recenter)
            .ignoresSafeArea()
            .overlay(alignment: .top) { if nav.phase == .guiding { instruction } }
            .overlay(alignment: .topLeading) {
                if nav.phase != .guiding {
                    CircleIconButton(icon: .close, label: L("Cerrar el mapa"), background: Theme.bg, action: close).padding(16)
                }
            }
            .safeAreaInset(edge: .bottom) { panel }
            .task { nav.start() }
            .alert(nav.errorMessage ?? "", isPresented: Binding(get: { nav.errorMessage != nil }, set: { if !$0 { nav.errorMessage = nil } })) {
                Button("Cerrar") {}
            }
            .onChange(of: nav.phase, initial: true) { _, phase in
                // En ruta la pantalla no se apaga.
                UIApplication.shared.isIdleTimerDisabled = phase == .guiding
            }
    }

    @ViewBuilder private var instruction: some View {
        if let plan = nav.plan, let progress = nav.progress {
            let maneuver = plan.maneuvers[progress.next]
            HStack(spacing: 16) {
                Image(systemName: maneuver.turn.symbol).font(.system(size: 34, weight: .bold))
                VStack(alignment: .leading) {
                    Text(verbatim: distanceLabel(progress.toNext)).font(.title2.bold())
                    Text(verbatim: maneuver.instruction).font(.headline).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding()
            .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 18))
            .padding(.horizontal)
            .accessibilityElement(children: .combine)
        }
    }

    private var panel: some View {
        VStack(spacing: 12) {
            if !following {
                Button { recenter += 1 } label: { Label("Centrar", systemImage: "location.fill") }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(Palette.route))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            Group {
                switch nav.phase {
                case .browsing: browsing
                case .loading: ProgressView().frame(maxWidth: .infinity).padding()
                case .preview: preview
                case .guiding: guiding
                case .arrived: arrived
                }
            }
            .padding()
            .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 22))
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    @ViewBuilder private var browsing: some View {
        if nav.authorization == .denied || nav.authorization == .restricted {
            VStack(alignment: .leading, spacing: 10) {
                Text("Activa tu ubicación para ver lugares cerca y calcular la ruta.")
                Button("Abrir Ajustes") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if nav.nearest.isEmpty {
            Text("No hay lugares cerca").foregroundStyle(.secondary).frame(maxWidth: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(nav.nearest) { spot in
                        Button { nav.preview(spot) } label: { SpotRow(spot: spot, nav: nav) }.buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 210)
        }
    }

    @ViewBuilder private var preview: some View {
        if let spot = nav.destination, let plan = nav.plan {
            VStack(alignment: .leading, spacing: 12) {
                SpotRow(spot: spot, nav: nav)
                Text(verbatim: "\(distanceLabel(plan.length)) · \(minutes(plan.travelTime))").font(.headline)
                HStack {
                    Button("Cancelar", role: .cancel) { nav.end() }.buttonStyle(.bordered)
                    Button { nav.begin() } label: { Text("Ir").bold().frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(Palette.route))
                }
                .controlSize(.large)
                Button { spot.mapItem.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault]) } label: {
                    Text("Abrir en Mapas").font(AppFont.text(14, .semibold)).frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.muted)
            }
        }
    }

    @ViewBuilder private var guiding: some View {
        if let progress = nav.progress {
            HStack {
                VStack(alignment: .leading) {
                    Text(verbatim: minutes(progress.timeRemaining)).font(.title3.bold())
                    Text(verbatim: distanceLabel(progress.remaining)).foregroundStyle(.secondary)
                }
                Spacer()
                MuteButton(voice: nav.voice)
                Button("Terminar", role: .destructive) { nav.end() }.buttonStyle(.borderedProminent)
            }
        }
    }

    private var arrived: some View {
        VStack(spacing: 12) {
            Text("Llegaste a \(nav.destination?.name ?? "")").font(.headline)
            Button("Listo") { nav.finishArrival() }.buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity)
    }

    private func minutes(_ seconds: TimeInterval) -> String {
        Duration.seconds(max(60, (seconds / 60).rounded() * 60)).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}

private struct SpotRow: View {
    let spot: Spot
    let nav: Navigator

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: spot.kind.symbol).foregroundStyle(Color(Palette.color(spot.kind))).frame(width: 28)
            VStack(alignment: .leading) {
                Text(verbatim: spot.name).font(.headline).lineLimit(1)
                Text(verbatim: spot.ratingLabel).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            if let here = nav.here { Text(verbatim: distanceLabel(spot.distance(from: here.coordinate))).font(.subheadline) }
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

private struct MuteButton: View {
    let voice: Voice
    @State private var muted = false

    var body: some View {
        Button {
            voice.muted.toggle()
            muted = voice.muted
        } label: { Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill") }
            .buttonStyle(.bordered)
            .accessibilityLabel(muted ? Text("Activar voz") : Text("Silenciar voz"))
            .onAppear { muted = voice.muted }
    }
}

private struct MapRepresentable: UIViewControllerRepresentable {
    let nav: Navigator
    @Binding var following: Bool
    let recenter: Int

    final class Coordinator { var recenter = 0 }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> MapController {
        let controller = MapController()
        controller.onSelect = { nav.preview($0) }
        controller.onFollowingChange = { on in Task { @MainActor in following = on } }
        return controller
    }

    func updateUIViewController(_ controller: MapController, context: Context) {
        // Leerlas aquí hace que SwiftUI vuelva a llamar cuando cambian.
        _ = (nav.here, nav.spots, nav.phase, nav.progress)
        if context.coordinator.recenter != recenter {
            context.coordinator.recenter = recenter
            controller.recenter(nav)
        } else {
            controller.update(nav)
        }
    }
}
