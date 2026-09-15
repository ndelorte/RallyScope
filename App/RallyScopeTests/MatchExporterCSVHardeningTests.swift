import XCTest
@testable import RallyScope
import RallyScopeCore

/// Hardening-sprint finding #8: the CSV export only ever named the first
/// player of each team (so a doubles match's header read as if it were
/// singles, silently dropping the second player from each side), and its
/// "escaping" only handled a bare comma — a quote or a newline in a
/// player's name would produce a broken CSV row.
@MainActor
final class MatchExporterCSVHardeningTests: XCTestCase {
    private func header(of csv: String) -> String {
        String(csv.split(separator: "\n", omittingEmptySubsequences: false).first ?? "")
    }

    func test_doublesCSVNamesBothPlayersPerTeam() throws {
        let teamA = Team(first: UUID(), second: UUID())
        let teamB = Team(first: UUID(), second: UUID())
        let setup = MatchSetup.doubles(
            teamA: teamA, teamB: teamB, format: .bestOf3,
            firstServer: PlayerRef(side: .a, slot: .first),
            teamAFirstServerSlot: .first, teamBFirstServerSlot: .first
        )
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        let players = [
            PlayerEntity(id: teamA.first, name: "Ana"),
            PlayerEntity(id: teamA.second!, name: "Bea"),
            PlayerEntity(id: teamB.first, name: "Cami"),
            PlayerEntity(id: teamB.second!, name: "Dana"),
        ]

        let url = try MatchExporter.writeCSV(match: match, players: players)
        defer { try? FileManager.default.removeItem(at: url) }
        let content = try String(contentsOf: url, encoding: .utf8)
        let firstLine = header(of: content)

        XCTAssertTrue(firstLine.contains("Ana"), "team A's first player must be named")
        XCTAssertTrue(firstLine.contains("Bea"), "team A's second player must not be silently dropped")
        XCTAssertTrue(firstLine.contains("Cami"))
        XCTAssertTrue(firstLine.contains("Dana"), "team B's second player must not be silently dropped")
    }

    func test_singlesCSVStillNamesOnlyOnePlayerPerSide() throws {
        let playerA = PlayerEntity(name: "Ana")
        let playerB = PlayerEntity(name: "Beto")
        let setup = MatchSetup.singles(playerA: playerA.id, playerB: playerB.id, format: .bestOf3, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        let url = try MatchExporter.writeCSV(match: match, players: [playerA, playerB])
        defer { try? FileManager.default.removeItem(at: url) }
        let firstLine = header(of: try String(contentsOf: url, encoding: .utf8))
        XCTAssertTrue(firstLine.contains("Ana"))
        XCTAssertTrue(firstLine.contains("Beto"))
    }

    func test_playerNameWithCommaIsQuoted() throws {
        let playerA = PlayerEntity(name: "Ana, la zurda")
        let playerB = PlayerEntity(name: "Beto")
        let setup = MatchSetup.singles(playerA: playerA.id, playerB: playerB.id, format: .bestOf3, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        let url = try MatchExporter.writeCSV(match: match, players: [playerA, playerB])
        defer { try? FileManager.default.removeItem(at: url) }
        let firstLine = header(of: try String(contentsOf: url, encoding: .utf8))
        XCTAssertTrue(firstLine.contains("\"Ana, la zurda\""), "a name containing a comma must be wrapped in quotes")

        // Parsed field count on the header row must still be exactly 3
        // (metric column + two player columns) despite the embedded comma.
        XCTAssertEqual(parseCSVRow(firstLine).count, 3)
    }

    func test_playerNameWithQuoteIsEscapedByDoublingIt() throws {
        let playerA = PlayerEntity(name: "Bob \"Big\" Smith")
        let playerB = PlayerEntity(name: "Beto")
        let setup = MatchSetup.singles(playerA: playerA.id, playerB: playerB.id, format: .bestOf3, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        let url = try MatchExporter.writeCSV(match: match, players: [playerA, playerB])
        defer { try? FileManager.default.removeItem(at: url) }
        let firstLine = header(of: try String(contentsOf: url, encoding: .utf8))
        XCTAssertTrue(firstLine.contains("\"Bob \"\"Big\"\" Smith\""), "an embedded quote must be doubled per RFC 4180")
        let fields = parseCSVRow(firstLine)
        XCTAssertEqual(fields.count, 3)
        XCTAssertEqual(fields[1], "Bob \"Big\" Smith", "round-tripping the escaped field must recover the original name")
    }

    func test_playerNameWithNewlineIsQuoted() throws {
        let playerA = PlayerEntity(name: "Ana\nSegunda línea")
        let playerB = PlayerEntity(name: "Beto")
        let setup = MatchSetup.singles(playerA: playerA.id, playerB: playerB.id, format: .bestOf3, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        let url = try MatchExporter.writeCSV(match: match, players: [playerA, playerB])
        defer { try? FileManager.default.removeItem(at: url) }
        let content = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(content.contains("\"Ana\nSegunda línea\""), "a name containing a newline must be quoted so it doesn't fragment into an extra row")
    }

    // MARK: A tiny, spec-compliant-enough CSV row parser for the tests
    // above to check round-tripping, not a general-purpose CSV library.

    private func parseCSVRow(_ row: String) -> [String] {
        var fields: [String] = []
        var current = ""
        var inQuotes = false
        var chars = Array(row)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if inQuotes {
                if c == "\"" {
                    if i + 1 < chars.count, chars[i + 1] == "\"" {
                        current.append("\"")
                        i += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    current.append(c)
                }
            } else {
                if c == "\"" {
                    inQuotes = true
                } else if c == "," {
                    fields.append(current)
                    current = ""
                } else {
                    current.append(c)
                }
            }
            i += 1
        }
        fields.append(current)
        return fields
    }
}
