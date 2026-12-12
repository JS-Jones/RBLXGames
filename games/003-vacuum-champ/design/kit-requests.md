# Kit requests: game 003

1. **Rounds: a `teamWin` end reason** passed to `Rounds.endNow` (GDD: three knockdowns end the round early as a team win). The gameplay-engineer checks whether Kit v2's `Rounds.endNow` already accepts a custom reason. If it doesn't, handle it in the game layer for now and promote it to the kit later.

## Status (gameplay-engineer, Phase 3)
1. **teamWin: closed, no kit change.** `Rounds.endNow(reason)` keeps any string; `onEnd`, `hooks.onRoundEnd(ranking, reason)`
   and the Results payload all carry `"teamWin"`. Only the kit Results UI needs a label for unknown reasons (`Content.Kit`).
2. **Leaderstats names (open):** `Handles.setStatOrder` only allows Score / Lives / Best / Coins. Ask: a display name for Coins
   ("Popcorn") and custom game stats ("Wins"). Game fallback: "Coins" shows; Wins is on the overhead record tag.
3. **Currency `minScore` + `mult(h)` lines (open):** minimum payout only when score >= N, and pass/boost multipliers as payout
   lines. Game fallback: contract §1.4 (`Scoring.payoutExtra`, a `payoutExtra` GameEvent the Results card appends).

## From the advisor's contract review (#1, design/advice.md)
- **Robux, `lib/Kit/Server/Robux.luau:286-293`:** a product grant that returns false gets retried forever while the player has already paid. The kit should document this. Better, it should support a "credit" fallback so a grant that can't be applied right now banks a credit.
- **Offers:** a bundle's `grant` overrides `amount`, so the currency in the bundle is silently lost. Either apply both, or document it and assert on it.
- **Rounds "wins":** this counts the round's top scorer. Games with a team-win or survival record need a separate stat; document it.
- **UI Results:** add `Results.addLines(lines)` so a game's extra payout lines (min score, multipliers) show on the results card instead of as toasts. (ui-engineer, 4A)

## v2 (shooter)
- **Shop:** a `weapon` kind (buy, own, equip a gun Tool). The game handles it in its own layer until the kit adds it.
- **Currency:** live payout only (`rate = 0`, no end-of-round conversion).

## v2 status (gameplay-engineer, contract v2)
- **Shop `weapon` kind: open.** Game layer `Game/Guns` (in-order ladder, Tool items) per contract §7.
- **Currency live payout: closed, no kit change.** `perPoint 0` + `Currency.credit` from the game's 4 Hz flush.
- **Leaderstat display names (K2): still open** ("Coins" → "Cash", "Score" → "Damage").
- `Events` with `order = {}` runs paid FEVER only (checked: an empty order has no schedule).
- **Shop bug (advisor #2 item 8):** `lib/Kit/Server/Shop.luau:148`: `onEquip` replaces the default look for every kind, so equipping a skin makes trails vanish. Fix in the kit: forward non-skin kinds to `Shop.defaultLook`. Game 003 works around it in its own layer.
