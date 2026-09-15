# RallyScope — Scoring Rules & Format Model

This is the normative spec for `RallyScopeCore`'s scoring engine. Any test
in `RallyScopeCoreTests` that contradicts this file is wrong (fix the test),
unless this file itself is found to encode an incorrect tennis rule (fix
this file, then the test, then the code).

## 1. Format model

```swift
struct SetFormat {
    var gamesToWin: Int          // usually 6, 4 for short sets
    var winByTwoGames: Bool      // true for normal sets
    var tiebreakAtGamesApiece: Int?  // e.g. 6 -> tiebreak at 6-6; nil -> advantage set (play until 2-game lead)
    var tiebreakPoints: Int      // 7 normal, 10 super tiebreak
    var tiebreakWinByTwo: Bool   // true in all standard variants
}

enum FinalSetRule {
    case sameAsRegular
    case customSet(SetFormat)          // e.g. short deciding set, or full advantage set
    case superTiebreakOnly(points: Int) // final set replaced entirely by one tiebreak game (common: 10)
}

struct MatchFormat {
    var setsToWinMatch: Int      // 1 = single set, 2 = best-of-3, 3 = best-of-5
    var regularSet: SetFormat
    var finalSet: FinalSetRule
    var noAdScoring: Bool        // sudden-death point at deuce instead of advantage
}
```

Presets (all expressible via the struct above, no special-cased code paths):

| Preset | setsToWinMatch | regularSet | finalSet | noAd |
|---|---|---|---|---|
| Best of 3 | 2 | 6, WB2, TB@6→7 | sameAsRegular | false |
| Best of 5 | 3 | 6, WB2, TB@6→7 | sameAsRegular | false |
| Single set | 1 | 6, WB2, TB@6→7 | n/a | false |
| Best of 3, super-TB final | 2 | 6, WB2, TB@6→7 | superTiebreakOnly(10) | false |
| No-ad best of 3 | 2 | 6, WB2, TB@6→7 | sameAsRegular | true |
| Short sets (fast4-style) | 2 | 4, WB2, TB@3→7 | sameAsRegular | true |
| Custom | user-defined | user-defined | user-defined | user-defined |

## 2. Game scoring

Point sequence within a standard game: 0, 15, 30, 40, then:
- **Ad scoring** (`noAdScoring == false`): at 40-40 (deuce), the next point
  winner has "advantage"; if they win the following point too, they win the
  game; if they lose it, score returns to deuce. This can repeat indefinitely
  (win-by-two is implicit in ad scoring).
- **No-ad scoring** (`noAdScoring == true`): at 40-40, the next point is
  sudden death — its winner takes the game. No advantage state exists.
- Below deuce, first to `4` points (`0/15/30/40` → game) **and** at least 2
  clear points wins the game (e.g. 40-15 → next point for the leader wins,
  since 4-1 already clears by 2; but 40-30 → next point for leader wins the
  game at 4-2 which is also clear — the "win by 2" constraint only actually
  bites once both sides have reached 3 points (40), which is exactly the
  deuce case above). So: game ends the instant a side reaches ≥4 points with
  a lead of ≥2, except no-ad games end at the first point that gives either
  side a lead once both are at 3.

## 3. Tiebreak scoring

Triggered when both sides reach `tiebreakAtGamesApiece` games in a set whose
format defines one (e.g. 6-6 for a normal set). Points are counted
numerically (0, 1, 2, ...). Winner is first to reach `tiebreakPoints` with a
lead of ≥2 if `tiebreakWinByTwo`, else first to reach `tiebreakPoints`
outright. The tiebreak's game counts as a single game toward the set score
(e.g. winning a 7-6 tiebreak makes the set score 7-6).

**Super tiebreak as final set** (`FinalSetRule.superTiebreakOnly`): instead
of playing games, the deciding set is a single tiebreak to `points` (commonly
10), win by 2. It is recorded as one "set" in the match (e.g. final set score
"10-7"), not as a games-based set.

## 4. Set scoring

First to `gamesToWin` games with a lead of ≥2 wins the set, *unless* the
tiebreak trigger fires first (both reach `tiebreakAtGamesApiece`, e.g. 6-6),
in which case the tiebreak game decides the set (winner gets
`gamesToWin + 1` games, e.g. 7-6). If `tiebreakAtGamesApiece` is `nil`, the
set has no tiebreak and continues until one side leads by 2 games (advantage
set) — this must not infinite-loop in tests; tests use a bounded scripted
sequence.

