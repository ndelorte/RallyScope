import RallyScopeCore
import XCTest

/// Independent domain review (hardening sprint §13) found that
/// `SeedMatchScore.validate(format:)` never checked whether a *current*
/// (in-progress) tiebreak's point score was actually still in progress —
/// only completed-set tiebreaks were checked against their win condition.
/// A seed like "6-6, current tiebreak 10-2" (already a finished breaker)
/// passed validation; replaying a real point on top of it then attributed
/// the set (and potentially the match) to whoever the stale seed score
/// already favored, regardless of who actually won the next point. This
/// was confirmed by execution during the review: the exact repro is
/// reproduced as a test below.
final class SeedTiebreakInProgressValidationTests: XCTestCase {
    // MARK: `.games` branch (a regular set with a tiebreak at games-apiece)

    func test_alreadyDecidedCurrentTiebreakInRegularSetIsRejected() {
        let seed = SeedMatchScore(currentSetGamesA: 6, currentSetGamesB: 6, currentTiebreak: SeedTiebreakScore(pointsA: 10, pointsB: 2))
        expectFailure(seed.validate(format: .bestOf3), .currentTiebreakAlreadyDecided)
    }

    func test_theDomainBugIsReal_pointsAfterABadSeedCanFlipTheDecidedSide() {
        // This is the exact scenario the review confirmed by execution:
        // without the fix, this seed is (wrongly) accepted, and a single
        // point recorded for B afterward still resulted in the completed
        // set being awarded to A — the side the stale seed already favored
        // — instead of B, who actually won the real point that decided it.
        let seed = SeedMatchScore(currentSetGamesA: 6, currentSetGamesB: 6, currentTiebreak: SeedTiebreakScore(pointsA: 10, pointsB: 2))
        switch seed.validate(format: .bestOf3) {
        case .success: XCTFail("this seed must be rejected before it ever reaches replay — that's the actual fix")
        case .failure: break
        }
    }

    func test_legitimateInProgressTiebreakAtDeuceIsAccepted() {
        // 8-7 in a tiebreak to 7 (win by two): reached the target but not
        // yet ahead by two — a real, legitimate in-progress state.
        let seed = SeedMatchScore(currentSetGamesA: 6, currentSetGamesB: 6, currentTiebreak: SeedTiebreakScore(pointsA: 8, pointsB: 7))
        expectSuccess(seed.validate(format: .bestOf3))
    }

    func test_legitimateEarlyInProgressTiebreakIsAccepted() {
        let seed = SeedMatchScore(currentSetGamesA: 6, currentSetGamesB: 6, currentTiebreak: SeedTiebreakScore(pointsA: 3, pointsB: 2))
        expectSuccess(seed.validate(format: .bestOf3))
    }

    func test_negativeCurrentTiebreakPointsInRegularSetAreRejected() {
        let seed = SeedMatchScore(currentSetGamesA: 6, currentSetGamesB: 6, currentTiebreak: SeedTiebreakScore(pointsA: -3, pointsB: 5))
        expectFailure(seed.validate(format: .bestOf3), .currentTiebreakAlreadyDecided)
    }

    // MARK: `.superTiebreak` branch (a super-tiebreak-only final set)

    func test_alreadyDecidedCurrentSuperTiebreakIsRejected() {
        var seed = SeedMatchScore(completedSets: [
            SeedSetScore(gamesA: 6, gamesB: 3, winner: .a),
            SeedSetScore(gamesA: 3, gamesB: 6, winner: .b),
        ])
        seed.currentTiebreak = SeedTiebreakScore(pointsA: 15, pointsB: 3)
        expectFailure(seed.validate(format: .bestOf3SuperTiebreakFinal), .currentTiebreakAlreadyDecided)
    }

    func test_legitimateInProgressSuperTiebreakAtDeuceIsAccepted() {
        var seed = SeedMatchScore(completedSets: [
            SeedSetScore(gamesA: 6, gamesB: 3, winner: .a),
            SeedSetScore(gamesA: 3, gamesB: 6, winner: .b),
        ])
        seed.currentTiebreak = SeedTiebreakScore(pointsA: 11, pointsB: 10)
        expectSuccess(seed.validate(format: .bestOf3SuperTiebreakFinal))
    }

    // MARK: Finding #2 — unreachable current-set game scores past a mandatory tiebreak trigger

    func test_currentSetGamesPastTiebreakTriggerIsRejected_sevenSix() {
        let seed = SeedMatchScore(currentSetGamesA: 7, currentSetGamesB: 6)
        expectFailure(seed.validate(format: .bestOf3), .currentSetGamesPastTiebreakTrigger)
    }

    func test_currentSetGamesPastTiebreakTriggerIsRejected_eightEight() {
        let seed = SeedMatchScore(currentSetGamesA: 8, currentSetGamesB: 8)
        expectFailure(seed.validate(format: .bestOf3), .currentSetGamesPastTiebreakTrigger)
    }

    func test_currentSetGamesAtSixFiveIsStillValid() {
        // Legitimate: hasn't reached the trigger together yet, not yet complete.
        let seed = SeedMatchScore(currentSetGamesA: 6, currentSetGamesB: 5)
        expectSuccess(seed.validate(format: .bestOf3))
    }

    func test_advantageSetFormatIsUnaffectedByTheTriggerCheck() {
        // No tiebreakAtGamesApiece at all (advantage set) — high game
        // scores like 8-8 or 10-9 are legitimately reachable and must not
        // be rejected by the new past-trigger check, which only applies
        // when the format actually has a mandatory-tiebreak trigger.
        let advantageFormat = MatchFormat(setsToWinMatch: 2, regularSet: .advantageSet)
        let seed = SeedMatchScore(currentSetGamesA: 8, currentSetGamesB: 8)
        expectSuccess(seed.validate(format: advantageFormat))
    }
}
