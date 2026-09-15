import Foundation

/// Identifies a `Player` value. A plain UUID wrapper kept as a typealias so
/// call sites read clearly without adding indirection.
public typealias PlayerID = UUID

/// The two sides of a match. Tennis (singles or doubles) always has exactly
/// two sides; doubles further splits each side into two players via
/// `TeamSlot`.
public enum Side: String, Codable, Sendable, CaseIterable, Equatable, Identifiable {
    case a
    case b

    public var id: String { rawValue }
    public var opponent: Side { self == .a ? .b : .a }
}

/// Which of the two players on a side, in a fixed order established at
/// match setup. Singles only ever uses `.first`.
public enum TeamSlot: String, Codable, Sendable, CaseIterable, Equatable {
    case first
    case second
}

/// A reference to one specific player by their position in the match
/// (side + slot), rather than by `PlayerID` directly. This is what
/// `RallyScopeCore` uses internally so the engine never needs to look up a
/// roster to reason about "who".
public struct PlayerRef: Codable, Sendable, Equatable, Hashable {
    public var side: Side
    public var slot: TeamSlot

    public init(side: Side, slot: TeamSlot = .first) {
        self.side = side
        self.slot = slot
    }
}
