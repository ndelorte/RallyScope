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
    case setRecordedAfterMatchAlreadyDecided
    case currentSetPresentAfterMatchDecided
    case currentTiebreakAlreadyDecided
    case currentSetGamesPastTiebreakTrigger
}

/// Validation helpers for one completed set's score, checked against the
/// concrete `ResolvedSetFormat` for its position in the match — never a
/// format-agnostic generic rule (hardening-sprint finding #3: a bare
/// "win by >= 2" or "winner = loser + 1" rule accepted scores no format
/// could actually produce, e.g. a standard set finishing 2-0).
private enum SeedSetValidation {
    static func isValidCompletedSet(_ set: SeedSetScore, resolved: ResolvedSetFormat) -> Bool {
        switch resolved {
        case .games(let setFormat):
            return isValidCompletedRegularSet(set, setFormat: setFormat)
        case .superTiebreak(let points):
            return isValidFinishedTiebreak(pointsA: set.gamesA, pointsB: set.gamesB, target: points, winByTwo: true, winner: set.winner)
        }
    }

    private static func isValidCompletedRegularSet(_ set: SeedSetScore, setFormat: SetFormat) -> Bool {
        let winnerGames = set.winner == .a ? set.gamesA : set.gamesB
        let loserGames = set.winner == .a ? set.gamesB : set.gamesA
        if let tb = set.tiebreak {
            // A tiebreak-decided set always ends exactly gamesToWin+1 to
            // the trigger count, and only exists if the format has one.
            guard let trigger = setFormat.tiebreakAtGamesApiece else { return false }
            guard loserGames == trigger, winnerGames == trigger + 1 else { return false }
            return isValidFinishedTiebreak(pointsA: tb.pointsA, pointsB: tb.pointsB, target: setFormat.tiebreakPoints, winByTwo: setFormat.tiebreakWinByTwo, winner: set.winner)
        }
        // No tiebreak: both sides must not have reached the trigger count
        // together (that would have forced a tiebreak instead), the
        // winner must reach the required games, and the margin must
        // satisfy win-by-two when the format calls for it.
        if let trigger = setFormat.tiebreakAtGamesApiece, loserGames >= trigger, winnerGames >= trigger {
            return false
        }
        guard winnerGames >= setFormat.gamesToWin else { return false }
        return setFormat.winByTwoGames ? (winnerGames - loserGames >= 2) : (winnerGames > loserGames)
    }

    private static func isValidFinishedTiebreak(pointsA: Int, pointsB: Int, target: Int, winByTwo: Bool, winner: Side) -> Bool {
        guard pointsA >= 0, pointsB >= 0 else { return false }
        let winnerPoints = winner == .a ? pointsA : pointsB
        let loserPoints = winner == .a ? pointsB : pointsA
        guard winnerPoints >= target else { return false }
        return winByTwo ? (winnerPoints - loserPoints >= 2) : (winnerPoints > loserPoints)
    }

    /// A "current" (still-in-progress) tiebreak score must be non-negative
    /// and must not *already* satisfy the tiebreak's own win condition —
    /// otherwise it isn't actually in progress, it's a finished tiebreak
    /// masquerading as a current one (hardening-sprint finding: this let a
    /// seed like "6-6, current tiebreak 10-2" through validation, and the
    /// engine then replayed subsequent points on top of a breaker that was
    /// already effectively decided, so a real point later in the match
    /// could be attributed to the wrong side's set win).
    static func isValidInProgressTiebreak(pointsA: Int, pointsB: Int, target: Int, winByTwo: Bool) -> Bool {
        guard pointsA >= 0, pointsB >= 0 else { return false }
        let leader = max(pointsA, pointsB)
        let diff = abs(pointsA - pointsB)
        guard leader >= target else { return true }
        // Reaching the target with less than the required margin (e.g.
        // 8-7 in a tiebreak to 7, win-by-two) is a legitimate deuce-style
        // continuation, not a finished tiebreak.
        return winByTwo ? diff < 2 : false
    }
}

