import Foundation
import SwiftUI

struct PendingReview: Identifiable {
    let id = UUID()
    let tempVideoURL: URL
    let targetDayIndex: Int
    let audioEnabled: Bool
    let durationMs: Int64
    let width: Int
    let height: Int
    let fps: Int
    let lensFacing: LensFacing
    let aspectRatio: String
    let desqueeze: Float
    let presetId: String
}

private struct PersistedState: Codable {
    var prefs: UserPrefs
    var projects: [Project]
    var daysByProject: [String: [DayEntry]]
    var renderJobs: [RenderJob]
}

@MainActor
final class AppStore: ObservableObject {
    @Published var prefs = UserPrefs()
    @Published var projects: [Project] = []
    @Published var days: [DayEntry] = []
    @Published var renderJobs: [RenderJob] = []
    @Published var todayDate: Date = Date()
    @Published var pendingReview: PendingReview?
    @Published var selectedTab: AppTab = .capture
    @Published var captureTargetDayIndex: Int?
    @Published var toastMessage: String?
    @Published var capabilities: DeviceCapabilities = DeviceCapabilityManager.detect()

    private let store = FileStore.shared
    private var daysByProject: [String: [DayEntry]] = [:]
    private var midnightTimer: Timer?

    enum AppTab: Int, CaseIterable, Identifiable {
        case capture
        case journal
        case studio
        case settings

        var id: Int { rawValue }
        var title: String {
            switch self {
            case .capture: return "Capturar"
            case .journal: return "Diário"
            case .studio: return "Studio"
            case .settings: return "Definições"
            }
        }
        var icon: String {
            switch self {
            case .capture: return "video.circle.fill"
            case .journal: return "calendar"
            case .studio: return "film.stack"
            case .settings: return "gearshape"
            }
        }
    }

    init() {
        load()
        recoverInterruptedJobs()
        startClockRefresh()
    }

    var activeProject: Project? {
        if let id = prefs.activeProjectId, let p = projects.first(where: { $0.id == id }) {
            return p
        }
        return projects.first
    }

    var todayDayIndex: Int {
        guard let project = activeProject,
              let start = CalendarRules.date(from: project.startDateISO) else { return 1 }
        let idx = CalendarRules.dayIndex(for: todayDate, startDate: start)
        return max(1, min(AppConstants.totalDays, idx))
    }

    var capturedCount: Int {
        days.filter { $0.status == .captured || $0.status == .recovered }.count
    }

    var streakCount: Int {
        guard let project = activeProject,
              let start = CalendarRules.date(from: project.startDateISO) else { return 0 }
        let todayIdx = CalendarRules.dayIndex(for: todayDate, startDate: start)
        var streak = 0
        var cursor = min(AppConstants.totalDays, todayIdx)
        while cursor >= 1 {
            if let entry = days.first(where: { $0.dayIndex == cursor }),
               entry.status == .captured || entry.status == .recovered {
                streak += 1
                cursor -= 1
            } else if cursor == todayIdx {
                cursor -= 1
            } else {
                break
            }
        }
        return streak
    }

    func displayStatus(for day: DayEntry) -> DisplayDayStatus {
        guard let date = CalendarRules.date(from: day.dateISO) else { return .future }
        return CalendarRules.displayStatus(dayDate: date, referenceToday: todayDate, stored: day.status)
    }

    func createProject(name: String, startDate: Date, presetId: String) {
        let projectId = "proj_\(UUID().uuidString.prefix(8))"
        let startISO = CalendarRules.isoString(from: startDate)
        let preset = Presets.byId(presetId)

        let project = Project(
            id: projectId,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "O Meu Ano 360/5s" : name,
            startDateISO: startISO,
            timezoneId: TimeZone.current.identifier,
            defaultPresetId: preset.id,
            defaultAspectRatio: preset.optics.aspectRatio,
            createdAtISO: ISO8601DateFormatter().string(from: Date())
        )

        var newDays: [DayEntry] = []
        for idx in 1...AppConstants.totalDays {
            let d = CalendarRules.date(forIndex: idx, startDate: startDate)
            newDays.append(
                DayEntry(
                    id: "\(projectId)_day_\(idx)",
                    projectId: projectId,
                    dayIndex: idx,
                    dateISO: CalendarRules.isoString(from: d),
                    status: .empty,
                    isFavorite: false,
                    note: "",
                    activeClipId: nil,
                    versions: []
                )
            )
        }

        _ = store.projectDirectory(for: projectId)
        projects.append(project)
        daysByProject[projectId] = newDays
        prefs.activeProjectId = projectId
        prefs.defaultAspectRatio = preset.optics.aspectRatio
        prefs.defaultDesqueeze = preset.optics.desqueeze
        prefs.hasCompletedOnboarding = true
        days = newDays
        save()
    }

