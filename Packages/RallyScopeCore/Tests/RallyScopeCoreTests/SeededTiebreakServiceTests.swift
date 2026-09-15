import Foundation
import RallyScopeCore
import XCTest

/// Hardening-sprint regression: `ScoringEngine.applySeed` restored
/// `tiebreakPointsA`/`tiebreakPointsB`/`inTiebreak` from a seeded
/// `currentTiebreak`, but never restored `pointsPlayedInCurrentSlot` —
/// the counter `serverForNextPoint` uses to compute the 1-2-2 rotation
/// within a tiebreak. Any match resumed mid-tiebreak (regular or super)
/// therefore always computed the server as if 0 points had been played in
/// it, regardless of the actual score.
///
/// The property under test: for any reachable tiebreak score, the server
/// computed from a seed must be identical to the server computed by
/// replaying that many real points one by one from scratch. All test
/// scores here have |pointsA - pointsB| <= 1 so a simple strict
/// alternation can reach them without the tiebreak completing early
/// (`alternatingTiebreakPoints`).
final class SeededTiebreakServiceTests: XCTestCase {
    /// Every requested checkpoint, including the review's explicit list.
    private let checkpoints: [(Int, Int)] = [(0, 0), (1, 0), (1, 1), (2, 1), (4, 3), (6, 6), (9, 8)]

    private func alternatingTiebreakPoints(_ a: Int, _ b: Int) -> [PointRecord] {
        precondition(abs(a - b) <= 1, "test checkpoints must be reachable by strict alternation")
        var result: [PointRecord] = []
        var ai = 0, bi = 0
        while ai < a || bi < b {
            if ai < a && ai <= bi {
                result.append(Fixtures.pt(.a))
                ai += 1
            } else {
                result.append(Fixtures.pt(.b))
                bi += 1
            }
        }
        return result
    }

    // MARK: Singles, regular-set tiebreak (triggered at 6-6)

    func test_seededRegularTiebreakServerMatchesReplay_singles() {
        for (a, b) in checkpoints {
            let setup = Fixtures.singlesSetup(format: .bestOf3, firstServer: .a)

            var replayPoints: [PointRecord] = []
            for _ in 0..<6 { replayPoints += Fixtures.many(.a, 4); replayPoints += Fixtures.many(.b, 4) }
            replayPoints += alternatingTiebreakPoints(a, b)
            let expected = ScoringEngine.matchState(setup: setup, points: replayPoints)
            XCTAssertTrue(expected.inTiebreak, "sanity: replay should still be mid-tiebreak at \(a)-\(b)")

            let seed = SeedMatchScore(currentSetGamesA: 6, currentSetGamesB: 6, currentTiebreak: SeedTiebreakScore(pointsA: a, pointsB: b))
            if case .failure(let error) = seed.validate(format: setup.format) {
                XCTFail("seed for \(a)-\(b) should be valid, got \(error)")
            }
            var seededSetup = setup
            seededSetup.seed = seed
            let viaSeed = ScoringEngine.matchState(setup: seededSetup, points: [])

            XCTAssertEqual(viaSeed.nextServer, expected.nextServer, "seeded tiebreak at \(a)-\(b) must derive the same server as a full replay")
            XCTAssertEqual(viaSeed.tiebreakPointsA, a)
            XCTAssertEqual(viaSeed.tiebreakPointsB, b)
        }
    }

    // MARK: Doubles, regular-set tiebreak

    func test_seededRegularTiebreakServerMatchesReplay_doubles() {
        for (a, b) in checkpoints {
            let setup = Fixtures.doublesSetup(format: .bestOf3)

            var replayPoints: [PointRecord] = []
            for _ in 0..<6 { replayPoints += Fixtures.many(.a, 4); replayPoints += Fixtures.many(.b, 4) }
            replayPoints += alternatingTiebreakPoints(a, b)
            let expected = ScoringEngine.matchState(setup: setup, points: replayPoints)

            var seededSetup = setup
            seededSetup.seed = SeedMatchScore(currentSetGamesA: 6, currentSetGamesB: 6, currentTiebreak: SeedTiebreakScore(pointsA: a, pointsB: b))
            let viaSeed = ScoringEngine.matchState(setup: seededSetup, points: [])

            XCTAssertEqual(viaSeed.nextServer, expected.nextServer, "doubles seeded tiebreak at \(a)-\(b) must derive the same server as a full replay")
        }
    }

    // MARK: Super tiebreak (final-set replacement), singles and doubles

    func test_seededSuperTiebreakServerMatchesReplay_singles() {
        for (a, b) in checkpoints {
            let setup = Fixtures.singlesSetup(format: .bestOf3SuperTiebreakFinal, firstServer: .a)

            // Reach the final (super-tiebreak) set: A wins set1 6-0, B wins set2 6-0.
            var replayPoints = (0..<6).flatMap { _ in Fixtures.many(.a, 4) }
            replayPoints += (0..<6).flatMap { _ in Fixtures.many(.b, 4) }
            replayPoints += alternatingTiebreakPoints(a, b)
            let expected = ScoringEngine.matchState(setup: setup, points: replayPoints)
            XCTAssertTrue(expected.isSuperTiebreakSet, "sanity: replay should be mid-super-tiebreak at \(a)-\(b)")

            var seededSetup = setup
            seededSetup.seed = SeedMatchScore(
                completedSets: [
                    SeedSetScore(gamesA: 6, gamesB: 0, winner: .a),
                    SeedSetScore(gamesA: 0, gamesB: 6, winner: .b),
                ],
                currentTiebreak: SeedTiebreakScore(pointsA: a, pointsB: b)
            )
            let viaSeed = ScoringEngine.matchState(setup: seededSetup, points: [])

            XCTAssertEqual(viaSeed.nextServer, expected.nextServer, "seeded super tiebreak at \(a)-\(b) must derive the same server as a full replay")
        }
    }

