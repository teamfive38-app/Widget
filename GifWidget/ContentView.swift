import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import WidgetKit

struct ContentView: View {
    @State private var preview: UIImage? = GifStore.loadAnimatedImage()
    @State private var photoItem: PhotosPickerItem?
    @State private var showImporter = false
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                previewCard

                HStack(spacing: 16) {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label("Photos", systemImage: "photo.on.rectangle")
                    }
                    Button { showImporter = true } label: {
                        Label("Fichiers", systemImage: "folder")
                    }
                    if preview != nil {
                        Button(role: .destructive, action: clear) {
                            Label("Supprimer", systemImage: "trash")
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(isLoading)

                Text("Ajoute ensuite le widget « GIF Widget » depuis l'écran d'accueil (appui long → +).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(40)
            .frame(maxWidth: 700)
            .navigationTitle("GIF Widget")
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task { await importFromPhotos(item) }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.gif]) { result in
            importFromFiles(result)
        }
        .alert("Erreur", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var previewCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24).fill(.quaternary)
            if isLoading {
                ProgressView()
            } else if let preview {
                AnimatedImageView(image: preview).padding(12)
            } else {
                ContentUnavailableView("Aucun GIF", systemImage: "photo",
                                       description: Text("Choisis un GIF dans Photos ou Fichiers."))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 420)
    }

    // MARK: - Import

    private func importFromPhotos(_ item: PhotosPickerItem) async {
        isLoading = true
        defer { isLoading = false; photoItem = nil }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw GifError.invalidData
            }
            try await store(data)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func importFromFiles(_ result: Result<URL, Error>) {
        Task {
            isLoading = true
            defer { isLoading = false }
            do {
                let url = try result.get()
                // Fichier hors sandbox : accès temporaire obligatoire
                let granted = url.startAccessingSecurityScopedResource()
                defer { if granted { url.stopAccessingSecurityScopedResource() } }
                try await store(Data(contentsOf: url))
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// Découpage hors thread principal, puis rafraîchissement du widget.
    private func store(_ data: Data) async throws {
        try await Task.detached(priority: .userInitiated) {
            try GifStore.save(gifData: data)
        }.value
        preview = GifStore.loadAnimatedImage()
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func clear() {
        GifStore.clear()
        preview = nil
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// UIImageView pour jouer le GIF (SwiftUI Image n'anime pas).
struct AnimatedImageView: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.contentMode = .scaleAspectFit
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return view
    }

    func updateUIView(_ view: UIImageView, context: Context) {
        view.image = image
        view.startAnimating()
    }
}
