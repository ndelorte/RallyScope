import Foundation
import RallyScopeCore

// These matter because the app layer will persist `MatchSetup` and
// `[PointRecord]` as-is (SwiftData/JSON) and export match JSON directly
// from these types (docs/product-spec.md §14) — a Codable round-trip bug
// here would silently corrupt saved matches or exports.

private func roundTrip<T: Codable & Equatable>(_ value: T, _ label: String) {
    do {
        let data = try JSONEncoder().encode(value)
        let decoded = try JSONDecoder().decode(T.self, from: data)
        expectEqual(decoded, value, "\(label) round-trip")
    } catch {
        fail("\(label) failed to round-trip: \(error)")
    }
}

func test_pointRecordCodableRoundTrip() {
    roundTrip(Fixtures.pt(.a), "plain point")
    roundTrip(Fixtures.ace(.b, serve: .second), "ace")
    roundTrip(Fixtures.doubleFault(against: .a), "double fault")
    roundTrip(
        PointRecord(winner: .a, detail: PointDetail(outcome: .winner, producingSide: .a, byPlayer: PlayerRef(side: .a, slot: .second), shot: .smash)),
        "classified point with shot + doubles attribution"
    )
}

func test_matchLifecycleStateCodableRoundTrip() {
    roundTrip(MatchLifecycleState.draft, "draft")
    roundTrip(MatchLifecycleState.inProgress, "inProgress")
    roundTrip(MatchLifecycleState.paused, "paused")
    roundTrip(MatchLifecycleState.completed, "completed")
    roundTrip(MatchLifecycleState.retired(side: .b, atPointIndex: 42), "retired")
    roundTrip(MatchLifecycleState.walkover(winner: .a), "walkover")
}

func test_matchFormatCodableRoundTrip() {
    roundTrip(MatchFormat.bestOf3, "bestOf3")
    roundTrip(MatchFormat.bestOf5, "bestOf5")
    roundTrip(MatchFormat.singleSet, "singleSet")
    roundTrip(MatchFormat.bestOf3SuperTiebreakFinal, "bestOf3SuperTiebreakFinal")
    roundTrip(MatchFormat.noAdBestOf3, "noAdBestOf3")
    roundTrip(MatchFormat.shortSetsBestOf3, "shortSetsBestOf3")
    roundTrip(
        MatchFormat(setsToWinMatch: 2, regularSet: SetFormat(gamesToWin: 5, tiebreakAtGamesApiece: nil), finalSet: .customSet(.shortSet)),
        "fully custom format"
    )
}

func test_matchSetupCodableRoundTrip() {
    let setup = Fixtures.doublesSetup(format: .bestOf3SuperTiebreakFinal)
    roundTrip(setup, "doubles setup")

    var withSeedAndAnchor = Fixtures.singlesSetup(format: .bestOf3)
    withSeedAndAnchor.seed = SeedMatchScore(
        completedSets: [SeedSetScore(gamesA: 7, gamesB: 6, tiebreak: SeedTiebreakScore(pointsA: 7, pointsB: 3), winner: .a)],
        currentSetGamesA: 1, currentSetGamesB: 0
    )
    withSeedAndAnchor.serverAnchors = [ServerAnchor(atSlotIndex: 3, server: PlayerRef(side: .b))]
    roundTrip(withSeedAndAnchor, "singles setup with seed + server anchor")
}

func test_fullPointHistoryCodableRoundTrip() {
    let setup = Fixtures.singlesSetup(format: .bestOf3)
    let points: [PointRecord] = [
        Fixtures.ace(.a), Fixtures.pt(.b), Fixtures.doubleFault(against: .a),
        Fixtures.winner(.b), Fixtures.forcedError(by: .a), Fixtures.unforcedError(by: .b),
    ]
    roundTrip(points, "full point history")
    // And the state derived from it must match after a JSON round trip of
    // the setup + points, exactly as the app would reload a saved match.
    do {
        let setupData = try JSONEncoder().encode(setup)
        let pointsData = try JSONEncoder().encode(points)
        let reloadedSetup = try JSONDecoder().decode(MatchSetup.self, from: setupData)
        let reloadedPoints = try JSONDecoder().decode([PointRecord].self, from: pointsData)
        let original = ScoringEngine.matchState(setup: setup, points: points)
        let reloaded = ScoringEngine.matchState(setup: reloadedSetup, points: reloadedPoints)
        expectEqual(original, reloaded, "a saved-and-reloaded match must derive the exact same state")
    } catch {
        fail("match save/reload round-trip failed: \(error)")
    }
}

let codableRoundTripTests: [(String, () -> Void)] = [
    ("test_pointRecordCodableRoundTrip", test_pointRecordCodableRoundTrip),
    ("test_matchLifecycleStateCodableRoundTrip", test_matchLifecycleStateCodableRoundTrip),
    ("test_matchFormatCodableRoundTrip", test_matchFormatCodableRoundTrip),
    ("test_matchSetupCodableRoundTrip", test_matchSetupCodableRoundTrip),
    ("test_fullPointHistoryCodableRoundTrip", test_fullPointHistoryCodableRoundTrip),
]
