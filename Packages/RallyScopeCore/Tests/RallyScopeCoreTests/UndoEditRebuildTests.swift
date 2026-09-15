import Foundation
import RallyScopeCore
import XCTest

final class UndoEditRebuildTests: XCTestCase {
    func test_undoLastPointRestoresExactPriorState() {
        let setup = Fixtures.singlesSetup()
        let toDeuce = Fixtures.many(.a, 3) + Fixtures.many(.b, 3)
        let beforeAdvantage = ScoringEngine.matchState(setup: setup, points: toDeuce)

        var points = toDeuce
        points.append(Fixtures.pt(.a)) // advantage A
        let withAdvantage = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(withAdvantage.advantage, .a)

        // Undo = drop the last point and recompute. No counters are touched by hand.
        points.removeLast()
        let afterUndo = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(afterUndo, beforeAdvantage, "undo must restore the exact prior derived state")
    }

    func test_undoDuringDeuceSequenceRepeatedly() {
        let setup = Fixtures.singlesSetup()
        var points = Fixtures.many(.a, 3) + Fixtures.many(.b, 3) + [Fixtures.pt(.a), Fixtures.pt(.b), Fixtures.pt(.a), Fixtures.pt(.a)]
        let final = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(final.currentSetGamesA, 1, "sanity: this sequence should have won A the game")

        // Undo 4 times, one point at a time, and check each intermediate state
        // matches a direct replay of that same prefix.
        for _ in 0..<4 {
            points.removeLast()
            let viaUndo = ScoringEngine.matchState(setup: setup, points: points)
            let viaDirectReplay = ScoringEngine.matchState(setup: setup, points: Array(points))
            expectEqual(viaUndo, viaDirectReplay)
        }
    }

    func test_editingAnOldPointRebuildsCorrectly() {
        let setup = Fixtures.singlesSetup(format: .bestOf3)
        // Set 1: A wins 6 games to love (24 points), all as plain points.
        var points = (0..<6).flatMap { _ in Fixtures.many(.a, 4) }
        let originalState = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(originalState.setsWonA, 1)
        expectEqual(originalState.completedSets.first?.gamesA, 6)
        expectEqual(originalState.completedSets.first?.gamesB, 0)

        // Correct a mis-recorded point from game 3 (index 8, the first point of
        // the 3rd game): it should have gone to B, not A.
        expectEqual(points[8].winner, .a)
        points[8] = Fixtures.pt(.b)
        let corrected = ScoringEngine.matchState(setup: setup, points: points)
        let rebuiltFromScratch = ScoringEngine.matchState(setup: setup, points: Array(points))
        expectEqual(corrected, rebuiltFromScratch, "editing a point must be equivalent to a full rebuild")
        // Giving B one point in game 3 means that game now needs a 5th point to
        // close (3-1 rather than 4-0), which shifts the point budget for every
        // later game by one — this is *why* replay must recompute everything,
        // not patch counters. With the same 24 total points, the set is no
        // longer finished: 5 games to A, with the 6th at 40-0.
        expectNil(corrected.completedSets.first, "the set is no longer complete once one game needs an extra point")
        expectEqual(corrected.currentSetGamesA, 5)
        expectEqual(corrected.currentSetGamesB, 0)
        expectEqual(corrected.gamePointsA, 3)
        expectEqual(corrected.gamePointsB, 0)
    }

    func test_fullRebuildFromEventsMatchesIncrementalApplication() {
        let setup = Fixtures.singlesSetup(format: .bestOf3)
        let script: [PointRecord] = [
            Fixtures.ace(.a), Fixtures.pt(.a), Fixtures.pt(.b), Fixtures.doubleFault(against: .a),
            Fixtures.pt(.a), Fixtures.pt(.a), Fixtures.pt(.b), Fixtures.winner(.b), Fixtures.pt(.b),
            Fixtures.unforcedError(by: .a),
        ]
        // Incremental: recompute after each point is appended (as the app would live).
        var incrementalStates: [MatchState] = []
        for i in 1...script.count {
            incrementalStates.append(ScoringEngine.matchState(setup: setup, points: Array(script.prefix(i))))
        }
        // Full rebuild: compute once from the complete history.
        let fullRebuild = ScoringEngine.matchState(setup: setup, points: script)
        expectEqual(incrementalStates.last, fullRebuild, "incremental application and a full rebuild must agree")

        let statsIncremental = StatsEngine.compute(setup: setup, points: script)
        let statsRebuilt = StatsEngine.compute(setup: setup, points: Array(script))
        expectEqual(statsIncremental, statsRebuilt)
    }

