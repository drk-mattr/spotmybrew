import SwiftUI

@main
struct SpotMyBrewApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var app = AppState()
    private let language = LanguageStore.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                // Idioma elegido en la app (no el del sistema): cambia al instante sin reiniciar.
                .environment(\.locale, language.locale)
                .tint(Theme.accent)
                .preferredColorScheme(.dark)
        }
    }
}

enum Tab: Hashable { case inicio, mapa, explorar, perfil }

/// v10: qué hace tocar otra vez la pestaña activa (como en las apps de iOS).
enum TabReselect: Equatable {
    case popToRoot, scrollToTop

    static func action(pathCount: Int) -> TabReselect { pathCount > 0 ? .popToRoot : .scrollToTop }
}

/// v10: ancla del principio de cada pantalla raíz, para "volver arriba".
enum ScrollTop {
    static let id = "scroll-top"
}

extension View {
    /// v10: al volver a tocar `tab` estando en la raíz, sube hasta arriba (animado) y, si hay, recarga.
    /// Va sobre el `ScrollView`; el primer bloque de adentro lleva `.id(ScrollTop.id)`.
    func scrollsToTopOnReselect(_ tab: Tab?, refresh: (() async -> Void)? = nil) -> some View {
        modifier(ReselectScroll(tab: tab, refresh: refresh))
    }
}

private struct ReselectScroll: ViewModifier {
    @Environment(AppState.self) private var app
    let tab: Tab?
    let refresh: (() async -> Void)?

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content.onChange(of: tab.flatMap { app.scrollTop[$0] } ?? 0) { _, _ in
                guard tab != nil else { return }
                withAnimation(.snappy(duration: 0.35)) { proxy.scrollTo(ScrollTop.id, anchor: .top) }
                if let refresh { Task { await refresh() } }
            }
        }
    }
}

@Observable
@MainActor
final class AppState {
    var signedIn: Bool
    var needsUsername = false
    var username: String?
    var displayName: String?
    /// Foto de perfil propia (de /v1/me).
    var avatarUrl: URL?
    /// `admin` de /v1/me: muestra el panel y las acciones de admin.
    var isAdmin = false
    var tab: Tab = .inicio
    var inicioPath = NavigationPath()
    var mapaPath = NavigationPath()
    var explorarPath = NavigationPath()
    var perfilPath = NavigationPath()

    /// Flujo de calificar (pantallas 3–5): pantalla completa, sin barra.
    var rating = false
    var calificarPath = NavigationPath()
    /// Sube cada vez que se publica algo, para que el feed y el perfil se recarguen.
    var publishes = 0
    /// Navegación a pantalla completa.
    var driving = false
    /// Hoja de "Reportar" abierta (check-in o persona).
    var reporting: ReportTarget?
    /// Aviso flotante de un momento ("Gracias. Revisamos…").
    var notice: String?
    /// Avisos sin leer (badge de la campana y del ícono).
    var unreadCount = 0 {
        didSet { if unreadCount != oldValue { syncBadge() } }
    }
    /// id propio (de /v1/me), para saber qué check-ins son tuyos.
    var userId: Int?
    /// Hoja de comentarios abierta (desde una tarjeta, un aviso o un push).
    var comments: CommentsTarget?
    /// Pantalla previa al permiso de push ("Te avisamos cuando…"), después de entrar.
    var pushPrompt = false
    /// Push tocado antes de tener sesión lista (Face ID, cargando): se abre al entrar.
    var pendingTarget: PushTarget?
    /// Link de spotmybrew.com que falta abrir (llegó sin sesión lista).
    var pendingLink: DeepLink?
    let social = SocialStore()
    /// v7: chat (no leídos, tiempo real).
    let chat = ChatStore()
    /// Hoja "Enviar a…" de una calificación.
    var sharing: Checkin?
    /// v12: hoja para editar una calificación tuya.
    var editingCheckin: Checkin?
    /// Visor de stories abierto (pantalla completa).
    var storyViewer: StorySession?
    /// Cámara/editor para publicar una story.
    var composingStory = false
    /// Sube al publicar o borrar una story, para que el rail se recargue.
    var storiesVersion = 0
    /// Stories que viste en esta sesión (el rail las pinta como vistas sin volver a pedirlas).
    var viewedStories: Set<Int> = []
    /// Stories que borraste en esta sesión (el archivo las quita sin recargar).
    var deletedStories: Set<Int> = []
    /// v8: sube al crear, editar o borrar una destacada (la fila del perfil se recarga).
    var highlightsVersion = 0
    /// v8: tu link de invitación y cuántos se unieron con él (de /v1/me).
    var inviteUrl: URL?
    var invitedCount = 0
    /// v8: a cuántos sigues (de /v1/me): con menos de 3, las sugerencias van hasta arriba del feed.
    var followingCount: Int?
    /// v8: sugerencias que descartaste o ya seguiste en esta sesión (@usuario).
    var dismissedSuggestions: Set<String> = []
    /// v8: quién te invitó (link `/i/<username>` abierto sin sesión); se manda como `ref` al verificar.
    var inviteRef: String? = InviteRef.current()
    /// v10: tu cuenta es privada y cuántas solicitudes para seguirte esperan (de /v1/me).
    var isPrivate = false
    var pendingFollowRequests = 0

