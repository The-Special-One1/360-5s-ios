import AVKit
import SwiftUI

struct CaptureView: View {
    @EnvironmentObject var store: AppStore
    @StateObject private var camera = CameraEngine()
    @State private var showGrid = true
    @State private var aspectRatio: AspectRatioOption = .r9_16
    @State private var desqueeze: DesqueezeFactor = .f1_00
    @State private var selectedPresetId: String = Presets.neutral.id
    @State private var showEVSlider = false

    private var targetDayIndex: Int {
        store.captureTargetDayIndex ?? store.todayDayIndex
    }

    var body: some View {
        ZStack {
            Tokens.bg.ignoresSafeArea()

            if let review = store.pendingReview {
                ReviewTakeView(review: review) {
                    Task { await store.commitPendingReview() }
                } onRetake: {
                    store.discardPendingReview()
                } onDiscard: {
                    store.discardPendingReview()
                }
            } else {
                cameraContent
            }
        }
        .task {
            showGrid = store.prefs.showGrid
            if let project = store.activeProject {
                selectedPresetId = project.defaultPresetId
                aspectRatio = AspectRatioOption(rawValue: project.defaultAspectRatio) ?? .r9_16
            }
            desqueeze = DesqueezeFactor(rawValue: store.prefs.defaultDesqueeze) ?? .f1_00
            camera.lensFacing = store.prefs.defaultLensFacing
            await camera.requestPermissionsAndStart(wantAudio: store.prefs.recordAudio)
        }
        .onDisappear {
            camera.stopSession()
        }
    }

    private var cameraContent: some View {
        VStack(spacing: 0) {
            // Barra superior
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("DIA \(targetDayIndex)/\(AppConstants.totalDays)")
                        .font(.caption.weight(.bold))
                        .foregroundColor(Tokens.accent)
                    Text(Presets.byId(selectedPresetId).shortName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(Tokens.textPrimary)
                }

                Spacer()

                Picker("Proporção", selection: $aspectRatio) {
                    ForEach(AspectRatioOption.allCases) { opt in
                        Text(opt.rawValue).tag(opt)
                    }
                }
                .pickerStyle(.menu)
                .tint(Tokens.textPrimary)

                Button {
                    showEVSlider.toggle()
                } label: {
                    Text(String(format: "EV %+.1f", camera.exposureEV))
                        .font(.caption.monospacedDigit())
                        .foregroundColor(showEVSlider ? Tokens.accent : Tokens.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Tokens.surfaceRaised)
                        .cornerRadius(8)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            // Viewfinder
            ZStack {
                if camera.isSessionRunning {
                    CameraPreviewView(
                        session: camera.session,
                        onTapFocus: { pt in camera.focus(at: pt, lock: false) },
                        onLongPressLock: { pt in camera.focus(at: pt, lock: true) }
                    )
                    .scaleEffect(x: 1.0, y: CGFloat(1.0 / desqueeze.rawValue))
                    .clipped()
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "video.slash")
                            .font(.system(size: 40))
                            .foregroundColor(Tokens.textMuted)
                        Text(camera.errorMessage ?? "A inicializar câmara…")
                            .font(.subheadline)
                            .foregroundColor(Tokens.textMuted)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                        Button("Tentar novamente") {
                            Task { await camera.requestPermissionsAndStart(wantAudio: store.prefs.recordAudio) }
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Tokens.accent)
                        .cornerRadius(10)
                    }
                }

                if showGrid {
                    RuleOfThirdsGrid()
                        .stroke(Color.white.opacity(0.28), lineWidth: 0.7)
                        .allowsHitTesting(false)
                }

                if camera.isFocusLocked {
                    Text("AE/AF LOCK")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Tokens.accent)
                        .cornerRadius(6)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .padding(.top, 14)
                }

                if camera.isRecording {
                    Text(String(format: "%.1f / 5.0 s", camera.elapsedSeconds))
                        .font(.caption.monospacedDigit().bold())
                        .foregroundColor(Tokens.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Tokens.error)
                        .cornerRadius(8)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .padding(.top, 14)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, 8)

            if showEVSlider {
                HStack(spacing: 12) {
                    Text("EV")
                        .font(.caption.bold())
                        .foregroundColor(Tokens.textMuted)
                    Slider(
                        value: Binding(
                            get: { camera.exposureEV },
                            set: { camera.setExposureEV($0) }
                        ),
                        in: camera.minEV...camera.maxEV
                    )
                    .tint(Tokens.accent)
                    Button("0") { camera.setExposureEV(0) }
                        .font(.caption)
                        .foregroundColor(Tokens.accent)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }

            // Origin Aware Menu (máx. 5 ações)
            let actions = OriginAwareMenu.build(
                for: .init(
                    presetId: selectedPresetId,
                    desqueeze: desqueeze.rawValue,
                    showGrid: showGrid,
                    torchOn: camera.torchOn,
                    hasTorch: camera.hasTorch,
                    audioEnabled: store.prefs.recordAudio
                )
            )
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(actions) { action in
                        Button {
                            handleOriginAction(action.id)
                        } label: {
                            Label(action.title, systemImage: action.systemImage)
                                .font(.caption.weight(.medium))
                                .foregroundColor(action.isActive ? .black : Tokens.textPrimary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(action.isActive ? Tokens.accent : Tokens.surfaceRaised)
                                .cornerRadius(20)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }

            // Botão circular Button-to-Progress 0 → 5s
            HStack(spacing: 28) {
                Menu {
                    ForEach(Presets.all) { preset in
                        Button(preset.name) {
                            selectedPresetId = preset.id
                            aspectRatio = AspectRatioOption(rawValue: preset.optics.aspectRatio) ?? aspectRatio
                            desqueeze = DesqueezeFactor(rawValue: preset.optics.desqueeze) ?? .f1_00
                        }
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "camera.filters")
                            .font(.title3)
                        Text("Look")
                            .font(.caption2)
                    }
                    .foregroundColor(Tokens.textPrimary)
                    .frame(width: 56)
                }

                Button {
                    if camera.isRecording {
                        camera.cancelRecording()
                    } else {
                        startFiveSecondTake()
                    }
                } label: {
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.35), lineWidth: 5)
                            .frame(width: 82, height: 82)
                        Circle()
                            .trim(from: 0, to: CGFloat(camera.recordingProgress))
                            .stroke(Tokens.error, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 82, height: 82)
                        Circle()
                            .fill(camera.isRecording ? Tokens.error : Tokens.accent)
                            .frame(width: camera.isRecording ? 44 : 64, height: camera.isRecording ? 44 : 64)
                            .animation(.easeInOut(duration: 0.15), value: camera.isRecording)
                    }
                }
                .disabled(!camera.isSessionRunning)

                Button {
                    camera.switchCamera(includeAudio: store.prefs.recordAudio)
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                            .font(.title3)
                        Text(camera.lensFacing.label)
                            .font(.caption2)
                    }
                    .foregroundColor(Tokens.textPrimary)
                    .frame(width: 56)
                }
            }
            .padding(.bottom, 16)
        }
    }

    private func handleOriginAction(_ id: String) {
        switch id {
        case "desqueeze":
            let all = DesqueezeFactor.allCases
            if let idx = all.firstIndex(of: desqueeze) {
                desqueeze = all[(idx + 1) % all.count]
            }
        case "grid":
            showGrid.toggle()
            store.prefs.showGrid = showGrid
            store.savePrefs()
        case "audio":
            store.prefs.recordAudio.toggle()
            store.savePrefs()
            camera.configureSession(facing: camera.lensFacing, includeAudio: store.prefs.recordAudio && camera.audioGranted)
        case "torch":
            camera.toggleTorch()
        case "flip":
            camera.switchCamera(includeAudio: store.prefs.recordAudio)
        default:
            break
        }
    }

    private func startFiveSecondTake() {
        let dayIdx = targetDayIndex
        camera.recordFiveSeconds { result in
            switch result {
            case .success(let payload):
                Task {
                    await store.preparePendingReview(
                        tempVideoURL: payload.url,
                        targetDayIndex: dayIdx,
                        audioEnabled: payload.audioEnabled,
                        lensFacing: camera.lensFacing,
                        aspectRatio: aspectRatio.rawValue,
                        desqueeze: desqueeze.rawValue,
                        presetId: selectedPresetId
                    )
                }
            case .failure(let error):
                camera.errorMessage = error.localizedDescription
            }
        }
    }
}

