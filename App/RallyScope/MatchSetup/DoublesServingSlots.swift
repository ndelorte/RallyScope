import RallyScopeCore

/// Computes which of each team's two players serves first *for that team*
/// (`MatchSetup.doubles`'s `teamAFirstServerSlot`/`teamBFirstServerSlot`),
/// given the single `PlayerRef` the user picked as the match's first
/// server. Extracted out of `NewMatchView` so this logic is unit-testable
/// without UI automation.
enum DoublesServingSlots {
    /// The side that matches `firstServer.side` must serve with exactly
    /// the player the user picked — that's the whole point of
    /// `firstServer` carrying a slot. The *other* side hasn't been asked
    /// about yet (the UI only asks "who serves first"), so it falls back
    /// to `otherTeamDefault` (whoever the app lists first for that team).
    static func compute(firstServer: PlayerRef, otherTeamDefault: TeamSlot = .first) -> (teamA: TeamSlot, teamB: TeamSlot) {
        let teamA: TeamSlot = firstServer.side == .a ? firstServer.slot : otherTeamDefault
        let teamB: TeamSlot = firstServer.side == .b ? firstServer.slot : otherTeamDefault
        return (teamA, teamB)
    }
}
