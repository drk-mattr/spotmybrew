import PhotosUI
import SwiftUI
import UIKit

/// Foto de perfil en "Editar perfil": tocarla abre Tomar foto / Elegir de fototeca / Quitar foto.
/// Sube a R2 (igual que las fotos de check-in) y guarda con PATCH /v1/me.
struct AvatarEditor: View {
    @Environment(AppState.self) private var app
    var onChanged: () async -> Void = {}

    @State private var choosing = false
    @State private var camera = false
    @State private var library = false
    @State private var item: PhotosPickerItem?
    @State private var preview: UIImage?
    @State private var progress: Double?
    @State private var busy = false
    @State private var error: String?
    private let hasCamera = UIImagePickerController.isSourceTypeAvailable(.camera)

    var body: some View {
        VStack(spacing: 10) {
            Button { choosing = true } label: {
                ZStack {
                    if let preview {
                        Image(uiImage: preview).resizable().scaledToFill()
                            .frame(width: 104, height: 104).clipShape(Circle())
                    } else {
                        AvatarView(name: app.displayName ?? app.username, url: app.avatarUrl, size: 104, style: .me)
                    }
                    if busy {
                        Circle().fill(Theme.bg.opacity(0.55)).frame(width: 104, height: 104)
                        ProgressView(value: progress ?? 0).progressViewStyle(.circular).tint(Theme.ink)
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.onAccent)
                        .frame(width: 34, height: 34)
                        .background(Theme.accent, in: Circle())
                        .overlay(Circle().stroke(Theme.bg, lineWidth: 3))
                }
            }
            .buttonStyle(.plain)
            .disabled(busy)
            .accessibilityLabel("Foto de perfil")
            .accessibilityHint("Cambiar o quitar la foto")

            Text(busy ? L("Subiendo…") : L("Cambiar foto"))
                .font(AppFont.text(14, .semibold)).foregroundStyle(busy ? Theme.muted : Theme.accent)
                .onTapGesture { if !busy { choosing = true } }
            if let error {
                Text(error).font(AppFont.text(13)).foregroundStyle(Theme.danger).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .confirmationDialog("Foto de perfil", isPresented: $choosing, titleVisibility: .visible) {
            if hasCamera { Button("Tomar foto") { camera = true } }
            Button("Elegir de fototeca") { library = true }
            if app.avatarUrl != nil {
                Button("Quitar foto", role: .destructive) { Task { await save(nil) } }
            }
            Button("Cancelar", role: .cancel) {}
        }
        .photosPicker(isPresented: $library, selection: $item, matching: .images, preferredItemEncoding: .compatible)
        .onChange(of: item) { _, picked in
            guard let picked else { return }
            item = nil
            Task {
                guard let raw = try? await picked.loadTransferable(type: Data.self), let image = UIImage(data: raw) else {
                    error = L("No pudimos abrir esa foto. Prueba con otra.")
                    return
                }
                await save(image)
            }
        }
        .fullScreenCover(isPresented: $camera) {
            CameraPicker { image in Task { await save(image) } }
                .ignoresSafeArea()
        }
    }

    /// Con imagen: recorta, sube y guarda. Sin imagen: quita la foto.
    private func save(_ image: UIImage?) async {
        busy = true
        error = nil
        progress = 0
        preview = image
        defer { busy = false; progress = nil }
        do {
            var signedId: String?
            if let image {
                guard let jpeg = await Task.detached(priority: .userInitiated, operation: { PhotoPrep.avatarJpeg(from: image) }).value else {
                    throw APIError(status: 0, message: L("No pudimos leer esa foto. Prueba con otra."))
                }
                signedId = try await app.api.upload(jpeg: jpeg) { value in
                    Task { @MainActor in progress = value }
                }
            }
            let me = try await app.api.setAvatar(signedId)
            app.apply(me)
            // Si el API viejo no regresa avatar_url, nos quedamos con lo que sabemos.
            if me.avatarUrl == nil, image != nil { preview = image } else { preview = nil }
            app.publishes += 1
            await onChanged()
            app.notice = image == nil ? L("Quitaste tu foto de perfil.") : L("Listo, tu foto de perfil cambió.")
        } catch let err as APIError where err.status == 503 {
            preview = nil
            error = L("Las fotos no están disponibles en este momento. Intenta más tarde.")
        } catch {
            preview = nil
            self.error = (error as? APIError)?.message ?? L("No se pudo subir la foto. Revisa tu conexión e intenta de nuevo.")
        }
    }
}
