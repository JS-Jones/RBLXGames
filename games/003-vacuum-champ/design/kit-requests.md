# Kit requests: game 003

1. **Rounds: a `teamWin` end reason** passed to `Rounds.endNow` (GDD: three knockdowns end the round early as a team win). The gameplay-engineer checks whether Kit v2's `Rounds.endNow` already accepts a custom reason. If it doesn't, handle it in the game layer for now and promote it to the kit later.

## Status (gameplay-engineer, Phase 3)
1. **teamWin: closed, no kit change.** `Rounds.endNow(reason)` keeps any string; `onEnd`, `hooks.onRoundEnd(ranking, reason)`
   and the Results payload all carry `"teamWin"`. Only the kit Results UI needs a label for unknown reasons (`Content.Kit`).
2. **Leaderstats names (open):** `Handles.setStatOrder` only allows Score / Lives / Best / Coins. Ask: a display name for Coins
   ("Popcorn") and custom game stats ("Wins"). Game fallback: "Coins" shows; Wins is on the overhead record tag.
3. **Currency `minScore` + `mult(h)` lines (open):** minimum payout only when score >= N, and pass/boost multipliers as payout
   lines. Game fallback: contract §1.4 (`Scoring.payoutExtra`, a `payoutExtra` GameEvent the Results card appends).
