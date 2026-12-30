import AVFoundation
import SwiftUI
import UIKit

@MainActor
final class CameraEngine: NSObject, ObservableObject {
    @Published var isSessionRunning = false
    @Published var isRecording = false
    @Published var recordingProgress: Double = 0
    @Published var elapsedSeconds: Double = 0
    @Published var errorMessage: String?
    @Published var lensFacing: LensFacing = .back
    @Published var torchOn = false
    @Published var hasTorch = false
    @Published var exposureEV: Float = 0
    @Published var minEV: Float = -2
    @Published var maxEV: Float = 2
    @Published var isFocusLocked = false
    @Published var permissionDenied = false
    @Published var audioGranted = false

    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.threesixtyfives.camera.session")
    private let movieOutput = AVCaptureMovieFileOutput()
    private var videoInput: AVCaptureDeviceInput?
    private var audioInput: AVCaptureDeviceInput?
    private var recordingTimer: Timer?
    private var recordingStartDate: Date?
    private var recordingCompletion: ((Result<(url: URL, audioEnabled: Bool), Error>) -> Void)?
    private var activeAudioEnabled = false

    enum CameraError: LocalizedError {
        case unavailable
        case rejectedShortClip(durationMs: Int64)
        case permissionDenied

        var errorDescription: String? {
            switch self {
            case .unavailable:
                return "Câmara não disponível neste dispositivo ou simulador."
            case .rejectedShortClip(let ms):
                return String(format: "Tomada rejeitada: %.1f s (mínimo 4,9 s).", Double(ms) / 1000.0)
            case .permissionDenied:
                return "Permissão de câmara negada. Ative em Definições do iOS."
            }
        }
    }

    func requestPermissionsAndStart(wantAudio: Bool) async {
        let camStatus = AVCaptureDevice.authorizationStatus(for: .video)
        let camOK: Bool
        switch camStatus {
        case .authorized:
            camOK = true
        case .notDetermined:
            camOK = await AVCaptureDevice.requestAccess(for: .video)
        default:
            camOK = false
        }

        guard camOK else {
            permissionDenied = true
            errorMessage = CameraError.permissionDenied.errorDescription
            return
        }
        permissionDenied = false

        if wantAudio {
            let micStatus = AVCaptureDevice.authorizationStatus(for: .audio)
            switch micStatus {
            case .authorized:
                audioGranted = true
            case .notDetermined:
                audioGranted = await AVCaptureDevice.requestAccess(for: .audio)
            default:
                audioGranted = false
            }
        } else {
            audioGranted = false
        }

        configureSession(facing: lensFacing, includeAudio: wantAudio && audioGranted)
    }

    func configureSession(facing: LensFacing, includeAudio: Bool) {
        errorMessage = nil
        let targetPosition: AVCaptureDevice.Position = (facing == .back) ? .back : .front

        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.session.beginConfiguration()
            self.session.sessionPreset = .high

            if let existing = self.videoInput {
                self.session.removeInput(existing)
                self.videoInput = nil
            }
            if let existingAudio = self.audioInput {
                self.session.removeInput(existingAudio)
                self.audioInput = nil
            }

            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: targetPosition),
                  let input = try? AVCaptureDeviceInput(device: device),
                  self.session.canAddInput(input) else {
                self.session.commitConfiguration()
                Task { @MainActor in
                    self.isSessionRunning = false
                    self.errorMessage = CameraError.unavailable.errorDescription
                }
                return
            }

            self.session.addInput(input)
            self.videoInput = input

            if includeAudio,
               let mic = AVCaptureDevice.default(for: .audio),
               let micInput = try? AVCaptureDeviceInput(device: mic),
               self.session.canAddInput(micInput) {
                self.session.addInput(micInput)
                self.audioInput = micInput
            }

            if !self.session.outputs.contains(self.movieOutput), self.session.canAddOutput(self.movieOutput) {
                self.session.addOutput(self.movieOutput)
                self.movieOutput.maxRecordedDuration = CMTime(seconds: 5.0, preferredTimescale: 600)
                self.movieOutput.movieFragmentInterval = .invalid
            }

            self.session.commitConfiguration()
            if !self.session.isRunning {
                self.session.startRunning()
            }

            let minBias = device.minExposureTargetBias
            let maxBias = device.maxExposureTargetBias
            let torchAvailable = device.hasTorch

