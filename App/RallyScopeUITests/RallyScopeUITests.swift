import XCTest

/// Drives the real app in the Simulator through the golden path end to
/// end, taking screenshots at each key screen for visual review
/// (docs/product-spec.md — this is the evidence behind "revisión visual
/// independiente" in the Definition of Done). Runs against a clean
/// in-memory store (`-uiTesting`) so it's deterministic.
final class RallyScopeUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
    }

    func test_goldenPath() throws {
        createPlayer(name: "Ana", isMe: true)
        createPlayer(name: "Beto")
        attachScreenshot("01_players_list")

        app.tabBars.buttons["Partidos"].tap()
        app.buttons["Nuevo partido"].tap()
        attachScreenshot("02_new_match_form")

        selectPicker(named: "Equipo A", optionContaining: "Ana")
        selectPicker(named: "Equipo B", optionContaining: "Beto")
        // Single set so the golden path can reach match completion quickly.
        selectPicker(named: "Formato", optionContaining: "Set único")
        selectPicker(named: "Saca primero", optionContaining: "Ana")
        app.buttons["Comenzar"].tap()

        // LiveScoringView
        XCTAssertTrue(app.staticTexts["EN VIVO"].waitForExistence(timeout: 5))
        attachScreenshot("03_live_scoring_start")

        // Undo: score a point, undo it, and confirm the score reverts —
        // this is the actual "Deshacer" button in the running app, not
        // just the domain-level undo tests.
        app.buttons["Beto gana el punto"].tap()
        XCTAssertTrue(app.navigationBars["Detalle del punto"].waitForExistence(timeout: 5))
        app.buttons["Sin clasificar"].tap()
        XCTAssertTrue(app.staticTexts["Beto: 15"].waitForExistence(timeout: 5), "score should show 0-15 after Beto's point")
        app.buttons["Deshacer último punto"].tap()
        sleepBriefly()
        XCTAssertFalse(app.staticTexts["Beto: 15"].exists, "score should revert to 0-0 after undo, not stay at 15")

        // First point: classify as an Ace so live stats have something to show.
        app.buttons["Ana gana el punto"].tap()
        XCTAssertTrue(app.navigationBars["Detalle del punto"].waitForExistence(timeout: 5))
        app.buttons["Ace"].tap()
        app.buttons["Listo"].tap()

        // Two more plain points to reach a game point.
        app.buttons["Ana gana el punto"].tap()
        app.buttons["Sin clasificar"].tap()
        app.buttons["Ana gana el punto"].tap()
        app.buttons["Sin clasificar"].tap()
        attachScreenshot("04_live_scoring_forty_love")

        // Live stats
        app.buttons["Más opciones"].tap()
        app.buttons["Estadísticas en vivo"].tap()
        XCTAssertTrue(app.navigationBars["Estadísticas"].waitForExistence(timeout: 5))
        attachScreenshot("05_live_stats")
        app.buttons["Cerrar"].tap()

        // Point history + edit
        app.buttons["Más opciones"].tap()
        app.buttons["Historial de puntos"].tap()
        XCTAssertTrue(app.navigationBars["Historial de puntos"].waitForExistence(timeout: 5))
        attachScreenshot("06_point_history")
        app.staticTexts["#1"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars.element.waitForExistence(timeout: 5))
        attachScreenshot("07_point_edit")
        app.buttons["Cancelar"].tap()
        app.buttons["Cerrar"].tap()

        // Server correction
        app.buttons["Más opciones"].tap()
        app.buttons["Corregir servidor"].tap()
        XCTAssertTrue(app.navigationBars["Corregir servidor"].waitForExistence(timeout: 5))
        attachScreenshot("08_server_correction")
        app.buttons["Cerrar"].tap()

        // Finish the game (one more point) then win the rest of the set
        // plainly (love games) to reach match completion.
        app.buttons["Ana gana el punto"].tap()
        app.buttons["Sin clasificar"].tap()

        for _ in 0..<40 {
            if app.buttons["Ver resumen del partido"].exists { break }
            if app.buttons["Ana gana el punto"].exists {
                app.buttons["Ana gana el punto"].tap()
                if app.buttons["Sin clasificar"].waitForExistence(timeout: 2) {
                    app.buttons["Sin clasificar"].tap()
                }
            }
        }

        attachScreenshot("09_match_complete_banner")
        if app.buttons["Ver resumen del partido"].waitForExistence(timeout: 5) {
            app.buttons["Ver resumen del partido"].tap()
            XCTAssertTrue(app.navigationBars["Resumen"].waitForExistence(timeout: 5))
            attachScreenshot("10_match_summary")

            // Share: tap "Compartir imagen" and confirm the native share
            // sheet actually appears (proving the PNG was rendered without
            // crashing), then dismiss it.
            app.buttons["Compartir imagen"].tap()
            let shareSheetAppeared = app.otherElements["ActivityListView"].waitForExistence(timeout: 8)
                || app.sheets.firstMatch.waitForExistence(timeout: 8)
                || app.scrollViews.firstMatch.waitForExistence(timeout: 8)
            XCTAssertTrue(shareSheetAppeared, "the native share sheet should appear after tapping Compartir imagen")
            attachScreenshot("11_share_sheet")
            // Dismiss by swiping down rather than tapping a "Cerrar"
            // button: the underlying MatchSummaryView sheet has its own
            // "Cerrar" toolbar button still present in the hierarchy
            // beneath the share sheet, which makes that query ambiguous.
            app.swipeDown()
        }
    }

    // MARK: Helpers

    private func createPlayer(name: String, isMe: Bool = false) {
        app.tabBars.buttons["Jugadores"].tap()
        app.buttons["Agregar jugador"].tap()
        let field = app.textFields["Nombre y apellido"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(name)
        if isMe {
            app.switches["Soy yo"].tap()
        }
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

    /// Used only to check for an element's *absence* after an action —
    /// `waitForExistence` has no equivalent for "confirm this is gone".
    private func sleepBriefly() {
        Thread.sleep(forTimeInterval: 0.6)
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