    /// Archivo de stories (desde el visor de tu story): Perfil › Archivo.
    func openStoryArchive() {
        tab = .perfil
        perfilPath = NavigationPath()
        perfilPath.append(Route.storyArchive)
    }
    /// En el chat la barra flotante se esconde (la caja de texto va hasta abajo).
    var navHidden = false

    let api = APIClient.shared

    /// "Hola, {nombre}": el nombre si lo hay, si no el @usuario.
    var greetingName: String { displayName?.split(separator: " ").first.map(String.init) ?? username ?? "" }

    /// Con Face ID activado: la app pide Face ID antes de mostrar nada.
    var locked = false
    var biometricEnabled = BiometricSettings.enabled
    /// "¿Entrar con Face ID la próxima vez?" después de entrar con el código.
    var offerBiometrics = false
    var unlocking = false
    var backgroundedAt: Date?

    init() {
        signedIn = api.token != nil
        api.onUnauthorized = { [weak self] in self?.signOutLocally() }
        PushManager.shared.app = self
        chat.app = self
        // Ya había sesión (actualización desde 1.2, que solo estaba en español): se queda en español sin
        // preguntar; se cambia en Configuración › Idioma.
        if signedIn, !LanguageStore.shared.chosen { LanguageStore.shared.set(AppLanguage.source) }
        LanguageStore.shared.onChange = { [weak self] lang in
            guard let self else { return }
            Task { await self.languageChanged(lang) }
        }
        if biometricEnabled {
            api.persistsToken = false
            if SecureToken.exists {
                // Hay sesión, pero el token se lee hasta pasar Face ID.
                signedIn = true
                locked = true
            } else {
                disableBiometrics()
            }
        }
        #if DEBUG
        DebugLaunch.configure(self)
        #endif
    }

    func signedIn(as me: Me) {
        apply(me)
        signedIn = true
        tab = .inicio
        Task { await afterLogin() }
    }

    /// Recién entró con el código: sincroniza el idioma y ofrece push (pantalla previa, no el permiso en frío).
    func afterLogin() async {
        // Al entrar siempre se guarda el idioma elegido (el API puede tener el del request, no uno guardado).
        serverLocale = nil
        await syncLocale()
        if await PushManager.shared.shouldOfferPrompt() { pushPrompt = true }
    }

    func apply(_ me: Me) {
        username = me.username
        displayName = me.displayName
        needsUsername = me.needsUsername
        avatarUrl = me.avatarUrl
        isAdmin = me.admin == true
        userId = me.id
        serverLocale = me.locale
        inviteUrl = me.inviteUrl
        if let invited = me.invitedCount { invitedCount = invited }
        followingCount = me.followingCount
        isPrivate = me.private == true
        if let pending = me.pendingFollowRequests { pendingFollowRequests = pending }
        if let unread = me.unreadNotifications { unreadCount = unread }
        if let messages = me.unreadMessages, messages != chat.unread.inbox {
            chat.unread.inbox = messages
            syncBadge()
        }
    }

