import XCTest
@testable import RallyScope
import RallyScopeCore

/// Regression coverage for a hardening-sprint finding: `NewMatchView`
/// let the user pick *any* of the four doubles players as first server,
/// but hardcoded `teamAFirstServerSlot`/`teamBFirstServerSlot` to `.first`
/// when building the `MatchSetup`, so picking A2 or B2 as first server
/// silently started the match with A1/B1 serving instead.
///
/// These tests build the setup exactly the way `NewMatchView.start()`
/// does (via `DoublesServingSlots.compute`, extracted from that view so
/// it's testable without UI automation) and check the actual server for
/// four consecutive game slots — i.e. one full rotation of all four
/// players — for each of the four possible first-server choices.
final class DoublesFirstServerTests: XCTestCase {
    private let teamA = Team(first: UUID(), second: UUID())
    private let teamB = Team(first: UUID(), second: UUID())

    private func makeSetup(firstServer: PlayerRef) -> MatchSetup {
        let slots = DoublesServingSlots.compute(firstServer: firstServer)
        return .doubles(
            teamA: teamA, teamB: teamB, format: .bestOf3, firstServer: firstServer,
            teamAFirstServerSlot: slots.teamA, teamBFirstServerSlot: slots.teamB
        )
    }

    /// Server for each of the next `count` game slots, advancing by
    /// playing a clean 4-point game each time (winner is irrelevant to
    /// service rotation).
    private func serverSequence(setup: MatchSetup, count: Int) -> [PlayerRef] {
        var points: [PointRecord] = []
        var servers: [PlayerRef] = []
        for _ in 0..<count {
            let state = ScoringEngine.matchState(setup: setup, points: points)
            guard let server = state.nextServer else {
                XCTFail("expected a server while the match is still in progress")
                return servers
            }
            servers.append(server)
            points += Array(repeating: PointRecord(winner: .a), count: 4)
        }
        return servers
    }

    func test_A1AsFirstServer() {
        let setup = makeSetup(firstServer: PlayerRef(side: .a, slot: .first))
        let servers = serverSequence(setup: setup, count: 4)
        XCTAssertEqual(servers, [
            PlayerRef(side: .a, slot: .first),
            PlayerRef(side: .b, slot: .first),
            PlayerRef(side: .a, slot: .second),
            PlayerRef(side: .b, slot: .second),
        ])
    }

    func test_A2AsFirstServer() {
        let setup = makeSetup(firstServer: PlayerRef(side: .a, slot: .second))
        let servers = serverSequence(setup: setup, count: 4)
        XCTAssertEqual(servers[0], PlayerRef(side: .a, slot: .second), "A2 was explicitly chosen as first server")
        XCTAssertEqual(servers, [
            PlayerRef(side: .a, slot: .second),
            PlayerRef(side: .b, slot: .first),
            PlayerRef(side: .a, slot: .first),
            PlayerRef(side: .b, slot: .second),
        ])
    }

    func test_B1AsFirstServer() {
        let setup = makeSetup(firstServer: PlayerRef(side: .b, slot: .first))
        let servers = serverSequence(setup: setup, count: 4)
        XCTAssertEqual(servers, [
            PlayerRef(side: .b, slot: .first),
            PlayerRef(side: .a, slot: .first),
            PlayerRef(side: .b, slot: .second),
            PlayerRef(side: .a, slot: .second),
        ])
    }

    func test_B2AsFirstServer() {
        let setup = makeSetup(firstServer: PlayerRef(side: .b, slot: .second))
        let servers = serverSequence(setup: setup, count: 4)
        XCTAssertEqual(servers[0], PlayerRef(side: .b, slot: .second), "B2 was explicitly chosen as first server")
        XCTAssertEqual(servers, [
            PlayerRef(side: .b, slot: .second),
            PlayerRef(side: .a, slot: .first),
            PlayerRef(side: .b, slot: .first),
            PlayerRef(side: .a, slot: .second),
        ])
    }

    /// The full 4-player cycle must repeat identically starting from slot
    /// 4 (i.e. game 5) — server rotation must stay consistent indefinitely,
    /// not just for the first cycle.
    func test_fullCycleRepeatsConsistently() {
        for firstServer in [
            PlayerRef(side: .a, slot: .first), PlayerRef(side: .a, slot: .second),
            PlayerRef(side: .b, slot: .first), PlayerRef(side: .b, slot: .second),
        ] {
            let setup = makeSetup(firstServer: firstServer)
            let servers = serverSequence(setup: setup, count: 8)
            XCTAssertEqual(Array(servers[0..<4]), Array(servers[4..<8]), "the 4-player rotation must repeat identically every 4 games for firstServer \(firstServer)")
        }
    }
}
