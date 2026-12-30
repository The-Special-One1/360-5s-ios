import SwiftUI

struct StudioView: View {
    @EnvironmentObject var store: AppStore
    @State private var globalPresetId = Presets.cinemaAnamorphic.id

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Resumo Time Capsule
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Time Capsule")
                            .font(.caption.weight(.bold))
                            .foregroundColor(Tokens.accent)
                        Text(store.activeProject?.name ?? "360/5s")
                            .font(.title2.bold())
                            .foregroundColor(Tokens.textPrimary)
                        let totalSeconds = store.capturedCount * 5
                        Text("\(store.capturedCount) clipes · \(totalSeconds) s de filme bruto (meta: 1800 s)")
                            .font(.subheadline)
                            .foregroundColor(Tokens.textMuted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(Tokens.surface)
                    .cornerRadius(14)

                    // Look Global (não-destrutivo)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Global Look")
                            .font(.headline)
                            .foregroundColor(Tokens.textPrimary)
                        Text("Aplica o estilo de filme a todos os sidecars JSON sem tocar nos ficheiros originais.")
                            .font(.caption)
                            .foregroundColor(Tokens.textMuted)

                        Picker("Preset global", selection: $globalPresetId) {
                            ForEach(Presets.all) { preset in
                                Text(preset.name).tag(preset.id)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(Tokens.accent)

                        Button {
                            store.applyGlobalLook(presetId: globalPresetId)
                        } label: {
                            Text("Aplicar a todos os clipes")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Tokens.surfaceRaised)
                                .foregroundColor(Tokens.accent)
                                .cornerRadius(10)
                        }
                    }
                    .padding(16)
                    .background(Tokens.surface)
                    .cornerRadius(14)

                    // Exportações
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Exportar")
                            .font(.headline)
                            .foregroundColor(Tokens.textPrimary)

                        ForEach(ExportKind.allCases) { kind in
                            Button {
                                store.startExport(kind: kind)
                            } label: {
                                HStack {
                                    Text(kind.rawValue)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundColor(Tokens.textPrimary)
                                    Spacer()
                                    Image(systemName: kind == .backupZip ? "archivebox" : "square.and.arrow.up")
                                        .foregroundColor(Tokens.accent)
                                }
                                .padding(12)
                                .background(Tokens.surfaceRaised)
                                .cornerRadius(10)
                            }
                        }
                    }
                    .padding(16)
                    .background(Tokens.surface)
                    .cornerRadius(14)

                    // Fila de render
                    if !store.renderJobs.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Fila de exportação")
                                .font(.headline)
                                .foregroundColor(Tokens.textPrimary)

                            ForEach(store.renderJobs) { job in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(job.kind.rawValue)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundColor(Tokens.textPrimary)
                                        Spacer()
                                        Text(job.status.label)
                                            .font(.caption.weight(.bold))
                                            .foregroundColor(job.status == .completed ? Tokens.success : (job.status == .failed ? Tokens.error : Tokens.accent))
                                    }
                                    if job.status == .rendering || job.status == .queued {
                                        ProgressView(value: job.progress)
                                            .tint(Tokens.accent)
                                        Button("Cancelar") {
                                            store.cancelJob(job.id)
                                        }
                                        .font(.caption)
                                        .foregroundColor(Tokens.error)
                                    }
                                    if let err = job.errorMessage {
                                        Text(err)
                                            .font(.caption2)
                                            .foregroundColor(Tokens.error)
                                    }
                                    if let path = job.outputPath, job.status == .completed {
                                        Text(URL(fileURLWithPath: path).lastPathComponent)
                                            .font(.caption2.monospaced())
                                            .foregroundColor(Tokens.textMuted)
                                    }
                                }
                                .padding(12)
                                .background(Tokens.surfaceRaised)
                                .cornerRadius(10)
                            }
                        }
                        .padding(16)
                        .background(Tokens.surface)
                        .cornerRadius(14)
                    }
                }
                .padding(16)
            }
            .background(Tokens.bg.ignoresSafeArea())
            .navigationTitle("Studio")
        }
    }
}
