import Foundation

/// Pure replay engine: `(MatchSetup, [PointRecord]) -> MatchState`. No
/// stored state, no side effects, deterministic. See docs/architecture.md
/// "Why event sourcing".
public enum ScoringEngine {
    /// Full derived state after replaying every point in `points`.
    public static func matchState(setup: MatchSetup, points: [PointRecord]) -> MatchState {
        var sim = SimState()
        if let seed = setup.seed {
            sim.applySeed(seed, format: setup.format)
        }
        for point in points {
            sim.apply(point, format: setup.format)
            sim.pointsPlayed += 1
        }
        return sim.toMatchState(setup: setup)
    }

    /// State as it stood immediately *before* `points[index]` was played —
    /// used to compute what that point's pressure context was (break/set/
    /// match point) without a separate rules implementation.
    public static func matchState(setup: MatchSetup, pointsBefore points: [PointRecord], index: Int) -> MatchState {
        matchState(setup: setup, points: Array(points.prefix(index)))
    }

    /// Whether a new point can still legally be recorded (match not
    /// already decided).
    public static func canRecordPoint(setup: MatchSetup, existingPoints: [PointRecord]) -> Bool {
        !matchState(setup: setup, points: existingPoints).isMatchComplete
    }
}

/// Internal mutable simulation used purely inside a single replay call.
/// Never stored, never exposed.
struct SimState {
    var completedSets: [CompletedSetScore] = []
    var currentSetIndex = 0
    var currentSetGamesA = 0
    var currentSetGamesB = 0
    var inTiebreak = false
    var tiebreakPointsA = 0
    var tiebreakPointsB = 0
    var gamePointsA = 0
    var gamePointsB = 0
    var advantage: Side?
    var setsWonA = 0
    var setsWonB = 0
    var matchWinner: Side?
    /// Count of fully completed game/tiebreak "slots" so far, used for
    /// service rotation (docs/scoring-rules.md §6-7).
    var gameSlotsCompleted = 0
    /// Points played so far within the slot currently in progress (only
    /// meaningful during a tiebreak of any kind).
    var pointsPlayedInCurrentSlot = 0
    var pointsPlayed = 0

    mutating func applySeed(_ seed: SeedMatchScore, format: MatchFormat) {
        for (index, set) in seed.completedSets.enumerated() {
            let wasSuperTiebreak: Bool
            if case .superTiebreak = format.resolvedFormat(forSetIndex: index) {
                wasSuperTiebreak = true
            } else {
                wasSuperTiebreak = false
            }
            completedSets.append(CompletedSetScore(
                gamesA: set.gamesA, gamesB: set.gamesB, tiebreak: set.tiebreak,
                wasSuperTiebreakDecider: wasSuperTiebreak, winner: set.winner
            ))
            if set.winner == .a { setsWonA += 1 } else { setsWonB += 1 }
            // A super-tiebreak-decided set stores the breaker's own point
            // score in gamesA/gamesB (docs/architecture.md), not a game
            // count — live play always advances `gameSlotsCompleted` by
            // exactly 1 for that slot (`finishSet`'s `.superTiebreak`
            // case), so a seed replaying the same set must match that,
            // not add the raw point total (independent-review finding:
            // this was inert today only because reaching a super-tiebreak
            // final set from a seed always means the match is already
            // decided, so nothing currently reads the resulting wrong
            // `currentGameSlotIndex` — but the value itself was wrong).
            gameSlotsCompleted += wasSuperTiebreak ? 1 : (set.gamesA + set.gamesB)
        }
        currentSetIndex = seed.completedSets.count
        currentSetGamesA = seed.currentSetGamesA
        currentSetGamesB = seed.currentSetGamesB
        gameSlotsCompleted += seed.currentSetGamesA + seed.currentSetGamesB
        if let tb = seed.currentTiebreak {
            inTiebreak = true
            tiebreakPointsA = tb.pointsA
            tiebreakPointsB = tb.pointsB
            // Every point played in a tiebreak increments exactly one
            // side's count, so the total points played so far is simply
            // their sum. Without this, `serverForNextPoint` always
            // computed the 1-2-2 rotation as if resuming at point 0,
            // regardless of the actual seeded score (hardening-sprint
            // finding #2).
            pointsPlayedInCurrentSlot = tb.pointsA + tb.pointsB
        }
        gamePointsA = seed.currentGamePointsA
        gamePointsB = seed.currentGamePointsB
        advantage = seed.currentGameAdvantage
        if setsWonA >= format.setsToWinMatch { matchWinner = .a }
        if setsWonB >= format.setsToWinMatch { matchWinner = .b }
    }

