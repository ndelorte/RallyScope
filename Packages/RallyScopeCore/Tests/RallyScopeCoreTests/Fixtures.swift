import Foundation
import RallyScopeCore

enum Fixtures {
    static func singlesSetup(
        format: MatchFormat = .bestOf3,
        firstServer: Side = .a,
        seed: SeedMatchScore? = nil
    ) -> MatchSetup {
        .singles(playerA: UUID(), playerB: UUID(), format: format, firstServer: firstServer, seed: seed)
    }

    static func doublesSetup(
        format: MatchFormat = .bestOf3,
        firstServer: PlayerRef = PlayerRef(side: .a, slot: .first),
        teamAFirstServerSlot: TeamSlot = .first,
        teamBFirstServerSlot: TeamSlot = .first,
        seed: SeedMatchScore? = nil
    ) -> MatchSetup {
        let teamA = Team(first: UUID(), second: UUID())
        let teamB = Team(first: UUID(), second: UUID())
        return .doubles(
            teamA: teamA, teamB: teamB, format: format, firstServer: firstServer,
            teamAFirstServerSlot: teamAFirstServerSlot, teamBFirstServerSlot: teamBFirstServerSlot,
            seed: seed
        )
    }

    /// A plain, unclassified point (score-only mode).
    static func pt(_ winner: Side, serve: ServeNumber = .first) -> PointRecord {
        PointRecord(winner: winner, serveNumber: serve)
    }

    static func ace(_ side: Side, serve: ServeNumber = .first) -> PointRecord {
        PointRecord(winner: side, serveNumber: serve, detail: PointDetail(outcome: .ace, producingSide: side))
    }

    static func doubleFault(against side: Side) -> PointRecord {
        // `side` is the side that double-faulted; the opponent wins the point.
        PointRecord(
            winner: side.opponent, serveNumber: .second, isDoubleFault: true,
            detail: PointDetail(outcome: .doubleFault, producingSide: side)
        )
    }

    static func winner(_ side: Side, serve: ServeNumber = .first) -> PointRecord {
        PointRecord(winner: side, serveNumber: serve, detail: PointDetail(outcome: .winner, producingSide: side))
    }

    static func unforcedError(by side: Side, serve: ServeNumber = .first) -> PointRecord {
        PointRecord(winner: side.opponent, serveNumber: serve, detail: PointDetail(outcome: .unforcedError, producingSide: side))
    }

    static func forcedError(by side: Side, serve: ServeNumber = .first) -> PointRecord {
        PointRecord(winner: side.opponent, serveNumber: serve, detail: PointDetail(outcome: .forcedError, producingSide: side))
    }

    /// Repeats `winner` `n` times.
    static func many(_ winner: Side, _ n: Int) -> [PointRecord] {
        Array(repeating: pt(winner), count: n)
    }

    /// One clean 4-love game per entry, in order. Convenience for building
    /// whole-match fixtures where only the resulting game/set score matters.
    static func games(_ winners: [Side]) -> [PointRecord] {
        winners.flatMap { many($0, 4) }
    }
}
