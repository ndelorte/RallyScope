# RallyScope — Testing Strategy

## Principle

Evidence over claims. Nothing is "done" without a command that was actually
run, with output pasted or summarized with its exit code, in this
conversation and in `docs/progress.md`.

## Layers

1. **`RallyScopeCoreTests` (XCTest, `swift test`)** — the scoring/statistics
   domain. Runnable today with only Command Line Tools (no Xcode needed),
   since the package has no UIKit/SwiftUI/SwiftData dependency. This is
   where the bulk of correctness rigor lives, per product-spec §20.
2. **App unit tests (Xcode)** — persistence round-trip, SwiftData mapping,
   view-model glue. Requires Xcode; blocked until installed (see
   `progress.md`).
3. **UI/functional simulation tests** — scripted full matches (product-spec
   §23) exercised as `RallyScopeCoreTests` fixtures that assert final score
   *and* final statistics for a whole scripted point sequence, not just
   isolated rule checks. This gives confidence beyond unit-level correctness
   without needing the simulator.
4. **Simulator visual/accessibility review** — requires Xcode; blocked until
   installed.

## Required scoring coverage (product-spec §20 checklist)

- [ ] 0/15/30/40 progression
- [ ] deuce
- [ ] advantage
- [ ] game completion incl. win-by-two
- [ ] no-ad sudden death
- [ ] set won 6-x for x in {0,1,2,3,4}
- [ ] 6-6 triggers tiebreak
- [ ] tiebreak win (7-x)
- [ ] tiebreak win-by-two beyond 7 (e.g. 10-8)
- [ ] super tiebreak (to 10, win by 2) as final-set replacement
- [ ] short set format (to 4 games)
- [ ] best-of-3 match completion (2-0 and 2-1)
- [ ] best-of-5 match completion (3-0, 3-1, 3-2)
- [ ] fully custom format
- [ ] final set uses `finalSet` rule, not `regularSet`
- [ ] break point detection (generated/converted/saved)
- [ ] set point detection
- [ ] match point detection
- [ ] singles service rotation across many games
- [ ] tiebreak service rotation (1-2-2 pattern + individual server sequence)
- [ ] doubles service order across a full set
- [ ] first/second serve tracking + double fault auto point
- [ ] ace (first and second serve)
- [ ] undo of last point restores exact prior state
- [ ] editing a point N games ago and rebuilding reproduces correct current
      state
- [ ] full rebuild from an event list matches incrementally-applied state
- [ ] retirement preserves score/stats and blocks further scoring
- [ ] pause/resume preserves state and point history
- [ ] match seeded at a valid mid-match score computes correctly from there
- [ ] invalid/corrupted seed state or point sequence is rejected, not
      silently accepted

Each checkbox above must map to at least one named test function; see
`progress.md`'s TESTS RUN section for the actual mapping once implemented.

## Functional scenario fixtures (product-spec §23)

Implemented as whole-match scripts in `RallyScopeCoreTests`, asserting both
final score and final derived statistics:

1. straightforward 2-set match
2. 3-set match including a tiebreak set
3. match decided by super tiebreak final set
4. no-ad match
5. short-sets match
6. doubles match (service order + player-level stat attribution)
7. match started from a seeded partial score
8. undo mid-deuce
9. editing an old point
10. retirement mid-match
11. first/second serve + double fault mix feeding serve stats
12. match where some points are recorded score-only (no stat detail)

## What "green" means

`swift test` must exit 0 from `Packages/RallyScopeCore`. A test is never
weakened, skipped, or deleted merely to reach green — if a test fails,
either the code or the test's understanding of the rule is wrong, and the
fix addresses that, documented in `progress.md`.

## Blocked layers

Layers 2 and 4 require Xcode, which is not installed on this machine as of
the start of this project (see `progress.md` DECISIONS/KNOWN FAILURES). They
are explicitly marked blocked, not silently skipped.
