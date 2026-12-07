import SwiftUI

/// Campana con el número de avisos sin leer. Abre "Avisos".
struct BellButton: View {
    @Environment(AppState.self) private var app

    var body: some View {
        NavigationLink(value: Route.notifications) {
            Image(systemName: "bell")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .background(Theme.card, in: Circle())
                .overlay(alignment: .topTrailing) {
                    if let badge = Badge.text(app.unreadCount) {
                        Text(badge)
                            .font(AppFont.text(11, .heavy))
                            .foregroundStyle(Theme.onAccent)
                            .padding(.horizontal, 5)
                            .frame(minWidth: 20, minHeight: 20)
                            .background(Theme.accent, in: Capsule())
                            .overlay(Capsule().stroke(Theme.bg, lineWidth: 2))
                            .offset(x: 4, y: -3)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(app.unreadCount > 0 ? "Avisos, \(app.unreadCount) sin leer" : "Avisos")
    }
}

/// "Seguir" (naranja) / "Siguiendo" (contorno) / v10 "Solicitado" (contorno; tocarlo cancela la solicitud).
/// Dejar de seguir pide confirmación. `followBack` cambia "Seguir" por "Seguir también" (avisos, o si esa
/// persona ya te sigue).
struct FollowButton: View {
    @Environment(AppState.self) private var app
    let user: User
    var followBack = false
    var compact = false
    /// Ocupa todo el ancho disponible (acciones del perfil).
    var fill = false
    @State private var confirming = false

    var body: some View {
        let state = FollowButtonState(status: app.social.status(user), followBack: followBack || user.followsYou == true)
        Button {
            switch state {
            case .following: confirming = true
            case .requested: Task { await app.setFollowing(user, false) }
            case .follow, .followBack: Task { await app.setFollowing(user, true) }
            }
        } label: {
            Text(state.title)
                .font(AppFont.text(compact ? 13 : 14, .bold))
                .foregroundStyle(state.filled ? Theme.onAccent : Theme.ink)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, compact ? 12 : 16)
                .frame(maxWidth: fill ? .infinity : nil, minHeight: compact ? 34 : 40)
                .background(state.filled ? Theme.accent : Color.clear, in: Capsule())
                .overlay(Capsule().stroke(state.filled ? .clear : Theme.line, lineWidth: 1.5))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: state)
        .accessibilityHint(state == .requested ? L("Toca para cancelar la solicitud") : "")
        .confirmationDialog("¿Dejar de seguir a \(user.handle)?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Dejar de seguir", role: .destructive) { Task { await app.setFollowing(user, false) } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            if user.isPrivate { Text("Es una cuenta privada: para volver a ver sus posts tendrás que mandar otra solicitud.") }
        }
    }
}

/// v10: candado junto al nombre de una cuenta privada.
struct PrivateBadge: View {
    var size: CGFloat = 11

    var body: some View {
        Image(systemName: "lock.fill")
            .font(.system(size: size, weight: .bold))
            .foregroundStyle(Theme.muted)
            .accessibilityLabel(Text("Cuenta privada"))
    }
}

/// Badge chico "Te sigue".
struct FollowsYouBadge: View {
    var body: some View {
        Text("Te sigue")
            .font(AppFont.text(11, .bold))
            .foregroundStyle(Theme.muted)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(Theme.line, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

/// Encabezado de pantalla empujada: regresar, título y algo a la derecha.
struct ScreenHeader<Trailing: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    var subtitle: String?
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            CircleIconButton(icon: .back, label: L("Regresar")) { dismiss() }
            VStack(alignment: .leading, spacing: 0) {
                Text(title).display(26, tracking: -0.03, lineHeight: 1.05)
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle).font(AppFont.text(13)).foregroundStyle(Theme.muted).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}
