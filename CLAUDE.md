# RallyScope — map for coding agents

Progressive disclosure: this file is a map, not a manual. Read the linked doc
before touching the area it covers.

## What this is

Native iOS (iPhone-only) offline tennis scoring app. Full product decisions:
[`docs/product-spec.md`](docs/product-spec.md). Do not re-derive product
scope from first principles — it's already decided there.

## Hard constraints (violating these is always wrong)

- Zero network calls at runtime. Dev-time internet (docs, deps) is fine.
- Zero login, zero cloud, zero analytics, zero paid APIs, zero subscriptions.
- Scoring/statistics domain (`Packages/RallyScopeCore`) must never import
  SwiftUI/UIKit/SwiftData. See [`docs/architecture.md`](docs/architecture.md).
- Score and stats are always *derived* from the persisted point-event
  sequence, never mutated as standalone counters. This is what makes
  undo/edit safe — see architecture.md's "Why event sourcing" section.
- Default to zero external dependencies. Adding one requires written
  justification in `docs/architecture.md`.
- UI strings are in Spanish.

## Where things live

- `docs/product-spec.md` — what to build (features, non-goals, DoD).
- `docs/architecture.md` — module layout, event-sourcing model, server
  correction mechanism, persistence plan.
- `docs/scoring-rules.md` — normative tennis rules the engine must implement
  exactly (format model, game/set/tiebreak/match math, service rotation
  singles+doubles, break/set/match point derivation).
- `docs/testing.md` — required test coverage checklist and functional
  scenario fixtures. A scoring change is not done until its row here is
  checked off with a named test.
- `docs/progress.md` — durable handoff log. **Update this before any risk of
  context loss** (end of a milestone, before compaction). Read it first when
  resuming work in a new session.

## Environment reality (do not re-check every session — but do verify if a
build/simulator step unexpectedly fails)

This machine may or may not have Xcode.app installed (only Command Line
Tools guarantee `swift build`/`swift test`). Check `docs/progress.md` for the
current status before assuming Xcode-dependent steps (simulator build, UI
tests, screenshots) are available. Never claim a Simulator/Xcode step passed
without having actually run it.

## Working agreements

- Branch: `feat/rallyscope-mvp`, never commit to `main` directly.
- Commit per milestone with conventional messages
  (`feat(scoring): ...`, `test(scoring): ...`).
- Never weaken or delete a test to make it pass; fix the code or fix the
  test's understanding of the rule (and say which, in the commit message).
- Before declaring any milestone done: run the relevant command, show/record
  its exit code, update `docs/progress.md`.
