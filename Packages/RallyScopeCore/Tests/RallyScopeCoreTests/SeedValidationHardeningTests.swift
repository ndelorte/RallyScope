import Foundation
import RallyScopeCore
import XCTest

/// Hardening-sprint finding #3: `SeedMatchScore.validate(format:)` checked
/// completed sets with a rule too generic for the concrete format ("with a
/// tiebreak: winner = loser + 1"; "without one: win by >= 2 games"),
/// completely ignoring how many games the format actually requires to win
/// a set, whether it allows a tiebreak at all, and whether a *super*
/// tiebreak final set actually reached its point target. It also never
/// checked that sets don't keep appearing after the match is already
/// decided, or that "current set" fields are empty once it is.
///
/// Every test below asserts what SHOULD happen; several fail against the
/// pre-fix implementation, which is the point — see the paired fix commit
/// for the confirmed-failing run.
final class SeedValidationHardeningTests: XCTestCase {
    private let standardBestOf3 = MatchFormat.bestOf3 // sets to 6, tiebreak at 6-6 -> 7

    // MARK: Rejected: doesn't reach the games required by the format

    func test_standardSetTwoZeroIsRejected() {
        let seed = SeedMatchScore(completedSets: [SeedSetScore(gamesA: 2, gamesB: 0, winner: .a)])
        expectFailure(seed.validate(format: standardBestOf3), .completedSetNotActuallyWon)
    }

    func test_fiveThreeInSetToSixIsRejected() {
        let seed = SeedMatchScore(completedSets: [SeedSetScore(gamesA: 5, gamesB: 3, winner: .a)])
        expectFailure(seed.validate(format: standardBestOf3), .completedSetNotActuallyWon)
    }

    // MARK: Rejected: reaches the games but not by the required margin

    func test_sixFiveWithoutTiebreakIsRejected() {
        let seed = SeedMatchScore(completedSets: [SeedSetScore(gamesA: 6, gamesB: 5, winner: .a)])
        expectFailure(seed.validate(format: standardBestOf3), .completedSetNotActuallyWon)
    }

    // MARK: Accepted: legitimate shapes

    func test_sevenFiveIsValid() {
        let seed = SeedMatchScore(completedSets: [SeedSetScore(gamesA: 7, gamesB: 5, winner: .a)])
        expectSuccess(seed.validate(format: standardBestOf3))
    }

    func test_sevenSixWithValidTiebreakIsValid() {
        let seed = SeedMatchScore(completedSets: [
            SeedSetScore(gamesA: 7, gamesB: 6, tiebreak: SeedTiebreakScore(pointsA: 7, pointsB: 3), winner: .a),
        ])
        expectSuccess(seed.validate(format: standardBestOf3))
    }

    // MARK: Rejected: a tiebreak-shaped score without a tiebreak, where the format requires one

    func test_sevenSixWithoutTiebreakDataIsRejectedWhenFormatRequiresOne() {
        let seed = SeedMatchScore(completedSets: [SeedSetScore(gamesA: 7, gamesB: 6, tiebreak: nil, winner: .a)])
        expectFailure(seed.validate(format: standardBestOf3), .completedSetNotActuallyWon)
    }

    // MARK: Rejected: the tiebreak's own point score isn't actually decisive

    func test_tiebreakScoreNotActuallyWonIsRejected() {
        let seed = SeedMatchScore(completedSets: [
            // 7-6 in games, but the recorded tiebreak points (5-4) never reached 7.
            SeedSetScore(gamesA: 7, gamesB: 6, tiebreak: SeedTiebreakScore(pointsA: 5, pointsB: 4), winner: .a),
        ])
        expectFailure(seed.validate(format: standardBestOf3), .completedSetNotActuallyWon)
    }

    // MARK: Rejected: extra set(s) recorded after the match was already decided