    /// Badge del ícono = avisos sin leer + conversaciones de la bandeja con mensajes sin leer (como el API).
    func syncBadge() {
        PushManager.shared.setBadge(unreadCount + chat.unread.inbox)
    }

    /// `locale` que tiene guardado el API (de /v1/me).
    var serverLocale: String?

    /// El idioma de la app manda: si el API tiene otro, se actualiza con PATCH /v1/me/settings.
    func syncLocale() async {
        let current = LanguageStore.shared.current
        guard signedIn, !locked, AppLanguage(code: serverLocale) != current else { return }
        if (try? await api.updateSettings(.locale(current))) != nil { serverLocale = current.rawValue }
    }

    /// Cambió el idioma en la app: API, dispositivo de push (para el idioma de los push) y aviso.
    func languageChanged(_ lang: AppLanguage) async {
        await syncLocale()
        await PushManager.shared.upload()
    }

    /// Abre lo que señala un push: la calificación (en sus comentarios si es un comentario), perfil o lugar.
    func open(_ target: PushTarget) {
        guard sessionReady, !needsUsername else {
            pendingTarget = target
            return
        }
        pendingTarget = nil
        rating = false
        driving = false
        reporting = nil
        sharing = nil
        editingCheckin = nil
        storyViewer = nil
        composingStory = false
        switch target {
        case .checkin(let id, let toComments, let cafe):
            comments = nil
            tab = .inicio
            inicioPath = NavigationPath()
            inicioPath.append(Route.checkin(CheckinLink(id: id, comments: toComments, fallbackCafe: cafe)))
        case .user(let name):
            tab = .inicio
            inicioPath = NavigationPath()
            inicioPath.append(Route.user(name))
        case .cafe(let id):
            tab = .inicio
            inicioPath = NavigationPath()
            inicioPath.append(Route.cafe(id))
        case .conversation(let id):
            comments = nil
            tab = .inicio
            inicioPath = NavigationPath()
            inicioPath.append(Route.inbox)
            inicioPath.append(Route.conversation(id))
        case .rate(let cafe, let name, let kind):
            comments = nil
            startRating(RateTarget(cafeId: cafe, name: name, kind: kind))
        case .followRequests:
            comments = nil
            tab = .inicio
            inicioPath = NavigationPath()
            inicioPath.append(Route.notifications)
            inicioPath.append(Route.followRequests)
        }
        Task { await refreshUnread() }
    }

    /// v8: un link de spotmybrew.com (universal link). `/i/x` sin sesión guarda a quien invitó para mandarlo al
    /// registrarse; con sesión abre su perfil. Lo demás se abre como un push (si no hay sesión, al entrar).
    func handle(url: URL) {
        // Link corto (/s/<code>): el API cuenta el clic y dice a qué link público lleva; ese se abre igual que siempre.
        if let code = ShortLinks.code(from: url) {
            Task {
                guard let target = await ShortLinks.resolve(code), ShortLinks.code(from: target) == nil else { return }
                handle(url: target)
            }
            return
        }
        guard let link = DeepLink(url: url) else { return }
        if case .invite(let name) = link {
            guard signedIn else {
                InviteRef.save(name)
                inviteRef = name
                return
            }
        }
        // Sin sesión lista se abre al entrar (refreshMe).
        guard sessionReady, !needsUsername else {
            pendingLink = link
            return
        }
        Task { await openLink(link) }
    }

    /// Lugar y calificación llegan con slug / public_id: se piden al API y se abre la pantalla con su id.
    func openLink(_ link: DeepLink) async {
        pendingLink = nil
        guard let target = await link.resolve(api: api) else { return }
        open(target)
    }

