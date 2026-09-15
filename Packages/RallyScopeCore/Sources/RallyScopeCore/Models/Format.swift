import Foundation

/// Rules for one set. See docs/scoring-rules.md §1.
public struct SetFormat: Codable, Sendable, Equatable {
    public var gamesToWin: Int
    public var winByTwoGames: Bool
    /// Games-apiece count that triggers a tiebreak (e.g. 6 -> triggers at
    /// 6-6). `nil` means no tiebreak: the set is played until one side
    /// leads by two games (an "advantage set").
    public var tiebreakAtGamesApiece: Int?
    public var tiebreakPoints: Int
    public var tiebreakWinByTwo: Bool

    public init(
        gamesToWin: Int = 6,
        winByTwoGames: Bool = true,
        tiebreakAtGamesApiece: Int? = 6,
        tiebreakPoints: Int = 7,
        tiebreakWinByTwo: Bool = true
    ) {
        self.gamesToWin = gamesToWin
        self.winByTwoGames = winByTwoGames
        self.tiebreakAtGamesApiece = tiebreakAtGamesApiece
        self.tiebreakPoints = tiebreakPoints
        self.tiebreakWinByTwo = tiebreakWinByTwo
    }

    public static let standard = SetFormat()
    public static let shortSet = SetFormat(gamesToWin: 4, tiebreakAtGamesApiece: 3, tiebreakPoints: 7)
    public static let advantageSet = SetFormat(tiebreakAtGamesApiece: nil)
}

/// How the deciding (last possible) set of the match is played.
public enum FinalSetRule: Codable, Sendable, Equatable {
    case sameAsRegular
    case customSet(SetFormat)
    /// The whole final set is replaced by a single tiebreak game to
    /// `points` (commonly 10), win by two.
    case superTiebreakOnly(points: Int)
}

public enum ResolvedSetFormat: Equatable {
    case games(SetFormat)
    case superTiebreak(points: Int)
}

public struct MatchFormat: Codable, Sendable, Equatable {
    /// Sets needed to win the match: 1 = single set, 2 = best-of-3,
    /// 3 = best-of-5.
    public var setsToWinMatch: Int
    public var regularSet: SetFormat
    public var finalSet: FinalSetRule
    /// Sudden-death point at deuce instead of ad scoring.
    public var noAdScoring: Bool

    public init(
        setsToWinMatch: Int,
        regularSet: SetFormat = .standard,
        finalSet: FinalSetRule = .sameAsRegular,
        noAdScoring: Bool = false
    ) {
        precondition(setsToWinMatch >= 1, "A match must require at least one set to win")
        self.setsToWinMatch = setsToWinMatch
        self.regularSet = regularSet
        self.finalSet = finalSet
        self.noAdScoring = noAdScoring
    }

    /// Maximum number of sets that could ever be played.
    public var totalSetsPossible: Int { setsToWinMatch * 2 - 1 }

    /// 0-based index of the deciding set (the one `finalSet` governs).
    public var finalSetIndex: Int { totalSetsPossible - 1 }

    public func resolvedFormat(forSetIndex index: Int) -> ResolvedSetFormat {
        guard index == finalSetIndex else { return .games(regularSet) }
        switch finalSet {
        case .sameAsRegular: return .games(regularSet)
        case .customSet(let format): return .games(format)
        case .superTiebreakOnly(let points): return .superTiebreak(points: points)
        }
    }

    // MARK: Presets

    public static let bestOf3 = MatchFormat(setsToWinMatch: 2)
    public static let bestOf5 = MatchFormat(setsToWinMatch: 3)
    public static let singleSet = MatchFormat(setsToWinMatch: 1)
    public static let bestOf3SuperTiebreakFinal = MatchFormat(
        setsToWinMatch: 2,
        finalSet: .superTiebreakOnly(points: 10)
    )
    public static let noAdBestOf3 = MatchFormat(setsToWinMatch: 2, noAdScoring: true)
    public static let shortSetsBestOf3 = MatchFormat(
        setsToWinMatch: 2,
        regularSet: .shortSet,
        finalSet: .superTiebreakOnly(points: 10),
        noAdScoring: true
    )
}
