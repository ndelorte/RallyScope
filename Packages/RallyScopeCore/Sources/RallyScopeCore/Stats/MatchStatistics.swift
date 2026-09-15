import Foundation

/// Aggregate stats for one side, folded from the point log. Every field
/// here maps to something the point log can actually prove — nothing is
/// invented (docs/product-spec.md §11).
public struct SideStatistics: Codable, Equatable, Sendable {
    public var pointsWon = 0
    public var gamesWon = 0
    public var setsWon = 0

    public var aces = 0
    public var doubleFaults = 0
    public var winners = 0
    public var forcedErrors = 0
    public var unforcedErrors = 0

    /// Points played on this side's serve where the point was ultimately
    /// played on the first serve (serveNumber == .first).
    public var firstServePointsPlayed = 0
    public var secondServePointsPlayed = 0
    public var pointsWonOnFirstServe = 0
    public var pointsWonOnSecondServe = 0
    public var servePointsPlayed = 0
    public var servePointsWon = 0
    public var returnPointsPlayed = 0
    public var returnPointsWon = 0

    /// Break points this side generated as the returner.
    public var breakPointsGenerated = 0
    public var breakPointsConverted = 0
    /// Break points faced while serving, and how many were saved.
    public var breakPointsFacedAsServer = 0
    public var breakPointsSaved = 0

    public var setPointsFaced = 0
    public var setPointsConverted = 0
    public var matchPointsFaced = 0
    public var matchPointsConverted = 0

    public var firstServePercentage: Double {
        guard servePointsPlayed > 0 else { return 0 }
        return Double(firstServePointsPlayed) / Double(servePointsPlayed)
    }
}

public struct PlayerOutcomeTally: Codable, Equatable, Sendable {
    public var aces = 0
    public var doubleFaults = 0
    public var winners = 0
    public var forcedErrors = 0
    public var unforcedErrors = 0
}

public struct MatchStatistics: Codable, Equatable, Sendable {
    public var sideA = SideStatistics()
    public var sideB = SideStatistics()
    public var playerTallies: [PlayerRef: PlayerOutcomeTally] = [:]
    public var tiebreakPointsPlayed = 0
    public var deucePointsPlayed = 0

    public func statistics(for side: Side) -> SideStatistics {
        side == .a ? sideA : sideB
    }
}
