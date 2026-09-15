import Foundation

/// A manual correction of who serves, effective from a given game/tiebreak
/// "slot" index onward (0-based, counting every regular game and every
/// tiebreak — including a super-tiebreak final set — as one slot). This is
/// keyed by slot rather than by point because a server mismatch is almost
/// always noticed at the start of a game, which is exactly how a person
/// would describe the correction ("actually, X is serving this game").
/// See docs/architecture.md "Server correction".
public struct ServerAnchor: Codable, Sendable, Equatable {
    public var atSlotIndex: Int
    public var server: PlayerRef

    public init(atSlotIndex: Int, server: PlayerRef) {
        self.atSlotIndex = atSlotIndex
        self.server = server
    }
}

public struct SeedTiebreakScore: Codable, Sendable, Equatable {
    public var pointsA: Int
    public var pointsB: Int

    public init(pointsA: Int, pointsB: Int) {
        self.pointsA = pointsA
        self.pointsB = pointsB
    }
}

public struct SeedSetScore: Codable, Sendable, Equatable {
    public var gamesA: Int
    public var gamesB: Int
    /// Present when the set was decided by a tiebreak (or *was* a
    /// super-tiebreak-only final set).
    public var tiebreak: SeedTiebreakScore?
    public var winner: Side

    public init(gamesA: Int, gamesB: Int, tiebreak: SeedTiebreakScore? = nil, winner: Side) {
        self.gamesA = gamesA
        self.gamesB = gamesB
        self.tiebreak = tiebreak
        self.winner = winner
    }
}

/// A starting score to seed a match that didn't begin at 0-0 in this app
/// (docs/product-spec.md §6). All `PointRecord`s recorded afterward are
/// replayed on top of this base exactly like normal points.
public struct SeedMatchScore: Codable, Sendable, Equatable {
    public var completedSets: [SeedSetScore]
    public var currentSetGamesA: Int
    public var currentSetGamesB: Int
    public var currentGamePointsA: Int
    public var currentGamePointsB: Int
    public var currentGameAdvantage: Side?
    public var currentTiebreak: SeedTiebreakScore?

    public init(
        completedSets: [SeedSetScore] = [],
        currentSetGamesA: Int = 0,
        currentSetGamesB: Int = 0,
        currentGamePointsA: Int = 0,
        currentGamePointsB: Int = 0,
        currentGameAdvantage: Side? = nil,
        currentTiebreak: SeedTiebreakScore? = nil
    ) {
        self.completedSets = completedSets
        self.currentSetGamesA = currentSetGamesA
        self.currentSetGamesB = currentSetGamesB
        self.currentGamePointsA = currentGamePointsA
        self.currentGamePointsB = currentGamePointsB
        self.currentGameAdvantage = currentGameAdvantage
        self.currentTiebreak = currentTiebreak
    }
}

public enum SeedValidationError: Error, Equatable, Sendable {
    case tooManyCompletedSets
    case negativeValue
    case currentGamePointsOutOfRange
    case advantageNotAllowedInNoAdFormat
    case advantageRequiresDeuce
    case currentSetAlreadyComplete
    case tiebreakNotExpectedAtThisScore
    case tiebreakExpectedButMissing
    case bothGameAndTiebreakPresent
    case completedSetNotActuallyWon
}

