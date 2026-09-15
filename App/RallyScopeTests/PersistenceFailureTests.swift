import XCTest
import SwiftData
@testable import RallyScope
import RallyScopeCore

/// Independent-review finding (persistence audit, hardening sprint §13):
/// `MatchRecord+Actions.persist()` used `try modelContext?.save()` — when
/// `modelContext` is `nil` (a record never inserted into any
/// `ModelContext`, or one whose context reference has gone nil), optional
/// chaining short-circuits to `nil` *without throwing*, so the `catch`
/// block never ran. `persist()` then fell straight through to
/// `lastPersistenceError = nil; return true`, silently reporting success
/// even though nothing was ever saved. `MatchRecordTests.swift`'s own
/// pattern of constructing a bare `MatchRecord(...)` without inserting it
/// happened to be exactly this triggering condition, which is why this
/// went unnoticed: those tests were never exercising SwiftData at all.
@MainActor
final class PersistenceFailureTests: XCTestCase {
    func test_mutatingAnUninsertedMatchRecordReportsAPersistenceFailure() {
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .bestOf3, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        // Deliberately never inserted into any ModelContext.
        XCTAssertNil(match.modelContext)

        XCTAssertTrue(match.appendPoint(PointRecord(winner: .a)))

        XCTAssertNotNil(
            match.lastPersistenceError,
            "a mutation on a record with no active ModelContext must report a persistence failure, not silently claim success"
        )
    }

    func test_mutatingAnInsertedAndSavedMatchRecordReportsNoFailure() throws {
        let schema = Schema([PlayerEntity.self, MatchRecord.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = ModelContext(container)

        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .bestOf3, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        context.insert(match)

        XCTAssertTrue(match.appendPoint(PointRecord(winner: .a)))
        XCTAssertNil(match.lastPersistenceError, "a real, working ModelContext must not report a persistence failure")
    }

    /// Independent-review finding: `PlayersListView.delete(at:)`,
    /// `MatchesListView.delete(at:)`, and `CorruptedMatchView`'s delete
    /// confirmation all called `modelContext.delete(x)` then
    /// `try modelContext.save()`, but on a thrown save error did nothing to
    /// undo the pending delete. Because a `@Query`-backed list reflects a
    /// context's *pending* (unsaved) changes immediately, the row would
    /// disappear from the UI in the same session as the "no se pudo
    /// eliminar" failure alert, while the record was still physically
    /// present in the store — reappearing after the next relaunch and
    /// contradicting what the failed-looking session just showed.
    ///
    /// A real `ModelContext.save()` failure isn't practical to force
    /// deterministically in a unit test (SwiftData gives no injection
    /// point for it), so this tests the primitive the fix relies on
    /// directly: `ModelContext.rollback()` must undo a pending delete so a
    /// subsequent fetch still finds the object, exactly as each of the
    /// three call sites' `catch` blocks now do before reporting failure.
    func test_rollbackAfterAPendingDeleteRestoresTheObjectToACleanFetch() throws {
        let schema = Schema([PlayerEntity.self, MatchRecord.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = ModelContext(container)

        let player = PlayerEntity(name: "Ana")
        context.insert(player)
        try context.save()

        context.delete(player)
        XCTAssertTrue(try context.fetch(FetchDescriptor<PlayerEntity>()).isEmpty, "the delete is pending and should already be reflected before any rollback/save")

        context.rollback()

        let afterRollback = try context.fetch(FetchDescriptor<PlayerEntity>())
        XCTAssertEqual(afterRollback.count, 1, "rollback() must undo the pending delete, not leave the object gone")
        XCTAssertEqual(afterRollback.first?.name, "Ana")
    }
}
