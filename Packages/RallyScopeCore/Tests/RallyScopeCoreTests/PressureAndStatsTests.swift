import Foundation
import RallyScopeCore

func test_aceAndDoubleFaultStats() {
    let setup = Fixtures.singlesSetup(firstServer: .a)
    // A serves game 1: ace, ace, then a double fault (point to B), then A wins to love... adjust to a clean game.
    let points = [
        Fixtures.ace(.a, serve: .first),
        Fixtures.ace(.a, serve: .second),
        Fixtures.doubleFault(against: .a),
        Fixtures.pt(.a), // A wins the 4th point outright to close the game 3-1... not enough to win yet (3 for A after 3 points won of 4 played -> gamePointsA should be 3 after aces(2)+this point(1)=3, B has 1 from double fault). Need one more to win.
    ]
    let state = ScoringEngine.matchState(setup: setup, points: points)
    expectEqual(state.gamePointsA, 3)
    expectEqual(state.gamePointsB, 1)

    let stats = StatsEngine.compute(setup: setup, points: points)
    expectEqual(stats.sideA.aces, 2, "two aces recorded for A")
    expectEqual(stats.sideA.doubleFaults, 1, "A's double fault should count against A, not B")
    expectEqual(stats.sideB.doubleFaults, 0)
    expectEqual(stats.sideB.pointsWon, 1, "B only won the double-fault point")
}

func test_winnerAndErrorAttributionDoesNotDoubleCount() {
    let setup = Fixtures.singlesSetup(firstServer: .a)
    let points = [
        Fixtures.winner(.a),               // A hits a winner, A wins point
        Fixtures.unforcedError(by: .b),    // B errs, A wins point
        Fixtures.forcedError(by: .a),      // A errs (forced), B wins point
    ]
    let stats = StatsEngine.compute(setup: setup, points: points)
    expectEqual(stats.sideA.winners, 1)
    expectEqual(stats.sideB.unforcedErrors, 1)
    expectEqual(stats.sideA.forcedErrors, 1)
    // Total outcome tallies must equal total classified points (no double counting).
    let totalOutcomes = stats.sideA.winners + stats.sideA.unforcedErrors + stats.sideA.forcedErrors
        + stats.sideB.winners + stats.sideB.unforcedErrors + stats.sideB.forcedErrors
    expectEqual(totalOutcomes, 3)
    expectEqual(stats.sideA.pointsWon, 2)
    expectEqual(stats.sideB.pointsWon, 1)
}

func test_firstAndSecondServeStats() {
    let setup = Fixtures.singlesSetup(firstServer: .a)
    let points = [
        Fixtures.pt(.a, serve: .first),   // A wins on 1st serve
        Fixtures.pt(.b, serve: .second),  // A served 2nd, B won the point
        Fixtures.pt(.a, serve: .first),   // A wins on 1st serve
    ]
    let stats = StatsEngine.compute(setup: setup, points: points)
    expectEqual(stats.sideA.servePointsPlayed, 3)
    expectEqual(stats.sideA.firstServePointsPlayed, 2)
    expectEqual(stats.sideA.secondServePointsPlayed, 1)
    expectEqual(stats.sideA.pointsWonOnFirstServe, 2)
    expectEqual(stats.sideA.pointsWonOnSecondServe, 0)
    expectTrue(abs(stats.sideA.firstServePercentage - (2.0 / 3.0)) < 0.0001)
    expectEqual(stats.sideA.servePointsWon, 2)
    expectEqual(stats.sideB.returnPointsPlayed, 3)
    expectEqual(stats.sideB.returnPointsWon, 1)
}

