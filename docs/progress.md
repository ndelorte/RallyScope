# RallyScope — Progress Log (durable handoff)

Last updated: 2026-09-15 (session 1, milestone A start)

## GOAL

Build RallyScope, a native iPhone tennis scoring app, to the Definition of
Done in `docs/product-spec.md` §17 / the original task brief. Domain scoring
logic must be SwiftUI-independent.

## CURRENT STATE

Repo bootstrap in progress. Docs written. `feat/rallyscope-mvp` branch
created. `RallyScopeCore` Swift package not yet created (next step).

## DONE

- Environment inspected (see DECISIONS/KNOWN FAILURES below).
- Git branch `feat/rallyscope-mvp` created from an empty `main`.
- `docs/product-spec.md`, `docs/architecture.md`, `docs/scoring-rules.md`,
  `docs/testing.md`, `README.md`, `CLAUDE.md` written.

## NOT DONE

Everything in the incremental plan (milestones B through Q of the original
brief): domain scoring engine, tests, persistence/event model, player/match
setup, live scoring UX, point classification, live stats, history/undo,
lifecycle states, final TV-style stats screen, JSON/CSV/PNG export,
accessibility/polish, functional/visual review, regression pass. The Xcode
app target itself does not exist yet.

## DECISIONS

- **No Xcode.app on this machine** — only Command Line Tools
  (`xcode-select -p` → `/Library/Developer/CommandLineTools`). Confirmed via
  `xcodebuild -version` failing, `mdfind`/`find` turning up no `Xcode*.app`
  anywhere, `xcodes` CLI absent. This blocks: creating the iOS app target,
  `xcodebuild`, `simctl`/Simulator, screenshots, UI/accessibility review in
  Simulator.
- Asked the user how to proceed. **User chose: install Xcode themselves**
  (App Store / developer.apple.com, their Apple ID) while I continue with
  everything not blocked by it. I do not attempt to install Xcode myself
  (requires interactive Apple ID login, large download, not something to
  trigger autonomously).
- Chosen architecture: event-sourced point log
  (`[PointRecord]` + `MatchSetup` → derived `MatchState`/`MatchStatistics`
  via pure replay), living entirely in a standalone SwiftPM package
  (`Packages/RallyScopeCore`) with no UIKit/SwiftUI/SwiftData imports. Full
  rationale in `docs/architecture.md`. This lets the highest-risk, most
  test-critical part of the app (tennis scoring correctness) be built and
  exhaustively tested right now with just `swift test`, independent of the
  Xcode blocker.
- Server-correction modeled as sparse `ServerAnchor` corrections rather than
  rewriting point history — see `docs/architecture.md` §"Server correction".
- No `frontend-design` skill is available in this environment (only web/
  artifact-oriented `design`/`dataviz` skills exist, not applicable to native
  SwiftUI). Visual design will follow hand-applied native-iOS design
  principles once the UI layer exists; documented so this isn't silently
  skipped.
- No third-party dependencies planned; none needed so far.

## FILES CHANGED

- `README.md`, `CLAUDE.md` (new)
- `docs/product-spec.md`, `docs/architecture.md`, `docs/scoring-rules.md`,
  `docs/testing.md`, `docs/progress.md` (new)

## TESTS RUN

None yet (no code exists yet). Next step creates `Packages/RallyScopeCore`
and its test target.

## KNOWN FAILURES / BLOCKERS

- Xcode.app not installed → app target creation, `xcodebuild`, Simulator,
  screenshots, UI/accessibility review all blocked until the user installs
  it. Everything else (domain engine + its full test suite, docs,
  architecture) proceeds in parallel.

## NEXT STEP

Create `Packages/RallyScopeCore` (Package.swift + Sources layout), implement
the format/model/engine per `docs/scoring-rules.md`, and build out the test
suite per `docs/testing.md`'s checklist, running `swift test` after each
meaningful chunk (not just once at the end).