    mutating func apply(_ point: PointRecord, format: MatchFormat) {
        guard matchWinner == nil else { return }
        let resolved = format.resolvedFormat(forSetIndex: currentSetIndex)
        switch resolved {
        case .superTiebreak(let target):
            pointsPlayedInCurrentSlot += 1
            if let winner = applyTiebreakPoint(point.winner, target: target, winByTwo: true) {
                let tb = SeedTiebreakScore(pointsA: tiebreakPointsA, pointsB: tiebreakPointsB)
                gameSlotsCompleted += 1
                pointsPlayedInCurrentSlot = 0
                finishSet(winner: winner, wasSuperTiebreak: true, tiebreak: tb, format: format)
            }

        case .games(let setFormat):
            if inTiebreak {
                pointsPlayedInCurrentSlot += 1
                if let winner = applyTiebreakPoint(point.winner, target: setFormat.tiebreakPoints, winByTwo: setFormat.tiebreakWinByTwo) {
                    if winner == .a { currentSetGamesA += 1 } else { currentSetGamesB += 1 }
                    let tb = SeedTiebreakScore(pointsA: tiebreakPointsA, pointsB: tiebreakPointsB)
                    gameSlotsCompleted += 1
                    pointsPlayedInCurrentSlot = 0
                    finishSet(winner: winner, wasSuperTiebreak: false, tiebreak: tb, format: format)
                }
            } else if let gameWinner = applyGamePoint(point.winner, noAd: format.noAdScoring) {
                if gameWinner == .a { currentSetGamesA += 1 } else { currentSetGamesB += 1 }
                gamePointsA = 0; gamePointsB = 0; advantage = nil
                gameSlotsCompleted += 1
                pointsPlayedInCurrentSlot = 0
                if let trigger = setFormat.tiebreakAtGamesApiece, currentSetGamesA == trigger, currentSetGamesB == trigger {
                    inTiebreak = true
                    tiebreakPointsA = 0; tiebreakPointsB = 0
                } else {
                    let leader = max(currentSetGamesA, currentSetGamesB)
                    let diff = abs(currentSetGamesA - currentSetGamesB)
                    let winByTwoSatisfied = !setFormat.winByTwoGames || diff >= 2
                    if leader >= setFormat.gamesToWin && winByTwoSatisfied {
                        let setWinner: Side = currentSetGamesA > currentSetGamesB ? .a : .b
                        finishSet(winner: setWinner, wasSuperTiebreak: false, tiebreak: nil, format: format)
                    }
                }
            }
        }
    }

    /// Returns the game winner, if this point finished the game.
    private mutating func applyGamePoint(_ winner: Side, noAd: Bool) -> Side? {
        if noAd {
            if gamePointsA == 3 && gamePointsB == 3 {
                return winner // sudden death
            }
            if winner == .a { gamePointsA += 1 } else { gamePointsB += 1 }
            if gamePointsA >= 4 { return .a }
            if gamePointsB >= 4 { return .b }
            return nil
        } else {
            if gamePointsA == 3 && gamePointsB == 3 {
                if let adv = advantage {
                    if adv == winner { return winner }
                    advantage = nil
                    return nil
                } else {
                    advantage = winner
                    return nil
                }
            } else {
                if winner == .a { gamePointsA += 1 } else { gamePointsB += 1 }
                if gamePointsA >= 4 && gamePointsA - gamePointsB >= 2 { return .a }
                if gamePointsB >= 4 && gamePointsB - gamePointsA >= 2 { return .b }
                return nil
            }
        }
    }

    /// Returns the tiebreak winner, if this point finished it.
    private mutating func applyTiebreakPoint(_ winner: Side, target: Int, winByTwo: Bool) -> Side? {
        if winner == .a { tiebreakPointsA += 1 } else { tiebreakPointsB += 1 }
        let leader = max(tiebreakPointsA, tiebreakPointsB)
        let diff = abs(tiebreakPointsA - tiebreakPointsB)
        if leader >= target && (!winByTwo || diff >= 2) {
            return tiebreakPointsA > tiebreakPointsB ? .a : .b
        }
        return nil
    }

    private mutating func finishSet(winner: Side, wasSuperTiebreak: Bool, tiebreak: SeedTiebreakScore?, format: MatchFormat) {
        // A super-tiebreak decider replaces the whole set, so its own score
        // (e.g. 10-7) is what should display as the "set" score, with no
        // separate tiebreak sub-score (docs/architecture.md).
        let gamesA = wasSuperTiebreak ? (tiebreak?.pointsA ?? currentSetGamesA) : currentSetGamesA
        let gamesB = wasSuperTiebreak ? (tiebreak?.pointsB ?? currentSetGamesB) : currentSetGamesB
        completedSets.append(CompletedSetScore(
            gamesA: gamesA, gamesB: gamesB, tiebreak: wasSuperTiebreak ? nil : tiebreak,
            wasSuperTiebreakDecider: wasSuperTiebreak, winner: winner
        ))
        if winner == .a { setsWonA += 1 } else { setsWonB += 1 }
        currentSetGamesA = 0; currentSetGamesB = 0
        inTiebreak = false
        tiebreakPointsA = 0; tiebreakPointsB = 0
        gamePointsA = 0; gamePointsB = 0; advantage = nil
        currentSetIndex += 1
        if (winner == .a ? setsWonA : setsWonB) >= format.setsToWinMatch {
            matchWinner = winner
        }
    }