    func selectProject(_ project: Project) {
        prefs.activeProjectId = project.id
        days = daysByProject[project.id] ?? []
        save()
    }

    func preparePendingReview(
        tempVideoURL: URL,
        targetDayIndex: Int,
        audioEnabled: Bool,
        lensFacing: LensFacing,
        aspectRatio: String,
        desqueeze: Float,
        presetId: String
    ) async {
        let meta = await store.probeVideo(at: tempVideoURL)
        pendingReview = PendingReview(
            tempVideoURL: tempVideoURL,
            targetDayIndex: targetDayIndex,
            audioEnabled: audioEnabled,
            durationMs: meta.durationMs,
            width: meta.width,
            height: meta.height,
            fps: meta.fps,
            lensFacing: lensFacing,
            aspectRatio: aspectRatio,
            desqueeze: desqueeze,
            presetId: presetId
        )
    }

    func commitPendingReview() async {
        guard let review = pendingReview,
              let project = activeProject,
              let dayIdx = days.firstIndex(where: { $0.dayIndex == review.targetDayIndex }) else {
            return
        }

        let day = days[dayIdx]
        let clipId = "clip_\(UUID().uuidString.prefix(8))"
        let projDir = store.projectDirectory(for: project.id)
        let relVideo = "Projects/\(project.id)/originals/day_\(String(format: "%03d", day.dayIndex))_\(clipId).mov"
        let relSidecar = "Projects/\(project.id)/sidecars/day_\(String(format: "%03d", day.dayIndex))_\(clipId).json"
        let videoDest = store.url(forRelativePath: relVideo)
        let sidecarDest = store.url(forRelativePath: relSidecar)
        let thumbDest = projDir.appendingPathComponent("thumbnails/\(clipId).jpg")

        do {
            let fm = FileManager.default
            if fm.fileExists(atPath: videoDest.path) {
                try fm.removeItem(at: videoDest)
            }
            try fm.moveItem(at: review.tempVideoURL, to: videoDest)
            let sha = try IntegrityService.sha256Hex(of: videoDest)
            await store.generateThumbnail(for: videoDest, savingTo: thumbDest)

            let preset = Presets.byId(review.presetId)
            let isRecovered = day.dayIndex < todayDayIndex && day.status == .empty
            let finalStatus: StoredDayStatus = isRecovered ? .recovered : .captured

            let sidecar = SidecarData(
                schema: AppConstants.sidecarSchema,
                engineVersion: AppConstants.engineVersion,
                originalSha256: sha,
                capture: SidecarCapture(
                    projectId: project.id,
                    dayIndex: day.dayIndex,
                    scheduledDate: day.dateISO,
                    capturedAt: ISO8601DateFormatter().string(from: Date()),
                    status: finalStatus.rawValue,
                    durationMs: review.durationMs,
                    audioEnabled: review.audioEnabled,
                    width: review.width,
                    height: review.height,
                    fps: review.fps,
                    deviceModel: capabilities.modelName,
                    osVersion: capabilities.osVersion
                ),
                optics: SidecarOptics(
                    lensFacing: review.lensFacing.rawValue,
                    desqueeze: review.desqueeze,
                    aspectRatio: review.aspectRatio
                ),
                film: SidecarFilm(
                    presetId: preset.id,
                    lutName: preset.film.lutName,
                    grainAmount: preset.film.grainAmount,
                    contrast: preset.film.contrast,
                    saturation: preset.film.saturation
                ),
                effects: SidecarEffects(
                    exposureOffsetEV: 0,
                    mirrorFrontCamera: review.lensFacing == .front
                )
            )
            try store.saveSidecar(sidecar, to: sidecarDest)

            let version = ClipVersion(
                id: UUID().uuidString,
                clipId: clipId,
                relativeVideoPath: relVideo,
                relativeSidecarPath: relSidecar,
                sha256: sha,
                durationMs: review.durationMs,
                audioEnabled: review.audioEnabled,
                width: review.width,
                height: review.height,
                fps: review.fps,
                capturedAtISO: ISO8601DateFormatter().string(from: Date())
            )

            days[dayIdx].status = finalStatus
            days[dayIdx].activeClipId = clipId
            days[dayIdx].versions.insert(version, at: 0)
            daysByProject[project.id] = days
            pendingReview = nil
            captureTargetDayIndex = nil
            save()
            showToast("Dia \(day.dayIndex) guardado com SHA-256 verificado.")
        } catch {
            showToast("Erro ao guardar: \(error.localizedDescription)")
        }
    }

