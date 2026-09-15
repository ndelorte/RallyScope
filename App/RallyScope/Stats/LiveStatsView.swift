import SwiftUI
import RallyScopeCore

/// Live in-match statistics (docs/product-spec.md §11). Read-only, purely
/// derived from the point log via `StatsEngine`.
struct LiveStatsView: View {
    let match: MatchRecord
    let players: [PlayerEntity]

    @Environment(\.dismiss) private var dismiss

    private var stats: MatchStatistics { match.statistics }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    header
                    StatTable(rows: rows, sideA: stats.sideA, sideB: stats.sideB)
                }
                .padding(Metrics.padding)
            }
            .background(Theme.background)
            .navigationTitle("Estadísticas")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }

    private var header: some View {
        HStack {
            Text(name(.a)).foregroundStyle(Theme.teamColor(for: .a))
            Spacer()
            Text(name(.b)).foregroundStyle(Theme.teamColor(for: .b))
        }
        .font(Typography.headline)
    }

    private func name(_ side: Side) -> String {
        let team = match.setup.participants.team(for: side)
        let first = players.first(where: { $0.id == team.first })?.name ?? "—"
        guard let secondID = team.second else { return first }
        let second = players.first(where: { $0.id == secondID })?.name ?? ""
        return "\(first)/\(second)"
    }

    private var rows: [StatRow] {
        [
            StatRow("Puntos ganados", \.pointsWon),
            StatRow("Games", \.gamesWon),
            StatRow("Sets", \.setsWon),
            StatRow("Aces", \.aces),
            StatRow("Dobles faltas", \.doubleFaults),
            StatRow("Winners", \.winners),
            StatRow("Errores forzados", \.forcedErrors),
            StatRow("Errores no forzados", \.unforcedErrors),
            StatRow("Puntos ganados al saque", \.servePointsWon),
            StatRow("Puntos ganados al resto", \.returnPointsWon),
            StatRow("Puntos con 1er saque", \.pointsWonOnFirstServe),
            StatRow("Puntos con 2do saque", \.pointsWonOnSecondServe),
            StatRow("Break points generados", \.breakPointsGenerated),
            StatRow("Break points convertidos", \.breakPointsConverted),
            StatRow("Break points salvados", \.breakPointsSaved),
        ]
    }
}

struct StatRow {
    let title: String
    let keyPath: KeyPath<SideStatistics, Int>
    init(_ title: String, _ keyPath: KeyPath<SideStatistics, Int>) {
        self.title = title
        self.keyPath = keyPath
    }
}

struct StatTable: View {
    let rows: [StatRow]
    let sideA: SideStatistics
    let sideB: SideStatistics

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                StatTableRow(
                    title: row.title,
                    valueA: sideA[keyPath: row.keyPath],
                    valueB: sideB[keyPath: row.keyPath]
                )
                if index < rows.count - 1 {
                    Divider().background(Theme.line)
                }
            }
        }
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Metrics.cornerRadius))
    }
}

struct StatTableRow: View {
    let title: String
    let valueA: Int
    let valueB: Int

    private var aLeads: Bool { valueA > valueB }
    private var bLeads: Bool { valueB > valueA }

    var body: some View {
        HStack {
            Text("\(valueA)")
                .font(Typography.headline.monospacedDigit())
                .foregroundStyle(aLeads ? Theme.teamA : Theme.textPrimary)
                .frame(width: 44, alignment: .trailing)
            Spacer()
            Text(title)
                .font(Typography.caption)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            Spacer()
            Text("\(valueB)")
                .font(Typography.headline.monospacedDigit())
                .foregroundStyle(bLeads ? Theme.teamB : Theme.textPrimary)
                .frame(width: 44, alignment: .leading)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .accessibilityElement(children: .combine)
    }
}