    func test_seededSuperTiebreakServerMatchesReplay_doubles() {
        for (a, b) in checkpoints {
            let setup = Fixtures.doublesSetup(format: .bestOf3SuperTiebreakFinal)

            var replayPoints = (0..<6).flatMap { _ in Fixtures.many(.a, 4) }
            replayPoints += (0..<6).flatMap { _ in Fixtures.many(.b, 4) }
            replayPoints += alternatingTiebreakPoints(a, b)
            let expected = ScoringEngine.matchState(setup: setup, points: replayPoints)

            var seededSetup = setup
            seededSetup.seed = SeedMatchScore(
                completedSets: [
                    SeedSetScore(gamesA: 6, gamesB: 0, winner: .a),
                    SeedSetScore(gamesA: 0, gamesB: 6, winner: .b),
                ],
                currentTiebreak: SeedTiebreakScore(pointsA: a, pointsB: b)
            )
            let viaSeed = ScoringEngine.matchState(setup: seededSetup, points: [])

            XCTAssertEqual(viaSeed.nextServer, expected.nextServer, "doubles seeded super tiebreak at \(a)-\(b) must derive the same server as a full replay")
        }
    }

    /// Continuing play *after* resuming from a seeded tiebreak must also
    /// stay correct — not just the very next point.
    func test_playAfterSeededTiebreakContinuesRotationCorrectly() {
        let setup = Fixtures.singlesSetup(format: .bestOf3, firstServer: .a)
        var replayPoints: [PointRecord] = []
        for _ in 0..<6 { replayPoints += Fixtures.many(.a, 4); replayPoints += Fixtures.many(.b, 4) }
        replayPoints += alternatingTiebreakPoints(4, 3)
        let expectedAfterTwoMore = ScoringEngine.matchState(setup: setup, points: replayPoints + [Fixtures.pt(.a), Fixtures.pt(.b)])

        var seededSetup = setup
        seededSetup.seed = SeedMatchScore(currentSetGamesA: 6, currentSetGamesB: 6, currentTiebreak: SeedTiebreakScore(pointsA: 4, pointsB: 3))
        let viaSeedAfterTwoMore = ScoringEngine.matchState(setup: seededSetup, points: [Fixtures.pt(.a), Fixtures.pt(.b)])

        XCTAssertEqual(viaSeedAfterTwoMore.nextServer, expectedAfterTwoMore.nextServer)
        XCTAssertEqual(viaSeedAfterTwoMore.tiebreakPointsA, expectedAfterTwoMore.tiebreakPointsA)
        XCTAssertEqual(viaSeedAfterTwoMore.tiebreakPointsB, expectedAfterTwoMore.tiebreakPointsB)
    }

    /// Independent domain review finding: a *completed* super-tiebreak
    /// set stores the breaker's final point score in `gamesA`/`gamesB`
    /// (e.g. 10-7), not a game count, but `applySeed` used to add that
    /// raw score to `gameSlotsCompleted` for every completed set uniformly
    /// — live play always advances the slot counter by exactly 1 for a
    /// super-tiebreak set (`finishSet`'s `.superTiebreak` case). A seed
    /// representing an already-finished match (two regular sets plus a
    /// completed super-tiebreak decider, all in `completedSets`, nothing
    /// current left to play) must derive the identical
    /// `currentGameSlotIndex` a real point-by-point replay of the same
    /// match would.
    func test_seededCompletedSuperTiebreakSetContributesOneSlotNotItsRawScore() {
        let setup = Fixtures.singlesSetup(format: .bestOf3SuperTiebreakFinal, firstServer: .a)

        // Live replay: A wins set1 6-0, B wins set2 6-0, A wins the super
        // tiebreak 10-7. (Not using `alternatingTiebreakPoints`: it only
        // supports a |a-b| <= 1 margin, and 10-7 needs a wider one — kept
        // safe by never letting A reach 10 before the intended last point.)
        var replayPoints = (0..<6).flatMap { _ in Fixtures.many(.a, 4) }
        replayPoints += (0..<6).flatMap { _ in Fixtures.many(.b, 4) }
        for _ in 0..<7 { replayPoints.append(Fixtures.pt(.a)); replayPoints.append(Fixtures.pt(.b)) }
        replayPoints += Fixtures.many(.a, 3)
        let expected = ScoringEngine.matchState(setup: setup, points: replayPoints)
        XCTAssertTrue(expected.isMatchComplete, "sanity: this replay should have decided the match")

        // The equivalent seed: the whole match already recorded as history.
        var seededSetup = setup
        let seed = SeedMatchScore(completedSets: [
            SeedSetScore(gamesA: 6, gamesB: 0, winner: .a),
            SeedSetScore(gamesA: 0, gamesB: 6, winner: .b),
            SeedSetScore(gamesA: 10, gamesB: 7, winner: .a),
        ])
        if case .failure(let error) = seed.validate(format: setup.format) {
            XCTFail("this seed should represent a valid, fully-decided match, got \(error)")
        }
        seededSetup.seed = seed
        let viaSeed = ScoringEngine.matchState(setup: seededSetup, points: [])

        XCTAssertEqual(viaSeed.isMatchComplete, expected.isMatchComplete)
        XCTAssertEqual(
            viaSeed.currentGameSlotIndex, expected.currentGameSlotIndex,
            "a completed super-tiebreak set must contribute exactly one slot, not its raw 10-7 point total"
        )
    }
}
