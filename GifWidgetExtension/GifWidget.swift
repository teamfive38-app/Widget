import SwiftUI
import WidgetKit

// WidgetKit n'anime pas les GIF : on fournit une timeline d'entrées,
// une par frame, que le système affiche à leur date.
// iOS ne garantit pas une précision sous la seconde → 1 s min. par frame.

struct GifEntry: TimelineEntry {
    let date: Date
    let frameIndex: Int?   // nil = aucun GIF enregistré
}

struct GifProvider: TimelineProvider {
    /// Intervalle minimum entre deux frames affichées.
    private let minInterval: TimeInterval = 1
    /// Plafond d'entrées par timeline (limite mémoire / budget du système).
    private let maxEntries = 300

    func placeholder(in context: Context) -> GifEntry {
        GifEntry(date: .now, frameIndex: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (GifEntry) -> Void) {
        completion(GifEntry(date: .now, frameIndex: GifStore.loadMetadata() == nil ? nil : 0))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GifEntry>) -> Void) {
        guard let meta = GifStore.loadMetadata(), meta.frameCount > 0 else {
            completion(Timeline(entries: [GifEntry(date: .now, frameIndex: nil)], policy: .never))
            return
        }

        // GIF à 1 frame : image fixe
        if meta.frameCount == 1 {
            completion(Timeline(entries: [GifEntry(date: .now, frameIndex: 0)], policy: .never))
            return
        }

        // Boucle sur les frames en respectant les délais (≥ minInterval)
        var entries: [GifEntry] = []
        var date = Date.now
        var index = 0
        while entries.count < maxEntries {
            entries.append(GifEntry(date: date, frameIndex: index))
            date += max(meta.delays[index], minInterval)
            index = (index + 1) % meta.frameCount
        }
        // Nouvelle timeline demandée à la fin de la boucle
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct GifWidgetView: View {
    let entry: GifEntry

    var body: some View {
        if let index = entry.frameIndex, let image = GifStore.loadFrame(index) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            VStack(spacing: 8) {
                Image(systemName: "photo")
                    .font(.largeTitle)
                Text("Choisis un GIF dans l'app")
                    .font(.caption)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(.secondary)
        }
    }
}

struct GifWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GifWidget", provider: GifProvider()) { entry in
            GifWidgetView(entry: entry)
                .containerBackground(.black, for: .widget)
        }
        .configurationDisplayName("GIF Widget")
        .description("Affiche ton GIF sur l'écran d'accueil.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
        .contentMarginsDisabled()   // image bord à bord
    }
}

@main
struct GifWidgetBundle: WidgetBundle {
    var body: some Widget {
        GifWidget()
    }
}
