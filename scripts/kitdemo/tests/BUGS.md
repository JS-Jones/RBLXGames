# Kit bugs found by the QA tests (scripts/kitdemo/tests)

Tested on slot 5, place version 11 (`python3 scripts/luau_test.py scripts/kitdemo --slot 5 --version 11 scripts/kitdemo/tests/*.luau`).
Result: 62 passed, 3 failed. Each failure below is a kit bug, not a test bug. Priority order.

## 1. MAJOR: the capped round payout's coin lines don't add up to the total (Kit.Server.Currency)
- **Test:** `30_currency.luau :: payout (pure): the maxPerRound cap keeps lines summing to the total`
- **Expected:** `Currency.payout({ score = 5000, rank = 1 })` with `maxPerRound = 500` returns lines that sum to `total` (500),
  so the Results screen's line-by-line count-up ends on the number that was actually paid.
- **Actual:** lines `Score=1000, Winner=25` (sum 1025) with `total = 500`. The UI shows +1000 and +25, then credits 500.
- **Where:** `lib/Kit/Server/Currency.luau:61` (`return lines, math.min(sub, S.maxPerRound)`). The cap is applied to the total only.
- **Suggested fix:** when `sub > maxPerRound`, trim the lines so they sum to the cap (for example reduce the last lines,
  or append a negative `{ key = "Cap", amount = maxPerRound - sub }` line plus a `Content.CoinLines.Cap` word).
  Any high-scoring game hits this: in the demo it takes 2,500+ points in a round.

## 2. MINOR: `Lives.lose` with an invalid amount burns the event id (Kit.Server.Lives)
- **Test:** `20_lives.luau :: a rejected lose (bad amount) doesn't burn its event id`
- **Expected:** `Lives.lose(h, "hit:1", 0/0)` is rejected and changes nothing, so a later valid `Lives.lose(h, "hit:1")` counts.
- **Actual:** the first, rejected call records `hit:1` as seen. The valid retry returns false and the player keeps 3 lives.
- **Where:** `lib/Kit/Server/Lives.luau:80` (`s[eventId] = true`) runs before the amount check at line 82.
- **Suggested fix:** validate `amount` first, then record the event id.

## 3. MINOR: `Format.short` doesn't match its header (Kit.UI.Format, owner ui-engineer)
- **Test:** `90_ui_format.luau :: Format.short matches its header example (1250 -> 1.2K)`
- **Expected (header line 7):** `1250 -> "1.2K"`.
- **Actual:** `"1,250"`. The code only abbreviates from 10,000 (`lib/Kit/UI/Format.luau:168`, `elseif a >= 1e4`).
- **Suggested fix:** either change the threshold to `1e3`, or fix the header example (for example `12500 -> "12.5K"`).
  The 10K threshold is arguably the better UI choice. If the header changes, update this test to match.

## Notes (not failing, worth a look)
- A player who leaves mid-round stays in `Results.ranking`, the round board and the podium with their score (they
  aren't paid). That's probably intended, but a winner who has left still gets the podium spot and the `winner` field.
- `Shop.useAbility` checks `Rounds.inRound(h)`, which is true for OUT players, so an OUT player can spend their ability
  cooldown. It's harmless in the demo (OUT players have no targets), but games whose abilities affect others should
  also check `Lives.isOut`.
