import XCTest
@testable import RallyScope
import RallyScopeCore

@MainActor
final class MatchExporterTests: XCTestCase {
    private func sampleMatch() -> MatchRecord {
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .singleSet, firstServer: .a)
        let match = MatchRecord(setup: setup, lifecycle: .inProgress)
        for _ in 0..<24 { match.appendPoint(PointRecord(winner: .a)) }
        return match
    }

    func test_jsonExportRoundTripsThroughDecoder() throws {
        let match = sampleMatch()
        let url = try MatchExporter.writeJSON(match: match)
        defer { try? FileManager.default.removeItem(at: url) }
        let data = try Data(contentsOf: url)
        let decoded = try JSONDecoder().decode(MatchExporter.ExportedMatch.self, from: data)
        XCTAssertEqual(decoded.points.count, 24)
        XCTAssertEqual(decoded.finalState.matchWinner, .a)
    }

    func test_csvExportContainsExpectedRowsAndNoNetworkPath() throws {
        let match = sampleMatch()
        let url = try MatchExporter.writeCSV(match: match, players: [])
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertTrue(url.isFileURL)
        let content = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(content.contains("Aces"))
        XCTAssertTrue(content.contains("Puntos ganados"))
        let lineCount = content.split(separator: "\n").count
        XCTAssertGreaterThan(lineCount, 5)
    }
}
