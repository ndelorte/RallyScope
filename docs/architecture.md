# RallyScope — Architecture

## Guiding constraint

The scoring/statistics domain must have **zero import of SwiftUI/UIKit/
SwiftData**. It is a plain Swift Package (`Packages/RallyScopeCore`) so it can
be reused unmodified by a future watchOS or iPadOS target. The iOS app is a
thin consumer of this package.

## Module layout

```
apptenis/
  Packages/
    RallyScopeCore/            SwiftPM package, iOS/macOS/watchOS-agnostic
      Sources/RallyScopeCore/
        Models/                Player, Side, MatchFormat, PointRecord, ...
        Engine/                Pure scoring/rotation/reconstruction logic
        Stats/                 Live + final statistics derivation
        Lifecycle/             Match state machine (draft/inProgress/...)
      Tests/RallyScopeCoreTests/
  App/                          Xcode project (iOS app target) — created once
                                Xcode is available on this machine; consumes
                                RallyScopeCore as a local Swift package
                                dependency. SwiftData models live here as thin
                                persistence wrappers around RallyScopeCore's
                                Codable value types, never re-implementing
                                scoring logic.
  docs/
```

`RallyScopeCore` has no dependency on `Foundation`'s Date-heavy APIs beyond
`Date`/`UUID`, and no dependency on any Apple UI framework. It is pure value
types (`struct`/`enum`), which makes it trivially unit-testable and
deterministic (no hidden global state; all functions take the full event
history as input and return derived state).

## Why event sourcing for the match

Section 10 of the product spec requires that undo/edit never manipulates
counters directly, and that score+stats can always be rebuilt from history.
Consequently the only mutable, persisted fact about "what happened in a
match" is an **ordered array of `PointRecord`**. Everything else — game
score, set score, current server, break/set/match point flags, all
statistics — is a pure function of:

```
(MatchSetup, [PointRecord]) -> MatchState
```

`MatchSetup` carries: format, who serves first, starting score (for a seeded
mid-match start), and player/team assignment. `MatchState` is fully
recomputed by `ScoringEngine.replay(setup:points:)` every time the point
array changes (append, delete-in-place, edit-in-place). This is the single
mechanism behind undo (drop last point + replay), edit (mutate one point +
replay) and crash-safe persistence (persist the array, recompute state on
load — state itself never needs to be stored).

Cost: replay is O(n) in the number of points played so far (a few hundred at
most per match) — negligible on-device.

## Server correction

Server-for-a-given-point is *primarily* derived by replaying standard
rotation rules from the match's start-of-match anchor. To satisfy "the user
must be able to correct the server if reality diverges from the recorded
state" without discarding history, `MatchSetup`/`MatchState` carries a sparse
list of `ServerAnchor` corrections: `(effectiveFromPointIndex, server,
serverPlayer)`. The replay engine picks the *latest anchor at or before* the
point being evaluated and applies normal rotation rules relative to that
anchor going forward. This keeps correction O(1) to record and does not
require rewriting prior points.

## Match lifecycle as data

`MatchLifecycleState` is an explicit enum (`draft`, `inProgress`, `paused`,
`completed`, `retired(side, at: pointIndex)`, `walkover(winner: Side)`). It is
stored alongside the point array, never derived from it (a paused match has
the same point history as if it were still in progress). Transitions are
validated by `MatchLifecycle` (e.g. you cannot resume a `completed` match).
Retirement/walkover never fabricate points; they just stop future scoring and
record the terminal fact.

## Statistics

`Packages/RallyScopeCore/Sources/RallyScopeCore/Stats/StatsEngine.swift`
folds over `[PointRecord]` once to produce a `MatchStatistics` value per
side/player. Because every point already encodes serve number, outcome kind,
and the specific player who produced the outcome, stats never double-count:
a point contributes to exactly one "won by" bucket and, if it has a detail,
exactly one outcome-kind bucket for exactly one player.

Pressure stats (break/set/match point) are computed by re-deriving, *before*
each point is applied, whether the pre-point score was a break/set/match
point opportunity for either side — this reuses the same score engine, so
there is no separate "pressure rules" implementation to drift out of sync.

## Persistence (iOS app layer, built once Xcode is available)

SwiftData `@Model` types are thin wrappers that store: `Player`, `MatchSetup`
(format + participants + who-serves-first + optional seed score), the
`[PointRecord]` array (as a `Codable` blob or child models — decided when the
app target exists), and `MatchLifecycleState`. The app target derives
`MatchState`/`MatchStatistics` on demand via `RallyScopeCore` — SwiftData
never stores derived score or stats.

## External dependencies

**Zero third-party dependencies in the shipped app or `RallyScopeCore`**,
matching the strong preference in the spec.

One dev-time-only tool is used to generate the Xcode project itself:
**XcodeGen** (`yonaskolb/XcodeGen`, MIT, installed via Homebrew), which
turns `App/project.yml` into `App/RallyScope.xcodeproj`. Justification: (1)
real value — hand-writing `project.pbxproj` is notoriously easy to corrupt
with a single syntax slip, and there is no official Apple CLI to scaffold a
new Xcode project; (2) no reasonable native alternative; (3) actively
maintained and widely used across the iOS community; (4) it contributes
nothing to the compiled app — it runs once at project-generation time and
its output (the `.xcodeproj`) is what actually gets built and is committed
to the repo, so opening/building the project never requires XcodeGen to be
installed. Any further dependency must be justified here the same way
before being added.

## Extensibility boundaries (not implemented, but not precluded)

- watchOS/iPadOS: consume `RallyScopeCore` directly; only the presentation
  layer changes.
- Cloud sync: `PointRecord`/`MatchSetup` are `Codable`, which is sufficient
  groundwork without building any sync code now.
