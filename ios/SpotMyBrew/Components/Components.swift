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

/// Tarjeta del feed: grande con foto o compacta sin foto.
struct CheckinCard: View {
    let checkin: Checkin

    var body: some View {
        if checkin.photoUrl != nil { photoCard } else { compactCard }
    }

    private var photoCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            PhotoBlock(url: checkin.photoUrl)
                .frame(height: 230)
                .overlay(alignment: .topLeading) {
                    HStack(spacing: 6) {
                        Text("★")
                        Text(Format.rating(checkin.rating))
                    }
                    .font(AppFont.display(16))
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 14).frame(height: 36)
                    .background(Theme.accent, in: Capsule())
                    .padding(16)
                    .accessibilityLabel("\(Format.rating(checkin.rating)) estrellas")
                }
                .overlay(alignment: .topTrailing) {
                    CheckinMenu(checkin: checkin, background: Theme.bg.opacity(0.75), size: 36)
                        .padding(16)
                }
                .overlay(alignment: .bottomLeading) {
                    if let drink = checkin.drink {
                        Text(drink)
                            .font(AppFont.text(13, .semibold))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 12).frame(height: 30)
                            .background(Theme.bg, in: Capsule())
                            .padding(16)
                    }
                }
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    userAvatar(size: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        headline(underline: true)
                        Text(Format.timeAgo(checkin.createdAt)).font(AppFont.text(12)).foregroundStyle(Theme.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    LikeButton(checkin: checkin, size: 20)
                        .padding(.trailing, -10)
                }
                if let note = checkin.note {
                    Text(note).font(AppFont.text(15)).lineSpacing(15 * 0.2).foregroundStyle(Theme.body)
                }
            }
            .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 18)
        }
        .cardStyle()
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var compactCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                tile
                VStack(alignment: .leading, spacing: 3) {
                    headline(underline: false)
                    Text(Format.dot(checkin.drink, Format.timeAgo(checkin.createdAt)))
                        .font(AppFont.text(13)).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 0) {
                    RatingNumber(value: checkin.rating, size: 22)
                    LikeButton(checkin: checkin, size: 16)
                        .padding(.trailing, -10)
                }
                .padding(.bottom, -14)
                CheckinMenu(checkin: checkin)
                    .padding(.trailing, -8)
            }
            if let note = checkin.note {
                Text(note).font(AppFont.text(15)).lineSpacing(15 * 0.2).foregroundStyle(Theme.body)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 16)
        .cardStyle()
    }

    /// Cuadro de la tarjeta sin foto: tarro para cerveza, vaso para cold brew, taza para lo demás.
    private var tile: some View {
        let beer = checkin.cafe.kind == .beer
        let cold = !beer && checkin.drink?.localizedCaseInsensitiveContains("cold") == true
        return Icon(name: beer ? .beer : cold ? .glass : .coffee, size: 34, lineWidth: 1.8)
            .foregroundStyle(beer ? Color(hex: 0xF2C27A) : cold ? Color(hex: 0x9FC3D9) : Theme.avatarBg)
            .frame(width: 64, height: 64)
            .background(beer ? Color(hex: 0x2E2210) : cold ? Color(hex: 0x26313A) : Theme.photo, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func userAvatar(size: CGFloat) -> some View {
        AvatarView(name: checkin.user.displayName ?? checkin.user.username, url: checkin.user.avatarUrl, size: size)
    }

    /// "@ana en Tostador Norte": usuario y lugar son links.
    private func headline(underline: Bool) -> some View {
        HStack(spacing: 0) {
            if let username = checkin.user.username {
                NavigationLink(value: Route.user(username)) {
                    Text("@\(username)").font(AppFont.text(15, .bold)).foregroundStyle(Theme.ink)
                }
                .buttonStyle(.plain)
            } else {
                Text("Alguien").font(AppFont.text(15, .bold))
            }
            if checkin.byOwner == true { OwnerBadge().padding(.leading, 5) }
            Text(" en ").font(AppFont.text(15)).foregroundStyle(Theme.ink)
            NavigationLink(value: Route.cafe(checkin.cafe.id)) {
                Text(checkin.cafe.name)
                    .font(AppFont.text(15, .bold))
                    .foregroundStyle(Theme.ink)
                    .underline(underline, color: Theme.accent)
                    .baselineOffset(0)
                    .lineLimit(1)
            }
            .buttonStyle(.plain)
        }
    }
}

/// Reseña compacta en la pantalla del lugar.
struct ReviewRow: View {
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
                    Text(note).font(AppFont.text(14)).lineSpacing(14 * 0.15).foregroundStyle(Theme.body)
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

enum Route: Hashable {
    case cafe(Int)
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
}

extension View {
    /// Destinos comunes a todos los NavigationStack. Sin barra del sistema: cada pantalla trae su encabezado.
    func appDestinations() -> some View {
        navigationDestination(for: Route.self) { route in
            Group {
                switch route {
                case .cafe(let id): CafeView(cafeId: id)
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
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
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
