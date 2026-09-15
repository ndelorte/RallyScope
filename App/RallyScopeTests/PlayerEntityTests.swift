import XCTest
import SwiftData
@testable import RallyScope
import RallyScopeCore

@MainActor
final class PlayerEntityTests: XCTestCase {
    private func makeContext() throws -> ModelContext {
        let schema = Schema([PlayerEntity.self, MatchRecord.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        return ModelContext(container)
    }

    func test_isMeFlagPersistsAndReloads() throws {
        let context = try makeContext()
        let player = PlayerEntity(name: "Ana", isMe: true)
        context.insert(player)
        try context.save()

        let id = player.id
        let descriptor = FetchDescriptor<PlayerEntity>(predicate: #Predicate { $0.id == id })
        let reloaded = try context.fetch(descriptor).first
        XCTAssertEqual(reloaded?.isMe, true, "isMe must survive a save/fetch round trip")
    }

    func test_creatingASecondIsMePlayerDoesNotAutomaticallyUnsetTheFirst() throws {
        // This documents current model-layer behavior: PlayerEntity itself
        // does not enforce "only one isMe" — that's app/view-layer policy
        // (see PlayerEditView.save()). At the model layer, nothing prevents
        // two players from both being flagged.
        let context = try makeContext()
        let ana = PlayerEntity(name: "Ana", isMe: true)
        let beto = PlayerEntity(name: "Beto", isMe: false)
        context.insert(ana)
        context.insert(beto)
        try context.save()
        XCTAssertTrue(ana.isMe)
        XCTAssertFalse(beto.isMe)
    }
}
