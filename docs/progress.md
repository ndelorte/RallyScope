# RallyScope — Progress Log (durable handoff)

Last updated: 2026-09-15 (session 1)

## GOAL

Build RallyScope, a native iPhone tennis scoring app, to the Definition of
Done in `docs/product-spec.md` §17 / the original task brief. Domain scoring
logic must be SwiftUI-independent, exhaustively tested, and correct.

## CURRENT STATE

The scoring/statistics domain (`Packages/RallyScopeCore`) is implemented and
exhaustively tested: 59 test functions, 271 assertions, all passing (exit
0). This covers 100% of `docs/testing.md`'s required-coverage checklist, all
12 functional scenario fixtures, and Codable round-trips for every model
that will be persisted/exported (de-risks the future JSON export and
SwiftData persistence work). The iOS app itself (SwiftUI views, SwiftData
persistence, Xcode project) has **not** been started yet — it is blocked on
Xcode, which is still not installed on this machine as of the last check
(`xcodebuild -version` still fails; user is installing it independently —
see DECISIONS). Re-checked at the end of this session; will resume UI/
persistence work once Xcode is confirmed present.

## DONE

- Docs bootstrap: `docs/product-spec.md`, `docs/architecture.md`,
  `docs/scoring-rules.md`, `docs/testing.md`, `README.md`, `CLAUDE.md`.
- `Packages/RallyScopeCore` SwiftPM package (Package.swift + Sources), with
  **zero UIKit/SwiftUI/SwiftData imports**, covering:
  - `Models/`: `Player`, `Side`/`TeamSlot`/`PlayerRef`, `MatchParticipants`/
    `Team`, `MatchFormat`/`SetFormat`/`FinalSetRule`, `PointRecord`/
    `PointDetail`/`PointValidationError`, `MatchSetup`/`SeedMatchScore`/
    `ServerAnchor`/`SeedValidationError`.
  - `Lifecycle/`: `MatchLifecycleState` (draft/inProgress/paused/completed/
    retired/walkover) + `MatchLifecycle` transition validation.
  - `Engine/`: `MatchState`, `CompletedSetScore`, `PointPressureInfo`, and
    `ScoringEngine` — the pure `(MatchSetup, [PointRecord]) -> MatchState`
    replay engine (game/set/tiebreak/super-tiebreak math, singles+doubles
    service rotation with 1-2-2 tiebreak pattern, manual server correction
    via slot-indexed anchors, break/set/match point detection by
    hypothetical-point simulation).
  - `Stats/`: `MatchStatistics`/`SideStatistics`/`PlayerOutcomeTally` +
    `StatsEngine` (folds the point log into per-side and per-player stats,
    reusing `ScoringEngine` for pressure context — no duplicated rules).
- Full test suite in `Packages/RallyScopeCore/Tests/RallyScopeCoreTests/`
  (`Fixtures.swift`, `TestSupport.swift`, `GameAndSetScoringTests.swift`,
  `MatchAndServiceTests.swift`, `PressureAndStatsTests.swift`,
  `UndoEditRebuildTests.swift`, `FunctionalScenarioTests.swift`,
  `AllTests.swift`), covering every checklist item in `docs/testing.md`.
- **Evidence**: `cd Packages/RallyScopeCore && bash Scripts/run_tests.sh`
  → `Ran 54 test functions, 250 assertions. ALL PASS` (exit 0), run
  repeatedly during development after every new suite/bugfix, not just once
  at the end. Two real engine bugs were found and fixed this way (see
  DECISIONS); several test-authoring mistakes were also caught and fixed
  (traced in the same section for transparency).

## NOT DONE

Everything requiring Xcode: the iOS app target itself, SwiftUI views
(point-recording screen, live stats, final TV-style summary, player/match
setup), SwiftData persistence layer, JSON/CSV/PNG export + share sheet,
Simulator builds, visual/accessibility review, app-level unit/UI tests.
Milestones E through Q of the original incremental plan have not started.

## DECISIONS

- **No Xcode.app on this machine** at session start — only Command Line
  Tools. User chose: **they install Xcode themselves**; I continue with
  everything not blocked by it in the meantime.
- **Additional, more severe toolchain finding (not just "no Xcode")**:
  even bare Swift compilation was initially broken on this machine,
  independent of Xcode:
  1. The **default active SDK** (`xcrun --show-sdk-path` →
     `MacOSX27.0.sdk`, a beta SDK built with Swift 6.4) does not match the
     installed compiler (Swift 6.3.3). Compiling anything failed with
     *"this SDK is not supported by the compiler... Please select a
     toolchain which matches the SDK."* Fix found: pass
     `-sdk /Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk`
     explicitly (that SDK matches the 6.3.3 compiler) — confirmed via a
     clean `swiftc -typecheck` with no errors.
  2. **SwiftPM's own `swift-package` binary is independently broken**:
     `swift build`/`swift test` fail with `dyld: Symbol not found:
     ...BuildServerProtocol...` regardless of `-sdk`/`SDKROOT` — a missing
     symbol in its own bundled `BuildServerProtocol.framework`, i.e. a
     corrupted/inconsistent Command Line Tools install for the SwiftPM
     component specifically. Plain `swiftc` is unaffected.
  3. Full `XCTest.framework` (as opposed to the `libswiftXCTest.dylib`
     shim) is not present outside Xcode.app on this machine either.
  - **Workaround adopted**: `Packages/RallyScopeCore/Scripts/run_tests.sh`
    compiles the library and test sources directly with `swiftc` (against
    the matching SDK), using a small custom assertion harness
    (`TestSupport.swift`) in place of XCTest. Test *files* still `import
    RallyScopeCore` normally and contain plain, real assertions — nothing
    about the tests themselves is weakened; only the runner differs from
    `swift test`. Documented in `docs/testing.md` "What green means".
    **Both of these toolchain defects are very likely to resolve once
    Xcode is installed** (Xcode bundles its own internally-consistent
    SDK/compiler/XCTest and `xcode-select` would point at it), so `swift
    test`/`XCTestCase` should be revisited then — tracked in NEXT STEP.