            Task { @MainActor in
                self.lensFacing = facing
                self.hasTorch = torchAvailable
                self.minEV = minBias
                self.maxEV = maxBias
                self.exposureEV = device.exposureTargetBias
                self.torchOn = false
                self.isSessionRunning = self.session.isRunning
            }
        }
    }

    func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
            Task { @MainActor in
                self.isSessionRunning = false
            }
        }
    }

    func switchCamera(includeAudio: Bool) {
        let next: LensFacing = (lensFacing == .back) ? .front : .back
        configureSession(facing: next, includeAudio: includeAudio && audioGranted)
    }

    func toggleTorch() {
        guard let device = videoInput?.device, device.hasTorch else { return }
        sessionQueue.async { [weak self] in
            guard let self else { return }
            do {
                try device.lockForConfiguration()
                let next = !self.torchOn
                device.torchMode = next ? .on : .off
                device.unlockForConfiguration()
                Task { @MainActor in self.torchOn = next }
            } catch {
                // Ignorado
            }
        }
    }

    func setExposureEV(_ value: Float) {
        guard let device = videoInput?.device else { return }
        let clamped = max(device.minExposureTargetBias, min(device.maxExposureTargetBias, value))
        exposureEV = clamped
        sessionQueue.async {
            do {
                try device.lockForConfiguration()
                device.setExposureTargetBias(clamped, completionHandler: nil)
                device.unlockForConfiguration()
            } catch {
                // Ignorado
            }
        }
    }

    func focus(at point: CGPoint, lock: Bool) {
        guard let device = videoInput?.device else { return }
        sessionQueue.async { [weak self] in
            do {
                try device.lockForConfiguration()
                if device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = point
                    device.focusMode = lock ? .locked : .autoFocus
                }
                if device.isExposurePointOfInterestSupported {
                    device.exposurePointOfInterest = point
                    device.exposureMode = lock ? .locked : .autoExpose
                }
                device.unlockForConfiguration()
                Task { @MainActor in
                    self?.isFocusLocked = lock
                }
            } catch {
                // Ignorado
            }
        }
    }

    func recordFiveSeconds(completion: @escaping (Result<(url: URL, audioEnabled: Bool), Error>) -> Void) {
        guard isSessionRunning, !isRecording else {
            completion(.failure(CameraError.unavailable))
            return
        }

        let outputURL = FileStore.shared.tempRecordingURL()
        activeAudioEnabled = (audioInput != nil)
        recordingCompletion = completion
        recordingProgress = 0
        elapsedSeconds = 0
        isRecording = true
        recordingStartDate = Date()

        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        if let connection = movieOutput.connection(with: .video), connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }
        movieOutput.maxRecordedDuration = CMTime(seconds: 5.0, preferredTimescale: 600)
        movieOutput.startRecording(to: outputURL, recordingDelegate: self)

        recordingTimer?.invalidate()
        recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let start = self.recordingStartDate else { return }
                let elapsed = Date().timeIntervalSince(start)
                self.elapsedSeconds = min(5.0, elapsed)
                self.recordingProgress = min(1.0, elapsed / 5.0)
            }
        }
    }

    func cancelRecording() {
        guard isRecording else { return }
        movieOutput.stopRecording()
        recordingTimer?.invalidate()
        recordingTimer = nil
    }
}

extension CameraEngine: AVCaptureFileOutputRecordingDelegate {
    nonisolated func fileOutput(
        _ output: AVCaptureFileOutput,
        didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection],
        error: Error?
    ) {
        let durationMs = Int64((output.recordedDuration.seconds * 1000.0).rounded())
        Task { @MainActor in
            self.recordingTimer?.invalidate()
            self.recordingTimer = nil
            self.isRecording = false
            self.recordingProgress = 0
            self.elapsedSeconds = 0
            UINotificationFeedbackGenerator().notificationOccurred(.success)

            let cb = self.recordingCompletion
            self.recordingCompletion = nil

            // Nota: o AVFoundation emite erro AVErrorMaximumDurationReached quando atinge 5.0s exatos.
            let isMaxDurationReached = (error as NSError?)?.code == AVError.maximumDurationReached.rawValue
            if let error, !isMaxDurationReached {
                cb?(.failure(error))
                return
            }

            if !RecordingRules.isComplete(durationMs: durationMs) {
                try? FileManager.default.removeItem(at: outputFileURL)
                cb?(.failure(CameraError.rejectedShortClip(durationMs: durationMs)))
                return
            }

            cb?(.success((url: outputFileURL, audioEnabled: self.activeAudioEnabled)))
        }
    }
}
