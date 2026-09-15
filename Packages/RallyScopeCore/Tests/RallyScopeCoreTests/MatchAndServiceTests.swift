import Foundation
import RallyScopeCore

func test_singlesServiceAlternatesEveryGame() {
    let setup = Fixtures.singlesSetup(firstServer: .a)
    let initial = ScoringEngine.matchState(setup: setup, points: [])
    expectEqual(initial.nextServer?.side, .a, "A serves the match's first game")

    let afterGame1 = ScoringEngine.matchState(setup: setup, points: Fixtures.many(.a, 4))
    expectEqual(afterGame1.nextServer?.side, .b, "service alternates after game 1")

    let afterGame2 = ScoringEngine.matchState(setup: setup, points: Fixtures.many(.a, 8))
    expectEqual(afterGame2.nextServer?.side, .a, "service alternates back after game 2")
}

func test_singlesServiceSurvivesIntoNextSetAlternation() {
    let setup = Fixtures.singlesSetup(firstServer: .a)
    // 6 games in set 1, all won by A in 4-love games: 6 games completed -> slot 6 -> server should be order[6 % 2] = order[0] = A? Let's check parity: 6 games completed means slots 0..5 consumed; next slot index is 6, 6 % 2 == 0 -> A serves again. This matches real tennis (12 total games would flip back to A, 6 flips back to A too since alternation period is 2: even slot -> first server).
    let points = (0..<6).flatMap { _ in Fixtures.many(.a, 4) }
    let state = ScoringEngine.matchState(setup: setup, points: points)
    expectEqual(state.completedSets.count, 1)
    expectEqual(state.nextServer?.side, .a, "after 6 games (even count) the original first server serves again")
}

func test_tiebreakServiceRotationSingles() {
    let setup = Fixtures.singlesSetup(firstServer: .a)
    var points: [PointRecord] = []
    for _ in 0..<6 { points += Fixtures.many(.a, 4); points += Fixtures.many(.b, 4) }
    // 12 games completed (6-6), slot index 12, 12 % 2 == 0 -> A serves point 0 of the tiebreak.
    let start = ScoringEngine.matchState(setup: setup, points: points)
    expectTrue(start.inTiebreak)
    expectEqual(start.nextServer?.side, .a, "A serves the first point of the tiebreak (their turn in rotation)")

    let afterOne = ScoringEngine.matchState(setup: setup, points: points + Fixtures.many(.a, 1))
    expectEqual(afterOne.nextServer?.side, .b, "after the first tiebreak point, service passes to B for two points")

    let afterThree = ScoringEngine.matchState(setup: setup, points: points + Fixtures.many(.a, 3))
    expectEqual(afterThree.nextServer?.side, .a, "service returns to A after B's two points (1-2-2 pattern)")
}

func test_doublesServiceOrderRotatesAcrossFourPlayers() {
    let setup = Fixtures.doublesSetup()
    // order = [A.first, B.first, A.second, B.second]
    let game0 = ScoringEngine.matchState(setup: setup, points: [])
    expectEqual(game0.nextServer, PlayerRef(side: .a, slot: .first))

    let game1 = ScoringEngine.matchState(setup: setup, points: Fixtures.many(.a, 4))
    expectEqual(game1.nextServer, PlayerRef(side: .b, slot: .first))

    let game2 = ScoringEngine.matchState(setup: setup, points: Fixtures.many(.a, 8))
    expectEqual(game2.nextServer, PlayerRef(side: .a, slot: .second))

    let game3 = ScoringEngine.matchState(setup: setup, points: Fixtures.many(.a, 12))
    expectEqual(game3.nextServer, PlayerRef(side: .b, slot: .second))

    let game4 = ScoringEngine.matchState(setup: setup, points: Fixtures.many(.a, 16))
    expectEqual(game4.nextServer, PlayerRef(side: .a, slot: .first), "the 4-player order repeats every 4 games")
}

