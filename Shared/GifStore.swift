import Foundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

/// Métadonnées du GIF enregistré, partagées entre l'app et le widget.
struct GifMetadata: Codable {
    var frameCount: Int
    var delays: [Double]      // durée de chaque frame en secondes
    var updatedAt: Date
}

/// Stockage du GIF dans le conteneur App Group (lisible par le widget).
enum GifStore {
    static let appGroup = "group.com.example.gifwidget"

    // Le widget charge toutes les frames en même temps et reste limité à ~30 Mo de RAM :
    // on plafonne le nombre de frames et on adapte leur taille à ce nombre.
    static let maxFrames = 60
    static let memoryBudget: Double = 16_000_000   // octets, frames décodées en RGBA

    static func pixelSize(forFrameCount n: Int) -> CGFloat {
        let side = (memoryBudget / 4 / Double(max(n, 1))).squareRoot()
        return CGFloat(min(max(side, 160), 500))
    }

    static var container: URL {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroup)!
            .appendingPathComponent("gif", isDirectory: true)
    }

    static var sourceURL: URL { container.appendingPathComponent("source.gif") }
    static var metadataURL: URL { container.appendingPathComponent("metadata.json") }

    static func frameURL(_ index: Int) -> URL {
        container.appendingPathComponent(String(format: "frame_%04d.png", index))
    }

    // MARK: - Écriture (app)

    /// Découpe le GIF en frames PNG réduites + écrit les métadonnées.
    static func save(gifData: Data) throws {
        guard let source = CGImageSourceCreateWithData(gifData as CFData, nil) else {
            throw GifError.invalidData
        }
        let count = CGImageSourceGetCount(source)
        guard count > 0 else { throw GifError.invalidData }

        let fm = FileManager.default
        try? fm.removeItem(at: container)
        try fm.createDirectory(at: container, withIntermediateDirectories: true)

        // Trop de frames : on en garde 1 sur `step`, en cumulant les délais sautés
        let step = Int((Double(count) / Double(maxFrames)).rounded(.up))
        let kept = Int((Double(count) / Double(step)).rounded(.up))

        // Miniature générée par ImageIO : décode directement à la bonne taille
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: pixelSize(forFrameCount: kept)
        ]

        var delays: [Double] = []
        for i in stride(from: 0, to: count, by: step) {
            guard let cg = CGImageSourceCreateThumbnailAtIndex(source, i, options as CFDictionary),
                  let png = UIImage(cgImage: cg).pngData() else { continue }
            try png.write(to: frameURL(delays.count), options: .atomic)
            let delay = (i..<min(i + step, count)).reduce(0) { $0 + frameDelay(source: source, index: $1) }
            delays.append(delay)
        }
        guard !delays.isEmpty else { throw GifError.invalidData }

        try gifData.write(to: sourceURL, options: .atomic)
        let meta = GifMetadata(frameCount: delays.count, delays: delays, updatedAt: .now)
        try JSONEncoder().encode(meta).write(to: metadataURL, options: .atomic)
    }

    static func clear() {
        try? FileManager.default.removeItem(at: container)
    }

    // MARK: - Lecture (app + widget)

    static func loadMetadata() -> GifMetadata? {
        guard let data = try? Data(contentsOf: metadataURL) else { return nil }
        return try? JSONDecoder().decode(GifMetadata.self, from: data)
    }

    static func loadFrame(_ index: Int) -> UIImage? {
        UIImage(contentsOfFile: frameURL(index).path)
    }

    /// Image animée pour l'aperçu dans l'app.
    static func loadAnimatedImage() -> UIImage? {
        guard let meta = loadMetadata() else { return nil }
        let frames = (0..<meta.frameCount).compactMap(loadFrame)
        guard !frames.isEmpty else { return nil }
        return UIImage.animatedImage(with: frames, duration: meta.delays.reduce(0, +))
    }

    // MARK: - Utilitaires

    /// Lit le délai d'une frame (unclamped en priorité, valeur par défaut 0,1 s).
    private static func frameDelay(source: CGImageSource, index: Int) -> Double {
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
              let gif = props[kCGImagePropertyGIFDictionary] as? [CFString: Any] else { return 0.1 }
        let delay = (gif[kCGImagePropertyGIFUnclampedDelayTime] as? Double)
            ?? (gif[kCGImagePropertyGIFDelayTime] as? Double)
            ?? 0.1
        return delay < 0.02 ? 0.1 : delay   // convention navigateurs pour les délais nuls
    }
}

enum GifError: LocalizedError {
    case invalidData
    var errorDescription: String? { "Ce fichier n'est pas un GIF valide." }
}
