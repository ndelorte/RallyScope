import SwiftUI
import SwiftData

@main
struct RallyScopeApp: App {
    let container: ModelContainer = {
        let schema = Schema([PlayerEntity.self, MatchRecord.self])
        // UI tests run against a clean in-memory store so they're
        // deterministic and never touch a developer's real match history.
        let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: isUITesting)
        return try! ModelContainer(for: schema, configurations: [config])
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}
