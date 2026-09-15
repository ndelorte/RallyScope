import Foundation
import RallyScopeCore

func test_pointProgression_loveToForty() {
    let setup = Fixtures.singlesSetup()
    let state = ScoringEngine.matchState(setup: setup, points: [Fixtures.pt(.a), Fixtures.pt(.a), Fixtures.pt(.a)])
    expectEqual(state.gamePointsA, 3, "A should be at 40")
    expectEqual(state.gamePointsB, 0, "B should be at love")
    expectEqual(state.gameScoreDisplay.a, "40")
    expectEqual(state.gameScoreDisplay.b, "0")
}

func test_deuceAndAdvantageCycle() {
    let setup = Fixtures.singlesSetup()
    let toDeuce = Fixtures.many(.a, 3) + Fixtures.many(.b, 3)
    let deuceState = ScoringEngine.matchState(setup: setup, points: toDeuce)
    expectEqual(deuceState.gamePointsA, 3, "deuce: A raw count")
    expectEqual(deuceState.gamePointsB, 3, "deuce: B raw count")
    expectNil(deuceState.advantage, "no advantage yet at deuce")
    expectTrue(deuceState.pressure.isDeuce, "pressure should flag deuce")

    let advA = ScoringEngine.matchState(setup: setup, points: toDeuce + [Fixtures.pt(.a)])
    expectEqual(advA.advantage, .a, "A should have advantage")
    expectEqual(advA.gameScoreDisplay.a, "Ad")

    let backToDeuce = ScoringEngine.matchState(setup: setup, points: toDeuce + [Fixtures.pt(.a), Fixtures.pt(.b)])
    expectNil(backToDeuce.advantage, "losing the advantage point returns to deuce")
    expectEqual(backToDeuce.gamePointsA, 3)
    expectEqual(backToDeuce.gamePointsB, 3)

    let gameWonByA = ScoringEngine.matchState(setup: setup, points: toDeuce + [Fixtures.pt(.a), Fixtures.pt(.a)])
    expectEqual(gameWonByA.currentSetGamesA, 1, "A should have won the game after holding advantage twice")
    expectEqual(gameWonByA.gamePointsA, 0, "game score resets after the game is won")
    expectNil(gameWonByA.advantage)
}

func test_gameWinByTwoWithoutDeuce() {
    let setup = Fixtures.singlesSetup()
    let state = ScoringEngine.matchState(setup: setup, points: Fixtures.many(.a, 4))
    expectEqual(state.currentSetGamesA, 1, "4-0 wins the game outright")
}

func test_noAdSuddenDeath() {
    let format = MatchFormat.noAdBestOf3
    let setup = Fixtures.singlesSetup(format: format)
    let toDeuce = Fixtures.many(.a, 3) + Fixtures.many(.b, 3)
    let atDeuce = ScoringEngine.matchState(setup: setup, points: toDeuce)
    expectNil(atDeuce.advantage, "no-ad never sets advantage")
    let decided = ScoringEngine.matchState(setup: setup, points: toDeuce + [Fixtures.pt(.b)])
    expectEqual(decided.currentSetGamesB, 1, "no-ad: next point wins the game outright")
    expectEqual(decided.currentSetGamesA, 0)
}

private func gamePoints(_ winner: Side) -> [PointRecord] { Fixtures.many(winner, 4) }

func test_setWonSixLove() {
    let setup = Fixtures.singlesSetup()
    let points = (0..<6).flatMap { _ in gamePoints(.a) }
    let state = ScoringEngine.matchState(setup: setup, points: points)
    expectEqual(state.completedSets.count, 1, "one set should be completed")
    expectEqual(state.completedSets.first?.gamesA, 6)
    expectEqual(state.completedSets.first?.gamesB, 0)
    expectEqual(state.completedSets.first?.winner, .a)
    expectEqual(state.setsWonA, 1)
    expectEqual(state.currentSetIndex, 1)
}

func test_sixSixTriggersTiebreak() {
    let setup = Fixtures.singlesSetup()
    var points: [PointRecord] = []
    for _ in 0..<6 {
        points += gamePoints(.a)
        points += gamePoints(.b)
    }
    let state = ScoringEngine.matchState(setup: setup, points: points)
    expectEqual(state.currentSetGamesA, 6)
    expectEqual(state.currentSetGamesB, 6)
    expectTrue(state.inTiebreak, "6-6 must trigger a tiebreak")
    expectTrue(state.pressure.isTiebreakPoint)
}