func test_doublesTiebreakServiceRotation() {
    // A fast format so the tiebreak triggers after just 1 game each (2 games -> slot index 2).
    let fastFormat = MatchFormat(setsToWinMatch: 2, regularSet: SetFormat(gamesToWin: 2, tiebreakAtGamesApiece: 1, tiebreakPoints: 7))
    let setup = Fixtures.doublesSetup(format: fastFormat)
    // order = [A.first, B.first, A.second, B.second]; slot index 2 -> base = order[2] = A.second
    var points = Fixtures.many(.a, 4) + Fixtures.many(.b, 4)
    let start = ScoringEngine.matchState(setup: setup, points: points)
    expectTrue(start.inTiebreak)
    expectEqual(start.nextServer, PlayerRef(side: .a, slot: .second), "tiebreak point 0 served by whoever's turn it was in the fixed order")

    points.append(Fixtures.pt(.a)) // tiebreak point 1
    let p1 = ScoringEngine.matchState(setup: setup, points: points)
    expectEqual(p1.nextServer, PlayerRef(side: .b, slot: .second), "next server in order serves the next two points")

    points.append(Fixtures.pt(.a)) // point 2
    let p2 = ScoringEngine.matchState(setup: setup, points: points)
    expectEqual(p2.nextServer, PlayerRef(side: .b, slot: .second), "still the same server for their second consecutive point")

    points.append(Fixtures.pt(.a)) // point 3
    let p3 = ScoringEngine.matchState(setup: setup, points: points)
    expectEqual(p3.nextServer, PlayerRef(side: .a, slot: .first), "rotation continues to the next player in the fixed 4-person order")
}

func test_manualServerCorrection() {
    let setup0 = Fixtures.singlesSetup(firstServer: .a)
    // Without correction, slot 1 (game 2) would be served by B.
    let uncorrected = ScoringEngine.matchState(setup: setup0, points: Fixtures.many(.a, 4))
    expectEqual(uncorrected.nextServer?.side, .b)

    // Correct: actually A is serving game 2 (slot index 1) too (e.g. a mistracked game earlier).
    var corrected = setup0
    corrected.serverAnchors = [ServerAnchor(atSlotIndex: 1, server: PlayerRef(side: .a))]
    let afterCorrection = ScoringEngine.matchState(setup: corrected, points: Fixtures.many(.a, 4))
    expectEqual(afterCorrection.nextServer?.side, .a, "manual correction overrides the computed rotation from that slot onward")

    // Rotation should continue normally (alternating) *from* the corrected slot.
    let nextSlot = ScoringEngine.matchState(setup: corrected, points: Fixtures.many(.a, 8))
    expectEqual(nextSlot.nextServer?.side, .b, "rotation continues normally after the corrected slot")
}

func test_breakPointSetPointMatchPointDetection() {
    let setup = Fixtures.singlesSetup(format: .singleSet, firstServer: .a)
    // Run A to 5 games, B to 0, then B needs this game to avoid a bagel but
    // more usefully: put A serving at 5-0 in games, love-40 in the game
    // (three points to B). Winning the next point would break serve AND
    // give B... no, let's keep it simple: A serving, 0-40 -> break point
    // for B; if A were instead one point from the SET, that would also be
    // a set point. Use a plain break-point-only scenario first.
    let toLoveForty = Fixtures.many(.b, 3)
    let pre = ScoringEngine.matchState(setup: setup, pointsBefore: toLoveForty, index: 3)
    expectEqual(pre.pressure.breakPointFor, .b, "0-40 on A's serve is a break point for B")

    let bSaves = false
    _ = bSaves
}

func test_setPointAndMatchPointDetection() {
    let setup = Fixtures.singlesSetup(format: .singleSet, firstServer: .a)
    // A wins 5 games to love, then leads 40-0 in the 6th game: winning the
    // next point wins the game, the set, and (since it's a single-set
    // match) the match too.
    var points = (0..<5).flatMap { _ in Fixtures.many(.a, 4) }
    points += Fixtures.many(.a, 3)
    let state = ScoringEngine.matchState(setup: setup, points: points)
    expectTrue(state.pressure.setPointFor.contains(.a), "40-0 serving for the set is a set point")
    expectTrue(state.pressure.matchPointFor.contains(.a), "in a single-set match this is also match point")
}

let matchAndServiceTests: [(String, () -> Void)] = [
    ("test_singlesServiceAlternatesEveryGame", test_singlesServiceAlternatesEveryGame),
    ("test_singlesServiceSurvivesIntoNextSetAlternation", test_singlesServiceSurvivesIntoNextSetAlternation),
    ("test_tiebreakServiceRotationSingles", test_tiebreakServiceRotationSingles),
    ("test_doublesServiceOrderRotatesAcrossFourPlayers", test_doublesServiceOrderRotatesAcrossFourPlayers),
    ("test_doublesTiebreakServiceRotation", test_doublesTiebreakServiceRotation),
    ("test_manualServerCorrection", test_manualServerCorrection),
    ("test_breakPointSetPointMatchPointDetection", test_breakPointSetPointMatchPointDetection),
    ("test_setPointAndMatchPointDetection", test_setPointAndMatchPointDetection),
]
