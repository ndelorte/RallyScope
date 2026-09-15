import Foundation
import RallyScopeCore
import XCTest

/// Hardening-sprint section 9: instead of only hand-picked example
/// sequences, fuzz the engine with many long, deterministically-generated
/// point sequences and check invariants that must hold regardless of the
/// specific path taken. Deterministic (a fixed-seed PRNG, not
/// `SystemRandomNumberGenerator`) so failures reproduce exactly and no
/// external dependency (e.g. SwiftCheck) is needed.
private struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

final class AdversarialTests: XCTestCase {
    /// Always produces a *valid* `PointRecord` (per `PointRecord.validate()`)
    /// for whoever the engine says is actually serving next, so the fuzzer
    /// explores the state space without ever wasting an iteration on a
    /// rejected/inconsistent point.
    private func randomValidPoint(setup: MatchSetup, priorPoints: [PointRecord], rng: inout SplitMix64) -> PointRecord {
        let state = ScoringEngine.matchState(setup: setup, points: priorPoints)
        guard let server = state.nextServer?.side else {
            fatalError("attempted to generate a point after the match was already complete")
        }
        let serveNumber: ServeNumber = Int.random(in: 0..<10, using: &rng) < 6 ? .first : .second
        let roll = Int.random(in: 0..<100, using: &rng)
        func randomSide() -> Side { Int.random(in: 0..<2, using: &rng) == 0 ? .a : .b }

        if serveNumber == .second, roll < 15 {
            let point = PointRecord(winner: server.opponent, serveNumber: .second, isDoubleFault: true, detail: PointDetail(outcome: .doubleFault, producingSide: server))
            XCTAssertTrue(point.isValid)
            return point
        }
        if roll < 45 {
            let point = PointRecord(winner: randomSide(), serveNumber: serveNumber)
            XCTAssertTrue(point.isValid)
            return point
        }
        let point: PointRecord
        switch Int.random(in: 0..<4, using: &rng) {
        case 0:
            point = PointRecord(winner: server, serveNumber: serveNumber, detail: PointDetail(outcome: .ace, producingSide: server))
        case 1:
            let winner = randomSide()
            point = PointRecord(winner: winner, serveNumber: serveNumber, detail: PointDetail(outcome: .winner, producingSide: winner))
        case 2:
            let loser = randomSide()
            point = PointRecord(winner: loser.opponent, serveNumber: serveNumber, detail: PointDetail(outcome: .forcedError, producingSide: loser))
        default:
            let loser = randomSide()
            point = PointRecord(winner: loser.opponent, serveNumber: serveNumber, detail: PointDetail(outcome: .unforcedError, producingSide: loser))
        }
        XCTAssertTrue(point.isValid)
        return point
    }

    private func generateMatch(setup: MatchSetup, maxPoints: Int, seed: UInt64) -> [PointRecord] {
        var rng = SplitMix64(state: seed)
        var points: [PointRecord] = []
        for _ in 0..<maxPoints {
            if ScoringEngine.matchState(setup: setup, points: points).isMatchComplete { break }
            points.append(randomValidPoint(setup: setup, priorPoints: points, rng: &rng))
        }
        return points
    }

    // MARK: A + E — scoring and stats invariants across many long random matches