    /// ¿Es mío este check-in?
    func isMine(_ checkin: Checkin) -> Bool {
        if let userId { return checkin.user.id == userId }
        return checkin.user.username != nil && checkin.user.username == username
    }

    /// Abre el flujo de calificar; con `target` entra directo a las estrellas.
    func startRating(_ target: RateTarget? = nil) {
        var path = NavigationPath()
        if let target { path.append(Route.rate(target)) }
        calificarPath = path
        rating = true
    }

    /// Abre la navegación; con `cafe` calcula la ruta a ese lugar.
    func drive(to cafe: Cafe? = nil) {
        if let cafe { Navigator.shared.go(to: Spot(cafe)) }
        driving = true
    }

    /// Cierra el flujo de calificar. Con `cafe` abre esa cafetería en la pestaña actual.
    func finishRating(goHome: Bool, cafe: Int? = nil) {
        rating = false
        calificarPath = NavigationPath()
        if goHome {
            inicioPath = NavigationPath()
            tab = .inicio
        }
        if let cafe { append(Route.cafe(cafe)) }
    }

    func append(_ route: Route) {
        switch tab {
        case .inicio: inicioPath.append(route)
        case .mapa: mapaPath.append(route)
        case .explorar: explorarPath.append(route)
        case .perfil: perfilPath.append(route)
        }
    }

    /// v10: sube cada vez que se vuelve a tocar la pestaña activa estando en su raíz: la pantalla sube hasta
    /// arriba (Inicio y Perfil además recargan).
    var scrollTop: [Tab: Int] = [:]

    func path(for tab: Tab) -> NavigationPath {
        switch tab {
        case .inicio: inicioPath
        case .mapa: mapaPath
        case .explorar: explorarPath
        case .perfil: perfilPath
        }
    }

    /// Tocar la pestaña activa: con pantallas empujadas regresa a su raíz; ya en la raíz, sube hasta arriba.
    func select(_ next: Tab) {
        if next == tab {
            switch TabReselect.action(pathCount: path(for: next).count) {
            case .popToRoot:
                switch next {
                case .inicio: inicioPath = NavigationPath()
                case .mapa: mapaPath = NavigationPath()
                case .explorar: explorarPath = NavigationPath()
                case .perfil: perfilPath = NavigationPath()
                }
            case .scrollToTop:
                scrollTop[next, default: 0] += 1
            }
        }
        tab = next
    }

    // MARK: Face ID

    /// Después de entrar con el código: ofrecer Face ID una vez (si hay y no dijo "Ahora no").
    func offerBiometricsIfAvailable() {
        offerBiometrics = BiometricSettings.shouldOffer(biometry: .current, enabled: biometricEnabled, declined: BiometricSettings.declined)
    }

    /// Activa Face ID: confirma con Face ID y guarda el token en el item protegido. false si no se pudo.
    @discardableResult
    func enableBiometrics() async -> Bool {
        guard let token = api.token else { return false }
        let biometry = Biometry.current
        #if DEBUG
        if DebugLaunch.enabled {
            biometricEnabled = true
            BiometricSettings.enabled = true
            return true
        }
        #endif
        guard await SecureToken.confirm(reason: L("Activa \(biometry.name) para entrar a SpotMyBrew sin escribir el código.")) else { return false }
        do {
            try SecureToken.save(token)
        } catch {
            notice = L("No pudimos activar \(biometry.name).")
            return false
        }
        Keychain.save(nil, for: "token")
        api.persistsToken = false
        biometricEnabled = true
        BiometricSettings.enabled = true
        return true
    }

    /// Apaga Face ID: borra el item protegido y, si hay sesión, regresa el token al llavero normal.
    func disableBiometrics() {
        SecureToken.delete()
        api.persistsToken = true
        if let token = api.token { Keychain.save(token, for: "token") }
        biometricEnabled = false
        BiometricSettings.enabled = false
    }

