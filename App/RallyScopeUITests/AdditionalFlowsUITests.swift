import XCTest

/// Covers two flows the main golden path doesn't: score-only recording
/// mode (no classification sheet after a point) and walkover (a result
/// registered without playing any points) — both explicitly required by
/// docs/product-spec.md.
final class AdditionalFlowsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
    }

    func test_scoreOnlyModeSkipsClassification() throws {
        createPlayer(name: "Cami")
        createPlayer(name: "Dani")

        app.tabBars.buttons["Partidos"].tap()
        app.buttons["Nuevo partido"].tap()
        selectPicker(named: "Equipo A", optionContaining: "Cami")
        selectPicker(named: "Equipo B", optionContaining: "Dani")
        app.buttons["Solo marcador"].tap()
        selectPicker(named: "Saca primero", optionContaining: "Cami")
        app.buttons["Comenzar"].tap()

        XCTAssertTrue(app.staticTexts["EN VIVO"].waitForExistence(timeout: 5))
        app.buttons["Cami gana el punto"].tap()
        // In score-only mode, tapping a point winner must record the point
        // immediately — no classification sheet should appear.
        XCTAssertFalse(
            app.navigationBars["Detalle del punto"].waitForExistence(timeout: 2),
            "score-only mode must not show the point classification sheet"
        )
        // The score Text carries a composite accessibility label
        // ("Cami: 15") for VoiceOver, so that's what XCUITest sees too.
        XCTAssertTrue(app.staticTexts["Cami: 15"].waitForExistence(timeout: 5), "the point should still be recorded for Cami even in score-only mode")
    }

    func test_walkoverRegistersResultWithoutPoints() throws {
        createPlayer(name: "Emi")
        createPlayer(name: "Fede")

        app.tabBars.buttons["Partidos"].tap()
        app.buttons["Nuevo partido"].tap()
        selectPicker(named: "Equipo A", optionContaining: "Emi")
        selectPicker(named: "Equipo B", optionContaining: "Fede")
        app.buttons["Registrar walkover"].tap()
        XCTAssertTrue(app.buttons["Emi gana"].waitForExistence(timeout: 5))
        app.buttons["Emi gana"].tap()

        // Back on the matches list; the new match should already show as
        // finished, with no score invented.
        XCTAssertTrue(app.staticTexts["Emi vs Fede"].waitForExistence(timeout: 5))
        app.staticTexts["Emi vs Fede"].tap()
        XCTAssertTrue(app.navigationBars["Resumen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Emi gana por walkover"].waitForExistence(timeout: 5))
    }

    func test_undoAfterMatchCompletionReopensTheMatch() throws {
        createPlayer(name: "Gaby")
        createPlayer(name: "Hugo")

        app.tabBars.buttons["Partidos"].tap()
        app.buttons["Nuevo partido"].tap()
        selectPicker(named: "Equipo A", optionContaining: "Gaby")
        selectPicker(named: "Equipo B", optionContaining: "Hugo")
        app.buttons["Solo marcador"].tap()
        selectPicker(named: "Formato", optionContaining: "Set único")
        selectPicker(named: "Saca primero", optionContaining: "Gaby")
        app.buttons["Comenzar"].tap()
        XCTAssertTrue(app.staticTexts["EN VIVO"].waitForExistence(timeout: 5))

        // 6 love games (24 points) wins a single set outright.
        for _ in 0..<24 {
            app.buttons["Gaby gana el punto"].tap()
        }

        XCTAssertTrue(app.buttons["Ver resumen del partido"].waitForExistence(timeout: 5), "the match should be complete after a 6-0 set")
        XCTAssertFalse(app.buttons["Gaby gana el punto"].isEnabled, "point buttons must be disabled once the match is over")

        app.buttons["Deshacer último punto"].tap()

        XCTAssertFalse(app.buttons["Ver resumen del partido"].waitForExistence(timeout: 2), "undoing the match-winning point must close the completed banner")
        XCTAssertTrue(app.buttons["Gaby gana el punto"].isEnabled, "the match must accept points again once reopened")
        // Score reverts from 6-0 finished to 5-0 with the 6th game at 40-0.
        XCTAssertTrue(app.staticTexts["Gaby: 40"].waitForExistence(timeout: 5))

        // The match must be genuinely playable again, not just visually reopened.
        app.buttons["Gaby gana el punto"].tap()
        XCTAssertTrue(app.buttons["Ver resumen del partido"].waitForExistence(timeout: 5), "replaying the same point must complete the match again")
    }

    // MARK: Helpers (duplicated from RallyScopeUITests: XCTest doesn't
    // share state between test classes, and these are a handful of lines).

    private func createPlayer(name: String) {
        app.tabBars.buttons["Jugadores"].tap()
        app.buttons["Agregar jugador"].tap()
        let field = app.textFields["Nombre y apellido"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(name)
        app.buttons["Guardar"].tap()
    }

    private func selectPicker(named label: String, optionContaining text: String) {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", label)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "Expected a picker row labeled \(label)")
        row.tap()
        let option = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 5), "Expected an option containing \(text) for picker \(label)")
        option.tap()
    }
}
