import SwiftUI
import RallyScopeCore

/// Fixed-size, self-contained view rendered to a PNG for sharing
/// (docs/product-spec.md §14). Must carry its own opaque background and
/// not depend on safe areas, since `ImageRenderer` snapshots it in
/// isolation.
struct ShareCard: View {
    let match: MatchRecord
    let players: [PlayerEntity]

    private var stats: MatchStatistics { match.statistics }

    var body: some View {
        VStack(spacing: 20) {
            HStack(spacing: 6) {
                Circle().fill(Theme.accent).frame(width: 10, height: 10)
                Text("RALLYSCOPE")
                    .font(Typography.label)
                    .foregroundStyle(Theme.textSecondary)
            }
            SummaryCard(match: match, players: players)
            StatTable(rows: shareRows, sideA: stats.sideA, sideB: stats.sideB)
            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(width: 360, height: 640, alignment: .top)
        .background(Theme.background)
    }

    private var shareRows: [StatRow] {
        [
            StatRow("Aces", \.aces),
            StatRow("Dobles faltas", \.doubleFaults),
            StatRow("Winners", \.winners),
            StatRow("Errores no forzados", \.unforcedErrors),
            StatRow("Break points convertidos", \.breakPointsConverted),
            StatRow("Puntos totales", \.pointsWon),
        ]
    }
}
