# RallyScope — Testing Strategy

## Principle

Evidence over claims. Nothing is "done" without a command that was actually
run, with output pasted or summarized with its exit code, in this
conversation and in `docs/progress.md`.

## Layers

1. **`RallyScopeCoreTests` (XCTest, `swift test`)** — the scoring/statistics
   domain. Runnable without a Simulator (needs a Swift toolchain with XCTest, e.g. Xcode's), since
   the package has no UIKit/SwiftUI/SwiftData dependency. This is where the
   bulk of correctness rigor lives, per product-spec §20. **103 tests,
   exit 0.**
2. **App unit tests (`App/RallyScopeTests`, Xcode/XCTest)** — SwiftData
   persistence round-trips, `MatchRecord` action semantics (append/undo/
   replace/pause/retire/server-correction), `MatchExporter` JSON/CSV
   output, `PlayerEntity.isMe`. **36 tests, exit 0.**
3. **UI/functional simulation tests** — scripted full matches (product-spec
   §23) exercised as `RallyScopeCoreTests` fixtures that assert final score
   *and* final statistics for a whole scripted point sequence, not just
   isolated rule checks. This gives confidence beyond unit-level correctness
   without needing the simulator.
4. **Simulator visual/accessibility review (`App/RallyScopeUITests`, 7
   tests)** — `RallyScopeUITests.test_goldenPath` drives the real app
   through players → match setup → live scoring (ace, plain points, double
   fault, a real tap of the "Deshacer" button) → live stats → point
   history/edit → server correction → a full completed set → match
   summary → tapping "Compartir imagen" and confirming the native share
   sheet appears with the rendered PNG, capturing a screenshot at every
   step (extracted via `xcrun xcresulttool export attachments` and
   reviewed image-by-image, in both light and dark appearance).
   `AdditionalFlowsUITests` covers score-only recording mode and walkover.
   `PersistenceRelaunchUITests` separately verifies persistence survives a
   real `terminate()`/`launch()` cycle against the on-disk store, not just
   an in-memory round trip. This layer is what actually found the real
   bugs listed in `progress.md` SESSION 2 (continued) — a
   `NavigationStack` value-identity collision, a
   translucent-sheet color bleed-through, non-scaling fonts, and (via
   `PersistenceRelaunchUITests`) SwiftData not actually persisting without
   an explicit `save()`.

## Required scoring coverage (product-spec §20 checklist)

All items below are implemented and passing as of 2026-09-15 (54 test
functions, 250 assertions, `Scripts/run_tests.sh` exit 0 — see
`progress.md` for the exact command/output and why it's a `swiftc`-based
harness rather than `swift test` on this machine).

- [x] 0/15/30/40 progression — `test_pointProgression_loveToForty`
- [x] deuce — `test_deuceAndAdvantageCycle`
- [x] advantage — `test_deuceAndAdvantageCycle`
- [x] game completion incl. win-by-two — `test_gameWinByTwoWithoutDeuce`
- [x] no-ad sudden death — `test_noAdSuddenDeath`, `test_scenario4_noAdMatch`
- [x] set won 6-x — `test_setWonSixLove`, `test_scenario1_straightforwardTwoSetMatch`
- [x] 6-6 triggers tiebreak — `test_sixSixTriggersTiebreak`
- [x] tiebreak win (7-x) — `test_tiebreakWinSevenPointsToNothing`
- [x] tiebreak win-by-two beyond 7 — `test_tiebreakWinByTwoBeyondSeven`
- [x] super tiebreak as final-set replacement — `test_finalSetUsesFinalSetRuleNotRegularSet`, `test_scenario3_superTiebreakDecidedMatch`
- [x] short set format — `test_shortSetFormat`, `test_shortSetTiebreakTriggerAtThreeThree`, `test_scenario5_shortSetsMatch`
- [x] best-of-3 match completion — `test_bestOf3MatchCompletion`
- [x] best-of-5 match completion — `test_bestOf5MatchCompletion`
- [x] fully custom format — `test_customFormat`
- [x] final set uses `finalSet` rule, not `regularSet` — `test_finalSetUsesFinalSetRuleNotRegularSet`
- [x] break point detection (generated/converted/saved) — `test_breakPointGeneratedConvertedSaved`
- [x] set point detection — `test_setPointAndMatchPointDetection`, `test_setAndMatchPointStats`
- [x] match point detection — `test_setPointAndMatchPointDetection`, `test_setAndMatchPointStats`
- [x] singles service rotation across many games — `test_singlesServiceAlternatesEveryGame`, `test_singlesServiceSurvivesIntoNextSetAlternation`
- [x] tiebreak service rotation (1-2-2 + individual sequence) — `test_tiebreakServiceRotationSingles`, `test_doublesTiebreakServiceRotation`
- [x] doubles service order across a full set — `test_doublesServiceOrderRotatesAcrossFourPlayers`, `test_scenario6_doublesMatchWithPlayerAttribution`
- [x] manual server correction — `test_manualServerCorrection`
- [x] first/second serve tracking + double fault auto point — `test_firstAndSecondServeStats`, `test_scenario11_firstSecondServeAndDoubleFaultMix`
- [x] ace (first and second serve) — `test_aceAndDoubleFaultStats`
- [x] undo of last point restores exact prior state — `test_undoLastPointRestoresExactPriorState`, `test_undoDuringDeuceSequenceRepeatedly`, `test_scenario8_undoMidDeuce`
- [x] editing a point and rebuilding reproduces correct state — `test_editingAnOldPointRebuildsCorrectly`, `test_scenario9_editingAnOldPoint`
- [x] full rebuild from an event list matches incremental application — `test_fullRebuildFromEventsMatchesIncrementalApplication`
- [x] retirement preserves score/stats and blocks further scoring — `test_retirementPreservesScoreAndBlocksFurtherScoring`, `test_scenario10_retirementMidMatch`
- [x] pause/resume preserves state and point history — `test_pauseResumePreservesPointHistory`
- [x] walkover records a result without inventing points — `test_walkoverRecordsResultWithoutInventingPoints`
- [x] match seeded at a valid mid-match score — `test_seededMidMatchScoreComputesCorrectly`, `test_scenario7_matchStartedFromSeededScore`
- [x] invalid/corrupted seed/point state is rejected — `test_corruptedSeedStatesAreRejected`, `test_corruptedPointRecordsAreRejected`
- [x] lifecycle transition rules (draft/inProgress/paused/completed/retired/walkover) — `test_lifecycleTransitions`
- [x] scoring stops once the match is decided — `test_scoringStopsAfterMatchComplete`
- [x] winner/error/ace/double-fault attribution never double-counts — `test_winnerAndErrorAttributionDoesNotDoubleCount`
- [x] doubles per-player stat attribution — `test_doublesPlayerAttribution`, `test_scenario6_doublesMatchWithPlayerAttribution`
- [x] score-only points still produce correct score/stats — `test_scenario12_matchWithSomeScoreOnlyPoints`

## Functional scenario fixtures (product-spec §23)

Implemented as whole-match scripts in `Tests/RallyScopeCoreTests/
FunctionalScenarioTests.swift`, asserting both final score and final derived
statistics. All 12 are implemented and passing:

1. straightforward 2-set match — `test_scenario1_straightforwardTwoSetMatch`
2. 3-set match including a tiebreak set — `test_scenario2_threeSetMatchWithATiebreak`
3. match decided by super tiebreak final set — `test_scenario3_superTiebreakDecidedMatch`
4. no-ad match — `test_scenario4_noAdMatch`
5. short-sets match — `test_scenario5_shortSetsMatch`
6. doubles match (service order + player-level stat attribution) — `test_scenario6_doublesMatchWithPlayerAttribution`
7. match started from a seeded partial score — `test_scenario7_matchStartedFromSeededScore`
8. undo mid-deuce — `test_scenario8_undoMidDeuce`
9. editing an old point — `test_scenario9_editingAnOldPoint`
10. retirement mid-match — `test_scenario10_retirementMidMatch`
11. first/second serve + double fault mix feeding serve stats — `test_scenario11_firstSecondServeAndDoubleFaultMix`
12. match where some points are recorded score-only — `test_scenario12_matchWithSomeScoreOnlyPoints`

## What "green" means

`swift test` must exit 0 from `Packages/RallyScopeCore`. Now that Xcode is
installed, this runs for real via genuine `XCTestCase` classes (one per
suite file, e.g. `GameAndSetScoringTests`) — **103 tests, exit 0**. Earlier
in this project, before Xcode was installed, this machine's default SDK and
SwiftPM's `swift-package` binary were both broken independent of Xcode, so
the suite temporarily ran via a hand-rolled `swiftc` harness with a custom
assertion layer standing in for XCTest; that workaround (`Scripts/
run_tests.sh`, `Tests/RallyScopeCoreTests/AllTests.swift`) was deleted once
real `swift test` started working — full history in `progress.md`
DECISIONS. A test is never weakened, skipped, or deleted merely to reach
green — if a test fails, either the code or the test's understanding of the
rule is wrong, and the fix addresses that, documented in `progress.md`.

## Blocked layers

None at the domain-test level anymore. App-level unit/UI tests and
Simulator visual/accessibility review are tracked as they're implemented in
`progress.md`.
