import Foundation

public struct CompletedSetScore: Codable, Sendable, Equatable {
    public var gamesA: Int
    public var gamesB: Int
    public var tiebreak: SeedTiebreakScore?
    public var wasSuperTiebreakDecider: Bool
    public var winner: Side

    public init(gamesA: Int, gamesB: Int, tiebreak: SeedTiebreakScore?, wasSuperTiebreakDecider: Bool, winner: Side) {
        self.gamesA = gamesA
        self.gamesB = gamesB
        self.tiebreak = tiebreak
        self.wasSuperTiebreakDecider = wasSuperTiebreakDecider
        self.winner = winner
    }
}

/// Pressure context computed for the point *about to be played*, i.e. the
/// question "if [side] wins the next point, do they win the
/// game/set/match?" evaluated against the score as it stood before that
/// point. See docs/scoring-rules.md §10.
public struct PointPressureInfo: Equatable, Sendable {
    public var breakPointFor: Side?
    public var setPointFor: [Side]
    public var matchPointFor: [Side]
    public var isTiebreakPoint: Bool
    public var isDeuce: Bool
    public var advantageFor: Side?

    public static let none = PointPressureInfo(
        breakPointFor: nil, setPointFor: [], matchPointFor: [], isTiebreakPoint: false,
        isDeuce: false, advantageFor: nil
    )
}

/// Fully derived match state after replaying a point sequence. Never stored
/// directly — always recomputed via `ScoringEngine.replay`.
public struct MatchState: Equatable, Sendable {
    public var format: MatchFormat
    public var completedSets: [CompletedSetScore]
    public var currentSetIndex: Int
    public var currentSetGamesA: Int
    public var currentSetGamesB: Int
    public var inTiebreak: Bool
    public var isSuperTiebreakSet: Bool
    public var tiebreakPointsA: Int
    public var tiebreakPointsB: Int
    public var gamePointsA: Int
    public var gamePointsB: Int
    public var advantage: Side?
    public var setsWonA: Int
    public var setsWonB: Int
    public var matchWinner: Side?
    public var pointsPlayed: Int
    /// 0-based index of the game/tiebreak "slot" currently in progress (or
    /// about to start). This is what `ServerAnchor.atSlotIndex` refers to —
    /// the app layer uses it to let the user correct "the server starting
    /// with the current game" without needing to reconstruct the count
    /// itself (docs/architecture.md "Server correction").
    public var currentGameSlotIndex: Int
    /// Who serves the *next* point, resolved through the serving order and
    /// any manual corrections. `nil` once the match is complete.
    public var nextServer: PlayerRef?
    /// Pressure info for the *next* point about to be played.
    public var pressure: PointPressureInfo

    public var isMatchComplete: Bool { matchWinner != nil }

    /// Tennis-style display strings for the game/tiebreak in progress.
    public var gameScoreDisplay: (a: String, b: String) {
        if inTiebreak {
            return ("\(tiebreakPointsA)", "\(tiebreakPointsB)")
        }
        if let advantage {
            return advantage == .a ? ("Ad", "40") : ("40", "Ad")
        }
        let labels = ["0", "15", "30", "40"]
        return (labels[min(gamePointsA, 3)], labels[min(gamePointsB, 3)])
    }
}
