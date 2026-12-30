import AVFoundation
import Foundation

enum ExportManager {
    enum ExportError: LocalizedError {
        case noClips
        case cannotCreateExportSession
        case exportFailed(String)

        var errorDescription: String? {
            switch self {
            case .noClips:
                return "Não existem clipes capturados para exportar neste intervalo."
            case .cannotCreateExportSession:
                return "Não foi possível iniciar o exportador de vídeo."
            case .exportFailed(let reason):
                return "Falha na exportação: \(reason)"
            }
        }
    }

    /// Montagem não-destrutiva preservando orientação e usando AVMutableComposition.
    static func exportSequence(
        videoURLs: [URL],
        destinationURL: URL,
        progress: @escaping (Double) -> Void
    ) async throws -> URL {
        guard !videoURLs.isEmpty else { throw ExportError.noClips }

        let composition = AVMutableComposition()
        guard let compVideo = composition.addMutableTrack(
            withMediaType: .video,
            preferredTrackID: kCMPersistentTrackID_Invalid
        ) else {
            throw ExportError.cannotCreateExportSession
        }
        let compAudio = composition.addMutableTrack(
            withMediaType: .audio,
            preferredTrackID: kCMPersistentTrackID_Invalid
        )

        var cursor: CMTime = .zero
        var firstTransform: CGAffineTransform?

        for (index, url) in videoURLs.enumerated() {
            let asset = AVURLAsset(url: url)
            let duration = try await asset.load(.duration)
            let range = CMTimeRange(start: .zero, duration: duration)

            if let vTrack = try await asset.loadTracks(withMediaType: .video).first {
                if firstTransform == nil {
                    firstTransform = try? await vTrack.load(.preferredTransform)
                }
                try compVideo.insertTimeRange(range, of: vTrack, at: cursor)
            }
            if let compAudio, let aTrack = try? await asset.loadTracks(withMediaType: .audio).first {
                try? compAudio.insertTimeRange(range, of: aTrack, at: cursor)
            }
            cursor = cursor + duration
            progress(Double(index + 1) / Double(videoURLs.count) * 0.4)
        }

        if let firstTransform {
            compVideo.preferredTransform = firstTransform
        }

        try? FileManager.default.removeItem(at: destinationURL)
        guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw ExportError.cannotCreateExportSession
        }
        exporter.outputURL = destinationURL
        exporter.outputFileType = .mp4
        exporter.shouldOptimizeForNetworkUse = true

        let pollTask = Task {
            while !Task.isCancelled && exporter.status == .exporting {
                progress(0.4 + Double(exporter.progress) * 0.6)
                try? await Task.sleep(nanoseconds: 150_000_000)
            }
        }

        await exporter.export()
        pollTask.cancel()

        switch exporter.status {
        case .completed:
            progress(1.0)
            return destinationURL
        default:
            throw ExportError.exportFailed(exporter.error?.localizedDescription ?? "Erro desconhecido")
        }
    }

    /// Gera um pacote de backup local com manifesto SHA-256 (pasta pronta para partilhar/comprimir).
    static func generateBackupManifest(
        project: Project,
        days: [DayEntry],
        destinationURL: URL
    ) throws -> URL {
        struct ManifestEntry: Codable {
            let dayIndex: Int
            let dateISO: String
            let status: String
            let videoPath: String
            let sidecarPath: String
            let sha256: String
            let durationMs: Int64
        }
        struct BackupManifest: Codable {
            let projectId: String
            let projectName: String
            let exportedAtISO: String
            let schema: Int
            let entries: [ManifestEntry]
        }

        let entries: [ManifestEntry] = days.compactMap { day in
            guard let clipId = day.activeClipId,
                  let version = day.versions.first(where: { $0.clipId == clipId }) else { return nil }
            return ManifestEntry(
                dayIndex: day.dayIndex,
                dateISO: day.dateISO,
                status: day.status.rawValue,
                videoPath: version.relativeVideoPath,
                sidecarPath: version.relativeSidecarPath,
                sha256: version.sha256,
                durationMs: version.durationMs
            )
        }

        let manifest = BackupManifest(
            projectId: project.id,
            projectName: project.name,
            exportedAtISO: ISO8601DateFormatter().string(from: Date()),
            schema: AppConstants.sidecarSchema,
            entries: entries
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(manifest)
        try FileStore.shared.writeAtomic(data, to: destinationURL)
        return destinationURL
    }
}
