import SwiftUI

enum JournalFilter: String, CaseIterable, Identifiable {
    case all = "Todos"
    case captured = "Capturados"
    case missed = "Em falta"
    case recovered = "Recuperados"
    case favorites = "Favoritos"

    var id: String { rawValue }
}

struct JournalView: View {
    @EnvironmentObject var store: AppStore
    @State private var filter: JournalFilter = .all
    @State private var selectedDayIndex: Int?

    private var filteredDays: [DayEntry] {
        store.days.filter { day in
            let st = store.displayStatus(for: day)
            switch filter {
            case .all: return true
            case .captured: return st == .captured
            case .missed: return st == .missed
            case .recovered: return st == .recovered
            case .favorites: return day.isFavorite
            }
        }
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 9)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Resumo e barra de progresso
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("\(store.capturedCount) / \(AppConstants.totalDays) dias")
                                .font(.title2.bold())
                                .foregroundColor(Tokens.textPrimary)
                            Spacer()
                            Text("Sequência: \(store.streakCount)d")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(Tokens.accent)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Tokens.surfaceRaised)
                                .cornerRadius(12)
                        }
                        ProgressView(value: Double(store.capturedCount), total: Double(AppConstants.totalDays))
                            .tint(Tokens.accent)
                        HStack(spacing: 12) {
                            legendDot(color: Tokens.success, text: "Capturado")
                            legendDot(color: Tokens.warning, text: "Recuperado")
                            legendDot(color: Tokens.accent, text: "Hoje")
                            legendDot(color: Tokens.error.opacity(0.6), text: "Em falta")
                        }
                        .font(.caption2)
                        .foregroundColor(Tokens.textMuted)
                    }
                    .padding(16)
                    .background(Tokens.surface)
                    .cornerRadius(14)

                    // Marcos
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(AppConstants.milestones, id: \.self) { m in
                                let reached = store.capturedCount >= m
                                Text("\(m)d")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(reached ? .black : Tokens.textMuted)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(reached ? Tokens.accent : Tokens.surface)
                                    .cornerRadius(10)
                            }
                        }
                    }

                    // Filtros
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(JournalFilter.allCases) { f in
                                Button {
                                    filter = f
                                } label: {
                                    Text(f.rawValue)
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(filter == f ? .black : Tokens.textPrimary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(filter == f ? Tokens.accent : Tokens.surface)
                                        .cornerRadius(16)
                                }
                            }
                        }
                    }

                    // Grelha dos 360 dias
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(filteredDays) { day in
                            let status = store.displayStatus(for: day)
                            Button {
                                selectedDayIndex = day.dayIndex
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(color(for: status))
                                        .frame(height: 36)
                                    Text("\(day.dayIndex)")
                                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                        .foregroundColor(status == .future ? Tokens.textMuted : Tokens.textPrimary)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    if day.isFavorite {
                                        Image(systemName: "star.fill")
                                            .font(.system(size: 7))
                                            .foregroundColor(Tokens.accent)
                                            .padding(3)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(Tokens.bg.ignoresSafeArea())
            .navigationTitle("Diário 360/5s")
            .sheet(item: Binding(
                get: { selectedDayIndex.map { DaySheetID(id: $0) } },
                set: { selectedDayIndex = $0?.id }
            )) { item in
                DayDetailView(dayIndex: item.id)
            }
        }
    }

    private func color(for status: DisplayDayStatus) -> Color {
        switch status {
        case .captured: return Tokens.success.opacity(0.65)
        case .recovered: return Tokens.warning.opacity(0.65)
        case .today: return Tokens.accent.opacity(0.45)
        case .missed: return Tokens.error.opacity(0.35)
        case .future: return Tokens.surface
        }
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(text)
        }
    }
}

private struct DaySheetID: Identifiable {
    let id: Int
}