## 5. Match scoring

First side to win `setsToWinMatch` sets wins the match. The set being played
when that threshold is not yet reached uses `regularSet`; the *last possible
set of the match* (e.g. 3rd set of a best-of-3, 5th of a best-of-5) uses
`finalSet` instead, whatever that resolves to (`sameAsRegular`,
`customSet`, or `superTiebreakOnly`).

## 6. Service rotation — singles

Server alternates every game, including tiebreak *games* as a whole (i.e.
whoever's turn it was to serve the next game serves the first point of the
tiebreak). Within a tiebreak: the player who serves point 1 serves only that
one point; thereafter service alternates every **2** points
(1-2-2-2-2-...), switching ends periodically (ends don't matter for this
domain model). At the end of the tiebreak, the player who did **not** serve
its first point serves the first game of the next set (service continues its
overall alternation as if the tiebreak had been one game).

## 7. Service rotation — doubles

Each team designates a fixed serving order between its two players for the
*entire match* at match setup (Player 1 of Team A serves the team's first
service game, Player 2 of Team A serves the team's second service game, and
so on alternating within the team every time it's that team's turn to
serve). Teams alternate service game-by-game as in singles (Team A serves
game 1, Team B serves game 2, Team A serves game 3, ...), and within each
team the two players alternate whose turn it is *each time that team serves*.

Tiebreak in doubles: point-server rotation is still 1-2-2-2..., but the
*individual player* serving rotates across all four players in serving-order
sequence (continuing the match's established A1→B1→A2→B2 rotation, i.e. the
sequence of *individuals* who serve is unaffected by team boundaries — it is
simply "whoever's turn is next in the fixed 4-player serving order", each
serving the appropriate number of consecutive points per the 1-2-2 pattern).

## 8. Manual server correction

The recorded server for point *N* is normally derived by replaying rotation
rules from match start. The app may record a `ServerAnchor` correction
(effective from a given point index onward) when the user indicates the
tracked server doesn't match reality. Rotation after a correction continues
normally, anchored at the corrected point. See `architecture.md`.

## 9. Point-level data model

Every played point records:
- `winner`: which side won the point (ground truth, always present).
- `serveNumber`: `.first` or `.second`.
- `isDoubleFault`: bool (implies `serveNumber == .second`, `winner` =
  returner's side).
- optional `PointDetail`: `outcome` (ace / winner / forcedError /
  unforcedError / doubleFault — mutually exclusive) + `byPlayer` (who hit the
  ace/winner, or who committed the error/fault) + optional `shot`.

Validity rule enforced by the engine: for `ace`/`winner`, `byPlayer`'s side
must equal `winner`; for `forcedError`/`unforcedError`/`doubleFault`,
`byPlayer`'s side must be the side that *lost* the point. This is what lets
statistics avoid double counting: each point contributes to at most one
outcome-kind bucket for exactly one player.

## 10. Break/set/match point detection

Computed by asking, for the score *before* a given point is played: "if
[side] wins the next point, do they win the game/set/match?" This is derived
via the same score engine (simulate the hypothetical point for each side),
never hand-rolled per screen.

- **Break point**: true for the returning side if winning the next point
  would win them the game *and* they are not the server.
- **Set point**: true for a side if winning the next point would win them
  the set.
- **Match point**: true for a side if winning the next point would win them
  the match.
- **Tiebreak point**: any point played while the game in progress is a
  tiebreak (super tiebreak included).

## 11. Statistics derivable from the point log

Per side/player, folding over `[PointRecord]`:
aces, double faults, winners, forced errors, unforced errors, total points
won, first-serve % (first-serve points attempted where the point was not a
second-serve/double-fault, divided by total service points), points won on
1st serve, points won on 2nd serve, points won on serve, points won on
return, break points generated/converted/saved, games won, sets won, and
tallies of how many points in the log were break/set/match/tiebreak points
(and, for each, whether the side facing the opportunity converted or saved
it). No metric is computed that the point log cannot support (e.g. no shot
placement stats, since direction of error is out of scope).
