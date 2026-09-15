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

    /// The existing relaunch test above only ever created a *player* and
    /// relaunched — it never exercised the exact shape of bug this test
    /// tier was built to catch (SwiftData autosave not firing before
    /// `terminate()`) for an **in-progress match's point history and
    /// lifecycle**, which is a materially different write path
    /// (`MatchRecord+Actions.appendPoint`, not `modelContext.insert` on a
    /// fresh `PlayerEntity`). A regression scoped only to match persistence
    /// would not be caught by the player-only test.
    func test_matchInProgressBeforeRelaunchKeepsItsScoreAndHistoryAfter() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        let suffix = Int(Date().timeIntervalSince1970)
        let nameA = "RelaunchMatchA\(suffix)"
        let nameB = "RelaunchMatchB\(suffix)"

        createPlayer(app: app, name: nameA)
        createPlayer(app: app, name: nameB)

        app.tabBars.buttons["Partidos"].tap()
        app.buttons["Nuevo partido"].tap()
        selectPicker(app: app, named: "Equipo A", optionContaining: nameA)
        selectPicker(app: app, named: "Equipo B", optionContaining: nameB)
        app.buttons["Solo marcador"].tap()
        selectPicker(app: app, named: "Formato", optionContaining: "Set único")
        selectPicker(app: app, named: "Saca primero", optionContaining: nameA)
        app.buttons["Comenzar"].tap()
        XCTAssertTrue(app.staticTexts["EN VIVO"].waitForExistence(timeout: 5))

        // 3 points for A: 40-love. Deliberately short of completing the
        // match — this is exercising mid-match persistence, not the
        // already-covered "completed match" path.
        for _ in 0..<3 {
            app.buttons["\(nameA) gana el punto"].tap()
        }
        XCTAssertTrue(app.staticTexts["\(nameA): 40"].waitForExistence(timeout: 5), "score should be 40-love for A before relaunch")

        app.terminate()
        app.launch()

        app.tabBars.buttons["Partidos"].tap()
        let matchRow = app.staticTexts["\(nameA) vs \(nameB)"]
        XCTAssertTrue(matchRow.waitForExistence(timeout: 5), "the in-progress match created before termination must still be listed after relaunch")
        matchRow.tap()

        XCTAssertTrue(app.staticTexts["EN VIVO"].waitForExistence(timeout: 5), "the match must still be in progress (not corrupted, not silently reset) after relaunch")
        XCTAssertTrue(
            app.staticTexts["\(nameA): 40"].waitForExistence(timeout: 5),
            "the exact score (40-love for A) recorded before termination must survive the relaunch, proving the point history itself was persisted, not just the match's existence"
        )
        XCTAssertTrue(app.buttons["Deshacer último punto"].isEnabled, "point history must have reloaded (undo requires a non-empty point log)")
    }

    // MARK: Helpers (duplicated from other UI test files: XCTest doesn't
    // share state between test classes, and these are a handful of lines).

    private func createPlayer(app: XCUIApplication, name: String) {
        app.tabBars.buttons["Jugadores"].tap()
        app.buttons["Agregar jugador"].tap()
        let field = app.textFields["Nombre y apellido"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(name)
        app.buttons["Guardar"].tap()
    }

    private func selectPicker(app: XCUIApplication, named label: String, optionContaining text: String) {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", label)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "Expected a picker row labeled \(label)")
        row.tap()
        let option = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 5), "Expected an option containing \(text) for picker \(label)")
        option.tap()
    }
}
