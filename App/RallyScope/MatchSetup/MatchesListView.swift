import SwiftUI
import SwiftData
import RallyScopeCore

struct MatchesListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MatchRecord.updatedAt, order: .reverse) private var matches: [MatchRecord]
    @Query private var playerEntities: [PlayerEntity]

    @State private var isPresentingNewMatch = false
    @State private var deleteErrorMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                if matches.isEmpty {
                    emptyState
                } else {
                    List {
                        ForEach(matches) { match in
                            NavigationLink(value: match) {
                                MatchRow(match: match, players: playerEntities)
                            }
                            .listRowBackground(Theme.surface)
                        }
                        .onDelete(perform: delete)
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("RallyScope")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isPresentingNewMatch = true
                    } label: {
                        Label("Nuevo partido", systemImage: "plus")
                    }
                }
            }
            .navigationDestination(for: MatchRecord.self) { match in
                destination(for: match)
            }
            .sheet(isPresented: $isPresentingNewMatch) {
                NewMatchView()
            }
            .persistenceErrorAlert($deleteErrorMessage)
        }
    }

    @ViewBuilder
    private func destination(for match: MatchRecord) -> some View {
        if match.isCorrupted {
            CorruptedMatchView(match: match)
        } else if match.lifecycle.isTerminal {
            MatchSummaryView(match: match, players: playerEntities)
        } else {
            LiveScoringView(match: match)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "sportscourt")
                .font(.system(size: 44))
                .foregroundStyle(Theme.textSecondary)
            Text("Todavía no hay partidos")
                .font(Typography.headline)
                .foregroundStyle(Theme.textPrimary)
            Text("Creá un partido para empezar a llevar el marcador.")
                .font(Typography.body)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            Button {
                isPresentingNewMatch = true
            } label: {
                Text("Crear el primer partido")
                    .font(Typography.headline)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .padding(.top, 8)
        }
        .padding(32)
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(matches[index])
        }
        do {
            try modelContext.save()
        } catch {
            // See PlayersListView.delete(at:) for why this rollback matters:
            // a @Query-backed list already reflects an unsaved delete.
            modelContext.rollback()
            deleteErrorMessage = "No se pudo eliminar el partido: \(error.localizedDescription)"
        }
    }
}

private struct MatchRow: View {
    let match: MatchRecord
    let players: [PlayerEntity]

    var body: some View {
        HStack(spacing: 12) {
            if match.isCorrupted {
                Label("No se puede leer este partido", systemImage: "exclamationmark.triangle.fill")
                    .font(Typography.headline)
                    .foregroundStyle(Theme.danger)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(participantsLabel)
                        .font(Typography.headline)
                        .foregroundStyle(Theme.textPrimary)
                    HStack(spacing: 6) {
                        statusBadge
                        Text(scoreSummary)
                            .font(Typography.caption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }

    private func name(for id: UUID) -> String {
        players.first(where: { $0.id == id })?.name ?? "Jugador"
    }

    private var participantsLabel: String {
        let p = match.setup.participants
        if p.kind == .singles {
            return "\(name(for: p.teamA.first)) vs \(name(for: p.teamB.first))"
        } else {
            let a2 = p.teamA.second.map(name(for:)) ?? ""
            let b2 = p.teamB.second.map(name(for:)) ?? ""
            return "\(name(for: p.teamA.first))/\(a2) vs \(name(for: p.teamB.first))/\(b2)"
        }
    }

    private var scoreSummary: String {
        let state = match.state
        let sets = state.completedSets.map { "\($0.gamesA)-\($0.gamesB)" }.joined(separator: ", ")
        if sets.isEmpty { return "Sin empezar" }
        return sets
    }

    private var statusBadge: some View {
        Text(statusLabel)
            .font(Typography.label)
            .foregroundStyle(statusColor)
    }

    private var statusLabel: String {
        switch match.lifecycle {
        case .draft: return "Borrador"
        case .inProgress: return "En curso"
        case .paused: return "Pausado"
        case .completed: return "Finalizado"
        case .retired: return "Abandonado"
        case .walkover: return "Walkover"
        }
    }

    private var statusColor: Color {
        switch match.lifecycle {
        case .inProgress: return Theme.accent
        case .paused: return Theme.textSecondary
        case .completed: return Theme.success
        case .retired, .walkover: return Theme.danger
        case .draft: return Theme.textSecondary
        }
    }
}
