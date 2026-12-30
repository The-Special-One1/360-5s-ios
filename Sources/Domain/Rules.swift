import Foundation

enum CalendarRules {
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func isoString(from date: Date, timeZone: TimeZone = .current) -> String {
        formatter.timeZone = timeZone
        return formatter.string(from: date)
    }

    static func date(from iso: String, timeZone: TimeZone = .current) -> Date? {
        formatter.timeZone = timeZone
        return formatter.date(from: iso)
    }

    static func dayIndex(for date: Date, startDate: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: startDate)
        let target = calendar.startOfDay(for: date)
        let days = calendar.dateComponents([.day], from: start, to: target).day ?? 0
        return days + 1
    }

    static func isInProject(date: Date, startDate: Date, calendar: Calendar = .current) -> Bool {
        let idx = dayIndex(for: date, startDate: startDate, calendar: calendar)
        return (1...AppConstants.totalDays).contains(idx)
    }

    static func date(forIndex index: Int, startDate: Date, calendar: Calendar = .current) -> Date {
        precondition((1...AppConstants.totalDays).contains(index), "dayIndex fora de 1..360: \(index)")
        let start = calendar.startOfDay(for: startDate)
        return calendar.date(byAdding: .day, value: index - 1, to: start) ?? start
    }

    static func endDate(from startDate: Date, calendar: Calendar = .current) -> Date {
        date(forIndex: AppConstants.totalDays, startDate: startDate, calendar: calendar)
    }

    static func displayStatus(
        dayDate: Date,
        referenceToday: Date,
        stored: StoredDayStatus,
        calendar: Calendar = .current
    ) -> DisplayDayStatus {
        switch stored {
        case .captured: return .captured
        case .recovered: return .recovered
        case .empty:
            let d = calendar.startOfDay(for: dayDate)
            let today = calendar.startOfDay(for: referenceToday)
            if d == today { return .today }
            if d < today { return .missed }
            return .future
        }
    }
}

enum RecordingRules {
    static func isComplete(durationMs: Int64) -> Bool {
        durationMs >= AppConstants.minValidDurationMs
    }

    static func frameRate(sampleCount: Int, firstPtsUs: Int64, lastPtsUs: Int64) -> Int {
        let spanUs = lastPtsUs - firstPtsUs
        guard sampleCount > 1, spanUs > 0 else { return 30 }
        let fps = Double(sampleCount - 1) / (Double(spanUs) / 1_000_000.0)
        return max(1, min(120, Int(fps.rounded())))
    }
}

enum TimelineRules {
    struct Track: Equatable {
        let firstPtsUs: Int64
        let lastPtsUs: Int64
        let sampleDurationUs: Int64
    }

    static func baseUs(for tracks: [Track]) -> Int64 {
        tracks.map(\.firstPtsUs).min() ?? 0
    }

    static func lengthUs(for tracks: [Track]) -> Int64 {
        let base = baseUs(for: tracks)
        return tracks.map { ($0.lastPtsUs - base) + $0.sampleDurationUs }.max() ?? 0
    }
}

/// Menu contextual Origin-Aware (máximo de 5 ações por contexto).
enum OriginAwareMenu {
    struct Context: Equatable {
        let presetId: String
        let desqueeze: Float
        let showGrid: Bool
        let torchOn: Bool
        let hasTorch: Bool
        let audioEnabled: Bool
    }

    struct Action: Identifiable, Equatable {
        let id: String
        let title: String
        let systemImage: String
        let isActive: Bool
    }

    static func build(for ctx: Context) -> [Action] {
        var actions: [Action] = []
        let preset = Presets.byId(ctx.presetId)

        if preset.id == Presets.cinemaAnamorphic.id || ctx.desqueeze > 1.0 {
            let label = String(format: "Desqueeze %.2f×", ctx.desqueeze)
            actions.append(Action(id: "desqueeze", title: label, systemImage: "aspectratio", isActive: ctx.desqueeze > 1.0))
        }

        actions.append(Action(id: "grid", title: "Grelha", systemImage: "grid", isActive: ctx.showGrid))
        actions.append(Action(id: "audio", title: ctx.audioEnabled ? "Áudio ON" : "Mudo", systemImage: ctx.audioEnabled ? "mic.fill" : "mic.slash", isActive: ctx.audioEnabled))

        if ctx.hasTorch {
            actions.append(Action(id: "torch", title: ctx.torchOn ? "Lanterna ON" : "Lanterna", systemImage: ctx.torchOn ? "flashlight.on.fill" : "flashlight.off.fill", isActive: ctx.torchOn))
        }

        actions.append(Action(id: "flip", title: "Alternar câmara", systemImage: "arrow.triangle.2.circlepath.camera", isActive: false))

        return Array(actions.prefix(5))
    }
}
