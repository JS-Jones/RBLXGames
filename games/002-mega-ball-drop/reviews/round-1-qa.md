# QA round 1: Mega Ball Drop M1 (Saved version 19, slot 2)

Tester: qa-playtester. Every number below comes from real headless runs on v19 (`scripts/luau_test.py`).
Walking time is **modelled** from the built stair geometry, not measured: Luau Execution servers don't simulate physics.
A real R15 rig given `MoveTo` never moved and never fell (y stayed at 4.0), so that test was removed.

## 1. Test results: 38 / 39 passed

The full suite was run in three batches. Running everything in one script goes over the 300 s execution limit.

| Batch | Files | Result |
|---|---|---|
| A | 10_ge_boot_sim, 20_ge_trips, 30_ge_load_odds (engineers), 50_qa_boot_world, 60_qa_state_tutorial | 28 / 29 |
| B | 70_qa_exploits_flows, 80_qa_pacing | 8 / 8 |
| C | 85_qa_twist_value | 2 / 2 |

The only failure is `50 :: qa audio`. There's no `Shared.AudioIds` module, so every `Sfx.Play` and `Sfx.PlayMusic` call does nothing and the game is silent (see QA-01).

New QA tests (in `tests/`, none of the engineers' tests were edited):
- **50_qa_boot_world**
  - Module loads: 63 modules (plus 10 client-only kit UI modules), 0 failures.
  - `World.Build`: every contract §5 anchor exists, along with the peg, kicker and bin attributes, the Cup and Ring PrimaryParts, and the booth `KitAction` prompt.
  - The world has **938 parts**, none unanchored. The deck tops are at 40, 71.5 and 115. A second `Build` returns the same model.
  - All 17 model builders build, each has a PrimaryPart, and each is within its part budget.
  - All 85 `Content` keys the code uses exist, and the intro card has at most 3 lines.
  - The AudioIds check is the one that FAILS.
- **60_qa_state_tutorial**
  - **HUD state:** `Carry`, `Deck`, `RailT0`/`RailX0`, `SlideDeck`, `KitCoins`, the leaderstats, `Slam.balance` and the pushed `State` all match the server through a whole trip.
  - **Climb XP:** over 40 real trips, Strength and Speed both level up, the stack size follows `carryCap`, WalkSpeed rises, and the deck-lock booleans flip.
  - **Events:** `LevelUp` carries the right effect values, `DeckUnlocked` fires once per deck, and the max levels clamp.
  - **Full tutorial on one account:** trip 1 pays 144 and the `BuyFirst` toast shows. Trips 2 and 3 were forced to miss; each gave a gold ball and the `NextTimeLinedUp` toast. Trip 4 hit a guaranteed jackpot of 2,013. Trip 5 sent no tutorial events and showed the `WaitLinedUp` tip, and the tutorial step survives a rejoin.
  - **Trip-4 waits from 8 cup starts:** 21.8 s on average, 52.1 s at worst.
  - **Upgrades:** a purchase without enough Tickets is rejected and leaves the balance at 0. Four purchases charge exactly `Formula.cost`, and the next drop pays with the new levels. Levels and balance persist across a rejoin. Max-level, `goldRing` and bad-id purchases are all rejected.
  - **FallMath:** the upgrade panel texts match `Formula`.
- **70_qa_exploits_flows**
  - **Remote spam:** 200 `Pour` calls in one frame get 188 rate-limited and release exactly the 10-ball stack. Non-boolean or missing arguments are rejected. Of 60 `Upgrade` calls, 10 go through and 50 are limited; 16 of 20 `GameSync` calls are limited.
  - **Deck teleport:** a teleport is credited 3.1 studs and refused with "climb". Bad deck ids, the locked Top deck and a double entry are all refused, and the entry x is clamped.
  - **Double payout:** none. There's one slam, `Σ pay` equals the credit, nothing extra arrives in the 30 s after the slam, and leaving mid-slide right after the slam doesn't change the balance.
  - **Death or reset:** a death mid-pour still pays the balls already poured, a reset mid-slide clears cleanly, and the next pick-up works.
  - **Join mid-drop:** a joiner receives all 17 live balls.
  - **AFK:** auto-pour fires at 20 s.
  - **Empty server and load:** with 0 players the server runs 325 s with no errors (the kit stays in Lobby). Four players then pour 100 balls between them: everyone slams, nothing stays stuck in Busy, and a kit round pays 0 Tickets.
- **80_qa_pacing**: a fresh bot playing optimal untimed trips with greedy upgrades (§2 below).
- **85_qa_twist_value**: Tickets per minute for timed and untimed play, and the untimed jackpot rate by stack size (§3 below).

The engineers' suite on its own, before my tests were added, was 17 / 17.

## 2. Pacing (GDD §2 / §6), fresh account, optimal untimed bot, 87 trips over 40 game minutes

| Metric | Measured | Target | |
|---|---|---|---|
| 1st upgrade | 0.37 min (trip 1) | trip 1 | OK |
| 5th / 10th upgrade | 1.53 / 1.93 min | ≤ 2 / ≤ 4 min | OK |
| 20th upgrade | 7.13 min | 5-8 min | OK |
| 30th upgrade | 18.6 min | ~13 min (balance table) | slow |
| Mid / Top deck unlock | 5.16 / 28.9 min | 3-6 / 20-30 min | OK (Top at the edge) |
| Low trip (after the tutorial) | **20.3 s** average | 14-18 s | **OUT** |
| Top trip (at unlock) | **32.3 s** | 22-28 s | **OUT** |
| Mid trip | 26.1 s | not set | |
| Levels at 3 / 6 / 13 / 28 min (Strength/Speed) | S4/V3, S5/V5, S8/V8, S13/V11 | ~4, 6, 9, 13 | Slightly behind on Speed |
| Level-ups on a fresh account (Low deck) | trips 1, 4, ~8, ~12 | "trip 1, then every 1-2 trips" (§15) | slower than the GDD says |

The trip times use a walk model built from the stair plan. Each flight has a maximum rise of 11 and a 20-stud run, and there are 5, 9 and 13 flights to the Low, Mid and Top decks. That gives walks of 226 / 346 / 466 studs, or about 14 / 22 / 29 s at WalkSpeed 16. The walk alone uses up nearly the whole Low trip budget.

## 3. The twist: measured, and it doesn't change play

The table shows Tickets per minute on live trips: untimed play pours at once with the spray centred, and timed play rides the rail until LINED UP and the ring lane line up, then pours. Each cell is 80 trips with upgrades at 5/4/3.

| Deck, stack | Untimed | Timed | Timed / untimed |
|---|---|---|---|
| Low, 1 | 1,163 | 222 | 0.19 |
| Low, 5 | 5,127 | 580 | 0.11 |
| Low, 15 | 14,067 | 1,233 | 0.09 |
| Mid, 1 | 2,586 | 894 | 0.35 |
| Mid, 5 | 11,366 | 2,248 | 0.20 |
| Mid, 15 | 33,307 | 5,882 | 0.18 |

What this shows:
- **Waiting costs too much.** A timed trip takes about 70 s against 19-26 s untimed: the bot waits roughly 50 s for a predictive LINED UP window that coincides with the rail passing the ring lane.
- **Live timed jackpots on the Low deck came in at 3 / 240.** `SimulateDrops` timed predicts 1 in 18.7, which would mean about 13. The Mid deck (12 / 240) matches its prediction.
- **Untimed jackpots rise with the stack** (`SimulateDrops`, `balls = N`), so spraying beats timing:
  - **Low:** 1 / 500 (1 ball), 1 / 400 (10 balls), **1 / 67** (40 balls).
  - **Mid:** 1 / 250, 1 / 67, **1 / 29**.
  - **Top:** 1 / 143, **1 / 31**, **1 / 12**.

  A 40-ball Top drop hits more often with no timing at all (1 / 12) than a timed pour does (1 / 17.5). The engineers' odds test only covers `balls = 1`, so it passes.

## 4. Bugs and issues (prioritised)

| ID | Sev | Owner | File:line | Repro | Expected fix |
|---|---|---|---|---|---|
| QA-01 | **BLOCKER (Gate C)** | audio-composer / Producer | `src/client/App.luau:90,118`; no `src/shared/AudioIds.luau` | Run `50 :: qa audio`, or play: there's no sound anywhere | GDD §15 M1 and the sheet list "the full fall feel (screen + sound)", and the owner asked for "addictive noises". `Fall/Audio` is fully wired by name, but no IDs exist. Either bring the synth SFX set (Plink, Glug, Bin*, Slam, CoinRoll, Fanfare, Bell, LevelUp, Unlock, Buy, Deny, Wait/Now, Whoosh, Riser, SlideWhistle) forward into M1 before Gate C, or the Producer tells the owner the playtest is silent. PIPELINE puts audio in 4B, which conflicts with the GDD's M1 list: the Producer decides |
| QA-02 | **MAJOR** | game-designer (+ gameplay-engineer) | `src/shared/Config.luau:80,96-100`; `src/server/Game/Balls.luau` (gold eligibility for whole drops) | Run `85_qa_twist_value` | The twist doesn't change play. Timing earns 0.09-0.35× as much as pouring at once, and big untimed stacks hit the jackpot at 1 / 12 to 1 / 67. Refine the rule (`DESIGN ISSUE`). Options: (a) only the FIRST ball of a drop can turn gold, or only balls released while LINED UP; (b) much more frequent windows (faster cup, lane picks biased toward the cup, a wider LinedUp), so the expected wait is ≤ one rail leg (about 7 s); (c) the jackpot scales with the stack (for example ×1,000 × balls carried × BallValue). Add a `balls = 40` case to the odds test |
| QA-03 | **MAJOR** | game-designer / world-builder | `src/shared/Models/Climb.luau:44,73`; gdd §2 | Run `80_qa_pacing` | Trip times are outside the band: Low 20.3 s (target 14-18), Top 32.3 s at unlock (target 22-28). The switchback walk alone is 226 / 466 studs. Shorten the walk (longer flights with fewer switchbacks, a direct ramp, the Pile beside the stair foot, a higher base WalkSpeed), or re-baseline the targets and the EV sim on the real geometry |
| QA-04 | MAJOR | gameplay-engineer | Live trips vs `Game.SimulateDrops` timed (Low) | `85_qa_twist_value`: 3 jackpots in 240 live timed Low trips, against about 13 predicted from 1 / 18.7 (Mid matches) | Find the gap between the sim's "timed" model and live pours on the Low deck. Suspects: arrival-time lead `Config.Tutorial.Arrive[1] = 2.0` against the real cup-height arrival, with only about ±1 stud of slack in the cup opening, and the ring check at release time. Then retune `OpenChance[1]` from live-style trips |
| QA-05 | MINOR | game-designer | `src/server/Game/Tutorial.luau:98` | `60 :: trip-4 jackpot from every cup start`: average 21.8 s, worst 52.1 s; with a forced worst case on one account, 45.4 s | The player sits on the rail with "WAIT..." for up to about a minute, with no auto-pour and no way off except resetting. That happens in minute 2-3 of a new account. Consider letting the trip-4 gate open on the ring lane alone and steering harder toward the cup (jackpot chance is already 1), or capping the wait at about 20 s |
| QA-06 | MINOR | game-designer | gdd §15 vs `src/shared/Config.luau:123` (`XpBase` 40 × L^1.25) | `60 :: qa training` log: level-ups on trips 1, 4, ~8, ~12 | §15 promises a level-up "about every 1-2 trips", but the formula gives one every 3-4 trips on the Low deck (each Low climb is 40 XP). The stack is only 4 balls by trip 10. Either fix the text or soften the curve (for example 30 × L^1.15), because the stack growing is the visible hook |
| QA-07 | MINOR | game-designer | gdd §12 | `80_qa_pacing` | The 30th upgrade arrives at 18.6 min against the balance table's ~13 min. Top unlocks at 28.9 min, right at the edge of 20-30. Speed lags slightly (V11 at 28 min, target ~13) |
| QA-08 | MINOR | gameplay-engineer | `src/server/Game/Balls.luau:342` | Code read | A tutorial search job (up to 32 sims) sits at `queue[1]` and runs across several frames, which holds back every other player's queued balls for that time. Move the search jobs to their own queue, or round-robin them |
| QA-09 | MINOR | gameplay-engineer | `src/server/Game/Trips.luau` (no "climb" feedback) | Code read: standing in a deck zone after a climb that wasn't credited (for example after a teleport) | `enterDeck` fails silently with "climb" and nothing tells the player why. Send a toast such as "Climb the stairs with your ball!" |

## 5. Play-through walkthrough (code read)

- **Join and intro:** the intro card opens on the first join only. It closes on tap or after 6 s, then the objective line and an arrow point to the Pile.
- **First trip:** you pick up automatically in the Pile. "Climb to the deck!" shows with a deck arrow. On the rail the DROP button shows WAIT... then NOW!, trip 1 pays 144, and then "Buy Ball Value!" shows with the booth arrow.
- **Tutorial result:** this works end to end on the server, and the `Tutorial` events, toasts and state that drive the client are all checked in 60.
- **Softlocks:** none found.
  - Death or a reset mid-pour or mid-slide clears the rail, slide and stack, and the balls already poured still pay.
  - Leaving mid-fall credits the balls that have landed, and leaving after the slam pays nothing twice.
  - The fall camera has two fallbacks: it finishes 4 s after the last ball when no slam arrives, or after 8 s if no ball ever spawned (`Fall/Drop.luau`).
  - Hiding the DROP button releases the hold.
- **Yields:** every client `WaitForChild` has a timeout (15-60 s). On the server, the only wait is `WaitForChild("Humanoid", 10)`.
- **Remotes:** `Pour` is boolean only and the server uses its own rail x; `Upgrade` takes an enum. Deck entry needs server-sampled climb height, so a teleport is refused. Positions from the client are only used for the zone checks.
- **Kit Rounds:**
  - The kit's Rounds still cycle Lobby (240 s), Playing (60 s) and Results with 0 Tickets paid, which is verified.
  - The client mounts no RoundHud or Results, so nothing appears on screen. That's correct for M1, since Golden Hour is M2.
  - When M2 starts, the HUD must mount a Golden Hour countdown, and the kit's Results payload must not be shown as a "winner" screen in this game.
- **HUD and owner asks:**
  - The HUD shows Tickets, Strength and Speed with XP bars, the carry count, level-up banners, speed lines, deck-unlock banners plus the in-world lock bars, LINED UP!, the UPGRADES button, the DROP button (touch, keyboard and gamepad), "Machine busy!" and the next goal. Everything is server-driven, as verified in 60.
  - Other players' balls are visible and replayed to joiners.
  - The one owner ask that's missing is the "addictive noises" (QA-01).
- **Mobile:** the DROP button is 132 px and sits above the jump button. UPGRADES is a button, pick-up happens automatically, and the slide runs by itself. There are no keyboard-only controls.

## 6. Audio checklist

- **Not met.** There's no `AudioIds` and no `design/audio.md`. The `Sfx.Play` names in use (Plink, Glug, Bin{Soft,Two,Triad,Big}, Sparkle, Slam, CoinRoll, Fanfare, Bell, Riser, Whoosh, SlideWhistle, LevelUp, Unlock, Buy, Deny, Click, Now) and `PlayMusic("Main", 0.35)` are all silent.
- The code itself is sound:
  - Missing IDs fail safe.
  - Music ducks to 70% during your fall.
  - Plinks are capped (12 per second for your own balls, 8 per second at volume 0.15 for other players').
  - Volumes sit between 0.35 and 0.9.
