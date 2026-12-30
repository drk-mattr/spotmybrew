import SwiftUI
import UIKit

// MARK: - Estrellas

/// Estrellas de solo lectura. Piso: 4.6 → 4 encendidas.
struct StarsView: View {
    let value: Double?
    var size: CGFloat = 18

    var body: some View {
        let lit = Format.litStars(value)
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { i in
                StarShape()
                    .fill(i < lit ? Theme.star : Theme.starOff)
                    .frame(width: size * 0.9, height: size * 0.9)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(Format.rating(value)) de 5 estrellas")
    }
}

/// 5 estrellas en cuadros de 60×60: tocar o arrastrar, con medias estrellas.
struct StarPicker: View {
    @Binding var value: Double
    var box: CGFloat = 60
    var spacing: CGFloat = 4

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(1...5, id: \.self) { n in
                let fill = max(0, min(1, value - Double(n - 1)))
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(fill > 0 ? Theme.starBoxOn : Theme.starBoxOff)
                    ZStack {
                        StarShape().fill(Theme.starOff)
                        StarShape().fill(Theme.star)
                            .mask(alignment: .leading) {
                                GeometryReader { g in Rectangle().frame(width: g.size.width * fill) }
                            }
                    }
                    .frame(width: box * 0.5, height: box * 0.5)
                }
                .frame(width: box, height: box)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0).onChanged { g in
                let width = box * 5 + spacing * 4
                let raw = g.location.x / width * 5
                let half = (raw * 2).rounded(.up) / 2
                let next = min(5, max(0.5, half))
                if next != value {
                    value = next
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
            }
        )
        .accessibilityElement()
        .accessibilityLabel("Calificación")
        .accessibilityValue(value > 0 ? "\(Format.rating(value)) de 5" : "Sin calificar")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(5, value + 0.5)
            case .decrement: value = max(0.5, value - 0.5)
            @unknown default: break
            }
        }
    }
}

// MARK: - Avatares

struct AvatarView: View {
    enum Style { case friend, me }

    let name: String?
    let url: URL?
    var size: CGFloat = 34
    var style: Style = .friend