func test_breakPointGeneratedConvertedSaved() {
    let setup = Fixtures.singlesSetup(format: .singleSet, firstServer: .a)
    // A serving. 0-40 (three points to B): one break point. B converts it.
    let converted = Fixtures.many(.b, 4)
    let statsConverted = StatsEngine.compute(setup: setup, points: converted)
    expectEqual(statsConverted.sideB.breakPointsGenerated, 1)
    expectEqual(statsConverted.sideB.breakPointsConverted, 1)
    expectEqual(statsConverted.sideA.breakPointsFacedAsServer, 1)
    expectEqual(statsConverted.sideA.breakPointsSaved, 0)

    // A serving. 0-40, then A saves it (wins the 4th point), eventually B wins the game after a 2nd break point.
    let saved = Fixtures.many(.b, 3) + [Fixtures.pt(.a)] + Fixtures.many(.b, 1)
    let statsSaved = StatsEngine.compute(setup: setup, points: saved)
    expectEqual(statsSaved.sideA.breakPointsSaved, 1, "A should have saved exactly one break point")
    expectEqual(statsSaved.sideB.breakPointsGenerated, 2, "0-40 and 15-40 are each their own break point opportunity")
    expectEqual(statsSaved.sideB.breakPointsConverted, 1, "only the second break point was converted")
}

func test_setAndMatchPointStats() {
    let setup = Fixtures.singlesSetup(format: .singleSet, firstServer: .a)
    var points = (0..<5).flatMap { _ in Fixtures.many(.a, 4) }
    points += Fixtures.many(.a, 3) // 40-0 serving for the set/match
    points.append(Fixtures.pt(.a)) // A converts
    let stats = StatsEngine.compute(setup: setup, points: points)
    expectEqual(stats.sideA.setPointsFaced, 1)
    expectEqual(stats.sideA.setPointsConverted, 1)
    expectEqual(stats.sideA.matchPointsFaced, 1)
    expectEqual(stats.sideA.matchPointsConverted, 1)
}

func test_doublesPlayerAttribution() {
    let setup = Fixtures.doublesSetup()
    let aFirst = PlayerRef(side: .a, slot: .first)
    let aSecond = PlayerRef(side: .a, slot: .second)
    let points = [
        PointRecord(winner: .a, detail: PointDetail(outcome: .ace, producingSide: .a, byPlayer: aFirst)),
        PointRecord(winner: .a, detail: PointDetail(outcome: .winner, producingSide: .a, byPlayer: aSecond)),
    ]
    let stats = StatsEngine.compute(setup: setup, points: points)
    expectEqual(stats.playerTallies[aFirst]?.aces, 1)
    expectEqual(stats.playerTallies[aSecond]?.winners, 1)
    expectEqual(stats.playerTallies[aSecond]?.aces ?? 0, 0, "the ace should not leak onto the other player's tally")
    expectEqual(stats.playerTallies[aFirst]?.winners ?? 0, 0)
    expectEqual(stats.sideA.aces, 1)
    expectEqual(stats.sideA.winners, 1)
}

func test_gamesAndSetsWonInStats() {
    let setup = Fixtures.singlesSetup(format: .bestOf3)
    var points = (0..<6).flatMap { _ in Fixtures.many(.a, 4) }
    points += Fixtures.many(.b, 4) // one game into set 2 for B
    let stats = StatsEngine.compute(setup: setup, points: points)
    expectEqual(stats.sideA.setsWon, 1)
    expectEqual(stats.sideA.gamesWon, 6)
    expectEqual(stats.sideB.gamesWon, 1)
}

let pressureAndStatsTests: [(String, () -> Void)] = [
    ("test_aceAndDoubleFaultStats", test_aceAndDoubleFaultStats),
    ("test_winnerAndErrorAttributionDoesNotDoubleCount", test_winnerAndErrorAttributionDoesNotDoubleCount),
    ("test_firstAndSecondServeStats", test_firstAndSecondServeStats),
    ("test_breakPointGeneratedConvertedSaved", test_breakPointGeneratedConvertedSaved),
    ("test_setAndMatchPointStats", test_setAndMatchPointStats),
    ("test_doublesPlayerAttribution", test_doublesPlayerAttribution),
    ("test_gamesAndSetsWonInStats", test_gamesAndSetsWonInStats),
]