    func test_setAfterMatchAlreadyDecidedIsRejected() {
        // bestOf5: 3 set wins decide it. A 4th completed set is impossible.
        let bestOf5 = MatchFormat.bestOf5
        let seed = SeedMatchScore(completedSets: [
            SeedSetScore(gamesA: 6, gamesB: 0, winner: .a),
            SeedSetScore(gamesA: 6, gamesB: 0, winner: .a),
            SeedSetScore(gamesA: 6, gamesB: 0, winner: .a),
            SeedSetScore(gamesA: 6, gamesB: 0, winner: .a),
        ])
        expectFailure(seed.validate(format: bestOf5), .setRecordedAfterMatchAlreadyDecided)
    }

    // MARK: Rejected: "current set" data present even though the match is already decided

    func test_currentSetPresentAfterMatchDecidedIsRejected() {
        let seed = SeedMatchScore(
            completedSets: [
                SeedSetScore(gamesA: 6, gamesB: 0, winner: .a),
                SeedSetScore(gamesA: 6, gamesB: 0, winner: .a),
            ],
            currentSetGamesA: 3, currentSetGamesB: 0
        )
        expectFailure(seed.validate(format: standardBestOf3), .currentSetPresentAfterMatchDecided)
    }

    func test_matchDecidedWithNoCurrentSetDataIsValid() {
        let seed = SeedMatchScore(completedSets: [
            SeedSetScore(gamesA: 6, gamesB: 0, winner: .a),
            SeedSetScore(gamesA: 6, gamesB: 0, winner: .a),
        ])
        expectSuccess(seed.validate(format: standardBestOf3))
    }

    // MARK: Rejected: super tiebreak final set that didn't reach its point target

    func test_superTiebreakFinalNotReachingTargetIsRejected() {
        // bestOf5 with a super-tiebreak final so the decider isn't also
        // the last *possible* set slot count-wise in a way that would
        // trip the unrelated "too many completed sets" guard.
        let format = MatchFormat(setsToWinMatch: 3, finalSet: .superTiebreakOnly(points: 10))
        let seed = SeedMatchScore(completedSets: [
            SeedSetScore(gamesA: 6, gamesB: 3, winner: .a),
            SeedSetScore(gamesA: 3, gamesB: 6, winner: .b),
            SeedSetScore(gamesA: 6, gamesB: 3, winner: .a),
            SeedSetScore(gamesA: 3, gamesB: 6, winner: .b),
            // Final set (index 4) is a super tiebreak; 3-1 never reaches 10.
            SeedSetScore(gamesA: 3, gamesB: 1, winner: .a),
        ])
        expectFailure(seed.validate(format: format), .completedSetNotActuallyWon)
    }

    func test_superTiebreakFinalValidScoreIsAccepted() {
        let format = MatchFormat(setsToWinMatch: 3, finalSet: .superTiebreakOnly(points: 10))
        let seed = SeedMatchScore(completedSets: [
            SeedSetScore(gamesA: 6, gamesB: 3, winner: .a),
            SeedSetScore(gamesA: 3, gamesB: 6, winner: .b),
            SeedSetScore(gamesA: 6, gamesB: 3, winner: .a),
            SeedSetScore(gamesA: 3, gamesB: 6, winner: .b),
            SeedSetScore(gamesA: 10, gamesB: 7, winner: .a),
        ])
        expectSuccess(seed.validate(format: format))
    }

    // MARK: Existing checklist scenarios must still hold (no regressions)

    func test_shortSetFormatStillValidatesCorrectly() {
        let seed = SeedMatchScore(completedSets: [SeedSetScore(gamesA: 4, gamesB: 1, winner: .a)])
        expectSuccess(seed.validate(format: .shortSetsBestOf3))
        let tooShort = SeedMatchScore(completedSets: [SeedSetScore(gamesA: 3, gamesB: 1, winner: .a)])
        expectFailure(tooShort.validate(format: .shortSetsBestOf3), .completedSetNotActuallyWon)
    }
}
