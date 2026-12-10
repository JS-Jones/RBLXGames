# QA round 4: Mega Ball Drop, rev 8b (owner playtest #2 redesign), Saved v51 on slot 2

Tester: qa-playtester. Every number below comes from real headless runs on v51 (place 135138318039747), 2026-12-10.
The QA tests 50-85 are rewritten for rev 8: Jump is gone, floors are bought, 16 reps, a 0.2 s gap, 293 element slots and 2,951 parts.
Test 85 (monetization) is reduced to regression checks, because the owner now handles monetization. The Jump Coil stair-barrier test is retired along with Jump.

## 1. Test results: 122 / 123 passed

| Run | Files | Result |
|---|---|---|
| A | 10-23 (engineer, plus world-builder 19 stair walk) | **77 / 77** |
| B | 50, 60, 70, 75, 85 (QA) | **41 / 41**. The first pass had 6 failures, all mine (test assumptions), fixed and re-run. The final 50 re-run was 6/6. |
| C | 80 pacing / aim / difficulty (measured) | **4 / 5**. The aim floor fails: a real issue, QA-22. |

Probes outside `tests/` (scratchpad): peg density per floor band; aim at 150 trips × 2 seeds; the jackpot pipeline on F6.
The F6 probe hit the execution timeout after printing its live numbers. Its Batch part did not run.

## 2. Owner checklist (playtest #2, 13 points, plus the 2026-12-10 slide note)

| # | Ask | Verdict | Evidence |
|---|---|---|---|
| 1 | Remove Jump entirely | **PASS** | No `jump` in GameState or the save. The world has no Pads or Jacks. A Jacks station id is refused. Migration drops `jump`. Leftover text: "Keeps: Speed, **Jump**…" (QA-29) |
| 2 | No invisible stair walls | **PASS** | 19_wb stair walk is green. 264 treads per side, rise 1.00, 0 breaks. Renders `qa4/stairsW*.png`, `stairsE.png` |
| 3 | Trails work; skins visible to others | **PASS** (code + wire) | Skin and trail indices ride in every BallMsg (23_ge). `Fall/Balls.luau:216` styles every player's balls. The carried stack has no trail (QA-31) |
| 4 | 0.1 s gap (now 0.2) and keep sliding while pouring | **PASS** | Measured gaps 0.200-0.200 s, and 16 balls sweep 30 studs. On the server the rail x never stood still from deck entry to send-down on F1/F5/F10. Client `Rail.luau:369-385` drives the HRP whenever Deck > 0, during and after the pour. Send-down: F1 2.5 s, F5 7.7 s, F10 8.1 s after the last ball (≤ 8 s + one step) |
| 5 | Floors bought with Tickets | **PASS** | Order, funds, max and exact-funds are all checked. 10 BuyFloor calls in one frame give `ok,order,order,limited…`: one floor, charged once. Buying while carrying is fine. First visit pays once. Floors persist and Supersize keeps them. Speed 70 unlocks nothing |
| 5b | Migration | **PASS** | An M1 blob (Speed 12) migrates to floorsOwned 4, visited 15, milestones str 15/spd 10/drops 10/jackpots 1, and has no first-visit windfall. A rev 4 blob (Speed 30) migrates to floorsOwned 6, visited 63, str 25/spd 30/drops 250/rings 500, with 0 claimable. A second migrate is a no-op. An explicit floorsOwned is kept |
| 6 | Speed makes you faster | **PASS** | WalkSpeed L1 16, L6 21, L11 26, L31 36, L71+ 56 (GDD). A level-up re-applies Humanoid.WalkSpeed. The feel extras are missing (QA-30) |
| 7 | Rings solid, visible, distinct speeds | **PASS** | Ten distinct speeds were measured: 3.0 to 13.8 studs/s. No Glass material in the world. The client forces segments to transparency 0. The renders show solid rings |
| 8 | Peg density about the same per floor | **PASS with MINOR** | 28-38 slots per floor band, except Rooftop Rush with 19 (QA-28). Hits per ball rise from F1 4.6 to F10 28.5. All 8 element types fire |
| 9 | Height map on the right | **PASS** (code review) | `client/HeightMap.luau`: ticks, YOU and others, cost or lock, tap tooltips. Not run on a client |
| 10 | Clear Quests and Milestones spot | **PASS with MINOR** | The HUD GOALS panel has 7 rows. A claim pays once per step at Mult × avg (12,000 = 3 × 4K). 10 claims in one frame pay once. The plaza board is missing (QA-32) |
| 11 | Tooltips that stay | **PARTIAL** | The HUD ability button, the event chips/banners and the height map have sticky tooltips. **The shop's ability rows show no description before you buy** (QA-27) |
| 12 | Monetization frozen | **PASS** | Ids are 0, so the store shows "Soon". Regression tests are green |
| 13 | Better names and an immersive climb | **PASS** (code review) | Names are "Tippy Toes … Star Summit", and the gates show Ticket costs (no "SPEED"). `client/Environment.luau` follows camera Y: clouds at 110-140, the sky darkening from Thin Air, stars, the moon |

