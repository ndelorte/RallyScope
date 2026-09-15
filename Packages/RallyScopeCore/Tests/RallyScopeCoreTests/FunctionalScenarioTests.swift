import Foundation
import RallyScopeCore
import XCTest

// Whole-match fixtures per docs/testing.md §"Functional scenario fixtures".
// Each asserts final score *and* derived statistics, not just isolated
// rule checks.

final class FunctionalScenarioTests: XCTestCase {
    func test_scenario1_straightforwardTwoSetMatch() {
        let setup = Fixtures.singlesSetup(format: .bestOf3)
        var points = Fixtures.games([.b, .b, .b, .a, .a, .a, .a, .a, .a]) // set 1: 6-3 A
        points += Fixtures.games([.b, .b, .b, .b, .a, .a, .a, .a, .a, .a]) // set 2: 6-4 A
        let state = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(state.matchWinner, .a)
        expectEqual(state.completedSets.map { "\($0.gamesA)-\($0.gamesB)" }, ["6-3", "6-4"])
        let stats = StatsEngine.compute(setup: setup, points: points)
        expectEqual(stats.sideA.gamesWon, 12)
        expectEqual(stats.sideB.gamesWon, 7)
        expectEqual(stats.sideA.setsWon, 2)
    }

    func test_scenario2_threeSetMatchWithATiebreak() {
        let setup = Fixtures.singlesSetup(format: .bestOf3)
        var points: [PointRecord] = []
        for _ in 0..<6 { points += Fixtures.games([.a]); points += Fixtures.games([.b]) } // 6-6
        points += Fixtures.many(.a, 7) // tiebreak 7-0 -> set 1 to A, 7-6
        points += Fixtures.games([.a, .a, .a, .b, .b, .b, .b, .b, .b]) // set 2: 6-3 B
        points += Fixtures.games([.b, .b, .b, .b, .a, .a, .a, .a, .a, .a]) // set 3: 6-4 A
        let state = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(state.matchWinner, .a)
        expectEqual(state.completedSets.count, 3)
        expectEqual(state.completedSets[0].tiebreak?.pointsA, 7)
        expectEqual(state.completedSets[0].gamesA, 7)
        expectEqual(state.completedSets[0].gamesB, 6)
        expectEqual(state.completedSets[1].winner, .b)
        expectEqual(state.completedSets[2].winner, .a)
    }

    func test_scenario3_superTiebreakDecidedMatch() {
        let setup = Fixtures.singlesSetup(format: .bestOf3SuperTiebreakFinal)
        var points = Fixtures.games([.a, .a, .b, .b, .b, .b, .b, .b]) // set1 6-2 B
        expectEqual(ScoringEngine.matchState(setup: setup, points: points).completedSets.last?.winner, .b)
        points += Fixtures.games([.b, .b, .a, .a, .a, .a, .a, .a]) // set2 6-2 A
        let beforeFinal = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(beforeFinal.setsWonA, 1)
        expectEqual(beforeFinal.setsWonB, 1)
        expectTrue(beforeFinal.isSuperTiebreakSet)
        points += Fixtures.many(.b, 10)
        let final = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(final.matchWinner, .b)
        expectEqual(final.completedSets.last?.gamesA, 0)
        expectEqual(final.completedSets.last?.gamesB, 10)
    }

    func test_scenario4_noAdMatch() {
        let setup = Fixtures.singlesSetup(format: .noAdBestOf3)
        // Game 1 goes to deuce (3-3) then is decided by sudden death.
        var points = Fixtures.many(.a, 3) + Fixtures.many(.b, 3) + Fixtures.many(.b, 1) // B wins the sudden-death point
        let afterGame1 = ScoringEngine.matchState(setup: setup, points: points)
        expectNil(afterGame1.advantage, "no-ad matches never produce an advantage state")
        expectEqual(afterGame1.currentSetGamesB, 1)
        // Finish the rest of the match plainly: A takes the set 6-1, and set 2 6-2.
        points += Fixtures.games([.a, .a, .a, .a, .a, .a]) // 6 more games to A -> set1 6-1
        points += Fixtures.games([.b, .b, .a, .a, .a, .a, .a, .a]) // set2 6-2 A
        let final = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(final.matchWinner, .a)
        expectEqual(final.completedSets.first?.gamesA, 6)
        expectEqual(final.completedSets.first?.gamesB, 1)
    }

