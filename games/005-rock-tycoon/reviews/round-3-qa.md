# Round 3 QA: Rock Tycoon full M2 build (Saved v46, slot 3)

## Test results (all run on v46)
**Full suite** (the 13 files that existed at the start, after the two stale-test updates):
`luau_test.py 005-rock-tycoon --version 46 --per-file --jobs 3 tests/*.luau` gave **RESULT: 54 passed, 2 failed (13 files)**.
- FAIL `11_ge_board_rows` (whole file): it hit the 300 s task limit at row 16, and did so again when run alone. Rows 3-15 were all clean: outs 0, settles 0, p95 ≤ 12.8 s, maxEvents ≤ 96.
- FAIL `22_ge_m2` (whole file): it hit the 300 s task limit during its 8th test (events). Its first 7 tests passed. The last 4 tests (events, shop, robux, report) **passed** when run on their own (a scratch copy, 4/4).
- Everything else passed: golden, layout, the bins and aim floors (stage-6 verify ratio 1.14 ≥ 1.1), core, session (Cave 19.6 / 23.5 / 40.9 min for the model, careless and worst bots, 0 nets), trails, the world (2,808 parts at build), HUD **0 layout problems on every device**, solidity (full r16 b15 with every element: 0 problems, 0 deep), exploits and pacing.

**Stale tests updated:**
- `80_qa_pacing`: the Cave band is now 18-30 min. It measured 19.56 and passed.
- `75_qa_exploits`: the money check is now `balance == lifetime + non-drop credits`. Every `Kit.Currency.credit` with a reason other than "drop" (Goals, Daily, Offers) is tallied. Passed.

**New round-3 files** (every one run on v46, 17 tests):
| File | Result | What it covers |
|---|---|---|
| `82_qa_m2_world` | 3/3 | All 53 stage 3-6 pads spawn on ground with nothing in the way, buy, disappear and build their thing: gates 4-8, 4 elementals + feeder, Cliff Belt + chute, altar, area gates open. Board r16 / b15 / x3 / 8 types; pack 70, pick 6, tank 150, platform 200. Full build 3,165 parts, all anchored. 72 cave/magma/diamond veins match Config. Mining needs an open area ("closed") and the right pickaxe ("tier"). Veins shrink and the arch counts follow. A stump refuses. A rejoin keeps every count (finite, saved). |
| `84_qa_m2_systems` | 2/2 | Elementals: water, fire, lightning and void each make 10 balls in 20 s at their Config value, with no rocks. Gates multiply them, they reach the platform, and the safety net stays off. Rebirth end to end: refused below $1T, refused mid-pour, the step only opens the card, never calls the can't-afford offer, ×2 pays **exactly** double on the same seed. Data, runtime and world all reset (altar, elementals, Cliff Belt, tank, furnace and gates gone; area gates closed; pad models = the opening's visible pads; every vein model full). Saved across a rejoin. |
| `85_qa_m2_late` | 5/5 | 3 full-board server drops: the sum of rep pay = slam total = credit for each drop. Seen: 7 portal, 19 vortex, 1 cup, 38 comet, 29 split children. The event schedule runs on its own (RichRocks → DoubleSmelt → GoldHour, cyclic). FEVER ends. Cliff Belt pours add no hype. Goals: all 6 tracks claim once at their step with reward = max($10, k × avg); the info row refuses. Daily claims once per day; a quest pays once. Total and Rebirths boards update. Safety net: off with a producer or a rock in the pack, fires once in the true dead end, cooldown holds. Every `Content.*` key the source uses exists (121 grep hits + the toast keys + ShopItems). |
| `86_qa_m2_money` | 6/6 | Shop: buy, no double buy, equip; the trail byte is on the wire; skins; pass-only items refused; owned after rejoin. Robux: all 12 keys return "soon" and nothing is prompted; the catalog has 6 passes and 6 products, all id 0. Stub receipts: every product granted exactly once per PurchaseId (the Daily Deal +50% is honoured; RichRocks +600 s once; the Starter Bundle gives copper + x2). Passes, granted twice, take effect once: pack ×2, smelt ÷2, swing ×0.7, items, AutoCarry belt, passMult 2.2. Can't-afford: a step never asks; the click path runs `new`, then `busy` in a fall, then `nopack` (ids 0), then `affordable`. Beacon: 5 per minute, the window reopens after 60 s, control characters stripped, per-player limits. |
| `88_qa_longrun` | **0/1** | The model bot to Rebirth in a single task (182-188 s wall): **Rebirth at 98.0 min, below the band.** See the pacing table and M-1. |

**Totals this round: 70 passed, 3 failed.** The failures are the 2 GE file timeouts and the 88 pacing band.
Not runnable headlessly (code review only): the client's "SOON" label (`Kit.UI.Robux.price()` returns `Robux.Soon` for id ≤ 0), BuyPrompt `PromptTriggered`, and Shop `onEquip` setting the `BallTrail` / `PickSkin` attributes (the kit only runs it for real players with a character).

