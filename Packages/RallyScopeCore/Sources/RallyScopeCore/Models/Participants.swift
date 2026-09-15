import Foundation

public enum MatchKind: String, Codable, Sendable, Equatable {
    case singles
    case doubles
}

/// One side's players. `second` is nil for singles.
public struct Team: Codable, Sendable, Equatable {
    public var first: PlayerID
    public var second: PlayerID?

    public init(first: PlayerID, second: PlayerID? = nil) {
        self.first = first
        self.second = second
    }

    public func playerID(for slot: TeamSlot) -> PlayerID? {
        switch slot {
        case .first: return first
        case .second: return second
        }
    }
}

public struct MatchParticipants: Codable, Sendable, Equatable {
    public var kind: MatchKind
    public var teamA: Team
    public var teamB: Team

    public init(kind: MatchKind, teamA: Team, teamB: Team) {
        self.kind = kind
        self.teamA = teamA
        self.teamB = teamB
    }

    public static func singles(playerA: PlayerID, playerB: PlayerID) -> MatchParticipants {
        MatchParticipants(kind: .singles, teamA: Team(first: playerA), teamB: Team(first: playerB))
    }

    public static func doubles(teamA: Team, teamB: Team) -> MatchParticipants {
        MatchParticipants(kind: .doubles, teamA: teamA, teamB: teamB)
    }

    public func team(for side: Side) -> Team {
        side == .a ? teamA : teamB
    }

    public func playerID(for ref: PlayerRef) -> PlayerID? {
        team(for: ref.side).playerID(for: ref.slot)
    }
}
