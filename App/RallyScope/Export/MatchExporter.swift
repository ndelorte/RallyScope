import Foundation
import UIKit
import RallyScopeCore

/// Local-only export: JSON of the full match, CSV of stats/results, and a
/// PNG share card (docs/product-spec.md §14). Everything writes to a
/// temporary file the share sheet can pick up — no network involved.
enum MatchExporter {
    struct ExportedMatch: Codable {
        var setup: MatchSetup
        var points: [PointRecord]
        var lifecycle: MatchLifecycleState
        var finalState: ExportedState
        var statistics: ExportedStatistics
    }

    struct ExportedState: Codable {
        var completedSets: [CompletedSetScore]
        var currentSetGamesA: Int
        var currentSetGamesB: Int
        var setsWonA: Int
        var setsWonB: Int
        var matchWinner: Side?
    }

    struct ExportedStatistics: Codable {
        var sideA: SideStatistics
        var sideB: SideStatistics
    }

    static func writeJSON(match: MatchRecord) throws -> URL {
        let state = match.state
        let stats = match.statistics
        let export = ExportedMatch(
            setup: match.setup,
            points: match.points,
            lifecycle: match.lifecycle,
            finalState: ExportedState(
                completedSets: state.completedSets,
                currentSetGamesA: state.currentSetGamesA,
                currentSetGamesB: state.currentSetGamesB,
                setsWonA: state.setsWonA,
                setsWonB: state.setsWonB,
                matchWinner: state.matchWinner
            ),
            statistics: ExportedStatistics(sideA: stats.sideA, sideB: stats.sideB)
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(export)
        let url = temporaryURL(name: "RallyScope-\(match.id.uuidString.prefix(8))", ext: "json")
        try data.write(to: url, options: .atomic)
        return url
    }

    static func writeCSV(match: MatchRecord, players: [PlayerEntity]) throws -> URL {
        let stats = match.statistics
        func playerName(_ id: PlayerID?) -> String? {
            guard let id else { return nil }
            return players.first(where: { $0.id == id })?.name
        }
        func name(_ side: Side) -> String {
            let team = match.setup.participants.team(for: side)
            let first = playerName(team.first) ?? "Jugador \(side.rawValue.uppercased())"
            guard let second = playerName(team.second) else { return first }
            return "\(first) / \(second)"
        }
        var lines = ["Métrica,\(csvField(name(.a))),\(csvField(name(.b)))"]
        let rows: [(String, KeyPath<SideStatistics, Int>)] = [
            ("Puntos ganados", \.pointsWon), ("Games", \.gamesWon), ("Sets", \.setsWon),
            ("Aces", \.aces), ("Dobles faltas", \.doubleFaults), ("Winners", \.winners),
            ("Errores forzados", \.forcedErrors), ("Errores no forzados", \.unforcedErrors),
            ("Puntos al saque ganados", \.servePointsWon), ("Puntos al resto ganados", \.returnPointsWon),
            ("Break points generados", \.breakPointsGenerated), ("Break points convertidos", \.breakPointsConverted),
            ("Break points salvados", \.breakPointsSaved),
        ]
        for (title, keyPath) in rows {
            lines.append("\(csvField(title)),\(stats.sideA[keyPath: keyPath]),\(stats.sideB[keyPath: keyPath])")
        }
        let csv = lines.joined(separator: "\n")
        let url = temporaryURL(name: "RallyScope-\(match.id.uuidString.prefix(8))", ext: "csv")
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    static func writeTemporaryPNG(_ image: UIImage) throws -> URL {
        guard let data = image.pngData() else {
            throw NSError(domain: "MatchExporter", code: 1, userInfo: [NSLocalizedDescriptionKey: "No se pudo generar el PNG"])
        }
        let url = temporaryURL(name: "RallyScope-resumen", ext: "png")
        try data.write(to: url, options: .atomic)
        return url
    }

    /// RFC 4180-style escaping: quote the field if it contains a comma, a
    /// quote, or a newline; double any internal quotes.
    private static func csvField(_ value: String) -> String {
        guard value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r") else {
            return value
        }
        let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }

    private static func temporaryURL(name: String, ext: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("\(name).\(ext)")
    }
}
