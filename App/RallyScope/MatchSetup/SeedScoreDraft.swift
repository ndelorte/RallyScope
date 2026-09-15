import Foundation
import RallyScopeCore

/// Editable state for "comenzar desde un marcador existente" (product-spec
/// §6). Deliberately simpler than the full `SeedMatchScore` model: seeded
/// completed sets are assumed not to have ended in a tiebreak (a reasonable
/// simplification for manual entry — the common case of "we already played
/// N full sets" rarely needs tiebreak-level precision to resume tracking).
struct SeedSetDraft: Identifiable {
    let id = UUID()
    var gamesA: Int = 6
    var gamesB: Int = 3
}

struct SeedScoreDraft {
    var isEnabled = false
    var completedSets: [SeedSetDraft] = []
    var currentSetGamesA: Int = 0
    var currentSetGamesB: Int = 0
    var currentGamePointsA: Int = 0
    var currentGamePointsB: Int = 0
    var currentGameAdvantage: Side?

    func makeSeed() -> SeedMatchScore? {
        guard isEnabled else { return nil }
        let sets = completedSets.compactMap { draft -> SeedSetScore? in
            guard draft.gamesA != draft.gamesB else { return nil }
            return SeedSetScore(gamesA: draft.gamesA, gamesB: draft.gamesB, winner: draft.gamesA > draft.gamesB ? .a : .b)
        }
        return SeedMatchScore(
            completedSets: sets,
            currentSetGamesA: currentSetGamesA,
            currentSetGamesB: currentSetGamesB,
            currentGamePointsA: currentGameAdvantage == nil ? currentGamePointsA : 3,
            currentGamePointsB: currentGameAdvantage == nil ? currentGamePointsB : 3,
            currentGameAdvantage: currentGameAdvantage
        )
    }
}
