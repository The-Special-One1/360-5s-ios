import AVKit
import SwiftUI

struct DayDetailView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let dayIndex: Int

    @State private var noteText = ""
    @State private var integrityResult: Bool?
    @State private var player: AVPlayer?

    private var day: DayEntry? {
        store.days.first { $0.dayIndex == dayIndex }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let day {
                    let status = store.displayStatus(for: day)
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Dia \(day.dayIndex) · \(day.dateISO)")
                                    .font(.title3.bold())
                                    .foregroundColor(Tokens.textPrimary)
                                Text(status.label)
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(Tokens.accent)
                            }
                            Spacer()
                            Button {
                                store.toggleFavorite(dayIndex: day.dayIndex)
                            } label: {
                                Image(systemName: day.isFavorite ? "star.fill" : "star")
                                    .font(.title2)
                                    .foregroundColor(day.isFavorite ? Tokens.accent : Tokens.textMuted)
                            }
                        }

                        if let activeId = day.activeClipId,
                           let version = day.versions.first(where: { $0.clipId == activeId }) {
                            if let player {
                                VideoPlayer(player: player)
                                    .frame(height: 280)
                                    .cornerRadius(14)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                metaRow("Duração", String(format: "%.2f s", Double(version.durationMs) / 1000.0))
                                metaRow("Resolução", "\(version.width)×\(version.height) · \(version.fps) fps")
                                metaRow("Áudio", version.audioEnabled ? "Ativo" : "Mudo")
                                metaRow("SHA-256", String(version.sha256.prefix(18)) + "…")
                                if let sidecar = store.sidecar(for: version) {
                                    metaRow("Preset (filme)", Presets.byId(sidecar.film.presetId).name)
                                    metaRow("Ótica (original)", "\(sidecar.optics.aspectRatio) · \(String(format: "%.2f×", sidecar.optics.desqueeze))")
                                }
                            }
                            .padding(14)
                            .background(Tokens.surface)
                            .cornerRadius(12)

                            HStack(spacing: 10) {
                                Button {
                                    integrityResult = store.verifyIntegrity(for: day)
                                } label: {
                                    Label("Verificar SHA-256", systemImage: "checkmark.shield")
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(Tokens.surfaceRaised)
                                        .foregroundColor(Tokens.textPrimary)
                                        .cornerRadius(10)
                                }

                                Button {
                                    store.captureTargetDayIndex = day.dayIndex
                                    store.selectedTab = .capture
                                    dismiss()
                                } label: {
                                    Label("Regravar", systemImage: "arrow.clockwise")
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(Tokens.accent)
                                        .foregroundColor(.black)
                                        .cornerRadius(10)
                                }
                            }

                            if let ok = integrityResult {
                                Text(ok ? "Integridade confirmada: o original coincide com o SHA-256." : "Atenção: falha na verificação SHA-256!")
                                    .font(.caption)
                                    .foregroundColor(ok ? Tokens.success : Tokens.error)
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Ajustar look (não altera o vídeo original)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(Tokens.textMuted)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(Presets.all) { preset in
                                            Button(preset.shortName) {
                                                store.applyFilmPreset(to: day.dayIndex, presetId: preset.id)
                                            }
                                            .font(.caption.weight(.medium))
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(Tokens.surfaceRaised)
                                            .foregroundColor(Tokens.textPrimary)
                                            .cornerRadius(10)
                                        }
                                    }
                                }
                            }
                        } else {
                            VStack(spacing: 12) {
                                Image(systemName: "film")
                                    .font(.largeTitle)
                                    .foregroundColor(Tokens.textMuted)
                                Text(status == .missed ? "Dia em falta. Pode gravar agora como Recuperado." : "Ainda sem clipe para este dia.")
                                    .font(.subheadline)
                                    .foregroundColor(Tokens.textMuted)
                                    .multilineTextAlignment(.center)
                                if status == .missed || status == .today {
                                    Button {
                                        store.captureTargetDayIndex = day.dayIndex
                                        store.selectedTab = .capture
                                        dismiss()
                                    } label: {
                                        Text(status == .missed ? "Recuperar dia" : "Capturar hoje")
                                            .font(.headline)
                                            .foregroundColor(.black)
                                            .padding(.horizontal, 24)
                                            .padding(.vertical, 12)
                                            .background(Tokens.accent)
                                            .cornerRadius(12)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                            .background(Tokens.surface)
                            .cornerRadius(12)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Nota do dia")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(Tokens.textMuted)
                            TextField("Escreva uma memória breve…", text: $noteText, axis: .vertical)
                                .lineLimit(3...6)
                                .padding(12)
                                .background(Tokens.surface)
                                .cornerRadius(10)
                                .foregroundColor(Tokens.textPrimary)
                            Button("Guardar nota") {
                                store.updateNote(dayIndex: day.dayIndex, note: noteText)
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundColor(Tokens.accent)
                        }
                    }
                    .padding(16)
                    .onAppear {
                        noteText = day.note
                        if let activeId = day.activeClipId,
                           let version = day.versions.first(where: { $0.clipId == activeId }) {
                            player = AVPlayer(url: store.videoURL(for: version))
                        }
                    }
                    .onDisappear {
                        player?.pause()
                    }
                }
            }
            .background(Tokens.bg.ignoresSafeArea())
            .navigationTitle("Detalhe do dia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fechar") { dismiss() }
                }
            }
        }
    }

    private func metaRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundColor(Tokens.textMuted)
            Spacer()
            Text(value)
                .font(.caption.monospaced())
                .foregroundColor(Tokens.textPrimary)
        }
    }
}
