import AVFoundation
import Foundation
import UIKit

final class FileStore {
    static let shared = FileStore()
    private let fm = FileManager.default

    private init() {}

    var documentsURL: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    var rootURL: URL {
        let url = documentsURL.appendingPathComponent("360_5S", isDirectory: true)
        ensureDirectory(url)
        return url
    }

    var stateFileURL: URL {
        rootURL.appendingPathComponent("app_state.json")
    }

    func projectDirectory(for projectId: String) -> URL {
        let base = rootURL
            .appendingPathComponent("Projects", isDirectory: true)
            .appendingPathComponent(projectId, isDirectory: true)
        let subdirs = ["originals", "sidecars", "thumbnails", "proxies", "luts", "renders", "exports"]
        for sub in subdirs {
            ensureDirectory(base.appendingPathComponent(sub, isDirectory: true))
        }
        return base
    }

    func url(forRelativePath rel: String) -> URL {
        rootURL.appendingPathComponent(rel)
    }

    func writeAtomic(_ data: Data, to targetURL: URL) throws {
        ensureDirectory(targetURL.deletingLastPathComponent())
        let tmp = targetURL.appendingPathExtension("tmp")
        try data.write(to: tmp, options: .atomic)
        if fm.fileExists(atPath: targetURL.path) {
            _ = try fm.replaceItemAt(targetURL, withItemAt: tmp)
        } else {
            try fm.moveItem(at: tmp, to: targetURL)
        }
    }

    func saveSidecar(_ sidecar: SidecarData, to targetURL: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(sidecar)
        try writeAtomic(data, to: targetURL)
    }

    func loadSidecar(from url: URL) throws -> SidecarData {
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(SidecarData.self, from: data)
    }

    func generateThumbnail(for videoURL: URL, savingTo thumbURL: URL) async {
        let asset = AVURLAsset(url: videoURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 480, height: 480)
        do {
            let cgImage = try generator.copyCGImage(at: CMTime(seconds: 0.5, preferredTimescale: 600), actualTime: nil)
            let uiImage = UIImage(cgImage: cgImage)
            if let jpeg = uiImage.jpegData(compressionQuality: 0.8) {
                try writeAtomic(jpeg, to: thumbURL)
            }
        } catch {
            // Falha silenciosa — thumbnail é regenerável.
        }
    }

    func probeVideo(at url: URL) async -> (durationMs: Int64, width: Int, height: Int, fps: Int) {
        let asset = AVURLAsset(url: url)
        let durationSeconds = (try? await asset.load(.duration))?.seconds ?? 0
        let durationMs = Int64((durationSeconds * 1000.0).rounded())
        var width = 1080
        var height = 1920
        var fps = 30

        if let track = try? await asset.loadTracks(withMediaType: .video).first {
            if let size = try? await track.load(.naturalSize),
               let transform = try? await track.load(.preferredTransform) {
                let transformed = size.applying(transform)
                width = max(1, Int(abs(transformed.width).rounded()))
                height = max(1, Int(abs(transformed.height).rounded()))
            }
            if let nominal = try? await track.load(.nominalFrameRate), nominal > 0 {
                fps = Int(nominal.rounded())
            }
        }
        return (durationMs, width, height, fps)
    }

    func directorySize(at url: URL) -> Int64 {
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey], options: [.skipsHiddenFiles]) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
               let size = values.fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    func clearCache(projectId: String) -> Int64 {
        let base = projectDirectory(for: projectId)
        var freed: Int64 = 0
        for folder in ["thumbnails", "proxies", "renders"] {
            let dir = base.appendingPathComponent(folder, isDirectory: true)
            freed += directorySize(at: dir)
            try? fm.removeItem(at: dir)
            ensureDirectory(dir)
        }
        return freed
    }

    func tempRecordingURL() -> URL {
        let url = fm.temporaryDirectory.appendingPathComponent("take_\(UUID().uuidString).mov")
        try? fm.removeItem(at: url)
        return url
    }

    private func ensureDirectory(_ url: URL) {
        if !fm.fileExists(atPath: url.path) {
            try? fm.createDirectory(at: url, withIntermediateDirectories: true)
        }
    }
}