## 3. Measurements

| Metric | Measured | GDD rev 8b target |
|---|---|---|
| Floor bought, first run, no Supersize (min) | F2 0.7, F3 1.2, F4 2.8, F5 6.9, F6 12.0, **F7 20.2** | 1-2, 2-4, 4-7, 8-12, 16-24, 35-50 |
| First Supersize | **18.0 min** | 35-50 |
| Longest gap with nothing new (the bot counts levels, floors, upgrades and Supersize only) | **120 s** (no Supersize) / 83 s | ≤ 75 |
| 1st / 10th / 20th upgrade | 0.4 / 1.7 / 2.8 min | trip 1 / ≤ 3 / ≤ 8 |
| A new player's first floor | after 2 Low trips (the tutorial jackpot of about 36K also covers F3) | |
| Aim ratio (HOME sweep / random), F2-F10 | **mean 1.20**. 150×2 runs: F2 1.31, F3 1.19, F4 1.21, F5 1.29, F6 1.20, F7 1.12, F8 1.23, F9 1.12, F10 1.20 | 1.3-1.6 |
| Fall p50/p95/max (s) | F1 2.1/2.7/3.4, F2 4.2/5.2/5.8, F5 7.3/9.0/10.5, F10 10.3/12.5/14.2 | |
| Walking climb at a typical Speed | F1 5.7 s … F10 11.9 s | ≤ 12 s |
| Trip = walk + deck-to-home (slide / SKIP) | Low ≈ 18.3 / 11.5 s; Summit ≈ 41.7 / 27.3 s | 17-24 / 11-15; 40-50 / 24-30 |
| Jackpots from your top floor (live, line policy) | F3 1 in 60; **F6 0/60 and 2/100**; F10 1 in 20 | 1 in 15-40 |
| Parts / element slots | 2,951 parts, 0 unanchored; 293 built slots (251 pegs + 42 elements; 2 portal exits) | ≤ 6,000 |

## 4. Bugs and issues