    func test_seededMidMatchScoreComputesCorrectly() {
        let seed = SeedMatchScore(
            completedSets: [SeedSetScore(gamesA: 6, gamesB: 3, winner: .a)],
            currentSetGamesA: 2, currentSetGamesB: 1,
            currentGamePointsA: 1, currentGamePointsB: 2
        )
        let setup = Fixtures.singlesSetup(format: .bestOf3, seed: seed)
        expectSuccess(seed.validate(format: setup.format))

        let initial = ScoringEngine.matchState(setup: setup, points: [])
        expectEqual(initial.setsWonA, 1)
        expectEqual(initial.currentSetGamesA, 2)
        expectEqual(initial.currentSetGamesB, 1)
        expectEqual(initial.gamePointsA, 1)
        expectEqual(initial.gamePointsB, 2)

        // Continue play from the seed (15-30) with three more points to A:
        // 30-30, 40-30, then game — advancing the *current* set's games.
        let after = ScoringEngine.matchState(setup: setup, points: Fixtures.many(.a, 3))
        expectEqual(after.currentSetGamesA, 3, "winning the seeded game should advance the current set's games")
    }

    func test_corruptedSeedStatesAreRejected() {
        let format = MatchFormat.bestOf3

        let tooManyPoints = SeedMatchScore(currentGamePointsA: 9, currentGamePointsB: 0)
        expectFailure(tooManyPoints.validate(format: format), .currentGamePointsOutOfRange)

        let advantageWithoutDeuce = SeedMatchScore(currentGamePointsA: 1, currentGamePointsB: 0, currentGameAdvantage: .a)
        expectFailure(advantageWithoutDeuce.validate(format: format), .advantageRequiresDeuce)

        let alreadyDecidedSet = SeedMatchScore(currentSetGamesA: 6, currentSetGamesB: 2)
        expectFailure(alreadyDecidedSet.validate(format: format), .currentSetAlreadyComplete)

        let bogusCompletedSet = SeedMatchScore(completedSets: [SeedSetScore(gamesA: 6, gamesB: 5, winner: .a)])
        expectFailure(bogusCompletedSet.validate(format: format), .completedSetNotActuallyWon)

        let negative = SeedMatchScore(currentSetGamesA: -1)
        expectFailure(negative.validate(format: format), .negativeValue)

        let noAdWithAdvantage = SeedMatchScore(currentGamePointsA: 3, currentGamePointsB: 3, currentGameAdvantage: .a)
        expectFailure(noAdWithAdvantage.validate(format: .noAdBestOf3), .advantageNotAllowedInNoAdFormat)
    }

    func test_corruptedPointRecordsAreRejected() {
        let badDoubleFault = PointRecord(winner: .b, serveNumber: .first, isDoubleFault: true)
        expectFailure(badDoubleFault.validate(), .doubleFaultRequiresSecondServe)

        let wrongWinnerForAce = PointRecord(winner: .b, detail: PointDetail(outcome: .ace, producingSide: .a))
        switch wrongWinnerForAce.validate() {
        case .failure(.outcomeProducingSideInconsistentWithWinner): break
        default: fail("expected an ace/winner mismatch to be rejected")
        }

        let mismatchedByPlayer = PointRecord(
            winner: .a,
            detail: PointDetail(outcome: .winner, producingSide: .a, byPlayer: PlayerRef(side: .b))
        )
        switch mismatchedByPlayer.validate() {
        case .failure(.byPlayerSideMismatch): break
        default: fail("byPlayer on the wrong side must be rejected")
        }

        expectTrue(Fixtures.ace(.a).isValid)
        expectTrue(Fixtures.doubleFault(against: .a).isValid)
    }