func test_tiebreakWinSevenPointsToNothing() {
    let setup = Fixtures.singlesSetup()
    var points: [PointRecord] = []
    for _ in 0..<6 { points += gamePoints(.a); points += gamePoints(.b) }
    points += Fixtures.many(.a, 7)
    let state = ScoringEngine.matchState(setup: setup, points: points)
    guard let set = state.completedSets.first else { return fail("expected a completed set") }
    expectEqual(set.gamesA, 7, "tiebreak winner takes the set 7-6")
    expectEqual(set.gamesB, 6)
    expectEqual(set.tiebreak?.pointsA, 7)
    expectEqual(set.tiebreak?.pointsB, 0)
    expectFalse(state.inTiebreak, "tiebreak should be over")
}

func test_tiebreakWinByTwoBeyondSeven() {
    let setup = Fixtures.singlesSetup()
    var points: [PointRecord] = []
    for _ in 0..<6 { points += gamePoints(.a); points += gamePoints(.b) }
    // Run the tiebreak to 6-6, then A needs to win by two: 8-6.
    for _ in 0..<6 { points.append(Fixtures.pt(.a)); points.append(Fixtures.pt(.b)) }
    let at6_6 = ScoringEngine.matchState(setup: setup, points: points)
    expectTrue(at6_6.inTiebreak, "still mid-tiebreak at 6-6")
    expectEqual(at6_6.tiebreakPointsA, 6)
    expectEqual(at6_6.tiebreakPointsB, 6)

    let at7_6 = ScoringEngine.matchState(setup: setup, points: points + [Fixtures.pt(.a)])
    expectTrue(at7_6.inTiebreak, "7-6 in a win-by-two tiebreak is not decided yet")

    let final = ScoringEngine.matchState(setup: setup, points: points + [Fixtures.pt(.a), Fixtures.pt(.a)])
    expectFalse(final.inTiebreak)
    expectEqual(final.completedSets.first?.tiebreak?.pointsA, 8)
    expectEqual(final.completedSets.first?.tiebreak?.pointsB, 6)
}

func test_shortSetFormat() {
    let setup = Fixtures.singlesSetup(format: .shortSetsBestOf3)
    let points = (0..<4).flatMap { _ in gamePoints(.a) }
    let state = ScoringEngine.matchState(setup: setup, points: points)
    expectEqual(state.completedSets.first?.gamesA, 4, "short set is won at 4 games")
}

func test_shortSetTiebreakTriggerAtThreeThree() {
    let setup = Fixtures.singlesSetup(format: .shortSetsBestOf3)
    var points: [PointRecord] = []
    for _ in 0..<3 { points += gamePoints(.a); points += gamePoints(.b) }
    let state = ScoringEngine.matchState(setup: setup, points: points)
    expectTrue(state.inTiebreak, "short set format triggers a tiebreak at 3-3")
}

func test_customFormat() {
    // A fully custom, non-preset format: sets to 5 games, no tiebreak
    // (advantage set), best of 3 with a super-tiebreak final.
    let custom = MatchFormat(
        setsToWinMatch: 2,
        regularSet: SetFormat(gamesToWin: 5, tiebreakAtGamesApiece: nil),
        finalSet: .superTiebreakOnly(points: 10)
    )
    let setup = Fixtures.singlesSetup(format: custom)
    var points: [PointRecord] = []
    // Run to 6-4 in games (an advantage-set win with no tiebreak involved).
    for _ in 0..<4 { points += gamePoints(.a); points += gamePoints(.b) }
    points += gamePoints(.a)
    points += gamePoints(.a)
    let state = ScoringEngine.matchState(setup: setup, points: points)
    expectEqual(state.completedSets.first?.gamesA, 6)
    expectEqual(state.completedSets.first?.gamesB, 4)
    expectFalse(state.completedSets.first?.tiebreak != nil, "advantage-set format never produces a tiebreak")
}