struct RuleOfThirdsGrid: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for i in 1...2 {
            let x = rect.width * CGFloat(i) / 3.0
            let y = rect.height * CGFloat(i) / 3.0
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: rect.height))
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: rect.width, y: y))
        }
        return path
    }
}

struct ReviewTakeView: View {
    let review: PendingReview
    let onSave: () -> Void
    let onRetake: () -> Void
    let onDiscard: () -> Void

    @State private var player: AVPlayer?

    var body: some View {
        VStack(spacing: 16) {
            Text("Rever tomada · Dia \(review.targetDayIndex)")
                .font(.headline)
                .foregroundColor(Tokens.textPrimary)
                .padding(.top, 12)

            if let player {
                VideoPlayer(player: player)
                    .cornerRadius(16)
                    .padding(.horizontal, 12)
            }

            Text(String(format: "%.2f s · %dx%d · %d fps · %@", Double(review.durationMs) / 1000.0, review.width, review.height, review.fps, review.audioEnabled ? "Com áudio" : "Mudo"))
                .font(.caption.monospacedDigit())
                .foregroundColor(Tokens.textMuted)

            HStack(spacing: 12) {
                Button(role: .destructive, action: onDiscard) {
                    Text("Descartar")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Tokens.surfaceRaised)
                        .foregroundColor(Tokens.error)
                        .cornerRadius(12)
                }

                Button(action: onRetake) {
                    Text("Regravar")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Tokens.surfaceRaised)
                        .foregroundColor(Tokens.textPrimary)
                        .cornerRadius(12)
                }

                Button(action: onSave) {
                    Text("Guardar")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Tokens.accent)
                        .foregroundColor(.black)
                        .cornerRadius(12)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .onAppear {
            let p = AVPlayer(url: review.tempVideoURL)
            player = p
            p.play()
        }
        .onDisappear {
            player?.pause()
        }
    }
}