    /// Pide Face ID y, si pasa, deja entrar. Si cambió la biometría, manda a entrar con el correo.
    func unlock() async {
        guard locked, !unlocking else { return }
        unlocking = true
        defer { unlocking = false }
        let biometry = Biometry.current
        #if DEBUG
        if DebugLaunch.enabled {
            try? await Task.sleep(for: .milliseconds(400))
            if UserDefaults.standard.bool(forKey: "lockFail") { return }
            await completeUnlock(token: "mock") { [api] in try await api.me() }
            return
        }
        #endif
        switch await SecureToken.read(reason: L("Entra a SpotMyBrew con \(biometry.name)")) {
        case .success(let token):
            await completeUnlock(token: token) { [api] in try await api.me() }
        case .failure(.canceled):
            break
        case .failure:
            disableBiometrics()
            signOutLocally()
            notice = L("Tu \(biometry.available ? biometry.name : "Face ID") cambió. Entra con tu correo y vuelve a activarlo en Perfil › Configuración.")
        }
    }

    /// Ya pasó Face ID: carga /v1/me *antes* de quitar el candado, igual que al entrar con el código.
    ///
    /// Quitar el candado desmonta `LockView`, y con ella se cancela su `.task` (desde donde se llama `unlock`).
    /// Antes se quitaba primero y luego se pedía /v1/me: la petición salía ya cancelada y la app abría sin
    /// @usuario, nombre, foto ni admin. Si /v1/me falla, `RootView` lo vuelve a pedir al quedar `sessionReady`.
    func completeUnlock(token: String, me load: () async throws -> Me) async {
        api.token = token
        if let me = try? await load() { apply(me) }
        locked = false
    }

    /// Hay sesión y ya pasó Face ID: lo que necesita `RootView` para cargar /v1/me.
    var sessionReady: Bool { signedIn && !locked }

    /// "Usar mi correo": olvida esta sesión y entra con el código.
    func useEmailInstead() {
        disableBiometrics()
        signOutLocally()
    }

    /// Al volver de segundo plano después de más de 5 min, vuelve a pedir Face ID.
    func sceneChanged(active: Bool, now: Date = .now) {
        if !active {
            if backgroundedAt == nil { backgroundedAt = now }
            return
        }
        defer { backgroundedAt = nil }
        guard signedIn, !locked, LockPolicy.shouldLock(enabled: biometricEnabled, backgroundedAt: backgroundedAt, now: now) else { return }
        api.token = nil // con Face ID no toca el llavero: solo lo olvida en memoria
        locked = true
    }

    func refreshMe() async {
        guard signedIn, !locked, let me = try? await api.me() else { return }
        apply(me)
        await syncLocale()
        await PushManager.shared.refreshRegistration()
        await PushManager.shared.upload()
        chat.start(api: api)
        if let pendingTarget { open(pendingTarget) }
        if let pendingLink { await openLink(pendingLink) }
        await NearbyMonitor.shared.appBecameActive(signedIn: sessionReady)
        await offerPushInside()
    }

    /// Ya con el feed a la vista: la pantalla previa al permiso de push para quien venía con sesión
    /// (1.2 solo la mostraba al entrar con el código). Una sola vez y solo si iOS no ha preguntado.
    func offerPushInside() async {
        guard sessionReady, !needsUsername, !pushPrompt else { return }
        try? await Task.sleep(for: .milliseconds(900))
        // Sin otra hoja encima (comentarios, reportar, calificar): solo una se puede mostrar a la vez.
        guard sessionReady, !needsUsername, !pushPrompt, !rating, comments == nil, reporting == nil else { return }
        if await PushManager.shared.offerPromptInside() { pushPrompt = true }
    }

    func logout() async {
        // Primero se da de baja el dispositivo (necesita la sesión), luego se cierra.
        await PushManager.shared.unregister(api: api)
        await api.logout()
        signOutLocally()
    }

    /// Borra la cuenta en el API y cierra la sesión aquí (el token ya quedó fuera del llavero).
    func deleteAccount() async throws {
        try await api.deleteAccount()
        signOutLocally()
        notice = L("Listo. Tu cuenta y tus datos se eliminaron.")
    }

