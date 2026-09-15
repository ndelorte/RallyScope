import Foundation

public enum ServeNumber: String, Codable, Sendable, CaseIterable, Equatable {
    case first
    case second
}

/// Mutually exclusive terminal categories for how a point ended. See
/// docs/product-spec.md §8 — "Error forzado" is `forcedError`.
public enum PointOutcomeKind: String, Codable, Sendable, CaseIterable, Equatable {
    case ace
    case winner
    case forcedError
    case unforcedError
    case doubleFault
}

/// Optional final-shot detail. No direction (net/long/wide) in this MVP.
public enum ShotType: String, Codable, Sendable, CaseIterable, Equatable {
    case forehand
    case backhand
    case reverseForehand
    case volley
    case smash
    case serve
    case returnOfServe
    case other
}

/// Captures both who won the point and who produced the terminal event,
/// so statistics never double-count (docs/scoring-rules.md §9).
public struct PointDetail: Codable, Sendable, Equatable {
    public var outcome: PointOutcomeKind
    /// The side of the player who hit the ace/winner, or who committed the
    /// error/double fault.
    public var producingSide: Side
    /// Optional specific player attribution (meaningful in doubles).
    public var byPlayer: PlayerRef?
    public var shot: ShotType?

    public init(
        outcome: PointOutcomeKind,
        producingSide: Side,
        byPlayer: PlayerRef? = nil,
        shot: ShotType? = nil
    ) {
        self.outcome = outcome
        self.producingSide = producingSide
        self.byPlayer = byPlayer
        self.shot = shot
    }
}

public enum PointValidationError: Error, Equatable, Sendable {
    case doubleFaultRequiresSecondServe
    case doubleFaultMustAwardReturner
    case outcomeProducingSideInconsistentWithWinner(outcome: PointOutcomeKind, winner: Side, producingSide: Side)
    case byPlayerSideMismatch(producingSide: Side, byPlayerSide: Side)
    case doubleFaultOutcomeMismatch
}

/// One played point. This is the only mutable, persisted fact about a
/// match — score and statistics are always derived by replaying the full
/// sequence (docs/architecture.md — "Why event sourcing").
public struct PointRecord: Identifiable, Codable, Sendable, Equatable {
    public var id: UUID
    public var winner: Side
    public var serveNumber: ServeNumber
    public var isDoubleFault: Bool
    public var detail: PointDetail?

    public init(
        id: UUID = UUID(),
        winner: Side,
        serveNumber: ServeNumber = .first,
        isDoubleFault: Bool = false,
        detail: PointDetail? = nil
    ) {
        self.id = id
        self.winner = winner
        self.serveNumber = serveNumber
        self.isDoubleFault = isDoubleFault
        self.detail = detail
    }

    /// Validates internal consistency. Does not require a `MatchParticipants`
    /// lookup — everything checked here is intrinsic to the record itself.
    public func validate() -> Result<Void, PointValidationError> {
        if isDoubleFault {
            guard serveNumber == .second else {
                return .failure(.doubleFaultRequiresSecondServe)
            }
            if let detail, detail.outcome != .doubleFault {
                return .failure(.doubleFaultOutcomeMismatch)
            }
        }
        if let detail {
            if detail.outcome == .doubleFault {
                // `isDoubleFault` is the single source of truth (it's the
                // only signal available in score-only mode, where there
                // may be no detail at all); whenever a detail *is*
                // present, it must agree with it in both directions.
                guard isDoubleFault else {
                    return .failure(.doubleFaultOutcomeMismatch)
                }
                // Double fault always awards the returner (opponent of the
                // faulting side).
                guard detail.producingSide == winner.opponent else {
                    return .failure(.doubleFaultMustAwardReturner)
                }
            } else {
                let expectedProducingSide: Side
                switch detail.outcome {
                case .ace, .winner:
                    expectedProducingSide = winner
                case .forcedError, .unforcedError:
                    expectedProducingSide = winner.opponent
                case .doubleFault:
                    expectedProducingSide = winner.opponent // unreachable, handled above
                }
                guard detail.producingSide == expectedProducingSide else {
                    return .failure(.outcomeProducingSideInconsistentWithWinner(
                        outcome: detail.outcome, winner: winner, producingSide: detail.producingSide
                    ))
                }
            }
            if let byPlayer = detail.byPlayer, byPlayer.side != detail.producingSide {
                return .failure(.byPlayerSideMismatch(producingSide: detail.producingSide, byPlayerSide: byPlayer.side))
            }
        }
        return .success(())
    }

    public var isValid: Bool {
        if case .success = validate() { return true }
        return false
    }
}
