# RallyScope — Product Spec (MVP)

Status: authoritative source of truth for MVP scope. Product decisions here are
final; do not re-litigate them without an explicit user request. This file
records *what* to build; `architecture.md` records *how*.

## 1. Concept

RallyScope is a local, offline, iPhone-only iOS app for scoring and tracking
detailed statistics of tennis matches in real time. No login, no cloud, no
social features, no subscriptions.

Primary user: someone sitting courtside with the phone next to them, entering
each point with minimal attention diverted from the match. Four personas share
the same flow: a player scoring their own match, a coach tracking a student,
a spectator, or someone recording a match between two third parties.

## 2. Non-goals (this MVP)

Accounts, cloud sync, social, ranking, head-to-head history, historical
trends, pre-match goals, analytics/telemetry, camera/vision tracking, Apple
Watch, iPad-specific UI, notifications, backend, in-app AI. These must not be
*precluded* by the architecture, but none are implemented now.

## 3. Platforms & constraints

- iPhone only, portrait primary orientation.
- UI language: Spanish.
- Swift + SwiftUI (+ SwiftData if it fits cleanly).
- 100% local storage, zero backend, zero login, zero paid APIs.
- **Zero network calls at runtime.** Internet is only usable during
  development (fetching docs, dependencies).
- External dependencies: none by default. Any addition must be justified
  in writing in `architecture.md` against: real value, no reasonable native
  alternative, maintained/trustworthy, documented reason.

## 4. Players

Fields (MVP only, nothing more): `id`, `name`, `handedness` (right/left),
`isMe` (bool). Players are created, edited, and selected quickly from a
local list. Any player can be flagged `isMe`.

Doubles: Team A and Team B each have two players. Scoring belongs to the
*team*, not the individual — but terminal stat events (ace, winner, forced
error, unforced error, double fault) can optionally be attributed to one of
the two players on that team. Service order/rotation among the four players
must be tracked correctly.

## 5. Matches

Supports singles and doubles. Match creation: pick players/teams, pick who
serves first, configure format, start at 0-0 **or** seed a valid in-progress
score.

Two recording modes:
- **Score-only**: record only which side won each point.
- **Statistical**: after recording the point winner, optionally add serve
  number, terminal outcome, and shot detail — all skippable.

## 6. Scoring engine (see `scoring-rules.md` for full detail)

Pure Swift domain module, no SwiftUI/UIKit dependency, unit-testable in
isolation, so it can later back watchOS/iPadOS without rewriting rules.
Must support: best-of-3, best-of-5, single set, standard sets to 6, tiebreak
to 7, super tiebreak to 10 (as a final-set replacement), no-ad scoring, short
sets, fully custom formats, win-by-two where applicable, deuce/advantage,
correct automatic server rotation (singles + doubles + tiebreak), set/match
points, break points, and manual server correction.

## 7. Match lifecycle

Explicit states: `draft`, `inProgress`, `paused`, `completed`, `retired`,
`walkover`. Pausing is resumable. Retirement records who retired and keeps
all prior score/stats. Walkover records a result without inventing points.
No state transition may destroy previously recorded data.

## 8. Point recording

Primary interaction: two large "X gana el punto" controls, optimized for
speed and peripheral-vision use. After selecting the winner, the point can be
saved immediately as "sin clasificar", or classified with one mutually
exclusive terminal outcome:

- Ace
- Winner
- Forced error ("Error forzado")
- Unforced error
- Double fault

The model must separately capture *who won the point* and *who produced the
event* (the hitter for ace/winner; the erring/faulting player for
error/double-fault) so stats derive without double counting.

## 9. Serve tracking

Each point records first or second serve. UX: default state is "1er saque";
a quick "Falla 1°" action moves to second serve; a second fault is an
automatic double fault awarding the point to the returner. Ace records
whether it was on first or second serve. This data must persist to compute
first-serve %, points won on 1st serve, points won on 2nd serve — even though
"first serve fault" itself is never a terminal outcome shown to the user.

## 10. Terminal shot (optional)

Optional detail per point: drive, revés (backhand), drive invertido
(two-handed/inverted drive), volea (volley), smash, saque (serve), devolución
(return), otro. No error direction (net/long/wide) in this MVP. No shot-by-
shot rally tracking. Always skippable.

## 11. Undo & edit

Undo of the last point must be extremely accessible. Full point history with
the ability to correct any past point. Undo/edit must never manipulate
counters directly — the match is a sequence of persisted point events; score
and stats are *derived* by replaying that sequence. The system must be able
to fully reconstruct score and stats from the event history alone.

## 12. Live statistics (minimum set)

Aces, double faults, winners, forced errors, unforced errors, total points
won, break points generated/converted/saved, games, sets, points won on
serve, points won on return, first-serve %, points won on 1st serve, points
won on 2nd serve. Pressure stats derived from point history: break points,
set points, match points, tiebreak points, deuce/advantage where useful.
Never invent a metric the recorded data can't actually support.

## 13. Final summary

High visual priority screen, broadcast-stats inspired: two symmetric numeric
columns (Player/Team A, Player/Team B) around a central metric label column.
Must read instantly which side was better per dimension. Sport-elegant
identity — not a generic SaaS dashboard, no "AI purple gradient", no card
overload, no gratuitous charts.

## 14. Export & share

1. Full match JSON export.
2. CSV of stats/results.
3. Locally-rendered PNG share card of the final summary, opened via the
   native iOS share sheet (so it can be sent over WhatsApp *if installed*,
   with no WhatsApp SDK or direct integration).

## 15. UX priorities

Court-side, phone-beside-you use: big touch targets, glanceable at a
distance, minimal decisions per point, advanced stats always skippable,
subtle haptic feedback, no default sounds, protection against accidental
taps, obvious undo, visible server state, visible first/second serve, score
that cannot be misread. Gestures are always a shortcut, never the only way to
perform a critical action. Accessibility: Dynamic Type, VoiceOver labels,
contrast, adequate touch targets, never color-only semantics.

## 16. Color identity

Team/Player A and B need consistent, distinguishable visual identity for the
duration of a match, without relying on red/green as the only signal, without
looking childish or like generic AI-generated UI.

## 17. Definition of Done

See `testing.md` and `progress.md`. Non-negotiable: evidence over claims. A
requirement is not "done" without an executed check demonstrating it.
