import Foundation

/// Folds a point log into `MatchStatistics`, reusing `ScoringEngine` for
/// pre-point pressure/server context so pressure rules never drift from the
/// scoring rules (docs/architecture.md "Statistics").
public enum StatsEngine {
    public static func compute(setup: MatchSetup, points: [PointRecord]) -> MatchStatistics {
        var stats = MatchStatistics()

        for (index, point) in points.enumerated() {
            let preState = ScoringEngine.matchState(setup: setup, pointsBefore: points, index: index)
            let winner = point.winner
            let loser = winner.opponent

            apply(\.pointsWon, to: winner, in: &stats, delta: 1)

            if preState.pressure.isTiebreakPoint { stats.tiebreakPointsPlayed += 1 }
            if preState.pressure.isDeuce { stats.deucePointsPlayed += 1 }

            if let server = preState.nextServer {
                let serverSide = server.side
                let receiverSide = serverSide.opponent

                apply(\.servePointsPlayed, to: serverSide, in: &stats, delta: 1)
                apply(\.returnPointsPlayed, to: receiverSide, in: &stats, delta: 1)
                if winner == serverSide {
                    apply(\.servePointsWon, to: serverSide, in: &stats, delta: 1)
                } else {
                    apply(\.returnPointsWon, to: receiverSide, in: &stats, delta: 1)
                }

                switch point.serveNumber {
                case .first:
                    apply(\.firstServePointsPlayed, to: serverSide, in: &stats, delta: 1)
                    if winner == serverSide { apply(\.pointsWonOnFirstServe, to: serverSide, in: &stats, delta: 1) }
                case .second:
                    apply(\.secondServePointsPlayed, to: serverSide, in: &stats, delta: 1)
                    if winner == serverSide { apply(\.pointsWonOnSecondServe, to: serverSide, in: &stats, delta: 1) }
                }

                if let breakPointSide = preState.pressure.breakPointFor {
                    apply(\.breakPointsGenerated, to: breakPointSide, in: &stats, delta: 1)
                    apply(\.breakPointsFacedAsServer, to: serverSide, in: &stats, delta: 1)
                    if winner == breakPointSide {
                        apply(\.breakPointsConverted, to: breakPointSide, in: &stats, delta: 1)
                    } else {
                        apply(\.breakPointsSaved, to: serverSide, in: &stats, delta: 1)
                    }
                }
            }

            for side in preState.pressure.setPointFor {
                apply(\.setPointsFaced, to: side, in: &stats, delta: 1)
                if winner == side { apply(\.setPointsConverted, to: side, in: &stats, delta: 1) }
            }
            for side in preState.pressure.matchPointFor {
                apply(\.matchPointsFaced, to: side, in: &stats, delta: 1)
                if winner == side { apply(\.matchPointsConverted, to: side, in: &stats, delta: 1) }
            }

            // `isDoubleFault` is the single source of truth for both the
            // side- and player-level tallies (hardening-sprint finding
            // #4) — it's the only signal guaranteed present in score-only
            // mode, and `PointRecord.validate()` now enforces that
            // `detail.outcome == .doubleFault` can never disagree with it
            // whenever a detail is present. Reading the two independently
            // for different totals is exactly what let them diverge.
            if point.isDoubleFault {
                apply(\.doubleFaults, to: loser, in: &stats, delta: 1)
                // Defense in depth: only attribute to a player when the
                // detail actually agrees this was the double fault (an
                // unvalidated/malformed record could have `isDoubleFault`
                // true alongside a detail describing something else).
                if let detail = point.detail, detail.outcome == .doubleFault, let byPlayer = detail.byPlayer {
                    var tally = stats.playerTallies[byPlayer, default: PlayerOutcomeTally()]
                    tally.doubleFaults += 1
                    stats.playerTallies[byPlayer] = tally
                }
            }

            if let detail = point.detail, detail.outcome != .doubleFault {
                switch detail.outcome {
                case .ace: apply(\.aces, to: detail.producingSide, in: &stats, delta: 1)
                case .winner: apply(\.winners, to: detail.producingSide, in: &stats, delta: 1)
                case .forcedError: apply(\.forcedErrors, to: detail.producingSide, in: &stats, delta: 1)
                case .unforcedError: apply(\.unforcedErrors, to: detail.producingSide, in: &stats, delta: 1)
                case .doubleFault: break // excluded by the condition above
                }
                if let byPlayer = detail.byPlayer {
                    var tally = stats.playerTallies[byPlayer, default: PlayerOutcomeTally()]
                    switch detail.outcome {
                    case .ace: tally.aces += 1
                    case .winner: tally.winners += 1
                    case .forcedError: tally.forcedErrors += 1
                    case .unforcedError: tally.unforcedErrors += 1
                    case .doubleFault: break // excluded by the condition above
                    }
                    stats.playerTallies[byPlayer] = tally
                }
            }
        }

        let finalState = ScoringEngine.matchState(setup: setup, points: points)
        stats.sideA.gamesWon = totalGamesWon(.a, in: finalState)
        stats.sideB.gamesWon = totalGamesWon(.b, in: finalState)
        stats.sideA.setsWon = finalState.setsWonA
        stats.sideB.setsWon = finalState.setsWonB

        return stats
    }

    private static func totalGamesWon(_ side: Side, in state: MatchState) -> Int {
        var total = state.completedSets.reduce(0) { $0 + (side == .a ? $1.gamesA : $1.gamesB) }
        total += side == .a ? state.currentSetGamesA : state.currentSetGamesB
        return total
    }

    private static func apply(
        _ keyPath: WritableKeyPath<SideStatistics, Int>,
        to side: Side,
        in stats: inout MatchStatistics,
        delta: Int
    ) {
        if side == .a {
            stats.sideA[keyPath: keyPath] += delta
        } else {
            stats.sideB[keyPath: keyPath] += delta
        }
    }
}
