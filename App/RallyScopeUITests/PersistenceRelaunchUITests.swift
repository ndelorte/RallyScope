import XCTest

/// Verifies persistence actually survives a real app relaunch — not just a
/// round trip through a single in-memory `ModelContext` (that's already
/// covered by `RallyScopeTests`). Launches against the **real, on-disk**
/// SwiftData store (no `-uiTesting` flag), so this intentionally
/// accumulates one extra player per run — each run uses a unique,
/// timestamped name so it never depends on a clean slate.
final class PersistenceRelaunchUITests: XCTestCase {
    func test_playerCreatedBeforeRelaunchIsStillThereAfter() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        let uniqueName = "RelaunchCheck\(Int(Date().timeIntervalSince1970))"

        app.tabBars.buttons["Jugadores"].tap()
        app.buttons["Agregar jugador"].tap()
        let field = app.textFields["Nombre y apellido"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(uniqueName)
        app.buttons["Guardar"].tap()
        XCTAssertTrue(app.staticTexts[uniqueName].waitForExistence(timeout: 5), "player should appear immediately after saving")

        app.terminate()
        app.launch()

        app.tabBars.buttons["Jugadores"].tap()
        XCTAssertTrue(
            app.staticTexts[uniqueName].waitForExistence(timeout: 5),
            "a player created before the app was terminated must still be there after relaunch — this is what proves SwiftData persistence, not just in-memory state"
        )
    }
}