## Pacing (v46, real sim, fake Clock, Goals claimed after every pour, Daily streak day 1)
Times are minutes from spawn. Rebirth = $1T in hand with the Elemental Altar owned (lifetime is sampled every clock step).
| Bot | $1K | $1M | $1B | $1T | **Rebirth** | Quarry / Cave / Magma / Diamond / Altar | Gaps median / longest | Nets | Goals paid by Rebirth |
|---|---|---|---|---|---|---|---|---|---|
| Band (GDD §2) | 4-6 | 25-38 | 60-80 | 110-135 | **110-140** | (model 3 / 26 / 47 / 75 / 102) | ≤ 100 s / ≤ 390 s | 0 | (model ~$226B per run) |
| model, aims | 4.4 | 26.2 | **52.1** | **97.3** | **98.0** | 2.4 / 18.9 / 35.9 / 63.3 / 85.8 | 21 s / 365 s | 0 | **$487B** |
| model, no aim | 6.3 | 30.6 | 65.2 | **104.6** | **104.6** | 3.9 / 23.2 / 39.9 / 71.7 / 98.0 | 21 s / 365 s | 0 | $327B |
| careless (seed 3) | 6.9 | 32.7 | 70.8 | 112.2 | 113.7 (≥ 105 ✓) | 4.5 / 26.0 / 46.6 / 77.3 / 103.6 | 23 s / 365 s | 0 | $159B |
| worst-order | 6.8 | 42.4 | 100.4 | 144.9 | 145.3 (≤ 165 ✓) | 4.5 / 35.3 / 60.9 / 109.1 / 135.0 | 26 s / 705 s | 0 | $530B |
| run 2 (R1, ×2, cost $3T) | 3.3 | 16.3 | 36.1 | 63.1 | 63.9 (60-90 ✓) | 1.3 / 12.5 / 24.6 / 44.0 / 55.9 | 6 s / 352 s | 0 | $714B |

Key pads for the model with aim: autobelt at 51.7, water at 85.7, gate8 at 98.5; all 81 pads were owned by 98.5. The model's deficit against the economy model grows every stage: −7, −11, −12, −16 and −16 min at Cave, Magma, Diamond, Altar and Rebirth.
Rocks used by the end of each run (an upper bound on "by the next gate"; band 50-70%):

| Bot | Edge | Quarry | Cave | Magma | Diamond |
|---|---|---|---|---|---|
| Model | 5/45 | 106/408 (26%) | 146/448 (33%) | 540/888 (61%) | **720/720** |
| Worst-order | 20/45 | 226/408 (55%) | 232/448 (52%) | 835/888 | 720/720 |

## Issues (prioritised)
### BLOCKER
None. No softlock, no lost value, no trusted client input and no unhandled server error turned up in any test or bot run (0 `Ctx.errors`, 0 safety nets in 5 full runs).

