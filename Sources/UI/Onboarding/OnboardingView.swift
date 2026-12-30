import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var store: AppStore
    @State private var step = 0
    @State private var projectName = "O Meu Ano 360/5s"
    @State private var startDate = Date()
    @State private var selectedPresetId = Presets.cinemaAnamorphic.id

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            if step == 0 {
                VStack(spacing: 18) {
                    Image("BrandImagotipo")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 260)
                        .padding(18)
                        .background(Color(hex: 0xF7F7F7))
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .shadow(color: .black.opacity(0.45), radius: 18, y: 10)

                    Text("A year. Five seconds a day.")
                        .font(.headline)
                        .foregroundColor(Tokens.accent)
                    Text("Um clipe de exatamente 5 segundos por dia durante 360 dias. O original nunca é alterado — a estética vive num ficheiro sidecar JSON.")
                        .font(.subheadline)
                        .foregroundColor(Tokens.textMuted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                Spacer()

                Button {
                    withAnimation { step = 1 }
                } label: {
                    Text("Começar projeto")
                        .font(.headline)
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Tokens.accent)
                        .cornerRadius(14)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text("Novo Projeto")
                            .font(.largeTitle.bold())
                            .foregroundColor(Tokens.textPrimary)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Nome")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(Tokens.textMuted)
                            TextField("O Meu Ano 360/5s", text: $projectName)
                                .padding(14)
                                .background(Tokens.surface)
                                .cornerRadius(12)
                                .foregroundColor(Tokens.textPrimary)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Data de início")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(Tokens.textMuted)
                            DatePicker("", selection: $startDate, displayedComponents: .date)
                                .datePickerStyle(.compact)
                                .labelsHidden()
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Tokens.surface)
                                .cornerRadius(12)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Preset inicial (podes mudar depois sem perder o original)")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(Tokens.textMuted)

                            ForEach(Presets.all) { preset in
                                Button {
                                    selectedPresetId = preset.id
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(preset.name)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundColor(Tokens.textPrimary)
                                            Text(preset.description)
                                                .font(.caption)
                                                .foregroundColor(Tokens.textMuted)
                                                .multilineTextAlignment(.leading)
                                        }
                                        Spacer()
                                        if selectedPresetId == preset.id {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundColor(Tokens.accent)
                                        }
                                    }
                                    .padding(12)
                                    .background(selectedPresetId == preset.id ? Tokens.surfaceRaised : Tokens.surface)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(selectedPresetId == preset.id ? Tokens.accent : Tokens.border, lineWidth: 1)
                                    )
                                    .cornerRadius(12)
                                }
                            }
                        }

                        Button {
                            store.createProject(name: projectName, startDate: startDate, presetId: selectedPresetId)
                        } label: {
                            Text("Criar e ir para a Câmara")
                                .font(.headline)
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Tokens.accent)
                                .cornerRadius(14)
                        }
                        .padding(.top, 8)
                    }
                    .padding(24)
                }
            }
        }
        .background(Tokens.bg.ignoresSafeArea())
    }
}