    var body: some View {
        ZStack {
            Circle().fill(style == .me ? Theme.accent : Theme.avatarBg)
            if let url {
                AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Color.clear }
                    .clipShape(Circle())
            } else if style == .me {
                Text(Format.initial(name))
                    .font(AppFont.display(size > 50 ? size * 0.447 : size * 0.41))
                    .foregroundStyle(Theme.onAccent)
            } else {
                Text(Format.initials(name))
                    .font(.custom("Inter-Bold", fixedSize: 13))
                    .foregroundStyle(Theme.avatarInk)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Controles

/// Toggle en píldora (Amigos/Cerca, Top/Cerca de ti).
struct PillToggle<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.0) { value, label in
                let on = value == selection
                Button {
                    selection = value
                } label: {
                    Text(label)
                        .font(AppFont.text(15, .semibold))
                        .foregroundStyle(on ? Theme.onAccent : Theme.muted)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(on ? Theme.accent : .clear, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// Botón redondo de 44 con ícono (cerrar, regresar).
struct CircleIconButton: View {
    let icon: IconName
    let label: String
    var background: Color = Theme.card
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Icon(name: icon, size: 20, lineWidth: 2.2)
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .background(background, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Encabezado de los pasos del flujo de calificar: botón · "PASO N DE 2" · hueco.
struct StepHeader: View {
    let step: Int
    let icon: IconName
    let label: String
    let action: () -> Void

    var body: some View {
        HStack {
            CircleIconButton(icon: icon, label: label, action: action)
            Spacer()
            Text("PASO \(step) DE 2").eyebrow().foregroundStyle(Theme.muted)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
    }
}

/// Etiqueta de sección: "LO QUE DICE LA GENTE", "TU HISTORIAL".
struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text).eyebrow().foregroundStyle(Theme.muted)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Foto con placeholder #2B1C12 mientras no hay imagen. Sin foto y con `kind`, la taza o el tarro al centro.
struct PhotoBlock: View {
    let url: URL?
    var kind: PlaceKind?
    var iconSize: CGFloat = 56

    var body: some View {
        Theme.photo
            .overlay {
                if let url {
                    AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Color.clear }
                } else if let kind {
                    KindIcon(kind: kind, size: iconSize, lineWidth: 1.6)
                        .foregroundStyle(kind.color.opacity(0.85))
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}

/// Calificación en amarillo (Bricolage 800).
struct RatingNumber: View {
    let value: Double?
    var size: CGFloat = 20

    var body: some View {
        Text(Format.rating(value))
            .font(AppFont.display(size))
            .foregroundStyle(Theme.star)
            .accessibilityLabel("\(Format.rating(value)) estrellas")
    }
}

/// Badge "NUEVA" para lugares sin calificaciones.
struct NewBadge: View {
    var body: some View {
        Text("NUEVA")
            .font(AppFont.text(12, .bold))
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Theme.star, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// Fila de lugar: nombre, metadatos (con el ícono del tipo) y calificación (o NUEVA).
struct CafeListRow: View {
    let name: String
    let subtitle: String
    let rating: Double?
    var isNew = false
    var ratingSize: CGFloat = 18
    var kind: PlaceKind?
    /// Algo a la derecha de la calificación (el corazón en el historial).
    var accessory: AnyView?

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(AppFont.text(16, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                if !subtitle.isEmpty || kind != nil {
                    HStack(spacing: 5) {
                        if let kind {
                            KindIcon(kind: kind, size: 14, lineWidth: 2.4).foregroundStyle(kind.color)
                                .accessibilityLabel(kind.label)
                        }
                        Text(subtitle).font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if isNew {
                NewBadge()
            } else if let rating {
                RatingNumber(value: rating, size: ratingSize)
            }
            if let accessory { accessory.padding(.trailing, -10) }
        }
        .rowStyle()
        .contentShape(Rectangle())
    }
}

/// Fila del ranking con cuadro de 56 y el número en el color del tipo.
struct RankRow: View {
    let rank: Int
    let name: String
    let subtitle: String
    let rating: Double?
    var kind: PlaceKind = .coffee

    var body: some View {
        HStack(spacing: 14) {
            Text("\(rank)")
                .font(AppFont.display(22))
                .foregroundStyle(kind.color)
                .frame(width: 56, height: 56)
                .background(Theme.photo, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(AppFont.text(16, .bold)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(subtitle).font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RatingNumber(value: rating, size: 20)
        }
        .padding(.leading, 10).padding(.trailing, 16).padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Feed

/// Tarjeta del feed (Inicio y "Posts" del perfil), en bloques que no se aprietan en una fila:
/// quién y cuándo · lugar (hasta 2 líneas) con bebida y calificación · nota · foto · like.
/// Toda la parte del lugar abre el lugar; el @usuario abre su perfil.
/// Repost: en Inicio (y donde no se diga otra cosa) "↻ @ana reposteó" va dentro de la tarjeta, arriba (como
/// antes de 1.5.0, decisión del dueño); en "Posts" del perfil va arriba, fuera de la tarjeta (`repostAbove`).
struct CheckinCard: View {
    @Environment(AppState.self) private var app
    let checkin: Checkin
    /// Solo en el perfil: la línea del repost va fuera, arriba de la tarjeta (con "Reposteaste" si es tuyo).
    var repostAbove = false

    var body: some View {
        if repostAbove, let by = checkin.repostedBy {
            VStack(alignment: .leading, spacing: 8) {
                RepostBanner(user: by).padding(.horizontal, 6)
                card
            }
        } else {
            card
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !repostAbove, let by = checkin.repostedBy { RepostBanner(user: by, classic: true).padding(.bottom, -4) }
            header
            NavigationLink(value: Route.cafe(checkin.cafe.id)) { place }
                .buttonStyle(.plain)
                .accessibilityHint("Abre el lugar")
            actions
                .padding(.leading, -10).padding(.vertical, -6)
        }
        .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    /// like · comentar (si el autor los habilitó o ya hay) · repost (no en lo tuyo).
    private var actions: some View {
        HStack(spacing: 4) {
            LikeButton(checkin: checkin, size: 20)
            if checkin.showsComments || app.social.commentCount(checkin) > 0 { CommentButton(checkin: checkin) }
            if app.signedIn && !app.isMine(checkin) && checkin.repostsCount != nil { RepostButton(checkin: checkin) }
            if app.signedIn { SendToChatButton(checkin: checkin) }
            Spacer(minLength: 0)
        }
    }

    /// Foto/inicial + @usuario (una línea) + "· hace 4 h", y ⋯ a la derecha. Si no cabe todo en una línea
    /// (usuario largo o texto grande), el badge y el tiempo bajan a una segunda línea en vez de cortar el @usuario.
    private var header: some View {
        HStack(spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { author; meta(dot: true) }
                VStack(alignment: .leading, spacing: 2) {
                    author
                    meta(dot: false).padding(.leading, 38)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            CheckinMenu(checkin: checkin, size: 32)
                .padding(.trailing, -6)
        }
        .frame(minHeight: 32)
    }

    private func meta(dot: Bool) -> some View {
        HStack(spacing: 6) {
            if checkin.byOwner == true { OwnerBadge() }
            Text((dot ? "· " : "") + Format.shortAgo(checkin.createdAt))
                .font(AppFont.text(13))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .fixedSize()
            if checkin.editedAt != nil { EditedLabel() }
        }
    }

    @ViewBuilder private var author: some View {
        let label = HStack(spacing: 8) {
            AvatarView(name: checkin.user.displayName ?? checkin.user.username, url: checkin.user.avatarUrl, size: 30)
            Text(checkin.user.username.map { "@\($0)" } ?? L("Alguien"))
                .font(AppFont.text(14, .bold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        if let username = checkin.user.username {
            NavigationLink(value: Route.user(username)) { label }
                .buttonStyle(.plain)
                .accessibilityHint("Abre su perfil")
        } else {
            label
        }
    }

    /// Lugar en display a todo lo ancho, tipo + bebida, calificación grande; luego nota y foto.
    private var place: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(checkin.cafe.name)
                        .font(AppFont.displayScaled(21))
                        .tracking(-0.3)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        KindIcon(kind: checkin.cafe.kind, size: 15, lineWidth: 2.4)
                            .foregroundStyle(checkin.cafe.kind.color)
                            .accessibilityLabel(checkin.cafe.kind.label)
                        Text(checkin.drink ?? checkin.cafe.kind.label)
                            .font(AppFont.text(14, .semibold))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ratingPill
            }
            if let note = checkin.note, !note.isEmpty {
                TranslatableText(text: note, mentions: checkin.mentions, enabled: !app.isMine(checkin)) {
                    $0.font(AppFont.text(15))
                        .lineSpacing(15 * 0.2)
                        .foregroundStyle(Theme.body)
                        .lineLimit(4)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !checkin.allPhotoUrls.isEmpty { PhotoStrip(urls: checkin.allPhotoUrls) }
        }
        .contentShape(Rectangle())
    }

    private var ratingPill: some View {
        HStack(spacing: 4) {
            Text("★").font(AppFont.displayScaled(15))
            Text(Format.rating(checkin.rating)).font(AppFont.displayScaled(20))
        }
        .foregroundStyle(Theme.star)
        .padding(.horizontal, 12).frame(minHeight: 38)
        .background(Theme.starBoxOn, in: Capsule())
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Format.rating(checkin.rating)) estrellas")
    }
}

/// Reseña compacta en la pantalla del lugar.
struct ReviewRow: View {
    @Environment(AppState.self) private var app
    let checkin: Checkin
    /// El dueño verificado del lugar: su calificación lleva el badge "Dueño".
    var ownerId: Int?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AvatarView(name: checkin.user.displayName ?? checkin.user.username, url: checkin.user.avatarUrl, size: 36)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    if let username = checkin.user.username {
                        NavigationLink(value: Route.user(username)) {
                            Text("@\(username)").font(AppFont.text(14, .bold)).foregroundStyle(Theme.ink)
                        }
                        .buttonStyle(.plain)
                    }
                    if checkin.byOwner == true || (ownerId != nil && ownerId == checkin.user.id) { OwnerBadge() }
                    Text("★ \(Format.rating(checkin.rating))").font(AppFont.text(14, .bold)).foregroundStyle(Theme.star)
                    if let drink = checkin.drink {
                        Text("· \(drink)").font(AppFont.text(14)).foregroundStyle(Theme.muted)
                    }
                }
                if let note = checkin.note {
                    TranslatableText(text: note, mentions: checkin.mentions, enabled: !app.isMine(checkin)) {
                        $0.font(AppFont.text(14)).lineSpacing(14 * 0.15).foregroundStyle(Theme.body)
                    }
                }
                LikeButton(checkin: checkin, size: 15)
                    .padding(.leading, -9).padding(.vertical, -6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            CheckinMenu(checkin: checkin, size: 28)
                .foregroundStyle(Theme.muted)
                .padding(.top, -4)
        }
    }
}

/// Fotos de una calificación en la tarjeta: una sola, o varias que se deslizan con "1/3" en la esquina.
struct PhotoStrip: View {
    let urls: [URL]
    @State private var current: Int?

    var body: some View {
        Group {
            if urls.count == 1 {
                PhotoBlock(url: urls[0]).frame(maxWidth: .infinity)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 0) {
                        ForEach(Array(urls.enumerated()), id: \.offset) { index, url in
                            PhotoBlock(url: url).containerRelativeFrame(.horizontal).id(index)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $current)
                .overlay(alignment: .topTrailing) {
                    Text(verbatim: "\((current ?? 0) + 1)/\(urls.count)")
                        .font(AppFont.text(12, .bold)).monospacedDigit().foregroundStyle(Theme.ink)
                        .padding(.horizontal, 10).frame(height: 26)
                        .background(Theme.bg.opacity(0.75), in: Capsule())
                        .padding(10)
                }
            }
        }
        .frame(height: 210)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// "· editado" junto a la hora de un comentario o una calificación.
struct EditedLabel: View {
    var body: some View {
        Text("· editado").font(AppFont.text(12)).foregroundStyle(Theme.faint).lineLimit(1).fixedSize()
    }
}

/// Badge chico "Dueño" junto al @usuario del dueño verificado.
struct OwnerBadge: View {
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "checkmark.seal.fill").font(.system(size: 10, weight: .bold))
            Text("Dueño").font(AppFont.text(11, .bold))
        }
        .foregroundStyle(Theme.onAccent)
        .padding(.horizontal, 6).padding(.vertical, 2)
        .background(Theme.star, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .fixedSize()
        .accessibilityLabel("Dueño del lugar")
    }
}

// MARK: - Navegación

/// Qué calificación abrir y cómo: `comments` baja a sus comentarios; `fallbackCafe` es el lugar que se abre
/// si el API todavía no tiene `GET /v1/checkins/:id` (como antes de 1.3: el lugar del aviso).
struct CheckinLink: Hashable {
    let id: Int
    var comments = false
    var fallbackCafe: Int?
}

enum Route: Hashable {
    case cafe(Int)
    case checkin(CheckinLink)
    case user(String)
    case rate(RateTarget)
    case done(DoneInfo)
    case search
    case addPlace
    case notifications
    case people(String)
    case follows(String, FollowList)
    case likes(Int)
    case admin
    case adminSection(AdminSection)
    case settings
    /// v7: Mensajes (bandeja), una conversación, su info y "Nuevo mensaje".
    case inbox
    case conversation(Int)
    case chatInfo(Int)
    case newConversation
    /// Tus stories pasadas (solo tú las ves).
    case storyArchive
    /// v8: "Encuentra gente para seguir" (todas las sugerencias).
    case suggestions
    /// v10: solicitudes para seguirte y cuentas que bloqueaste.
    case followRequests
    case blockedAccounts
}

/// La pantalla de cada `Route`. Cada una abre los links de @menciones en su propio stack.
struct RouteView: View {
    let route: Route

    var body: some View {
        Group {
            switch route {
            case .cafe(let id): CafeView(cafeId: id)
            case .checkin(let link): CheckinDetailView(link: link)
            case .user(let username): ProfileView(username: username)
            case .rate(let target): RateView(target: target)
            case .done(let info): DoneView(info: info)
            case .search: SearchView()
            case .addPlace: AddPlaceView()
            case .notifications: NotificationsView()
            case .people(let q): PeopleSearchView(initial: q)
            case .follows(let username, let list): FollowListView(username: username, list: list)
            case .likes(let id): LikesListView(checkinId: id)
            case .admin: AdminView()
            case .adminSection(let section): AdminSectionView(section: section)
            case .settings: SettingsView()
            case .inbox: InboxView()
            case .conversation(let id): ChatView(conversationId: id)
            case .chatInfo(let id): ChatInfoView(conversationId: id)
            case .newConversation: NewConversationView()
            case .storyArchive: StoryArchiveView()
            case .suggestions: SuggestionsListView()
            case .followRequests: FollowRequestsView()
            case .blockedAccounts: BlockedAccountsView()
            }
        }
        .modifier(MentionLinks())
        .toolbar(.hidden, for: .navigationBar)
    }
}

extension View {
    /// Destinos comunes a todos los NavigationStack. Sin barra del sistema: cada pantalla trae su encabezado.
    func appDestinations() -> some View {
        navigationDestination(for: Route.self) { RouteView(route: $0) }
            .modifier(MentionLinks())
            .toolbar(.hidden, for: .navigationBar)
    }

    func screenBackground() -> some View {
        scrollContentBackground(.hidden).background(Theme.bg.ignoresSafeArea())
    }
}

/// Con la barra oculta, UIKit apaga el gesto de regresar deslizando. Lo volvemos a prender.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
