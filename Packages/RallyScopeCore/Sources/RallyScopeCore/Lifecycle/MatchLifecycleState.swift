import Foundation

/// Explicit match lifecycle (docs/product-spec.md §7). Stored alongside the
/// point history, never derived from it, so pausing/retiring/walkover never
/// destroy or fabricate data.
public enum MatchLifecycleState: Codable, Sendable, Equatable {
    case draft
    case inProgress
    case paused
    case completed
    case retired(side: Side, atPointIndex: Int)
    case walkover(winner: Side)

    private enum Kind: String, Codable {
        case draft, inProgress, paused, completed, retired, walkover
    }

    private enum CodingKeys: String, CodingKey {
        case kind, side, atPointIndex, winner
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(Kind.self, forKey: .kind) {
        case .draft: self = .draft
        case .inProgress: self = .inProgress
        case .paused: self = .paused
        case .completed: self = .completed
        case .retired:
            let side = try container.decode(Side.self, forKey: .side)
            let index = try container.decode(Int.self, forKey: .atPointIndex)
            self = .retired(side: side, atPointIndex: index)
        case .walkover:
            let winner = try container.decode(Side.self, forKey: .winner)
            self = .walkover(winner: winner)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .draft: try container.encode(Kind.draft, forKey: .kind)
        case .inProgress: try container.encode(Kind.inProgress, forKey: .kind)
        case .paused: try container.encode(Kind.paused, forKey: .kind)
        case .completed: try container.encode(Kind.completed, forKey: .kind)
        case .retired(let side, let index):
            try container.encode(Kind.retired, forKey: .kind)
            try container.encode(side, forKey: .side)
            try container.encode(index, forKey: .atPointIndex)
        case .walkover(let winner):
            try container.encode(Kind.walkover, forKey: .kind)
            try container.encode(winner, forKey: .winner)
        }
    }

    /// Whether points can still be recorded in this state.
    public var acceptsNewPoints: Bool { self == .inProgress }

    public var isTerminal: Bool {
        switch self {
        case .completed, .retired, .walkover: return true
        case .draft, .inProgress, .paused: return false
        }
    }
}

public enum LifecycleTransitionError: Error, Equatable, Sendable {
    case invalidTransition(from: MatchLifecycleState, to: MatchLifecycleState)
}

public enum MatchLifecycle {
    /// Validates a proposed transition. Most terminal states cannot be
    /// resumed or re-entered; a draft must start before it can
    /// pause/retire/finish. `.completed` is the one terminal state that
    /// *can* go back to `.inProgress` — undoing the match-winning point,
    /// or editing an earlier point so the match is no longer decided,
    /// must be able to reopen it (independent-review finding: this table
    /// used to omit that case even though the app already performed it
    /// directly, bypassing this validator entirely — see
    /// `MatchRecord+Actions.undoLastPoint`/`replacePoint`).
    /// `.retired`/`.walkover` stay genuinely terminal: reopening either is
    /// a distinct, deliberate operation this app doesn't offer.
    public static func canTransition(from: MatchLifecycleState, to: MatchLifecycleState) -> Bool {
        switch (from, to) {
        case (.draft, .inProgress): return true
        case (.inProgress, .paused): return true
        case (.paused, .inProgress): return true
        case (.inProgress, .completed), (.paused, .completed): return true
        case (.completed, .inProgress): return true
        case (.inProgress, .retired), (.paused, .retired): return true
        case (.draft, .walkover): return true
        default: return false
        }
    }

    public static func transition(
        from: MatchLifecycleState,
        to: MatchLifecycleState
    ) throws -> MatchLifecycleState {
        guard canTransition(from: from, to: to) else {
            throw LifecycleTransitionError.invalidTransition(from: from, to: to)
        }
        return to
    }
}
