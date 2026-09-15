import XCTest
import SwiftData
@testable import RallyScope
import RallyScopeCore

@MainActor
final class MatchRecordTests: XCTestCase {
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema([PlayerEntity.self, MatchRecord.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    func test_matchRecordPersistsAndReloadsSetupAndPoints() throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let playerA = PlayerEntity(name: "Ana", isMe: true)
        let playerB = PlayerEntity(name: "Beto")
        context.insert(playerA)
        context.insert(playerB)

        let setup = MatchSetup.singles(playerA: playerA.id, playerB: playerB.id, format: .bestOf3, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        context.insert(match)
        try context.save()

        let matchID = match.id
        let descriptor = FetchDescriptor<MatchRecord>(predicate: #Predicate { $0.id == matchID })
        let reloaded = try context.fetch(descriptor).first
        XCTAssertNotNil(reloaded)
        XCTAssertEqual(reloaded?.setup.participants.teamA.first, playerA.id)
        XCTAssertEqual(reloaded?.lifecycle, .inProgress)
    }

    func test_appendPointUpdatesDerivedStateAndPersists() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .singleSet, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        context.insert(match)

        for _ in 0..<4 {
            XCTAssertTrue(match.appendPoint(PointRecord(winner: .a)))
        }
        XCTAssertEqual(match.state.currentSetGamesA, 1)
        XCTAssertEqual(match.points.count, 4)
    }

    func test_matchAutoCompletesWhenLastPointDecidesIt() throws {
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .singleSet, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        for _ in 0..<24 {
            match.appendPoint(PointRecord(winner: .a))
        }
        XCTAssertEqual(match.lifecycle, .completed)
        XCTAssertFalse(match.appendPoint(PointRecord(winner: .b)), "no more points should be accepted once completed")
    }

    func test_undoRemovesLastPointAndRecomputesState() throws {
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .bestOf3, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        match.appendPoint(PointRecord(winner: .a))
        match.appendPoint(PointRecord(winner: .a))
        match.appendPoint(PointRecord(winner: .a))
        XCTAssertEqual(match.state.gamePointsA, 3)
        match.undoLastPoint()
        XCTAssertEqual(match.state.gamePointsA, 2)
        XCTAssertEqual(match.points.count, 2)
    }

    func test_replacePointRebuildsAndCanReopenACompletedMatch() throws {
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .singleSet, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        for _ in 0..<24 { match.appendPoint(PointRecord(winner: .a)) }
        XCTAssertEqual(match.lifecycle, .completed)

        match.replacePoint(at: 0, with: PointRecord(winner: .b))
        XCTAssertEqual(match.lifecycle, .inProgress, "changing an early point can undo the completion")
    }

    func test_pauseResumeLifecycle() throws {
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .bestOf3, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        match.pause()
        XCTAssertEqual(match.lifecycle, .paused)
        XCTAssertFalse(match.appendPoint(PointRecord(winner: .a)), "paused matches must not accept points")
        match.resume()
        XCTAssertEqual(match.lifecycle, .inProgress)
        XCTAssertTrue(match.appendPoint(PointRecord(winner: .a)))
    }

    func test_retireBlocksFurtherPointsAndPreservesHistory() throws {
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .bestOf3, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        match.appendPoint(PointRecord(winner: .a))
        match.retire(side: .b)
        XCTAssertTrue(match.lifecycle.isTerminal)
        XCTAssertFalse(match.appendPoint(PointRecord(winner: .a)))
        XCTAssertEqual(match.points.count, 1, "retirement must not discard prior points")
    }

    func test_serverCorrectionIsPersistedOnSetup() throws {
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .bestOf3, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        match.addServerCorrection(atSlotIndex: 0, server: PlayerRef(side: .b))
        XCTAssertEqual(match.setup.serverAnchors.count, 1)
        XCTAssertEqual(match.state.nextServer?.side, .b)
    }
}