extension SeedMatchScore {
    /// Structural sanity checks. Rejects seeds that could not represent a
    /// real, reachable match state for `format` — this is the primary
    /// gate against corrupted/invalid imported or hand-crafted state
    /// (docs/testing.md checklist).
    public func validate(format: MatchFormat) -> Result<Void, SeedValidationError> {
        guard completedSets.count <= format.totalSetsPossible else { return .failure(.tooManyCompletedSets) }
        for value in [currentSetGamesA, currentSetGamesB, currentGamePointsA, currentGamePointsB] where value < 0 {
            return .failure(.negativeValue)
        }

        var setsWonA = 0
        var setsWonB = 0
        for (index, set) in completedSets.enumerated() {
            if set.gamesA < 0 || set.gamesB < 0 { return .failure(.negativeValue) }
            if setsWonA >= format.setsToWinMatch || setsWonB >= format.setsToWinMatch {
                // The match was already decided by an earlier set — no
                // further sets should exist.
                return .failure(.setRecordedAfterMatchAlreadyDecided)
            }
            let resolvedForThisSet = format.resolvedFormat(forSetIndex: index)
            guard SeedSetValidation.isValidCompletedSet(set, resolved: resolvedForThisSet) else {
                return .failure(.completedSetNotActuallyWon)
            }
            if set.winner == .a { setsWonA += 1 } else { setsWonB += 1 }
        }

        if setsWonA >= format.setsToWinMatch || setsWonB >= format.setsToWinMatch {
            // Match already decided by the completed sets alone: there
            // must be no "current set" left to play.
            let currentSetIsEmpty = currentSetGamesA == 0 && currentSetGamesB == 0
                && currentGamePointsA == 0 && currentGamePointsB == 0
                && currentGameAdvantage == nil && currentTiebreak == nil
            return currentSetIsEmpty ? .success(()) : .failure(.currentSetPresentAfterMatchDecided)
        }

        let setIndex = completedSets.count
        let resolved = format.resolvedFormat(forSetIndex: setIndex)

        switch resolved {
        case .superTiebreak(let points):
            guard currentSetGamesA == 0, currentSetGamesB == 0 else {
                return .failure(.tiebreakNotExpectedAtThisScore)
            }
            guard currentGamePointsA == 0, currentGamePointsB == 0, currentGameAdvantage == nil else {
                return .failure(.bothGameAndTiebreakPresent)
            }
            if let tb = currentTiebreak {
                guard SeedSetValidation.isValidInProgressTiebreak(pointsA: tb.pointsA, pointsB: tb.pointsB, target: points, winByTwo: true) else {
                    return .failure(.currentTiebreakAlreadyDecided)
                }
            }

        case .games(let setFormat):
            let atTrigger = setFormat.tiebreakAtGamesApiece.map { currentSetGamesA == $0 && currentSetGamesB == $0 } ?? false

            if currentTiebreak != nil {
                guard atTrigger else { return .failure(.tiebreakNotExpectedAtThisScore) }
                guard currentGamePointsA == 0, currentGamePointsB == 0, currentGameAdvantage == nil else {
                    return .failure(.bothGameAndTiebreakPresent)
                }
                if let tb = currentTiebreak {
                    guard SeedSetValidation.isValidInProgressTiebreak(pointsA: tb.pointsA, pointsB: tb.pointsB, target: setFormat.tiebreakPoints, winByTwo: setFormat.tiebreakWinByTwo) else {
                        return .failure(.currentTiebreakAlreadyDecided)
                    }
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
                // Once a mandatory tiebreak trigger has been passed, the
                // only ways forward are "still building up to it" (leader
                // <= trigger) or an active tiebreak at exactly trigger-
                // trigger (handled above) — a "current" (non-tiebreak)
                // score past the trigger, like 7-6 or 8-8 when a tiebreak
                // triggers at 6-6, is not reachable under this format.
                if let trigger = setFormat.tiebreakAtGamesApiece, leader > trigger {
                    return .failure(.currentSetGamesPastTiebreakTrigger)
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
        // `firstServer` carries a slot for exactly one reason: whichever
        // side it names must serve with that specific player. This
        // function only ever reads `firstServer.side`, not `.slot` — the
        // corresponding `teamXFirstServerSlot` argument is what actually
        // decides it, so if the two ever disagree the match silently
        // starts with the wrong player serving (independent-review
        // finding: this is exactly the shape of a real bug fixed at the
        // app layer in `DoublesServingSlots.compute` — this precondition
        // stops the same mistake from being reintroduced one call site
        // away, since the domain layer is what's supposed to own this
        // invariant).
        precondition(
            firstServer.side == .a ? teamAFirstServerSlot == firstServer.slot : teamBFirstServerSlot == firstServer.slot,
            "firstServer's slot (\(firstServer.slot)) must match teamXFirstServerSlot for its side"
        )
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