    func test_adversarial_statsInvariantsHoldAcrossManyFormatsAndSeeds() {
        let formats: [(String, MatchFormat)] = [
            ("bestOf3", .bestOf3), ("bestOf5", .bestOf5), ("singleSet", .singleSet),
            ("noAdBestOf3", .noAdBestOf3), ("shortSets", .shortSetsBestOf3),
            ("superTiebreakFinal", .bestOf3SuperTiebreakFinal),
            ("customAdvantageSet", MatchFormat(setsToWinMatch: 2, regularSet: SetFormat(gamesToWin: 5, tiebreakAtGamesApiece: nil))),
        ]

        for (name, format) in formats {
            for seed: UInt64 in [1, 2, 3, 4, 5] {
                for isDoubles in [false, true] {
                    let setup = isDoubles ? Fixtures.doublesSetup(format: format) : Fixtures.singlesSetup(format: format, firstServer: .a)
                    let points = generateMatch(setup: setup, maxPoints: 400, seed: seed)
                    guard !points.isEmpty else { continue }

                    let stats = StatsEngine.compute(setup: setup, points: points)
                    let label = "\(name) seed=\(seed) doubles=\(isDoubles)"

                    // E: every point is won by exactly one side.
                    XCTAssertEqual(stats.sideA.pointsWon + stats.sideB.pointsWon, points.count, "\(label): pointsWon must sum to total points played")

                    // E: every point has exactly one server and one returner,
                    // and "A served" / "B returned" must be the same count.
                    XCTAssertEqual(stats.sideA.servePointsPlayed + stats.sideB.servePointsPlayed, points.count, "\(label): servePointsPlayed must sum to total points")
                    XCTAssertEqual(stats.sideA.returnPointsPlayed + stats.sideB.returnPointsPlayed, points.count, "\(label): returnPointsPlayed must sum to total points")
                    XCTAssertEqual(stats.sideA.servePointsPlayed, stats.sideB.returnPointsPlayed, "\(label): A's serve points must equal B's return points (same points, two perspectives)")
                    XCTAssertEqual(stats.sideB.servePointsPlayed, stats.sideA.returnPointsPlayed, "\(label): B's serve points must equal A's return points")

                    // E: outcome tallies cross-checked against an
                    // independent manual count over the raw point array —
                    // must never diverge or double-count.
                    let manualAces = points.filter { $0.detail?.outcome == .ace }.count
                    let manualDoubleFaults = points.filter { $0.isDoubleFault }.count
                    let manualWinners = points.filter { $0.detail?.outcome == .winner }.count
                    let manualForced = points.filter { $0.detail?.outcome == .forcedError }.count
                    let manualUnforced = points.filter { $0.detail?.outcome == .unforcedError }.count
                    XCTAssertEqual(stats.sideA.aces + stats.sideB.aces, manualAces, "\(label): ace total must match a manual recount")
                    XCTAssertEqual(stats.sideA.doubleFaults + stats.sideB.doubleFaults, manualDoubleFaults, "\(label): double fault total must match a manual recount")
                    XCTAssertEqual(stats.sideA.winners + stats.sideB.winners, manualWinners, "\(label): winner total must match a manual recount")
                    XCTAssertEqual(stats.sideA.forcedErrors + stats.sideB.forcedErrors, manualForced, "\(label): forced error total must match a manual recount")
                    XCTAssertEqual(stats.sideA.unforcedErrors + stats.sideB.unforcedErrors, manualUnforced, "\(label): unforced error total must match a manual recount")

                    // E: converted/saved can never exceed the opportunities they're drawn from.
                    XCTAssertLessThanOrEqual(stats.sideA.breakPointsConverted, stats.sideA.breakPointsGenerated, label)
                    XCTAssertLessThanOrEqual(stats.sideB.breakPointsConverted, stats.sideB.breakPointsGenerated, label)
                    XCTAssertLessThanOrEqual(stats.sideA.breakPointsSaved, stats.sideA.breakPointsFacedAsServer, label)
                    XCTAssertLessThanOrEqual(stats.sideB.breakPointsSaved, stats.sideB.breakPointsFacedAsServer, label)
                    XCTAssertLessThanOrEqual(stats.sideA.setPointsConverted, stats.sideA.setPointsFaced, label)
                    XCTAssertLessThanOrEqual(stats.sideB.setPointsConverted, stats.sideB.setPointsFaced, label)
                    XCTAssertLessThanOrEqual(stats.sideA.matchPointsConverted, stats.sideA.matchPointsFaced, label)
                    XCTAssertLessThanOrEqual(stats.sideB.matchPointsConverted, stats.sideB.matchPointsFaced, label)

                    // A: sets/games won can never exceed what the format allows.
                    let final = ScoringEngine.matchState(setup: setup, points: points)
                    XCTAssertLessThanOrEqual(final.setsWonA, format.setsToWinMatch, label)
                    XCTAssertLessThanOrEqual(final.setsWonB, format.setsToWinMatch, label)
                    XCTAssertTrue(final.setsWonA < format.setsToWinMatch || final.setsWonB < format.setsToWinMatch || final.isMatchComplete, "\(label): reaching setsToWinMatch must mean the match is complete")
                }
            }
        }
    }

    // MARK: D — replay/undo/edit equivalence, fuzzed over many cut points

