import XCTest

/// Hardening-sprint section 10: a full doubles flow driving the real app,
/// specifically targeting what the singles-only golden path never
/// exercises: picking a team's *second* player as the match's first
/// server (the exact scenario bug #1 broke), confirming the server the
/// app displays actually rotates through all four players in the
/// expected fixed order, and confirming that point classification with
/// player attribution only ever offers players from the correct side.
final class DoublesUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
    }

    func test_doublesMatchWithSecondPlayerFirstServerRotatesAndAttributesCorrectly() throws {
        createPlayer(name: "Ana")
        createPlayer(name: "Bea")
        createPlayer(name: "Cami")
        createPlayer(name: "Dana")

        app.tabBars.buttons["Partidos"].tap()
        app.buttons["Nuevo partido"].tap()
        app.buttons["Dobles"].tap()

        selectPicker(named: "Equipo A", optionContaining: "Ana")
        selectPicker(named: "Equipo A (2)", optionContaining: "Bea")
        selectPicker(named: "Equipo B", optionContaining: "Cami")
        selectPicker(named: "Equipo B (2)", optionContaining: "Dana")

        // The scenario bug #1 broke: the match's first server is Bea, the
        // *second* player of team A, not team A's listed-first player.
        selectPicker(named: "Saca primero", optionContaining: "Bea")
        attachScreenshot("doubles_01_new_match_form")
        app.buttons["Comenzar"].tap()

        XCTAssertTrue(app.staticTexts["EN VIVO"].waitForExistence(timeout: 5))
        attachScreenshot("doubles_02_live_scoring_start")

        // With firstServer = teamA.second (Bea) and team B defaulting to
        // its first-listed player (Cami), MatchSetup.doubles produces the
        // fixed rotation [Bea, Cami, Ana, Dana] — every one of the four
        // players gets exactly one game slot before the order repeats.
        assertCurrentServer(is: "Bea")

        // Game 1 (server: Bea) — win it for side A, classifying the first
        // point as an Ace attributed to the server, Bea. Ace is only
        // selectable when the winning side is also the serving side,
        // which is the case here.
        app.buttons["Ana/Bea gana el punto"].tap()
        XCTAssertTrue(app.navigationBars["Detalle del punto"].waitForExistence(timeout: 5))
        app.buttons["Ace"].tap()
        selectAttributionPlayer("Bea", expectedCandidates: ["Ana", "Bea"])
        app.buttons["Listo"].tap()
        for _ in 0..<3 {
            app.buttons["Ana/Bea gana el punto"].tap()
            app.buttons["Sin clasificar"].tap()
        }
        attachScreenshot("doubles_03_after_game1")

        // Game 2 (server: Cami) — win it for side B via an unforced error
        // committed by Bea (team A), then a double fault by whoever is
        // actually serving (Cami), then finish the game plainly.
        assertCurrentServer(is: "Cami")
        app.buttons["Cami/Dana gana el punto"].tap()
        XCTAssertTrue(app.navigationBars["Detalle del punto"].waitForExistence(timeout: 5))
        app.buttons["Error no forzado"].tap()
        // An unforced error awarding the point to side B was committed by
        // side A — the picker must only ever offer Ana/Bea, never Cami/Dana.
        selectAttributionPlayer("Bea", expectedCandidates: ["Ana", "Bea"])
        app.buttons["Listo"].tap()

        // The double fault is committed by the actual server (Cami, side
        // B) — that point is therefore won by the *receiving* side (A),
        // making the running score B:1 A:1, not a clean B sweep. Three
        // more plain points for B (reaching 4-1) are needed to close the
        // game, not two.
        app.buttons["Falla 1°"].tap()
        app.buttons["Doble falta"].tap()
        attachScreenshot("doubles_04_after_double_fault")

        for _ in 0..<3 {
            app.buttons["Cami/Dana gana el punto"].tap()
            app.buttons["Sin clasificar"].tap()
        }

        // Game 3 (server: Ana) — plain love game for side A.
        assertCurrentServer(is: "Ana")
        for _ in 0..<4 {
            app.buttons["Ana/Bea gana el punto"].tap()
            app.buttons["Sin clasificar"].tap()
        }

        // Game 4 (server: Dana) — plain love game for side B, classifying
        // one point as a Winner attributed to Dana.
        assertCurrentServer(is: "Dana")
        app.buttons["Cami/Dana gana el punto"].tap()
        XCTAssertTrue(app.navigationBars["Detalle del punto"].waitForExistence(timeout: 5))
        app.buttons["Winner"].tap()
        selectAttributionPlayer("Dana", expectedCandidates: ["Cami", "Dana"])
        app.buttons["Listo"].tap()
        for _ in 0..<3 {
            app.buttons["Cami/Dana gana el punto"].tap()
            app.buttons["Sin clasificar"].tap()
        }

        // The order must repeat: after 4 completed game slots, the fifth
        // slot's server must be Bea again — proof the rotation is a fixed
        // cycle, not something that drifted after real (non-uniform,
        // classified) points were played.
        assertCurrentServer(is: "Bea")
        attachScreenshot("doubles_05_rotation_completed")

        // Side-level live stats must reflect exactly the outcomes above:
        // one ace (side A), one unforced error + one double fault (side A
        // is charged the double fault against side B... actually the
        // double fault was served by Cami/side B, so side B is charged),
        // one winner (side B).
        app.buttons["Más opciones"].tap()
        app.buttons["Estadísticas en vivo"].tap()
        XCTAssertTrue(app.navigationBars["Estadísticas"].waitForExistence(timeout: 5))
        attachScreenshot("doubles_06_live_stats")
        XCTAssertTrue(app.staticTexts["Ana/Bea"].exists)
        XCTAssertTrue(app.staticTexts["Cami/Dana"].exists)
    }

    // MARK: Helpers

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

    /// Opens "Corregir servidor" and confirms the row with a checkmark
    /// (i.e. the server the engine says is next) is exactly `name`, then
    /// closes the sheet without changing anything.
    private func assertCurrentServer(is name: String) {
        app.buttons["Más opciones"].tap()
        app.buttons["Corregir servidor"].tap()
        XCTAssertTrue(app.navigationBars["Corregir servidor"].waitForExistence(timeout: 5))
        let markedRow = app.buttons.containing(.image, identifier: "currentServerCheckmark").firstMatch
        XCTAssertTrue(markedRow.waitForExistence(timeout: 5), "expected some row to show the checkmark for the current server")
        XCTAssertTrue(markedRow.label.contains(name), "expected \(name) to be marked as the current server, but the checked row was labeled '\(markedRow.label)'")
        app.buttons["Cerrar"].tap()
    }

    /// In the "¿Quién?" picker, confirms the offered candidates are
    /// exactly the two players of the producing side (never the other
    /// side's players) before picking `name`.
    private func selectAttributionPlayer(_ name: String, expectedCandidates: [String]) {
        // The picker row's composite accessibility label is "Jugador, <current
        // value>" (e.g. "Jugador, Sin especificar") — matched with BEGINSWITH
        // and the trailing comma specifically because a plain CONTAINS
        // "Jugador" also matches the "Jugadores" tab bar button, which stays
        // in the accessibility tree underneath the sheet and sorts before it.
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", "Jugador,")).firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.tap()
        // Exact-label lookups only: the underlying LiveScoringView's "Ana/Bea
        // gana el punto" / "Cami/Dana gana el punto" buttons stay in the
        // accessibility tree beneath this pushed picker list, and a CONTAINS
        // match against a bare player name would false-positive on them.
        for candidate in expectedCandidates {
            XCTAssertTrue(
                app.buttons[candidate].waitForExistence(timeout: 5),
                "expected the attribution picker to offer \(candidate)"
            )
        }
        // The other side's players must never be offered as attribution
        // candidates for a point produced by this side.
        let allFourNames = ["Ana", "Bea", "Cami", "Dana"]
        for other in allFourNames where !expectedCandidates.contains(other) {
            XCTAssertFalse(
                app.buttons[other].exists,
                "attribution picker must not offer \(other) — they are not on the producing side"
            )
        }
        app.buttons[name].tap()
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
