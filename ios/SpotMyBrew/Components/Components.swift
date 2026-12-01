import SwiftUI

struct StarsView: View {
    let value: Double?
    var size: CGFloat = 18

    var body: some View {
        let full = Int((value ?? 0).rounded())
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { i in
                Image(systemName: "star.fill")
                    .font(.system(size: size))
                    .foregroundStyle(i < full ? Theme.star : Theme.starOff)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(Format.rating(value)) de 5 estrellas")
    }
}

/// 5 estrellas grandes: tocar o arrastrar, con medias estrellas.
struct StarPicker: View {
    @Binding var value: Double
    private let size: CGFloat = 52

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                ForEach(1...5, id: \.self) { n in
                    let fill = max(0, min(1, value - Double(n - 1)))
                    ZStack(alignment: .leading) {
                        Image(systemName: "star.fill").foregroundStyle(Theme.starOff)
                        Image(systemName: "star.fill").foregroundStyle(Theme.star)
                            .mask(alignment: .leading) {
                                Rectangle().frame(width: size * fill)
                            }
                    }
                    .font(.system(size: size - 6))
                    .frame(width: geo.size.width / 5, height: size)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { g in
                    let raw = g.location.x / geo.size.width * 5
                    let half = (raw * 2).rounded(.up) / 2
                    let next = min(5, max(0.5, half))
                    if next != value {
                        value = next
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                }
            )
        }
        .frame(width: size * 5, height: size)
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

struct AvatarView: View {
    let name: String?
    let url: URL?
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            Circle().fill(size > 50 ? Theme.accent : Color(red: 0.953, green: 0.851, blue: 0.776))
            if let url {
                AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Color.clear }
                    .clipShape(Circle())
            } else {
                Text(Format.initials(name))
                    .font(.system(size: size * 0.36, weight: .bold))
                    .foregroundStyle(size > 50 ? Theme.onAccent : Color(red: 0.478, green: 0.188, blue: 0.047))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct CheckinCard: View {
    let checkin: Checkin
    var showCafe = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                AvatarView(name: checkin.user.displayName ?? checkin.user.username, url: checkin.user.avatarUrl)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        if let username = checkin.user.username {
                            NavigationLink(value: Route.user(username)) {
                                Text("@\(username)").fontWeight(.bold).foregroundStyle(Theme.ink)
                            }
                        }
                        if showCafe {
                            Text("calificó").foregroundStyle(Theme.ink)
                            NavigationLink(value: Route.cafe(checkin.cafe.id)) {
                                Text(checkin.cafe.name).fontWeight(.semibold).foregroundStyle(Theme.accent).lineLimit(1)
                            }
                        }
                    }
                    .font(.system(size: 15))
                    Text([Format.timeAgo(checkin.createdAt), checkin.drink].compactMap { $0 }.joined(separator: " · "))
                        .font(.footnote).foregroundStyle(Theme.muted)
                }
            }
            HStack(spacing: 8) {
                StarsView(value: checkin.rating, size: 18)
                Text(Format.rating(checkin.rating)).fontWeight(.semibold)
            }
            if let url = checkin.photoUrl {
                AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Theme.tint }
                    .frame(maxWidth: .infinity, minHeight: 200, maxHeight: 280)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            if let note = checkin.note {
                Text(note).font(.system(size: 15))
            }
        }
        .cardStyle()
    }
}

struct CafeRow: View {
    let name: String
    let subtitle: String
    let rating: Double?
    var rank: Int?
    var featured = false

    var body: some View {
        HStack(spacing: 14) {
            if let rank {
                Text("\(rank)").font(Theme.display(22)).foregroundStyle(Theme.accent).frame(width: 28)
            }
            VStack(alignment: .leading, spacing: 3) {
                if featured {
                    Text("MÁS CERCANA").font(.caption.bold()).foregroundStyle(Theme.accent)
                }
                Text(name).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.ink)
                Text(subtitle).font(.footnote).foregroundStyle(Theme.muted)
            }
            Spacer()
            if let rating {
                Label(Format.rating(rating), systemImage: "star.fill")
                    .labelStyle(StarLabelStyle())
            } else {
                Image(systemName: "chevron.right").foregroundStyle(Theme.muted)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(featured ? Theme.accent : Theme.line, lineWidth: featured ? 2 : 1))
    }
}

struct StarLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.foregroundStyle(Theme.star)
            configuration.title.fontWeight(.bold).foregroundStyle(Theme.ink)
        }
    }
}

enum Route: Hashable {
    case cafe(Int)
    case user(String)
    case rate(RateTarget)
    case done(cafeId: Int, count: Int)
}

extension View {
    /// Destinos comunes a todos los NavigationStack.
    func appDestinations() -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .cafe(let id): CafeView(cafeId: id)
            case .user(let username): ProfileView(username: username)
            case .rate(let target): RateView(target: target)
            case .done(let cafeId, let count): DoneView(cafeId: cafeId, count: count)
            }
        }
    }

    func screenBackground() -> some View {
        scrollContentBackground(.hidden).background(Theme.bg)
    }
}
