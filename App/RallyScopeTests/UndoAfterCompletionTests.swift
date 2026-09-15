import XCTest
@testable import RallyScope
import RallyScopeCore

/// Hardening-sprint finding #5: `canUndo` was `!lifecycle.isTerminal`, so
/// the instant the match-winning point auto-completed the match, the
/// "Deshacer" button became disabled — exactly the moment an accidental
/// courtside tap is most costly (the last point of the match) and most in
/// need of an easy undo.
///
/// Required behavior: `.completed` allows undoing the last point (and
/// re-opens the match to `.inProgress` if that point was indeed the
/// deciding one); `.retired` and `.walkover` remain protected.
@MainActor
final class UndoAfterCompletionTests: XCTestCase {
    func test_canUndoIsTrueImmediatelyAfterMatchCompletes() {
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .singleSet, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        for _ in 0..<24 { match.appendPoint(PointRecord(winner: .a)) }
        XCTAssertEqual(match.lifecycle, .completed, "sanity: 6-0 in a single-set match completes it")
        XCTAssertTrue(match.canUndo, "undo must remain available right after the match-winning point")
    }

    func test_undoingTheMatchWinningPointReopensTheMatch() {
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .singleSet, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        for _ in 0..<24 { match.appendPoint(PointRecord(winner: .a)) }
        XCTAssertEqual(match.lifecycle, .completed)

        match.undoLastPoint()

        XCTAssertEqual(match.lifecycle, .inProgress, "removing the deciding point must reopen the match")
        XCTAssertEqual(match.points.count, 23)
        XCTAssertFalse(match.state.isMatchComplete)
        XCTAssertEqual(match.state.gamePointsA, 3, "score must reflect exactly the remaining 23 points (40-0, one point from winning)")
    }

    func test_matchCanBeWonAgainAfterUndoingAndReplaying() {
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .singleSet, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        for _ in 0..<24 { match.appendPoint(PointRecord(winner: .a)) }
        match.undoLastPoint()
        XCTAssertEqual(match.lifecycle, .inProgress)

        XCTAssertTrue(match.appendPoint(PointRecord(winner: .a)), "the match must accept points again once reopened")
        XCTAssertEqual(match.lifecycle, .completed)
    }

    func test_retiredMatchCannotBeUndone() {
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .bestOf3, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        match.appendPoint(PointRecord(winner: .a))
        match.retire(side: .b)
        XCTAssertFalse(match.canUndo, "a retired match must not be undoable through the normal point-history undo")
        let pointsBefore = match.points.count
        match.undoLastPoint()
        XCTAssertEqual(match.points.count, pointsBefore, "undoLastPoint must be a no-op when canUndo is false")
        XCTAssertTrue(match.lifecycle.isTerminal)
    }

    func test_walkoverMatchCannotBeUndone() {
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .bestOf3, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .walkover(winner: .a))
        XCTAssertFalse(match.canUndo, "a walkover has no points to undo and must stay protected")
        XCTAssertEqual(match.points.count, 0)
    }
}