| ID | Sev | Owner | File:line | Repro | Expected fix |
|---|---|---|---|---|---|
| QA-22 | **MAJOR** | game-designer + gameplay-engineer | `src/shared/Config.luau:64` (Pour), `:326` (HomeRing) | `80 :: qa4 aim`, plus the probe: mean 1.20 over F2-F10 (2 × 150 trips). The 0.2 s gap doubled the sweep to 32 studs, so fewer balls cross the 9-wide home lane | Bring it back to ≥ 1.3 without stopping the rail. For example HomeRing.Mult 3, or a wider home-ring catch radius, or Reps 12. Then re-measure. (The engineer's 1.30 came from fewer trips) |
| QA-23 | **MAJOR** | game-designer | `Config.luau:24` (costs); the tutorial jackpot | Pacing A: every floor is bought about 2× faster than §2 (F7 at 20 min against 35-50). The trip-2 jackpot (about 36K) buys F2 and F3 by about minute 1 | Retune the costs and curve (or the jackpot size) to the §2 bands |
| QA-24 | **MAJOR** | game-designer | `Config.luau:289` | Pacing B: the first Supersize comes at 18 min against 35-50 | Retune together with QA-23 |
| QA-25 | **MAJOR** | game-designer | gdd §2 | Pacing A: a 120 s gap with nothing new while saving for F8 (6B) after F7 | Add filler (cheaper milestones, a floor-8 path) or flatten the F7→F8 jump |
| QA-26 | **MAJOR** | game-designer | `Config.luau:146` | `80 :: difficulty`: mid floors land 1 in 50-80+ (F6 2/160, 0 dash failures, 0 held), against a 1 in 15-40 target | Raise `Per`, or base n on the sum of rings |
| QA-27 | **MAJOR** | ui-engineer | `src/client/Abilities.luau:147` (Kit Shop cards show only name, price and cooldown) | Open SHOP → Abilities: no text says what Ring Slow, Lucky Cup and the rest do until you have bought and equipped one (owner #11) | Add an (i) tooltip or a desc line per ability card, using `Content.AbilityDesc` |
| QA-33 | **MAJOR** | game-designer + gameplay-engineer | `src/server/Game/Invites.luau:129` | `85 :: invites`: one invited 3-minute alt pays a 1M-average inviter **100M** (100 × avg). 10 a day is 1B a day | Cap each reward (for example min(100 × avg, a fixed cap) or 10 × avg) |
| QA-28 | MINOR | gameplay-engineer | `Config.luau:54` (`Shaft.Low = {80, 88}`) | Probe: the Rooftop Rush band has 19 slots in 2 rows, against 28-38 elsewhere | Add a row if the ring clearance allows, or more Bumpers there |
| QA-29 | MINOR | game-designer | `src/shared/Content.luau:260` | The Supersize panel says "Keeps: Speed, **Jump**, floors…" | Remove "Jump" |
| QA-30 | MINOR | ui-engineer | `src/client/Hud.luau:640` | GDD §6 asks for footstep dust, speed lines at ≥ 30, FOV +4 at ≥ 40, and a "26 → 27 speed" readout. There is only a banner plus one burst of speed lines | Add them as polish |
| QA-31 | MINOR | ui-engineer | `src/client/Carry.luau` | No trail on the carried stack (GDD §11) | Add a Trail to the top ball |
| QA-32 | MINOR | world-builder | `src/server/World/init.luau` | The plaza GOALS board (GDD §13.1) is not built. The HUD button works | Build it with a KitAction="Goals" prompt, or drop it from the GDD |
| QA-34 | MINOR | game-designer | `design/gdd.md:39, 89, 93, 98, 245` | The GDD still says 0.1 s, 1.6 s and a 16-stud sweep. The build and decisions.md use 0.2 s and 32 studs | Sync the doc |
| QA-35 | MINOR (frozen) | game-designer | `Content.Robux` | `Robux.Soon` and `CarpetRefused` are missing. The client falls back | Owner's call |

Checked and OK:
- Spam and bad arguments on all 9 game remotes (BuyFloor and ClaimMilestone included): rejected or rate limited, with no Tickets created.
- Teleporting up the tower: refused with "climb" (6.3 studs credited).
- One slam per drop.
- Balances: no negatives, NaN or inf. A 1e308 credit is capped at 1e300.
- Splitter caps (23_ge), and the load test with 8 fakes on F10.
- Leaving mid-fall credits the landed balls (1,431). Leaving mid-pour leaves no orphans and a clean rejoin (balls still in flight at leave aren't paid, per GDD §15).
- Leaving mid-slide, dying mid-slide and leaving on a station: no softlock.
- 0 → 4 → 0 players: clean.
- Ring Slow is server-wide.
- Events rotate with no payout.
- Daily streak = max(fixed, k × avg).
- Audio IDs are all non-zero numbers. Audio was not re-reviewed this round: no new sounds were added since round 3, which passed.

Renders (v51) are in `reviews/renders/qa4/`: hero, hero_alt, top, side, iso, floor5, floor8, summit, stairsW, stairsW_f12, stairsE, and the play shots play_rail3, play_fall, play_spawn and play_pile.
Rings read as solid, and the stairs are continuous. The renderer can't draw the summit sign's text.

## v56 re-run (rev 9; review round 1, fixes F1, F2 and F6)

### F1: full suite on Saved v56, 127 / 127 passed

| Run | Files | Result |
|---|---|---|
| A | 10-23 (engineer and world-builder) | **81 / 81** |
| B | 50, 60, 70, 75, 85 (QA) | **41 / 41** |
| C | 80 (pacing, trips, difficulty; measured) | **4 / 4** |
| D | 81_qa_aim (new, run on its own) | **1 / 1** |

Test changes:
- **Rev 9 milestones.** Stat steps now come every 3 levels, and the Best Drop track is checked. The rev 5 migration keeps the legacy every-5 history, so a rev 4 veteran gets a small backlog (1 Strength step).
- **Test 50.** `Signs.Jacks` is removed from the key list.
- **Aim.** The aim test moved to `81_qa_aim.luau` with 200 trips per floor and the Producer's rule: mean ≥ 1.3 and every floor ≥ 1.15.
  - Per floor: F1 1.52, F2 1.39, F3 1.25, F4 1.40, F5 1.39, F6 1.42, F7 1.38, F8 1.26, F9 1.36, F10 1.44.
  - Mean F2-F10 is **1.37** and the worst is 1.25. **QA-22 is closed.**
- **Invites.** One alt now pays at most `Invite.RewardCap` (1M), asserted. **QA-33 is closed.**
- **Pacing.** The accepted misses (decisions.md, rev 9) are reported, not failed:
  - First Supersize at 26.9 min.
  - The longest gap is 79.5 s with Supersize, and 155 s in the run without Supersize.
  - Early floors come fast because of the tutorial jackpot.

### F2: jackpot rate per timed trip after rev 9 (`Per 0.005 × the sum of rings`, Cap 0.06)

The setup: 200 live trips per floor, `policy = "line"`, 17 balls, on v56.

| Floor | Jackpots / trips | Rate | Target |
|---|---|---|---|
| F3 Rooftop Rush | 5 / 200 | **1 in 40.0** | 1 in 15-40 (at the edge) |
| F6 Jet Stream | 8 / 200 | **1 in 25.0** | in band |
| F8 Edge of the Sky | 8 / 200 | **1 in 25.0** | in band |

Every rolled jackpot was delivered by the dash (rolls 200, dash failures 0, nothing held). **QA-26 is closed.**
F3 sits on the low edge. That is acceptable, and `Per` should not be tuned for it.

### F6: audio checklist on v56

| Check | Result |
|---|---|
| Every audio.md sound has a trigger | **PASS.** 28 names are played from the client (`Audio.play` / `Sfx.Play` / `PlayMusic`). The Bin tiers are built as `"Bin" .. tier`. Treadmill and Lift come from the `Stations.luau:35-36` config. Siren goes through `Audio.handle`. All 36 AudioIds are non-zero numbers. |
| Siren stops at the catch | **PASS.** `Fall/Drop.luau:415` calls `Machine.stopSiren()` on the jackpot catch. `Machine.luau:359` also stops it at the end. It is a stoppable handle, so it never plays over the freeze. |
| The 3 event start stings | **PASS (they fire).** Golden Hour plays `GoldenHourStart` (`Events.luau:184`). Ball Rain and Ring Rush reuse `AbilityActivate` at pitch 1.1 / 0.9 (`:186`). FEVER plays `FeverStart` (`:240`). Ball Rain and Ring Rush have no dedicated sting (MINOR, audio-composer, optional). |
| Glug spacing at a 0.2 s gap | **PASS.** One `Glug` per spawned ball (`Drop.luau:388`). The sample is 0.20 s long, so 16 glugs chain back to back with no overlap. Pitch rises from 0.915 to 1.14 by `FallMath.pourPitch` (capped at 40). |
| RingPass | **PASS.** C-major step per ring, `2^(MAJOR[n]/12)` (`Fall/Audio.luau:81-84`), throttled to 0.08 s. |
| Music and volumes | **PASS.** Main loops at 0.35. One-shots play at 0.35-0.8. |
| Jump leftovers | `JumpPad` is **still used**: it is the Bounce Pad element's "boing" (`Elements.luau:302`). Keep it, and perhaps rename it later. `JumpingJack` is **unused**: remove it from `AudioIds.luau:40` or mark it unused (MINOR, audio-composer). |
