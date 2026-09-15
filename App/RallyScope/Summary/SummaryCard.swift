import SwiftUI
import RallyScopeCore

/// The match-result header: names, final set score line, and who won.
/// Shared between the in-app summary screen and the exported share card so
/// both use the same visual language (docs/product-spec.md §12).
struct SummaryCard: View {
    let match: MatchRecord
    let players: [PlayerEntity]

    private var state: MatchState { match.state }

    var body: some View {
        VStack(spacing: 16) {
            resultBadge
            HStack(alignment: .top) {
                nameColumn(.a)
                Spacer()
                setsColumn
                Spacer()
                nameColumn(.b)
            }
        }
        .padding(20)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Metrics.cornerRadius))
    }

    private var resultBadge: some View {
        Text(resultText)
            .font(Typography.caption)
            .foregroundStyle(Theme.textSecondary)
    }

    private var resultText: String {
        switch match.lifecycle {
        case .completed:
            guard let winner = state.matchWinner else { return "Partido finalizado" }
            return "\(name(winner)) ganó el partido"
        case .retired(let side, _):
            return "\(name(side.opponent)) gana por abandono"
        case .walkover(let winner):
            return "\(name(winner)) gana por walkover"
        default:
            return "Partido en curso"
        }
    }

    private func nameColumn(_ side: Side) -> some View {
        VStack(alignment: side == .a ? .leading : .trailing, spacing: 4) {
            Text(name(side))
                .font(Typography.headline)
                .foregroundStyle(Theme.teamColor(for: side))
            if state.matchWinner == side {
                Image(systemName: "trophy.fill")
                    .foregroundStyle(Theme.accent)
            }
        }
    }

    private var setsColumn: some View {
        VStack(spacing: 4) {
            ForEach(Array(state.completedSets.enumerated()), id: \.offset) { _, set in
                Text("\(set.gamesA)–\(set.gamesB)")
                    .font(Typography.scoreSecondary)
                    .foregroundStyle(Theme.textPrimary)
            }
        }
    }

    private func name(_ side: Side) -> String {
        let team = match.setup.participants.team(for: side)
        let first = players.first(where: { $0.id == team.first })?.name ?? "Jugador"
        guard let secondID = team.second else { return first }
        let second = players.first(where: { $0.id == secondID })?.name ?? ""
        return "\(first)/\(second)"
    }
}
