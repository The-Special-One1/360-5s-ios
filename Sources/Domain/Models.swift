import Foundation

enum AppConstants {
    static let engineVersion = "1.0.0"
    static let totalDays = 360
    static let clipDurationMs: Int64 = 5_000
    static let minValidDurationMs: Int64 = 4_900
    static let sidecarSchema = 1
    static let milestones = [7, 30, 60, 90, 180, 270, 360]
}

enum LensFacing: String, Codable, CaseIterable, Identifiable {
    case back
    case front
    var id: String { rawValue }
    var label: String {
        switch self {
        case .back: return "Traseira"
        case .front: return "Frontal"
        }
    }
}

enum StoredDayStatus: String, Codable {
    case empty
    case captured
    case recovered
}

enum DisplayDayStatus: String, Codable {
    case captured
    case recovered
    case missed
    case today
    case future

    var label: String {
        switch self {
        case .captured: return "Capturado"
        case .recovered: return "Recuperado"
        case .missed: return "Em falta"
        case .today: return "Hoje"
        case .future: return "Futuro"
        }
    }
}

enum SupportTier: String, Codable {
    case aCreator = "A · Creator"
    case bPlus = "B · Plus"
    case cStandard = "C · Standard"
    case unknown = "Desconhecido"

    var detail: String {
        switch self {
        case .aCreator:
            return "10-bit / Log / 4K60 / ProRes (quando disponível no hardware)."
        case .bPlus:
            return "4K30 + controlo manual básico de exposição e foco."
        case .cStandard:
            return "1080p30 estável com pipeline não-destrutivo e sidecar JSON."
        case .unknown:
            return "Capacidades ainda não avaliadas neste dispositivo."
        }
    }
}

enum AspectRatioOption: String, Codable, CaseIterable, Identifiable {
    case r9_16 = "9:16"
    case r4_5 = "4:5"
    case r16_9 = "16:9"
    case r4_3 = "4:3"
    case r3_2 = "3:2"
    case r239_1 = "2.39:1"

    var id: String { rawValue }

    /// Proporção largura / altura para sobreposição da máscara.
    var ratio: CGFloat {
        switch self {
        case .r9_16: return 9.0 / 16.0
        case .r4_5: return 4.0 / 5.0
        case .r16_9: return 16.0 / 9.0
        case .r4_3: return 4.0 / 3.0
        case .r3_2: return 3.0 / 2.0
        case .r239_1: return 2.39
        }
    }
}

enum DesqueezeFactor: Float, Codable, CaseIterable, Identifiable {
    case f1_00 = 1.00
    case f1_33 = 1.33
    case f1_50 = 1.50
    case f2_00 = 2.00

    var id: Float { rawValue }
    var label: String { String(format: "%.2f×", rawValue) }
}

struct OpticsSpec: Codable, Equatable {
    var lensFacing: LensFacing
    var desqueeze: Float
    var aspectRatio: String
}

struct FilmSpec: Codable, Equatable {
    var presetId: String
    var lutName: String?
    var grainAmount: Float
    var contrast: Float
    var saturation: Float
}

struct PresetDefinition: Codable, Equatable, Identifiable {
    let id: String
    let name: String
    let shortName: String
    let description: String
    let optics: OpticsSpec
    let film: FilmSpec
}

struct Project: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var startDateISO: String // yyyy-MM-dd
    var timezoneId: String
    var defaultPresetId: String
    var defaultAspectRatio: String
    var createdAtISO: String
}

struct ClipVersion: Codable, Identifiable, Equatable {
    let id: String
    let clipId: String
    let relativeVideoPath: String
    let relativeSidecarPath: String
    let sha256: String
    let durationMs: Int64
    let audioEnabled: Bool
    let width: Int
    let height: Int
    let fps: Int
    let capturedAtISO: String
}

struct DayEntry: Codable, Identifiable, Equatable {
    let id: String // "\(projectId)_day_\(dayIndex)"
    let projectId: String
    let dayIndex: Int // 1..360
    let dateISO: String
    var status: StoredDayStatus
    var isFavorite: Bool
    var note: String
    var activeClipId: String?
    var versions: [ClipVersion]
}

struct SidecarCapture: Codable, Equatable {
    let projectId: String
    let dayIndex: Int
    let scheduledDate: String
    let capturedAt: String
    let status: String
    let durationMs: Int64
    let audioEnabled: Bool
    let width: Int
    let height: Int
    let fps: Int
    let deviceModel: String
    let osVersion: String
}

struct SidecarOptics: Codable, Equatable {
    var lensFacing: String
    var desqueeze: Float
    var aspectRatio: String
}

struct SidecarFilm: Codable, Equatable {
    var presetId: String
    var lutName: String?
    var grainAmount: Float
    var contrast: Float
    var saturation: Float
}

struct SidecarEffects: Codable, Equatable {
    var exposureOffsetEV: Float
    var mirrorFrontCamera: Bool
}

struct SidecarData: Codable, Equatable {
    let schema: Int
    let engineVersion: String
    let originalSha256: String
    let capture: SidecarCapture
    var optics: SidecarOptics
    var film: SidecarFilm
    var effects: SidecarEffects
}

enum ExportKind: String, Codable, CaseIterable, Identifiable {
    case monthly = "Mensal (30 dias)"
    case quarterly = "Trimestral (90 dias)"
    case annual = "Anual (360 dias)"
    case social9_16 = "Social 9:16"
    case backupZip = "Backup Completo (.zip)"

    var id: String { rawValue }
}

enum RenderJobStatus: String, Codable {
    case queued
    case rendering
    case paused
    case completed
    case failed
    case cancelled

    var label: String {
        switch self {
        case .queued: return "Na fila"
        case .rendering: return "A processar"
        case .paused: return "Em pausa"
        case .completed: return "Concluído"
        case .failed: return "Falhou"
        case .cancelled: return "Cancelado"
        }
    }
}

struct RenderJob: Codable, Identifiable, Equatable {
    let id: String
    let projectId: String
    let kind: ExportKind
    var status: RenderJobStatus
    var progress: Double
    var outputPath: String?
    var errorMessage: String?
    let createdAtISO: String
    var updatedAtISO: String
}

struct UserPrefs: Codable, Equatable {
    var activeProjectId: String?
    var hasCompletedOnboarding: Bool = false
    var reminderEnabled: Bool = false
    var reminderHour: Int = 19
    var reminderMinute: Int = 0
    var showGrid: Bool = true
    var recordAudio: Bool = true
    var defaultAspectRatio: String = AspectRatioOption.r9_16.rawValue
    var defaultDesqueeze: Float = 1.00
    var defaultLensFacing: LensFacing = .back
}

struct DeviceCapabilities: Equatable {
    let modelName: String
    let osVersion: String
    let hasBackCamera: Bool
    let hasFrontCamera: Bool
    let supports4K30: Bool
    let supports4K60: Bool
    let supportsProRes: Bool
    let supportsAppleLog: Bool
    let supports10BitHDR: Bool
    let supportsManualFocus: Bool
    let supportsTorch: Bool
    let tier: SupportTier
}