extension SeedMatchScore {
    /// Structural sanity checks. Rejects seeds that could not represent a
    /// real, reachable match state for `format` — this is the primary
    /// gate against corrupted/invalid imported or hand-crafted state
    /// (docs/testing.md checklist).
    public func validate(format: MatchFormat) -> Result<Void, SeedValidationError> {
        if completedSets.count >= format.totalSetsPossible { return .failure(.tooManyCompletedSets) }
        for value in [currentSetGamesA, currentSetGamesB, currentGamePointsA, currentGamePointsB] where value < 0 {
            return .failure(.negativeValue)
        }
        for set in completedSets {
            if set.gamesA < 0 || set.gamesB < 0 { return .failure(.negativeValue) }
            let winnerGames = set.winner == .a ? set.gamesA : set.gamesB
            let loserGames = set.winner == .a ? set.gamesB : set.gamesA
            let looksWon = (set.tiebreak != nil && winnerGames == loserGames + 1)
                || (set.tiebreak == nil && winnerGames > loserGames && winnerGames - loserGames >= 2)
            if !looksWon { return .failure(.completedSetNotActuallyWon) }
        }

        let setIndex = completedSets.count
        let resolved = format.resolvedFormat(forSetIndex: setIndex)

        switch resolved {
        case .superTiebreak:
            guard currentSetGamesA == 0, currentSetGamesB == 0 else {
                return .failure(.tiebreakNotExpectedAtThisScore)
            }
            guard currentGamePointsA == 0, currentGamePointsB == 0, currentGameAdvantage == nil else {
                return .failure(.bothGameAndTiebreakPresent)
            }
            if let tb = currentTiebreak, tb.pointsA < 0 || tb.pointsB < 0 { return .failure(.negativeValue) }

        case .games(let setFormat):
            let atTrigger = setFormat.tiebreakAtGamesApiece.map { currentSetGamesA == $0 && currentSetGamesB == $0 } ?? false

            if currentTiebreak != nil {
                guard atTrigger else { return .failure(.tiebreakNotExpectedAtThisScore) }
                guard currentGamePointsA == 0, currentGamePointsB == 0, currentGameAdvantage == nil else {
                    return .failure(.bothGameAndTiebreakPresent)
                }
            } else {
                if atTrigger, setFormat.tiebreakAtGamesApiece != nil {
                    return .failure(.tiebreakExpectedButMissing)
                }
                // Current set must not already satisfy a set-complete condition.
                let leader = max(currentSetGamesA, currentSetGamesB)
                let diff = abs(currentSetGamesA - currentSetGamesB)
                if leader >= setFormat.gamesToWin && diff >= 2 {
                    return .failure(.currentSetAlreadyComplete)
                }
                // Game point bounds.
                if format.noAdScoring {
                    guard currentGameAdvantage == nil else { return .failure(.advantageNotAllowedInNoAdFormat) }
                    guard currentGamePointsA <= 3, currentGamePointsB <= 3 else {
                        return .failure(.currentGamePointsOutOfRange)
                    }
                } else {
                    if let adv = currentGameAdvantage {
                        _ = adv
                        guard currentGamePointsA == 3, currentGamePointsB == 3 else {
                            return .failure(.advantageRequiresDeuce)
                        }
                    } else {
                        guard currentGamePointsA <= 3, currentGamePointsB <= 3 else {
                            return .failure(.currentGamePointsOutOfRange)
                        }
                    }
                }
            }
        }
        return .success(())
    }
}

/// Everything needed to interpret a `[PointRecord]` array: format,
/// participants, who serves first (as the full serving order), and an
/// optional non-zero starting score.
public struct MatchSetup: Codable, Sendable, Equatable {
    public var format: MatchFormat
    public var participants: MatchParticipants
    /// Fixed serving order, length 2 (singles) or 4 (doubles). Index 0
    /// serves the match's first game slot; the rotation cycles through
    /// this array thereafter. See docs/scoring-rules.md §6-7.
    public var servingOrder: [PlayerRef]
    public var seed: SeedMatchScore?
    public var serverAnchors: [ServerAnchor]

    public init(
        format: MatchFormat,
        participants: MatchParticipants,
        servingOrder: [PlayerRef],
        seed: SeedMatchScore? = nil,
        serverAnchors: [ServerAnchor] = []
    ) {
        self.format = format
        self.participants = participants
        self.servingOrder = servingOrder
        self.seed = seed
        self.serverAnchors = serverAnchors
    }

    /// Convenience constructor for singles: `firstServer` is the side that
    /// serves the match's first game.
    public static func singles(
        playerA: PlayerID,
        playerB: PlayerID,
        format: MatchFormat,
        firstServer: Side,
        seed: SeedMatchScore? = nil
    ) -> MatchSetup {
        let order: [PlayerRef] = firstServer == .a
            ? [PlayerRef(side: .a), PlayerRef(side: .b)]
            : [PlayerRef(side: .b), PlayerRef(side: .a)]
        return MatchSetup(
            format: format,
            participants: .singles(playerA: playerA, playerB: playerB),
            servingOrder: order,
            seed: seed
        )
    }

    /// Convenience constructor for doubles.
    /// - Parameters:
    ///   - firstServer: who serves the match's very first game.
    ///   - teamAFirstServerSlot: which of team A's two players serves first
    ///     whenever it's team A's turn to serve.
    ///   - teamBFirstServerSlot: same, for team B.
    public static func doubles(
        teamA: Team,
        teamB: Team,
        format: MatchFormat,
        firstServer: PlayerRef,
        teamAFirstServerSlot: TeamSlot,
        teamBFirstServerSlot: TeamSlot,
        seed: SeedMatchScore? = nil
    ) -> MatchSetup {
        func otherSlot(_ slot: TeamSlot) -> TeamSlot { slot == .first ? .second : .first }
        let aOrder = [PlayerRef(side: .a, slot: teamAFirstServerSlot), PlayerRef(side: .a, slot: otherSlot(teamAFirstServerSlot))]
        let bOrder = [PlayerRef(side: .b, slot: teamBFirstServerSlot), PlayerRef(side: .b, slot: otherSlot(teamBFirstServerSlot))]
        let order: [PlayerRef]
        if firstServer.side == .a {
            order = [aOrder[0], bOrder[0], aOrder[1], bOrder[1]]
        } else {
            order = [bOrder[0], aOrder[0], bOrder[1], aOrder[1]]
        }
        return MatchSetup(
            format: format,
            participants: .doubles(teamA: teamA, teamB: teamB),
            servingOrder: order,
            seed: seed
        )
    }
}