    func test_scenario5_shortSetsMatch() {
        let setup = Fixtures.singlesSetup(format: .shortSetsBestOf3)
        var points = Fixtures.games([.b, .a, .a, .a, .a]) // set1 4-1 A
        points += Fixtures.games([.b, .b, .a, .a, .a, .a]) // set2 4-2 A
        let state = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(state.matchWinner, .a)
        expectEqual(state.completedSets.map { $0.gamesA }, [4, 4])
        expectEqual(state.completedSets.map { $0.gamesB }, [1, 2])
    }

    func test_scenario6_doublesMatchWithPlayerAttribution() {
        let setup = Fixtures.doublesSetup(format: .bestOf3)
        let aFirst = PlayerRef(side: .a, slot: .first)
        let bSecond = PlayerRef(side: .b, slot: .second)

        var points: [PointRecord] = [
            PointRecord(winner: .a, detail: PointDetail(outcome: .ace, producingSide: .a, byPlayer: aFirst)),
        ]
        points += Fixtures.many(.a, 3) // finish game 1 4-0 for A
        points += Fixtures.games([.b, .b, .a, .a, .a, .a, .a, .a]) // remaining games -> set1 6-2 A
        points += [PointRecord(winner: .a, detail: PointDetail(outcome: .unforcedError, producingSide: .b, byPlayer: bSecond))]
        points += Fixtures.many(.a, 3) // finish that game
        points += Fixtures.games([.b, .b, .b, .a, .a, .a, .a, .a]) // rest of set2 -> 6-3 A

        let state = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(state.matchWinner, .a)
        expectEqual(state.completedSets[0].gamesA, 6)
        expectEqual(state.completedSets[0].gamesB, 2)

        let stats = StatsEngine.compute(setup: setup, points: points)
        expectEqual(stats.playerTallies[aFirst]?.aces, 1)
        expectEqual(stats.playerTallies[bSecond]?.unforcedErrors, 1)
        expectEqual(stats.sideA.aces, 1)
        expectEqual(stats.sideB.unforcedErrors, 1)

        // Service order across the whole match cycles through all 4 players.
        let firstServer = ScoringEngine.matchState(setup: setup, points: []).nextServer
        expectEqual(firstServer, PlayerRef(side: .a, slot: .first))
    }

    func test_scenario7_matchStartedFromSeededScore() {
        let seed = SeedMatchScore(completedSets: [SeedSetScore(gamesA: 6, gamesB: 3, winner: .a)], currentSetGamesA: 3, currentSetGamesB: 2)
        let setup = Fixtures.singlesSetup(format: .bestOf3, seed: seed)
        expectSuccess(seed.validate(format: setup.format))

        var points = Fixtures.games([.b, .b, .b, .b]) // set2 finishes 3-6 (B)
        let afterSet2 = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(afterSet2.completedSets.last?.winner, .b)
        expectEqual(afterSet2.setsWonA, 1)
        expectEqual(afterSet2.setsWonB, 1)

        points += Fixtures.games([.b, .b, .a, .a, .a, .a, .a, .a]) // set3 6-2 A
        let final = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(final.matchWinner, .a)

        let stats = StatsEngine.compute(setup: setup, points: points)
        expectEqual(stats.sideA.gamesWon, 6 + 3 + 6, "seeded games must be included in the final tally")
        expectEqual(stats.sideB.gamesWon, 3 + 6 + 2)
    }

    func test_scenario8_undoMidDeuce() {
        let setup = Fixtures.singlesSetup()
        var points = Fixtures.many(.a, 3) + Fixtures.many(.b, 3) + [Fixtures.pt(.a)] // advantage A
        let withAdvantage = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(withAdvantage.advantage, .a)
        points.removeLast() // undo
        let afterUndo = ScoringEngine.matchState(setup: setup, points: points)
        expectTrue(afterUndo.pressure.isDeuce)
        expectNil(afterUndo.advantage)
        // Play resumes correctly after the undo.
        points.append(Fixtures.pt(.b))
        let advB = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(advB.advantage, .b)
    }