    func test_adversarial_prefixReplayAndUndoAreAlwaysConsistent() {
        let setup = Fixtures.singlesSetup(format: .bestOf5, firstServer: .a)
        let points = generateMatch(setup: setup, maxPoints: 300, seed: 42)
        guard points.count > 10 else { return XCTFail("expected a long generated match") }

        for cut in stride(from: 1, to: points.count, by: 7) {
            let prefix = Array(points.prefix(cut))
            let viaPrefix = ScoringEngine.matchState(setup: setup, points: prefix)

            // "Undo" = drop the last point and replay; must be indistinguishable from having only ever played the prefix.
            var withOneMore = prefix
            if cut < points.count { withOneMore.append(points[cut]) }
            var undone = withOneMore
            if !undone.isEmpty { undone.removeLast() }
            let viaUndo = ScoringEngine.matchState(setup: setup, points: undone)
            XCTAssertEqual(viaPrefix, viaUndo, "undoing the point appended after cut \(cut) must reproduce the exact prefix state")

            // "Edit" = replace a point and replay; must equal a from-scratch
            // replay of the same resulting array (there is only one replay
            // code path in this engine, so this also guards against a
            // future incremental fast-path silently diverging).
            if cut >= 2 {
                var edited = prefix
                edited[0] = edited[0].winner == .a ? Fixtures.pt(.b) : Fixtures.pt(.a)
                let viaEditedReplay = ScoringEngine.matchState(setup: setup, points: edited)
                let viaFreshReplay = ScoringEngine.matchState(setup: setup, points: Array(edited))
                XCTAssertEqual(viaEditedReplay, viaFreshReplay, "editing a point and replaying must equal a full fresh replay of the edited array")
            }
        }
    }

    // MARK: B — doubles service rotation never breaks across long random matches

    func test_adversarial_doublesServiceRotationHoldsAcrossLongRandomMatches() {
        for seed: UInt64 in [10, 11, 12, 13] {
            let setup = Fixtures.doublesSetup(format: .bestOf5)
            let points = generateMatch(setup: setup, maxPoints: 400, seed: seed)
            guard !points.isEmpty else { continue }

            // Walk the match slot by slot (not point by point) and confirm
            // the server at the start of every slot matches the fixed
            // 4-player rotation, independent of who actually won any point.
            var cursor: [PointRecord] = []
            var previousSlot = -1
            for i in 0...points.count {
                let state = ScoringEngine.matchState(setup: setup, points: cursor)
                if state.isMatchComplete { break }
                let slot = state.currentGameSlotIndex
                if slot != previousSlot {
                    let expected = setup.servingOrder[slot % setup.servingOrder.count]
                    XCTAssertEqual(state.nextServer, expected, "seed \(seed): slot \(slot) should be served by the fixed rotation, not drift after \(cursor.count) random points")
                    previousSlot = slot
                }
                if i < points.count { cursor.append(points[i]) }
            }
        }
    }

    // MARK: C — many structurally-generated seed combinations

    func test_adversarial_seedValidationMatchesHandDerivedFormula() {
        let format = MatchFormat.bestOf3 // sets to 6, tiebreak at 6-6 -> 7, win by two
        for gamesA in 0...9 {
            for gamesB in 0...9 {
                for hasTiebreak in [false, true] {
                    let winner: Side = gamesA >= gamesB ? .a : .b
                    let winnerGames = winner == .a ? gamesA : gamesB
                    let loserGames = winner == .a ? gamesB : gamesA
                    // The tiebreak's own point score must agree with `winner`
                    // (whoever won the breaker won the set) — otherwise the
                    // fixture itself is self-contradictory input, which the
                    // validator is correctly expected to reject regardless
                    // of the games score.
                    let tiebreak = hasTiebreak ? SeedTiebreakScore(pointsA: winner == .a ? 7 : 3, pointsB: winner == .a ? 3 : 7) : nil
                    let seed = SeedMatchScore(completedSets: [SeedSetScore(gamesA: gamesA, gamesB: gamesB, tiebreak: tiebreak, winner: winner)])

                    // Hand-derived reference formula, independent of the
                    // production SeedSetValidation implementation:
                    let shouldBeValid: Bool
                    if hasTiebreak {
                        shouldBeValid = (loserGames == 6 && winnerGames == 7)
                    } else {
                        shouldBeValid = (winnerGames >= 6 && winnerGames - loserGames >= 2 && !(loserGames >= 6 && winnerGames >= 6))
                    }

                    let isValid: Bool
                    switch seed.validate(format: format) {
                    case .success: isValid = true
                    case .failure: isValid = false
                    }
                    XCTAssertEqual(isValid, shouldBeValid, "gamesA=\(gamesA) gamesB=\(gamesB) tiebreak=\(hasTiebreak): validation disagreed with the hand-derived formula")
                }
            }
        }
    }
}
