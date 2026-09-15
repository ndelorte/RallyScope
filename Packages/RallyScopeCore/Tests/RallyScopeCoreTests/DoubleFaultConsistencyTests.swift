import Foundation
import RallyScopeCore
import XCTest

/// Hardening-sprint finding #4: `PointRecord` represented "was this a
/// double fault" in two places — `isDoubleFault` and
/// `detail?.outcome == .doubleFault` — and `validate()` only checked one
/// direction of their agreement (if `isDoubleFault` is true, a present
/// `detail` must say `.doubleFault`) but not the other (a `detail` saying
/// `.doubleFault` while `isDoubleFault` is false was accepted). Combined
/// with `StatsEngine` reading `isDoubleFault` for side stats but
/// `detail.outcome` for the per-player tally, these two "sources of
/// truth" could disagree and silently produce inconsistent totals.
///
/// Single source of truth chosen: `isDoubleFault` (see code comment on
/// `PointRecord`) — it's the only signal guaranteed present in score-only
/// mode, where there may be no `detail` at all. `detail.outcome ==
/// .doubleFault`, whenever a detail exists, must always agree with it;
/// `validate()` now enforces that in both directions.
final class DoubleFaultConsistencyTests: XCTestCase {
    // MARK: PointRecord.validate() — bidirectional invariant

    func test_correctDoubleFaultIsValid() {
        let point = PointRecord(
            winner: .b, serveNumber: .second, isDoubleFault: true,
            detail: PointDetail(outcome: .doubleFault, producingSide: .a)
        )
        expectSuccess(point.validate())
    }

    func test_doubleFaultFlagTrueWithNoDetailIsValid_scoreOnlyMode() {
        // Score-only mode never builds a PointDetail at all.
        let point = PointRecord(winner: .b, serveNumber: .second, isDoubleFault: true)
        expectSuccess(point.validate())
    }

    func test_detailSaysDoubleFaultButFlagIsFalse_isRejected() {
        let point = PointRecord(
            winner: .b, serveNumber: .second, isDoubleFault: false,
            detail: PointDetail(outcome: .doubleFault, producingSide: .a)
        )
        expectFailure(point.validate(), .doubleFaultOutcomeMismatch)
    }

    func test_flagTrueButDetailSaysSomethingElse_isRejected() {
        let point = PointRecord(
            winner: .b, serveNumber: .second, isDoubleFault: true,
            detail: PointDetail(outcome: .unforcedError, producingSide: .a)
        )
        expectFailure(point.validate(), .doubleFaultOutcomeMismatch)
    }

    func test_doubleFaultOnFirstServeIsRejected() {
        let point = PointRecord(winner: .b, serveNumber: .first, isDoubleFault: true)
        expectFailure(point.validate(), .doubleFaultRequiresSecondServe)
    }

    func test_doubleFaultAwardingTheFaultingSideIsRejected() {
        // A double fault must award the *returner*, never the server.
        let point = PointRecord(
            winner: .a, serveNumber: .second, isDoubleFault: true,
            detail: PointDetail(outcome: .doubleFault, producingSide: .a)
        )
        expectFailure(point.validate(), .doubleFaultMustAwardReturner)
    }

    func test_doubleFaultWithByPlayerOnWrongSideIsRejected() {
        let point = PointRecord(
            winner: .b, serveNumber: .second, isDoubleFault: true,
            detail: PointDetail(outcome: .doubleFault, producingSide: .a, byPlayer: PlayerRef(side: .b))
        )
        switch point.validate() {
        case .failure(.byPlayerSideMismatch): break
        default: XCTFail("byPlayer on the returner's side (not the faulting server's) must be rejected")
        }
    }

    // MARK: Side stats and player tally must never diverge

    func test_sideDoubleFaultCountMatchesPlayerTallySum_doubles() {
        let setup = Fixtures.doublesSetup()
        let a1 = PlayerRef(side: .a, slot: .first)
        let a2 = PlayerRef(side: .a, slot: .second)
        let points: [PointRecord] = [
            PointRecord(winner: .b, serveNumber: .second, isDoubleFault: true, detail: PointDetail(outcome: .doubleFault, producingSide: .a, byPlayer: a1)),
            PointRecord(winner: .b, serveNumber: .second, isDoubleFault: true, detail: PointDetail(outcome: .doubleFault, producingSide: .a, byPlayer: a2)),
            PointRecord(winner: .b, serveNumber: .second, isDoubleFault: true), // score-only: no player attribution
        ]
        for p in points { XCTAssertTrue(p.isValid) }
        let stats = StatsEngine.compute(setup: setup, points: points)
        XCTAssertEqual(stats.sideA.doubleFaults, 3, "all three double faults count at the side level")
        let attributedSum = (stats.playerTallies[a1]?.doubleFaults ?? 0) + (stats.playerTallies[a2]?.doubleFaults ?? 0)
        XCTAssertEqual(attributedSum, 2, "only the two attributed double faults should reach player tallies")
        XCTAssertLessThanOrEqual(attributedSum, stats.sideA.doubleFaults, "player-attributed total can never exceed the side total")
    }

    /// Defense in depth: even if a record with disagreeing fields somehow
    /// reached StatsEngine unvalidated, side and player totals must derive
    /// from the same canonical flag rather than reading different fields
    /// for different purposes.
    func test_statsNeverDoubleCountOrDivergeEvenOnMalformedInput() {
        let setup = Fixtures.singlesSetup()
        let malformed = PointRecord(
            winner: .b, serveNumber: .second, isDoubleFault: false,
            detail: PointDetail(outcome: .doubleFault, producingSide: .a)
        )
        XCTAssertFalse(malformed.isValid, "sanity: this record should never pass validate()")
        let stats = StatsEngine.compute(setup: setup, points: [malformed])
        // Canonical source is `isDoubleFault`; since it's false here, no
        // side should show a double fault for this point, even though the
        // detail claims one — StatsEngine must not read the two fields
        // independently for different totals.
        XCTAssertEqual(stats.sideA.doubleFaults, 0)
        XCTAssertEqual(stats.sideB.doubleFaults, 0)
    }

    // MARK: JSON import safety

    func test_invalidDecodedJSONIsDetectedAndNotSilentlyTrusted() throws {
        let json = """
        {
          "id": "\(UUID().uuidString)",
          "winner": "b",
          "serveNumber": "second",
          "isDoubleFault": false,
          "detail": { "outcome": "doubleFault", "producingSide": "a" }
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(PointRecord.self, from: json)
        // Codable alone doesn't enforce the invariant — callers importing
        // point history from JSON must call validate() themselves.
        expectFailure(decoded.validate(), .doubleFaultOutcomeMismatch)
    }
}