    func signOutLocally() {
        // v9: sin sesión no se vigila ningún lugar (la preferencia se queda en la cuenta).
        if NearbyMonitor.shared.enabled { Task { await NearbyMonitor.shared.disable() } }
        // Sin sesión no hay nada que proteger: Face ID queda apagado hasta volver a entrar con el código.
        if biometricEnabled || SecureToken.exists {
            SecureToken.delete()
            biometricEnabled = false
            BiometricSettings.enabled = false
        }
        api.persistsToken = true
        locked = false
        offerBiometrics = false
        signedIn = false
        username = nil
        displayName = nil
        avatarUrl = nil
        isAdmin = false
        needsUsername = false
        unreadCount = 0
        userId = nil
        serverLocale = nil
        inviteUrl = nil
        invitedCount = 0
        followingCount = nil
        isPrivate = false
        pendingFollowRequests = 0
        dismissedSuggestions = []
        comments = nil
        pushPrompt = false
        pendingTarget = nil
        pendingLink = nil
        social.reset()
        chat.reset()
        navHidden = false
        sharing = nil
        editingCheckin = nil
        storyViewer = nil
        composingStory = false
        rating = false
        driving = false
        reporting = nil
        tab = .inicio
        inicioPath = NavigationPath()
        mapaPath = NavigationPath()
        explorarPath = NavigationPath()
        perfilPath = NavigationPath()
    }
}

struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @State private var languageChosen: Bool = {
        #if DEBUG
        if DebugLaunch.forceLanguagePicker { return false }
        #endif
        return LanguageStore.shared.chosen
    }()

    var body: some View {
        Group {
            if app.locked {
                LockView()
            } else if !app.signedIn && !languageChosen {
                // Primer arranque: elegir idioma antes del correo.
                LanguagePickerView { languageChosen = true }
            } else if !app.signedIn {
                LoginView()
            } else if app.needsUsername {
                UsernameView()
            } else {
                MainTabs()
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .overlay(alignment: .top) { NoticeBanner() }
        // Universal links: spotmybrew.com/u/…, /i/…, /cafeterias/<slug> (y ?checkin=<public_id>).
        .onOpenURL { app.handle(url: $0) }
        // Se vuelve a pedir al entrar y al pasar Face ID (vive en RootView, que no se desmonta).
        .task(id: app.sessionReady) { await app.refreshMe() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { app.sceneChanged(active: false) }
            if phase == .active {
                app.sceneChanged(active: true)
                // v9: refresca la lista de lugares cerca (como mucho cada 6 h).
                Task { await NearbyMonitor.shared.appBecameActive(signedIn: app.sessionReady) }
            }
        }
        .sheet(isPresented: Binding(
            get: { app.offerBiometrics && app.signedIn && !app.needsUsername && !app.locked },
            set: { if !$0 { app.offerBiometrics = false } }
        )) {
            BiometricOfferSheet()
                .environment(app)
                .presentationDetents([.height(460)])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
    }
}

struct MainTabs: View {
    @Environment(AppState.self) private var app
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var app = app
        ZStack {
            tabStack(.inicio, path: $app.inicioPath) { FeedView() }
            tabStack(.mapa, path: $app.mapaPath) { MapScreen() }
            tabStack(.explorar, path: $app.explorarPath) { ExploreView() }
            tabStack(.perfil, path: $app.perfilPath) { ProfileView(username: nil) }
        }
        .overlay(alignment: .bottom) {
            if !app.navHidden { FloatingNav().transition(.opacity) }
        }
        .ignoresSafeArea(.keyboard)
        .task(id: scenePhase) {
            // Al volver a la app consulta de inmediato y luego cada 60 s; en segundo plano no.
            guard scenePhase == .active else { return }
            await app.pollUnread()
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            // El socket del chat solo vive con la app al frente.
            if phase == .active { app.chat.start(api: app.api) } else if phase == .background { app.chat.stop() }
        }
        .sheet(item: $app.sharing) { checkin in
            ShareToChatSheet(checkin: checkin)
                .environment(app)
                .presentationDetents([.large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
        .sheet(item: $app.editingCheckin) { checkin in
            EditCheckinSheet(checkin: checkin)
                .environment(app)
                .presentationDetents([.large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
        .fullScreenCover(item: $app.storyViewer) { session in
            StoryPlayerView(session: session)
                .environment(app)
                .environment(\.locale, LanguageStore.shared.locale)
        }
        .fullScreenCover(isPresented: $app.composingStory) {
            StoryComposer()
                .environment(app)
                .environment(\.locale, LanguageStore.shared.locale)
        }
        .sheet(item: $app.reporting) { target in
            ReportSheet(target: target)
                .environment(app)
                .presentationDetents([.large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
        .sheet(item: $app.comments) { target in
            CommentsSheet(target: target)
                .environment(app)
                .presentationDetents([.medium, .large])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
        // Después de la oferta de Face ID (si la hubo): la pantalla previa al permiso de push.
        .sheet(isPresented: Binding(
            get: { app.pushPrompt && !app.offerBiometrics },
            set: { if !$0 { app.pushPrompt = false } }
        )) {
            PushPromptSheet()
                .environment(app)
                .presentationDetents([.height(500)])
                .presentationBackground(Theme.bg)
                .presentationCornerRadius(32)
        }
        .fullScreenCover(isPresented: $app.driving) {
            RouteScreen { app.driving = false }
                .environment(\.locale, LanguageStore.shared.locale)
                .tint(Theme.accent)
                .preferredColorScheme(.dark)
        }
        // La ruta también puede empezar en CarPlay: el iPhone la enseña si no hay otra pantalla encima.
        // `initial`: también si abres o desbloqueas la app con la ruta ya en marcha.
        .onChange(of: Navigator.shared.phase, initial: true) { _, phase in
            guard phase == .guiding, !app.rating, !app.composingStory, app.storyViewer == nil, app.sharing == nil,
                  app.comments == nil, app.reporting == nil, app.editingCheckin == nil, !app.pushPrompt else { return }
            app.driving = true
        }
        .fullScreenCover(isPresented: $app.rating) {
            NavigationStack(path: $app.calificarPath) {
                WhereView().appDestinations()
            }
            .environment(app)
            .tint(Theme.accent)
            .preferredColorScheme(.dark)
        }
    }

    /// Las cuatro pilas viven siempre para no perder el scroll al cambiar de pestaña.
    private func tabStack<Content: View>(_ tab: Tab, path: Binding<NavigationPath>, @ViewBuilder root: () -> Content) -> some View {
        let active = app.tab == tab
        return NavigationStack(path: path) { root().appDestinations() }
            .opacity(active ? 1 : 0)
            .allowsHitTesting(active)
            .accessibilityHidden(!active)
    }
}

/// Barra flotante: píldora de 72, a 16 de los lados y 24 del fondo.
struct FloatingNav: View {
    @Environment(AppState.self) private var app

    var body: some View {
        HStack(spacing: 0) {
            item(.inicio, L("Inicio"), .home)
            item(.mapa, L("Mapa"), .map)
            Button { app.startRating() } label: {
                Icon(name: .plus, size: 26, lineWidth: 2.6)
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 56, height: 56)
                    .background(Theme.accent, in: Circle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 4)
            .accessibilityLabel("Calificar")
            item(.explorar, L("Explorar"), .compass)
            item(.perfil, L("Perfil"), .person)
        }
        .padding(.horizontal, 8)
        .frame(height: 72)
        .background(Theme.card, in: Capsule())
        .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
        .ignoresSafeArea(edges: .bottom)
    }

    private func item(_ tab: Tab, _ label: String, _ icon: IconName) -> some View {
        let on = app.tab == tab
        return Button { app.select(tab) } label: {
            VStack(spacing: 3) {
                Icon(name: icon, size: 24)
                Text(label).font(.custom(on ? "Inter-Bold" : "Inter-SemiBold", fixedSize: 11))
            }
            .foregroundStyle(on ? Theme.accent : Theme.muted)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