    func discardPendingReview() {
        if let url = pendingReview?.tempVideoURL {
            try? FileManager.default.removeItem(at: url)
        }
        pendingReview = nil
    }

    func toggleFavorite(dayIndex: Int) {
        guard let project = activeProject,
              let idx = days.firstIndex(where: { $0.dayIndex == dayIndex }) else { return }
        days[idx].isFavorite.toggle()
        daysByProject[project.id] = days
        save()
    }

    func updateNote(dayIndex: Int, note: String) {
        guard let project = activeProject,
              let idx = days.firstIndex(where: { $0.dayIndex == dayIndex }) else { return }
        days[idx].note = note
        daysByProject[project.id] = days
        save()
    }

    func applyFilmPreset(to dayIndex: Int, presetId: String) {
        guard let day = days.first(where: { $0.dayIndex == dayIndex }),
              let clipId = day.activeClipId,
              let version = day.versions.first(where: { $0.clipId == clipId }) else { return }
        let sidecarURL = store.url(forRelativePath: version.relativeSidecarPath)
        guard var sidecar = try? store.loadSidecar(from: sidecarURL) else { return }

        let preset = Presets.byId(presetId)
        // Altera apenas o filme — óptica original permanece intacta.
        sidecar.film = SidecarFilm(
            presetId: preset.id,
            lutName: preset.film.lutName,
            grainAmount: preset.film.grainAmount,
            contrast: preset.film.contrast,
            saturation: preset.film.saturation
        )
        try? store.saveSidecar(sidecar, to: sidecarURL)
        showToast("Look alterado para \(preset.shortName) (original preservado).")
    }

    func applyGlobalLook(presetId: String) {
        guard let project = activeProject else { return }
        var count = 0
        for day in days where day.activeClipId != nil {
            applyFilmPreset(to: day.dayIndex, presetId: presetId)
            count += 1
        }
        if let idx = projects.firstIndex(where: { $0.id == project.id }) {
            projects[idx].defaultPresetId = presetId
        }
        save()
        showToast("Look global aplicado a \(count) clipes (originais intactos).")
    }

    func verifyIntegrity(for day: DayEntry) -> Bool {
        guard let clipId = day.activeClipId,
              let version = day.versions.first(where: { $0.clipId == clipId }) else { return false }
        let url = store.url(forRelativePath: version.relativeVideoPath)
        return IntegrityService.verify(fileURL: url, expectedSha256: version.sha256)
    }

    func startExport(kind: ExportKind) {
        guard let project = activeProject else { return }
        let now = ISO8601DateFormatter().string(from: Date())
        let jobId = "job_\(UUID().uuidString.prefix(8))"
        let job = RenderJob(
            id: jobId,
            projectId: project.id,
            kind: kind,
            status: .queued,
            progress: 0,
            outputPath: nil,
            errorMessage: nil,
            createdAtISO: now,
            updatedAtISO: now
        )
        renderJobs.insert(job, at: 0)
        save()

        Task {
            updateJob(id: jobId, status: .rendering, progress: 0.05)
            let exportsDir = store.projectDirectory(for: project.id).appendingPathComponent("exports", isDirectory: true)

            do {
                let outputURL: URL
                if kind == .backupZip {
                    let manifestURL = exportsDir.appendingPathComponent("backup_manifest_\(jobId).json")
                    outputURL = try ExportManager.generateBackupManifest(
                        project: project,
                        days: days,
                        destinationURL: manifestURL
                    )
                } else {
                    let filteredDays = daysForExport(kind: kind)
                    let urls = filteredDays.compactMap { day -> URL? in
                        guard let clipId = day.activeClipId,
                              let version = day.versions.first(where: { $0.clipId == clipId }) else { return nil }
                        return store.url(forRelativePath: version.relativeVideoPath)
                    }
                    let fileURL = exportsDir.appendingPathComponent("360-5s_\(jobId).mp4")
                    outputURL = try await ExportManager.exportSequence(videoURLs: urls, destinationURL: fileURL) { [weak self] p in
                        Task { @MainActor in
                            self?.updateJob(id: jobId, status: .rendering, progress: p)
                        }
                    }
                }
                updateJob(id: jobId, status: .completed, progress: 1.0, outputPath: outputURL.path)
                showToast("Exportação concluída.")
            } catch {
                updateJob(id: jobId, status: .failed, progress: 0, errorMessage: error.localizedDescription)
                showToast("Exportação falhou: \(error.localizedDescription)")
            }
        }
    }

