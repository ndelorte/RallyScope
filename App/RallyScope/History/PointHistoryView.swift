import SwiftUI
import RallyScopeCore

/// Full point history with the ability to correct any past point
/// (docs/product-spec.md §10). Editing replays the whole match from
/// scratch via `MatchRecord.replacePoint`, never patches counters.
struct PointHistoryView: View {
    let match: MatchRecord
    let players: [PlayerEntity]

    @Environment(\.dismiss) private var dismiss
    @State private var editingIndex: Int?

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(match.points.enumerated().reversed()), id: \.offset) { index, point in
                    Button {
                        editingIndex = index
                    } label: {
                        PointHistoryRow(index: index, point: point, name: name(for:))
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Theme.surface)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Historial de puntos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
            .overlay {
                if match.points.isEmpty {
                    Text("Todavía no se registraron puntos.")
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .sheet(item: indexBinding) { wrapped in
                PointEditSheet(match: match, index: wrapped.value, players: players)
            }
        }
    }

    private var indexBinding: Binding<PointIndex?> {
        Binding(
            get: { editingIndex.map(PointIndex.init) },
            set: { editingIndex = $0?.value }
        )
    }

    private func name(for side: Side) -> String {
        let team = match.setup.participants.team(for: side)
        return players.first(where: { $0.id == team.first })?.name ?? "Jugador"
    }
}

private struct PointIndex: Identifiable {
    let value: Int
    var id: Int { value }
}

private struct PointHistoryRow: View {
    let index: Int
    let point: PointRecord
    let name: (Side) -> String

    var body: some View {
        HStack {
            Text("#\(index + 1)")
                .font(Typography.caption)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 32, alignment: .leading)
            Text(name(point.winner))
                .font(Typography.body)
                .foregroundStyle(Theme.teamColor(for: point.winner))
            Spacer()
            if let outcome = point.detail?.outcome {
                Text(outcomeLabel(outcome))
                    .font(Typography.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Text(point.serveNumber == .first ? "1S" : "2S")
                .font(Typography.caption)
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private func outcomeLabel(_ outcome: PointOutcomeKind) -> String {
        switch outcome {
        case .ace: return "Ace"
        case .winner: return "Winner"
        case .forcedError: return "Error forzado"
        case .unforcedError: return "Error no forzado"
        case .doubleFault: return "Doble falta"
        }
    }
}