    // MARK: Service rotation

    private func effectiveOrderIndex(forSlot slot: Int, anchors: [ServerAnchor], order: [PlayerRef]) -> Int {
        let count = order.count
        guard count > 0 else { return 0 }
        let applicable = anchors.filter { $0.atSlotIndex <= slot }.max(by: { $0.atSlotIndex < $1.atSlotIndex })
        guard let anchor = applicable, let anchorOrderIndex = order.firstIndex(of: anchor.server) else {
            return ((slot % count) + count) % count
        }
        let delta = slot - anchor.atSlotIndex
        return (((anchorOrderIndex + delta) % count) + count) % count
    }

    func serverForNextPoint(setup: MatchSetup) -> PlayerRef? {
        guard matchWinner == nil else { return nil }
        let order = setup.servingOrder
        guard !order.isEmpty else { return nil }
        let count = order.count
        let resolved = setup.format.resolvedFormat(forSetIndex: currentSetIndex)
        let isTiebreakSlot: Bool
        switch resolved {
        case .superTiebreak: isTiebreakSlot = true
        case .games: isTiebreakSlot = inTiebreak
        }
        let slot = gameSlotsCompleted
        let baseIndex = effectiveOrderIndex(forSlot: slot, anchors: setup.serverAnchors, order: order)
        guard isTiebreakSlot else { return order[baseIndex] }
        let n = pointsPlayedInCurrentSlot
        let offset = n == 0 ? 0 : 1 + (n - 1) / 2
        let idx = ((baseIndex + offset) % count + count) % count
        return order[idx]
    }

    // MARK: Pressure (break/set/match point)

    func pressure(setup: MatchSetup) -> PointPressureInfo {
        guard matchWinner == nil else { return .none }
        let resolved = setup.format.resolvedFormat(forSetIndex: currentSetIndex)
        let isTiebreak: Bool
        switch resolved {
        case .superTiebreak: isTiebreak = true
        case .games: isTiebreak = inTiebreak
        }
        let server = serverForNextPoint(setup: setup)

        func wouldWinSlot(_ side: Side) -> Bool {
            var copy = self
            copy.apply(PointRecord(winner: side), format: setup.format)
            return copy.gameSlotsCompleted > gameSlotsCompleted
        }
        func wouldWinSet(_ side: Side) -> Bool {
            var copy = self
            copy.apply(PointRecord(winner: side), format: setup.format)
            return copy.completedSets.count > completedSets.count && copy.completedSets.last?.winner == side
        }
        func wouldWinMatch(_ side: Side) -> Bool {
            var copy = self
            copy.apply(PointRecord(winner: side), format: setup.format)
            return copy.matchWinner == side
        }

        var breakPointFor: Side?
        if let server, !isTiebreak {
            let receiver = server.side.opponent
            if wouldWinSlot(receiver) { breakPointFor = receiver }
        }
        let setPointFor = Side.allCases.filter(wouldWinSet)
        let matchPointFor = Side.allCases.filter(wouldWinMatch)
        let isDeuce = !isTiebreak && !setup.format.noAdScoring && gamePointsA == 3 && gamePointsB == 3 && advantage == nil

        return PointPressureInfo(
            breakPointFor: breakPointFor,
            setPointFor: setPointFor,
            matchPointFor: matchPointFor,
            isTiebreakPoint: isTiebreak,
            isDeuce: isDeuce,
            advantageFor: isTiebreak ? nil : advantage
        )
    }

    /// Computed fresh (not tracked as mutated state) so it's correct even
    /// immediately after a set finishes, before any point of the next one
    /// has been played.
    private func resolvesToSuperTiebreak(setup: MatchSetup) -> Bool {
        guard matchWinner == nil, currentSetIndex < setup.format.totalSetsPossible else { return false }
        if case .superTiebreak = setup.format.resolvedFormat(forSetIndex: currentSetIndex) { return true }
        return false
    }

    func toMatchState(setup: MatchSetup) -> MatchState {
        MatchState(
            format: setup.format,
            completedSets: completedSets,
            currentSetIndex: currentSetIndex,
            currentSetGamesA: currentSetGamesA,
            currentSetGamesB: currentSetGamesB,
            inTiebreak: inTiebreak,
            isSuperTiebreakSet: resolvesToSuperTiebreak(setup: setup),
            tiebreakPointsA: tiebreakPointsA,
            tiebreakPointsB: tiebreakPointsB,
            gamePointsA: gamePointsA,
            gamePointsB: gamePointsB,
            advantage: advantage,
            setsWonA: setsWonA,
            setsWonB: setsWonB,
            matchWinner: matchWinner,
            pointsPlayed: pointsPlayed,
            currentGameSlotIndex: gameSlotsCompleted,
            nextServer: serverForNextPoint(setup: setup),
            pressure: pressure(setup: setup)
        )
    }
}