### MAJOR
- **M-1, game-designer: the model reaches Rebirth at 98.0 min, under the Producer's 100-min retune trigger** (decisions.md 2026-12-18).
  - Measured: $1B at 52.1 (band 60-80) and $1T at 97.3 (band 110-135). Even the unaimed model, the economy.py bot, rebirths at 104.6.
  - Causes the data points to: (a) aiming, ×1.2-1.47 through stage 5 (the no-aim run is 6.6 min slower); (b) **Goals paid $487B before Rebirth**, about half the $1T and 2× the model's $226B. The k × avg tracks (bestdrop up to $100 × 10^12, pads, areas 2.5×) scale with the stage-6 average drop. (c) Stage 6 takes only 12.2 min (Altar 85.8 → Rebirth 98.0).
  - Repro: `luau_test.py 005-rock-tycoon --version 46 tests/88_qa_longrun.luau` (prints LONGRUN / CHECKPOINT JSON).
  - Fix: re-run economy.py with the aimed multiplier and the measured Goals payout. Then either raise the stage 4-6 prices about 15-20% or cap the Goal reward (for example, bestdrop k 1 → 0.25, or a ceiling as a fraction of the next pad's price). Re-check with tests/88 for model 110-140, careless ≥ 105, worst ≤ 165, run 2 60-90.
- **M-2, game-designer: finite rocks are still not felt in stages 2-3.**
  - Over a whole run the model uses only 26% of Quarry rocks and 33% of Cave rocks (band 50-70% by the next gate), because it moves on to the more valuable tier as soon as it opens. Diamond goes the other way: it is mined out completely (720/720) in every run, so the cap only bites at stage 5-6, where the producers carry you.
  - Tension: the worst-order bot needs 55% / 52% of those rocks to stay at 0 nets, so a straight cut risks the softlock proof.
  - Fix: either accept this formally (Producer decision) or make old-tier rocks stay useful (for example, keep the Quarry/Cave the cheapest source for a stage-4+ quest or pad). Re-measure with tests/88, which prints `rocks` per area.
- **M-3, gameplay-engineer: two GE test files exceed the 300 s task limit**, so the full suite can't go green.
  - `tests/11_ge_board_rows.luau:8`: 14 × 500 sims, timed out at row 16, solo too.
  - `tests/22_ge_m2.luau`: the sim test plus 11 more tests, timed out in "events".
  - Repro: the full-suite command above.
  - Fix: split 11 into rows 3-9 and rows 10-16, and split 22 into two files (sim/beacon/prompt/rebirth, then the rest). Both halves of 22 are known to pass.

### MINOR
- **m-1, gameplay-engineer: `Rebirth.luau:30` / `:75`.** After a rebirth the **Auto Carry pass** holder's Cliff Belt is back but AUTO is OFF (`g.autoDrop = false`). The pass promises "the Cliff Belt works from the start".
  - Repro: tests/86 "every pass", which prints `autobelt true, AUTO false`.
  - Fix: in `Rebirth.after`, call `AutoDrop.set(P, true)` when `KitPass_AutoCarry` is owned, as `passGranted` does.
- **m-2, gameplay-engineer: `Goals.luau:25`.** The next-goal line only says REBIRTH when **no** pad is left. With $1T in hand and gate8 ($1.2T), vortex or another pad unbought, it says "save for GATE 8", although the Rebirth bar shows READY and the rebirth spends all your Cash.
  - Fix: return `kind = "rebirth"` once the balance is at least the cost and area5 is owned.
- **m-3, gameplay-engineer: `Session.luau:85/168`.** `note()` records `lifetimeAt` only after a manual pour. Once the Cliff Belt is on, the bot stops pouring by hand, so `$1B` / `$1T` are reported late. The unaimed model's $1B showed 98.4 min in Session against 65.2 min when sampled every step.
  - Fix: call `note()` from `spend()` too. tests/88 already samples every step.
- **m-4, game-designer: `Pads.luau:172`.** The Cliff Belt starts ON when bought, and from then on the platform is drained every 4 s, unaimed. The model bot never hand-pours again after minute ~52 of 98, so the owner's "satisfying drop" becomes a background event for the second half of the run.
  - Fix: decide on purpose whether it should start OFF, or have the AUTO chute pay less than an aimed hand pour. Today the aim bonus is lost silently.
- **m-5, world-builder: contract §8 budget.** The full build (81 pads + altar) is **3,165 parts**, over the contract's ≤ 3,000 at full build. It is well under the 6,000 hard cap and anchored.
  - Fix: trim about 200 parts or update the contract budget.
- **m-6, carried over (Producer): manual checks still needed.** BuyPrompt `PromptTriggered`, the client "SOON" price label, and the `BallTrail` / `PickSkin` attributes all need one live check each. They can't be fired headlessly (code paths reviewed).

## Play-through review (late game, as a player)
- **Join → … → stage 6 → Rebirth → run 2**: no softlock in any bot. The safety net fired 0 times in 5 full runs, and fired once in the constructed dead end. The Rebirth card only opens on a step or prompt; the confirm is the only path; it is refused mid-pour or mid-fall. After the rebirth the world, veins and pads reset cleanly. Run 2 rebirths again at 63.9 min.
- **Exploits**: every remote is validated and rate-limited (75, 86). Pour toggle spam keeps every ball. Rebirth can't be triggered by a step or by stepping on a pad. Receipts and passes are idempotent. The beacon is limited per player. No client value reaches the server.
- **Mobile**: AUTO, MINE and DROP are HUD buttons. HudLayout reports 0 overlaps on phone, small phone, tablet, laptop and desktop.
- **Onboarding gaps (late)**: see m-2 (the next-goal line hides Rebirth) and m-4 (AUTO takes over the drop). The intro guide doesn't repeat after a rebirth (by design: `tutorial.done` is kept).
- **The twist**: finite rocks shape stages 4-6 (diamond is fully mined out) but not stages 2-3 (see M-2).

## Audio (review-checklist)
- Every planned sound has a non-zero ID (tests/50: no silent SFX).
- These are triggered in the client: Mine, MineCrit, RockBreak, BackpackFull, TankLoad, Smelt, Gate, PadBuy, AreaUnlock, Rebirth, Elem×4, FeverStart, AbilityActivate and Deny. RichRocks, DoubleSmelt and GoldHour play through `Events.luau:165` (`Audio.play(kind)`). BeltHum is a looped sound at 0.12 (`Belt.luau:138`).
- Music: there is one Main loop at 0.35 (`App.luau:158`), which ducks 30% during your fall. That matches audio.md: per-area ambience was skipped on purpose. Volumes follow audio.md's mix notes.
