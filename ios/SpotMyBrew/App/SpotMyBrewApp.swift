import SwiftUI

@main
struct SpotMyBrewApp: App {
    @State private var app = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .tint(Theme.accent)
                .preferredColorScheme(.light)
        }
    }
}

enum Tab: Hashable { case inicio, explorar, calificar, perfil }

@Observable
@MainActor
final class AppState {
    var signedIn: Bool
    var needsUsername = false
    var username: String?
    var tab: Tab = .inicio
    var inicioPath = NavigationPath()
    var explorarPath = NavigationPath()
    var calificarPath = NavigationPath()
    var perfilPath = NavigationPath()

    let api = APIClient.shared

    init() {
        signedIn = api.token != nil
        api.onUnauthorized = { [weak self] in self?.signOutLocally() }
    }

    func signedIn(as me: Me) {
        username = me.username
        needsUsername = me.needsUsername
        signedIn = true
        tab = .inicio
    }

    /// Después de publicar: vuelve al feed con todas las pilas limpias.
    func finishRating(goHome: Bool) {
        inicioPath = NavigationPath()
        explorarPath = NavigationPath()
        calificarPath = NavigationPath()
        perfilPath = NavigationPath()
        if goHome { tab = .inicio }
    }

    func refreshMe() async {
        guard signedIn, let me = try? await api.me() else { return }
        username = me.username
        needsUsername = me.needsUsername
    }

    func logout() async {
        await api.logout()
        signOutLocally()
    }

    private func signOutLocally() {
        signedIn = false
        username = nil
        needsUsername = false
    }
}

struct RootView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        Group {
            if !app.signedIn {
                LoginView()
            } else if app.needsUsername {
                UsernameView()
            } else {
                MainTabs()
            }
        }
        .task { await app.refreshMe() }
    }
}

struct MainTabs: View {
    @Environment(AppState.self) private var app

    var body: some View {
        @Bindable var app = app
        TabView(selection: $app.tab) {
            NavigationStack(path: $app.inicioPath) { FeedView().appDestinations() }
                .tabItem { Label("Inicio", systemImage: "house") }
                .tag(Tab.inicio)
            NavigationStack(path: $app.explorarPath) { ExploreView().appDestinations() }
                .tabItem { Label("Explorar", systemImage: "safari") }
                .tag(Tab.explorar)
            NavigationStack(path: $app.calificarPath) { WhereView().appDestinations() }
                .tabItem { Label("Calificar", systemImage: "plus.circle.fill") }
                .tag(Tab.calificar)
            NavigationStack(path: $app.perfilPath) { ProfileView(username: nil).appDestinations() }
                .tabItem { Label("Perfil", systemImage: "person") }
                .tag(Tab.perfil)
        }
    }
}