func test_finalSetUsesFinalSetRuleNotRegularSet() {
    let setup = Fixtures.singlesSetup(format: .bestOf3SuperTiebreakFinal)
    var points: [PointRecord] = []
    // Set 1 to A 6-0, set 2 to B 6-0 -> final set (index 2) must be a super tiebreak.
    points += (0..<6).flatMap { _ in gamePoints(.a) }
    points += (0..<6).flatMap { _ in gamePoints(.b) }
    let beforeFinalSet = ScoringEngine.matchState(setup: setup, points: points)
    expectEqual(beforeFinalSet.setsWonA, 1)
    expectEqual(beforeFinalSet.setsWonB, 1)
    expectEqual(beforeFinalSet.currentSetIndex, 2)
    expectTrue(beforeFinalSet.isSuperTiebreakSet, "the deciding set must resolve to the super-tiebreak final-set rule")

    let matchOver = ScoringEngine.matchState(setup: setup, points: points + Fixtures.many(.a, 10))
    expectEqual(matchOver.matchWinner, .a)
    expectEqual(matchOver.completedSets.last?.gamesA, 10, "super tiebreak score is stored as the set score")
    expectEqual(matchOver.completedSets.last?.gamesB, 0)
    expectNil(matchOver.completedSets.last?.tiebreak, "super tiebreak set has no separate tiebreak sub-score")
}

func test_bestOf3MatchCompletion() {
    let setup = Fixtures.singlesSetup(format: .bestOf3)
    var points: [PointRecord] = []
    points += (0..<6).flatMap { _ in gamePoints(.a) }
    points += (0..<6).flatMap { _ in gamePoints(.a) }
    let state = ScoringEngine.matchState(setup: setup, points: points)
    expectEqual(state.matchWinner, .a, "2-0 in sets should win a best-of-3 match")
    expectTrue(state.isMatchComplete)
}

func test_bestOf5MatchCompletion() {
    let setup = Fixtures.singlesSetup(format: .bestOf5)
    var points: [PointRecord] = []
    points += (0..<6).flatMap { _ in gamePoints(.a) } // A 1-0
    points += (0..<6).flatMap { _ in gamePoints(.b) } // 1-1
    points += (0..<6).flatMap { _ in gamePoints(.a) } // A 2-1
    let notYetDone = ScoringEngine.matchState(setup: setup, points: points)
    expectFalse(notYetDone.isMatchComplete, "2-1 in a best-of-5 is not over yet")
    points += (0..<6).flatMap { _ in gamePoints(.b) } // 2-2
    points += (0..<6).flatMap { _ in gamePoints(.a) } // A 3-2
    let done = ScoringEngine.matchState(setup: setup, points: points)
    expectEqual(done.matchWinner, .a)
    expectEqual(done.completedSets.count, 5)
}

func test_singleSetFormat() {
    let setup = Fixtures.singlesSetup(format: .singleSet)
    let points = (0..<6).flatMap { _ in gamePoints(.b) }
    let state = ScoringEngine.matchState(setup: setup, points: points)
    expectEqual(state.matchWinner, .b, "a single won set should end a single-set match")
}

let gameAndSetScoringTests: [(String, () -> Void)] = [
    ("test_pointProgression_loveToForty", test_pointProgression_loveToForty),
    ("test_deuceAndAdvantageCycle", test_deuceAndAdvantageCycle),
    ("test_gameWinByTwoWithoutDeuce", test_gameWinByTwoWithoutDeuce),
    ("test_noAdSuddenDeath", test_noAdSuddenDeath),
    ("test_setWonSixLove", test_setWonSixLove),
    ("test_sixSixTriggersTiebreak", test_sixSixTriggersTiebreak),
    ("test_tiebreakWinSevenPointsToNothing", test_tiebreakWinSevenPointsToNothing),
    ("test_tiebreakWinByTwoBeyondSeven", test_tiebreakWinByTwoBeyondSeven),
    ("test_shortSetFormat", test_shortSetFormat),
    ("test_shortSetTiebreakTriggerAtThreeThree", test_shortSetTiebreakTriggerAtThreeThree),
    ("test_customFormat", test_customFormat),
    ("test_finalSetUsesFinalSetRuleNotRegularSet", test_finalSetUsesFinalSetRuleNotRegularSet),
    ("test_bestOf3MatchCompletion", test_bestOf3MatchCompletion),
    ("test_bestOf5MatchCompletion", test_bestOf5MatchCompletion),
    ("test_singleSetFormat", test_singleSetFormat),
]
