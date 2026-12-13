import SwiftUI
import WidgetKit

// Animation fluide sans timeline :
// toutes les frames sont empilées, chacune masquée par un secteur angulaire géant
// qui tourne comme une aiguille d'horloge (1 tour = durée du GIF).
// Le centre de rotation est placé très loin sous le widget : vu du widget,
// chaque secteur ressemble à une bande qui le recouvre entièrement pendant
// le délai de sa frame, puis laisse la place à la suivante.

struct GifEntry: TimelineEntry {
    let date: Date
    let metadata: GifMetadata?   // nil = aucun GIF enregistré
}

struct GifProvider: TimelineProvider {
    func placeholder(in context: Context) -> GifEntry {
        GifEntry(date: .now, metadata: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (GifEntry) -> Void) {
        completion(GifEntry(date: .now, metadata: GifStore.loadMetadata()))
    }

    /// Une seule entrée : l'animation est portée par la rotation, pas par la timeline.
    /// L'app recharge le widget quand le GIF change.
    func getTimeline(in context: Context, completion: @escaping (Timeline<GifEntry>) -> Void) {
        let entry = GifEntry(date: .now, metadata: GifStore.loadMetadata())
        completion(Timeline(entries: [entry], policy: .never))
    }
}

struct GifWidgetView: View {
    let entry: GifEntry

    var body: some View {
        if let meta = entry.metadata, meta.frameCount > 0 {
            let frames = (0..<meta.frameCount).compactMap(GifStore.loadFrame)
            if frames.count == meta.frameCount, frames.count > 1 {
                AnimatedFrames(frames: frames, delays: meta.delays)
            } else if let first = frames.first {
                frameImage(first)
            }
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

private func frameImage(_ image: UIImage) -> some View {
    Image(uiImage: image)
        .resizable()
        .scaledToFill()
}

struct AnimatedFrames: View {
    let frames: [UIImage]
    let delays: [Double]

    private var total: Double { delays.reduce(0, +) }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                ForEach(frames.indices, id: \.self) { i in
                    frameImage(frames[i])
                        .frame(width: size.width, height: size.height)
                        .clipped()
                        .mask(mask(for: i, in: size))
                }
            }
        }
    }

    /// Masque de la frame i : secteur de [start, start + sweep] degrés.
    private func mask(for index: Int, in size: CGSize) -> some View {
        let start = delays[..<index].reduce(0, +) / total * 360
        let sweep = delays[index] / total * 360
        let minSweep = (delays.min() ?? 0) / total * 360
        let diag = (size.width * size.width + size.height * size.height).squareRoot()

        // Distance du centre de rotation : assez loin pour que le bord d'un secteur
        // traverse le widget en ~1/4 de la frame la plus courte (transition nette).
        let distance = min(diag * 4 / (minSweep * .pi / 180), 200_000)
        let radius = distance + diag

        return Sector(start: start, sweep: sweep)
            .frame(width: radius * 2, height: radius * 2)
            .clockRotation(period: total)
            .offset(y: distance)          // centre de rotation sous le widget
            .frame(width: size.width, height: size.height)
    }
}

/// Secteur angulaire mesuré depuis « midi », dans le sens antihoraire.
/// Une rotation horaire de θ l'amène sur midi quand θ ∈ [start, start + sweep].
struct Sector: Shape {
    let start: Double
    let sweep: Double

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let overlap = 0.02   // léger recouvrement : évite une ligne de jointure visible
        var path = Path()
        path.move(to: center)
        path.addArc(center: center,
                    radius: rect.width / 2,
                    startAngle: .degrees(-90 - start - sweep - overlap),
                    endAngle: .degrees(-90 - start + overlap),
                    clockwise: false)
        path.closeSubpath()
        return path
    }
}

struct GifWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GifWidget", provider: GifProvider()) { entry in
            GifWidgetView(entry: entry)
                .containerBackground(.black, for: .widget)
        }
        .configurationDisplayName("GIF Widget")
        .description("Affiche ton GIF animé sur l'écran d'accueil.")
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