    func test_scenario9_editingAnOldPoint() {
        let setup = Fixtures.singlesSetup(format: .bestOf3)
        var points = Fixtures.games([.a, .a, .a, .a, .a, .a]) // 6-0 set to A
        let winnerRef = PlayerRef(side: .a)
        points[0] = PointRecord(winner: .a, detail: PointDetail(outcome: .ace, producingSide: .a, byPlayer: winnerRef))
        let stats = StatsEngine.compute(setup: setup, points: points)
        expectEqual(stats.sideA.aces, 1)
        let state = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(state.completedSets.first?.gamesA, 6, "classifying an already-decisive point doesn't change the score")
    }

    func test_scenario10_retirementMidMatch() {
        let setup = Fixtures.singlesSetup(format: .bestOf3)
        var points = Fixtures.games([.a, .a, .a, .a, .a, .a]) // set 1 to A
        points += Fixtures.games([.a, .a]) // 2 games into set 2
        points += Fixtures.many(.a, 2) // 30-0 in the 3rd game of set 2
        let lifecycle = MatchLifecycleState.retired(side: .b, atPointIndex: points.count)
        let state = ScoringEngine.matchState(setup: setup, points: points)

        expectTrue(lifecycle.isTerminal)
        expectFalse(lifecycle.acceptsNewPoints)
        expectEqual(state.setsWonA, 1)
        expectEqual(state.currentSetGamesA, 2)
        expectEqual(state.gamePointsA, 2)
        // The pure engine has no concept of retirement — from its
        // perspective the match isn't decided (A leads 1 set to 0, hasn't
        // reached match point), so `canRecordPoint` says yes. Blocking a
        // stray point recorded after retirement (a UI bug, say) is
        // therefore entirely `lifecycle.acceptsNewPoints`'s job (already
        // asserted false above), not something the engine enforces on its
        // own — this asserts that split responsibility explicitly instead
        // of a tautological `false && X` that passed regardless of what
        // `canRecordPoint` returned.
        expectTrue(ScoringEngine.canRecordPoint(setup: setup, existingPoints: points), "the engine alone doesn't know the match was retired")
    }

    func test_scenario11_firstSecondServeAndDoubleFaultMix() {
        let setup = Fixtures.singlesSetup(firstServer: .a)
        let points: [PointRecord] = [
            Fixtures.ace(.a, serve: .first),
            Fixtures.pt(.a, serve: .first),
            Fixtures.doubleFault(against: .a),
            Fixtures.pt(.b, serve: .second),
        ]
        // Game: A ace(1st), A wins(1st) -> 30-0; DF(2nd) -> 30-15; B wins on A's 2nd serve -> 30-30.
        let stats = StatsEngine.compute(setup: setup, points: points)
        expectEqual(stats.sideA.servePointsPlayed, 4)
        expectEqual(stats.sideA.firstServePointsPlayed, 2)
        expectEqual(stats.sideA.secondServePointsPlayed, 2)
        expectEqual(stats.sideA.pointsWonOnFirstServe, 2)
        expectEqual(stats.sideA.pointsWonOnSecondServe, 0)
        expectEqual(stats.sideA.doubleFaults, 1)
        expectEqual(stats.sideA.aces, 1)
        expectTrue(abs(stats.sideA.firstServePercentage - 0.5) < 0.0001)
    }

    func test_scenario12_matchWithSomeScoreOnlyPoints() {
        let setup = Fixtures.singlesSetup(format: .bestOf3)
        var points = Fixtures.many(.a, 4) // plain, unclassified game
        points.append(Fixtures.ace(.a)) // start game 2 with one classified point
        points += Fixtures.many(.a, 3) // finish game 2 plainly
        points += Fixtures.games([.a, .a, .a, .a]) // finish set 6-0
        let state = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(state.completedSets.first?.gamesA, 6, "score-only points must still produce a correct score")
        let stats = StatsEngine.compute(setup: setup, points: points)
        expectEqual(stats.sideA.aces, 1, "only the one classified point should count toward outcome stats")
        expectEqual(stats.sideA.pointsWon, 24, "every point counts toward points won regardless of classification")
    }

}