- Architecture: event-sourced point log (`[PointRecord]` + `MatchSetup` →
  derived `MatchState`/`MatchStatistics` via pure replay in
  `ScoringEngine`/`StatsEngine`), living entirely in `Packages/
  RallyScopeCore` with no UIKit/SwiftUI/SwiftData imports. Full rationale in
  `docs/architecture.md`.
- Server correction modeled as sparse `ServerAnchor(atSlotIndex:server:)`
  corrections (game/tiebreak-slot granularity, not point granularity — see
  `docs/architecture.md` "Server correction" for why) rather than rewriting
  point history.
- A super-tiebreak-only final set stores its score directly as the
  "set" score (e.g. completed-set gamesA/gamesB = 10/7) with no separate
  tiebreak sub-score, per `docs/architecture.md`.
- Two real engine bugs found via the test suite and fixed:
  1. `isSuperTiebreakSet` was tracked as mutated state that lagged by one
     point (stayed `false` immediately after a set finished, until the next
     point of the new set was played), so checking it right after a set
     ended gave a wrong answer. Fixed by computing it fresh from the
     current `currentSetIndex`/format on every `toMatchState` call instead
     of tracking it as mutated state — removed the dead mutable field
     entirely (`ScoringEngine.swift`).
  2. `finishSet` used `currentSetGamesA/B` (always 0/0) as the completed
     set's game score for a super-tiebreak-only final set instead of the
     tiebreak's own point score. Fixed to use the tiebreak score as the
     set's `gamesA`/`gamesB` in that case, matching the architecture doc.
  Several additional failures during test-writing turned out to be
  incorrect test expectations, not engine bugs (e.g. assuming a game
  always takes exactly 4 points, or that editing an early point can't
  change how many total points the rest of a scripted sequence represents)
  — corrected in the test files themselves once traced by hand; documented
  here for transparency per "evidence > claims".
- No `frontend-design` skill is available in this environment (only web/
  artifact-oriented `design`/`dataviz` skills exist). Visual design will
  follow hand-applied native-iOS design principles once the UI layer
  exists.
- No third-party dependencies used or currently needed.

## FILES CHANGED

- `README.md`, `CLAUDE.md`, `docs/*.md` (bootstrap + updates)
- `Packages/RallyScopeCore/Package.swift`
- `Packages/RallyScopeCore/Sources/RallyScopeCore/**/*.swift` (13 files:
  Models, Engine, Stats, Lifecycle)
- `Packages/RallyScopeCore/Tests/RallyScopeCoreTests/**/*.swift` (8 files)
- `Packages/RallyScopeCore/Scripts/run_tests.sh`,
  `Packages/RallyScopeCore/Scripts/ManualRunner/main.swift`

## TESTS RUN

`cd Packages/RallyScopeCore && bash Scripts/run_tests.sh`
→ compiles `RallyScopeCore` as a real library module (`swiftc -sdk
/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk -module-name
RallyScopeCore -emit-module -emit-library ...`), compiles+links the test
suite against it, runs it.
**Result: `Ran 54 test functions, 250 assertions. ALL PASS` — exit 0.**
Full mapping of checklist item → test function(s) is in `docs/testing.md`.

## KNOWN FAILURES / BLOCKERS

- Xcode.app not installed → iOS app target, `xcodebuild`, Simulator,
  screenshots, UI/accessibility review, real JSON/CSV/PNG-in-app export,
  SwiftData persistence-survives-relaunch verification: all blocked.
- `swift build`/`swift test` (SwiftPM) do not work on this machine even for
  the pure-Swift package, due to a corrupted `swift-package` binary
  (independent of the SDK mismatch, independent of Xcode). Worked around
  with `Scripts/run_tests.sh` (see DECISIONS). Should be re-tested once
  Xcode is installed.
- The default active SDK (`MacOSX27.0`, beta) does not match the installed
  6.3.3 compiler; `Scripts/run_tests.sh` pins `-sdk` explicitly to work
  around this. If this machine's Xcode/CLT setup changes, re-verify the SDK
  path in that script still exists.

## NEXT STEP

1. Once the user confirms Xcode is installed: verify `xcodebuild -version`,
   `xcrun simctl list devices`, and retry `swift build`/`swift test` in
   `Packages/RallyScopeCore` directly (both toolchain defects above may
   disappear once `xcode-select` points at Xcode's internally-consistent
   toolchain) — if so, port `Tests/RallyScopeCoreTests` to real
   `XCTestCase` classes (mechanical: `expectEqual` → `XCTAssertEqual`, wrap
   each `test_*` function as a method) so `swift test`/Xcode's test
   navigator work too, and keep `Scripts/run_tests.sh` only as a fallback.
2. Create the Xcode iOS app project under `App/`, add `RallyScopeCore` as a
   local Swift package dependency.
3. Build persistence (SwiftData wrappers per `docs/architecture.md`), then
   player/match setup UI, then the live scoring screen (milestones D-G of
   the original plan), continuing to run real tests/builds after each and
   updating this file before context risk.