    func cancelJob(_ jobId: String) {
        updateJob(id: jobId, status: .cancelled, progress: 0)
    }

    func clearCache() -> Int64 {
        guard let project = activeProject else { return 0 }
        let freed = store.clearCache(projectId: project.id)
        showToast("Cache libertada.")
        return freed
    }

    func projectStorageBytes() -> Int64 {
        guard let project = activeProject else { return 0 }
        return store.directorySize(at: store.projectDirectory(for: project.id))
    }

    func thumbnailURL(for clipId: String) -> URL? {
        guard let project = activeProject else { return nil }
        let url = store.projectDirectory(for: project.id).appendingPathComponent("thumbnails/\(clipId).jpg")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func videoURL(for version: ClipVersion) -> URL {
        store.url(forRelativePath: version.relativeVideoPath)
    }

    func sidecar(for version: ClipVersion) -> SidecarData? {
        try? store.loadSidecar(from: store.url(forRelativePath: version.relativeSidecarPath))
    }

    func updateReminder(enabled: Bool, hour: Int, minute: Int) async {
        prefs.reminderEnabled = enabled
        prefs.reminderHour = hour
        prefs.reminderMinute = minute
        save()
        if enabled {
            let ok = await ReminderService.scheduleDailyReminder(hour: hour, minute: minute)
            if !ok {
                prefs.reminderEnabled = false
                save()
                showToast("Ative as notificações nas Definições do iOS.")
            }
        } else {
            ReminderService.cancelReminder()
        }
    }

    func savePrefs() { save() }

    private func daysForExport(kind: ExportKind) -> [DayEntry] {
        let captured = days.filter { $0.activeClipId != nil }.sorted { $0.dayIndex < $1.dayIndex }
        switch kind {
        case .monthly: return Array(captured.suffix(30))
        case .quarterly: return Array(captured.suffix(90))
        case .social9_16: return Array(captured.suffix(12))
        case .annual, .backupZip: return captured
        }
    }

    private func updateJob(id: String, status: RenderJobStatus, progress: Double, outputPath: String? = nil, errorMessage: String? = nil) {
        guard let idx = renderJobs.firstIndex(where: { $0.id == id }) else { return }
        renderJobs[idx].status = status
        renderJobs[idx].progress = progress
        if let outputPath { renderJobs[idx].outputPath = outputPath }
        if let errorMessage { renderJobs[idx].errorMessage = errorMessage }
        renderJobs[idx].updatedAtISO = ISO8601DateFormatter().string(from: Date())
        save()
    }

    private func recoverInterruptedJobs() {
        for i in renderJobs.indices where renderJobs[i].status == .rendering {
            renderJobs[i].status = .paused
        }
    }

    private func startClockRefresh() {
        midnightTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.todayDate = Date()
            }
        }
    }

    private func showToast(_ message: String) {
        toastMessage = message
        Task {
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            if toastMessage == message {
                toastMessage = nil
            }
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: store.stateFileURL),
              let state = try? JSONDecoder().decode(PersistedState.self, from: data) else {
            return
        }
        prefs = state.prefs
        projects = state.projects
        daysByProject = state.daysByProject
        renderJobs = state.renderJobs
        if let active = activeProject {
            days = daysByProject[active.id] ?? []
        }
    }

    private func save() {
        let state = PersistedState(
            prefs: prefs,
            projects: projects,
            daysByProject: daysByProject,
            renderJobs: renderJobs
        )
        if let data = try? JSONEncoder().encode(state) {
            try? store.writeAtomic(data, to: store.stateFileURL)
        }
    }
}
