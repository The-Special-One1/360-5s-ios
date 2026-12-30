import SwiftUI

/// Definições da app.
/// Nota: A secção "Identidade Visual" / explicação dos logotipos foi removida conforme pedido.
struct SettingsView: View {
    @EnvironmentObject var store: AppStore
    @State private var showNewProjectSheet = false
    @State private var newProjectName = ""
    @State private var newProjectDate = Date()
    @State private var newProjectPreset = Presets.cinemaAnamorphic.id
    @State private var reminderTime = Date()
    @State private var storageText = "A calcular…"

    var body: some View {
        NavigationStack {
            Form {
                Section("Projeto ativo") {
                    if let active = store.activeProject {
                        HStack {
                            Text("Nome")
                            Spacer()
                            Text(active.name).foregroundColor(Tokens.textMuted)
                        }
                        HStack {
                            Text("Início")
                            Spacer()
                            Text(active.startDateISO).foregroundColor(Tokens.textMuted)
                        }
                    }

                    if store.projects.count > 1 {
                        ForEach(store.projects) { proj in
                            Button {
                                store.selectProject(proj)
                                refreshStorage()
                            } label: {
                                HStack {
                                    Text(proj.name)
                                    Spacer()
                                    if proj.id == store.activeProject?.id {
                                        Image(systemName: "checkmark").foregroundColor(Tokens.accent)
                                    }
                                }
                            }
                        }
                    }

                    Button("Criar novo projeto") {
                        showNewProjectSheet = true
                    }
                    .foregroundColor(Tokens.accent)
                }

                Section("Predefinições de captura") {
                    Toggle("Mostrar grelha", isOn: Binding(
                        get: { store.prefs.showGrid },
                        set: { store.prefs.showGrid = $0; store.savePrefs() }
                    ))
                    Toggle("Gravar áudio", isOn: Binding(
                        get: { store.prefs.recordAudio },
                        set: { store.prefs.recordAudio = $0; store.savePrefs() }
                    ))
                    Picker("Câmara padrão", selection: Binding(
                        get: { store.prefs.defaultLensFacing },
                        set: { store.prefs.defaultLensFacing = $0; store.savePrefs() }
                    )) {
                        ForEach(LensFacing.allCases) { f in
                            Text(f.label).tag(f)
                        }
                    }
                }

                Section("Lembrete diário") {
                    Toggle("Ativar notificação diária", isOn: Binding(
                        get: { store.prefs.reminderEnabled },
                        set: { enabled in
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
                            Task {
                                await store.updateReminder(enabled: enabled, hour: comps.hour ?? 19, minute: comps.minute ?? 0)
                            }
                        }
                    ))
                    DatePicker("Hora", selection: $reminderTime, displayedComponents: .hourAndMinute)
                        .onChange(of: reminderTime) { newValue in
                            guard store.prefs.reminderEnabled else { return }
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                            Task {
                                await store.updateReminder(enabled: true, hour: comps.hour ?? 19, minute: comps.minute ?? 0)
                            }
                        }
                }

                Section("Armazenamento") {
                    HStack {
                        Text("Espaço usado")
                        Spacer()
                        Text(storageText).foregroundColor(Tokens.textMuted)
                    }
                    Button("Limpar cache (thumbnails e renders temporários)") {
                        _ = store.clearCache()
                        refreshStorage()
                    }
                    .foregroundColor(Tokens.accent)
                }

                Section("Capacidades reais deste iPhone") {
                    let cap = store.capabilities
                    capRow("Nível", cap.tier.rawValue)
                    capRow("4K 30 fps", cap.supports4K30 ? "Sim" : "Não")
                    capRow("4K 60 fps", cap.supports4K60 ? "Sim" : "Não")
                    capRow("10-bit HDR (HLG)", cap.supports10BitHDR ? "Sim" : "Não")
                    capRow("Apple Log", cap.supportsAppleLog ? "Sim" : "Não")
                    capRow("ProRes", cap.supportsProRes ? "Sim" : "Não")
                    capRow("Foco manual (lock)", cap.supportsManualFocus ? "Sim" : "Não")
                    capRow("Lanterna", cap.supportsTorch ? "Sim" : "Não")
                    Text(cap.tier.detail)
                        .font(.caption)
                        .foregroundColor(Tokens.textMuted)
                }

                Section("Sobre") {
                    HStack {
                        Text("Autor")
                        Spacer()
                        Text("Santo António").foregroundColor(Tokens.textPrimary)
                    }
                    HStack {
                        Text("Versão")
                        Spacer()
                        Text(AppConstants.engineVersion).foregroundColor(Tokens.textMuted)
                    }
                    HStack {
                        Text("Pipeline")
                        Spacer()
                        Text("Não-destrutivo (sidecar JSON)").foregroundColor(Tokens.textMuted)
                    }
                    Link(destination: URL(string: "https://github.com/The-Special-One1/360-5s-ios")!) {
                        HStack {
                            Text("Código & Suporte (GitHub)")
                            Spacer()
                            Image(systemName: "arrow.up.right.square")
                                .foregroundColor(Tokens.accent)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Tokens.bg.ignoresSafeArea())
            .navigationTitle("Definições")
            .onAppear {
                var comps = DateComponents()
                comps.hour = store.prefs.reminderHour
                comps.minute = store.prefs.reminderMinute
                if let d = Calendar.current.date(from: comps) {
                    reminderTime = d
                }
                refreshStorage()
            }
            .sheet(isPresented: $showNewProjectSheet) {
                NavigationStack {
                    Form {
                        TextField("Nome do projeto", text: $newProjectName)
                        DatePicker("Data de início", selection: $newProjectDate, displayedComponents: .date)
                        Picker("Preset inicial", selection: $newProjectPreset) {
                            ForEach(Presets.all) { p in
                                Text(p.name).tag(p.id)
                            }
                        }
                    }
                    .navigationTitle("Novo projeto")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancelar") { showNewProjectSheet = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Criar") {
                                store.createProject(name: newProjectName, startDate: newProjectDate, presetId: newProjectPreset)
                                showNewProjectSheet = false
                                refreshStorage()
                            }
                        }
                    }
                }
            }
        }
    }

    private func capRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value).foregroundColor(Tokens.textMuted)
        }
    }

    private func refreshStorage() {
        let bytes = store.projectStorageBytes()
        storageText = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