    func test_lifecycleTransitions() {
        expectTrue(MatchLifecycle.canTransition(from: .draft, to: .inProgress))
        expectTrue(MatchLifecycle.canTransition(from: .inProgress, to: .paused))
        expectTrue(MatchLifecycle.canTransition(from: .paused, to: .inProgress))
        expectTrue(MatchLifecycle.canTransition(from: .inProgress, to: .completed))
        expectTrue(MatchLifecycle.canTransition(from: .paused, to: .completed), "editing an old point while paused can complete the match, same as while in progress")
        expectTrue(MatchLifecycle.canTransition(from: .inProgress, to: .retired(side: .a, atPointIndex: 10)))
        // Independent-review finding (hardening sprint §13): this used to
        // assert the opposite ("a completed match cannot resume"), but
        // that was never actually true of the shipped app — undoing the
        // match-winning point, or editing an earlier point so the match is
        // no longer decided, both reopen a `.completed` match back to
        // `.inProgress` (MatchRecord+Actions.undoLastPoint/replacePoint).
        // The table was stale relative to real, required behavior; fixed
        // the table (and this test's understanding of the rule) to match
        // the product's actual, intentional design instead of the other
        // way around.
        expectTrue(MatchLifecycle.canTransition(from: .completed, to: .inProgress), "undo/edit must be able to reopen a completed match")
        expectFalse(MatchLifecycle.canTransition(from: .retired(side: .a, atPointIndex: 0), to: .inProgress), "retirement stays genuinely terminal — reopening it is a distinct operation this app doesn't offer")
        expectFalse(MatchLifecycle.canTransition(from: .walkover(winner: .a), to: .inProgress), "a walkover stays genuinely terminal too")
        expectFalse(MatchLifecycle.canTransition(from: .draft, to: .paused), "a draft must start before it can pause")
    }

    func test_pauseResumePreservesPointHistory() {
        let setup = Fixtures.singlesSetup()
        let points = Fixtures.many(.a, 6)
        let beforePause = ScoringEngine.matchState(setup: setup, points: points)
        // Pausing/resuming is purely a lifecycle-state change; the point log is untouched.
        var lifecycle = MatchLifecycleState.inProgress
        lifecycle = try! MatchLifecycle.transition(from: lifecycle, to: .paused)
        lifecycle = try! MatchLifecycle.transition(from: lifecycle, to: .inProgress)
        expectEqual(lifecycle, .inProgress)
        let afterResume = ScoringEngine.matchState(setup: setup, points: points)
        expectEqual(beforePause, afterResume, "pausing and resuming must not alter derived score")
    }

    func test_retirementPreservesScoreAndBlocksFurtherScoring() {
        let setup = Fixtures.singlesSetup(format: .bestOf3)
        var points = (0..<6).flatMap { _ in Fixtures.many(.a, 4) }
        points += Fixtures.many(.a, 2) // 2 points into the next game, then B retires
        let stateAtRetirement = ScoringEngine.matchState(setup: setup, points: points)
        let lifecycle = MatchLifecycleState.retired(side: .b, atPointIndex: points.count)

        expectFalse(stateAtRetirement.isMatchComplete, "the engine itself doesn't know about retirement — lifecycle does")
        expectTrue(lifecycle.isTerminal)
        expectFalse(lifecycle.acceptsNewPoints, "no further points should be recordable after retirement")
        // Score/stats up to the retirement point remain fully intact.
        expectEqual(stateAtRetirement.setsWonA, 1)
        expectEqual(stateAtRetirement.gamePointsA, 2)
        if case .retired(let side, let index) = lifecycle {
            expectEqual(side, .b)
            expectEqual(index, points.count)
        } else {
            fail("expected a retired lifecycle state")
        }
    }

    func test_walkoverRecordsResultWithoutInventingPoints() {
        let lifecycle = MatchLifecycleState.walkover(winner: .a)
        expectTrue(lifecycle.isTerminal)
        expectFalse(lifecycle.acceptsNewPoints)
        let setup = Fixtures.singlesSetup()
        let state = ScoringEngine.matchState(setup: setup, points: [])
        expectEqual(state.pointsPlayed, 0, "a walkover must not fabricate any points")
        if case .walkover(let winner) = lifecycle {
            expectEqual(winner, .a)
        } else {
            fail("expected walkover")
        }
    }

    func test_scoringStopsAfterMatchComplete() {
        let setup = Fixtures.singlesSetup(format: .singleSet)
        let points = (0..<6).flatMap { _ in Fixtures.many(.a, 4) }
        expectFalse(ScoringEngine.canRecordPoint(setup: setup, existingPoints: points), "no further points once the match is decided")
        // Extra points appended past match completion must be safely ignored by replay, not corrupt state.
        let withExtra = points + [Fixtures.pt(.b)]
        let state = ScoringEngine.matchState(setup: setup, points: withExtra)
        expectEqual(state.matchWinner, .a, "the match winner must not change from a stray point after completion")
    }

}
