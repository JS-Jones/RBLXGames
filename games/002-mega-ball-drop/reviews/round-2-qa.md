# QA round 2: Mega Ball Drop M1 (Saved version 28, slot 2)

Tester: qa-playtester. Every number below comes from real headless runs on v28.
Walking is modelled, because Luau Execution servers don't simulate physics (see round 1).
The model uses the world-builder's `Models/Anchors.walk(deck)` plus the 17 studs it leaves out (the slide exit to the Pile's reach, then on to the stair foot).

## 1. Test results: 39 / 43 passed

| Run | Files | Result |
|---|---|---|
| A | 10_ge_boot_sim, 20_ge_trips, 30_ge_load_odds, 40_ge_pacing | 17 / 18 |
| B | 50_qa_boot_world | 5 / 5 |
| C | 60_qa_state_tutorial (updated to rev 3/4) | 7 / 7 |
| D | 70_qa_exploits_flows | 7 / 7 |
| E | 80_qa_pacing (updated: Anchors walk, rev 4 targets) | 1 / 1 |
| F | 85_qa_twist_value (rewritten for rev 4: parked cup, one gold shot per drop) | 2 / 5 |

Failures:
- **`30 :: odds` (the engineer's test):** it still asserts untimed ≤ 1/150 on the Top deck, and Top measures 1/73. `decisions.md` relaxed that target to ≤ 1/60, so the assertion needs updating (QA-12).
- **`85 :: qa twist deck 1/2/3`:** timed play earns 0.25-1.6× as much as untimed, against the gdd §2 target of ≥ 1.4× at every stack size. This is a real design miss (QA-10, QA-11).

Test 60 changes, all to match the new rules:
- The deck-lock and unlock checks now read `Config.Decks[i].Speed`.
- The WalkSpeed check uses `Formula.walkSpeed`.
- New assertion: level-ups land on trips 1, 2, 4 and 6 (S2, S3, S4, S5). This passes.
- Trips 2-3 now force a real miss. The cup is pushed away every step, so there's no LINED UP window and the gate opens on the 10 s cap.
- The trip-4 worst case is now checked against the cap plus one rail pass (≤ 32 s).

Test 85 now includes the measurements of the LINED UP schedule and of the untimed jackpot rate by stack size.

## 2. Pacing (fresh bot, optimal untimed trips, greedy upgrades, 132 trips over 40 game minutes)

| Metric | v28 | Target (gdd rev 4) | |
|---|---|---|---|
| Low trip / Top trip at unlock | **11.6 s / 20.9 s** | 9-13 / 18-24 | OK (was 20.3 / 32.3) |
| Mid trip | 16.0 s | | |
| 1st / 5th / 10th upgrade | 0.21 / 0.47 / 0.49 min | trip 1 / ≤ 2 / ≤ 4 | OK |
| 20th upgrade | **3.50 min** | 5-8 min | **fast** (QA-13) |
| 30th upgrade | 9.27 min | 12-18 (gdd §12) | fast |
| Mid / Top unlock | 2.92 / 22.0 min | 2-4 / 18-25 | OK |
| Level-ups (Strength/Speed) | trips 1, 2, 4, 6, then every ~2.5 trips | 1, 2, 4, 6, then every 2-3 | OK (asserted) |
| Levels at 3 / 6 / 13 / 28 min | S8/V7, S11/V10, S18/V15, S30/V23 | Speed 7 by ~2.5, Speed 20 by ~20 | OK |
| Walk, slide exit to deck zone | 91 / 165 / 256 studs | ≤ 80 / 150 / 245 (route only) | The route alone is 74 / 148 / 239. The engineer's 40 test leaves out the extra 17 studs (QA-14) |

## 3. The twist (live trips, 80 per cell, upgrades 5/4/3, two independent runs)

The timed bot rides the rail until the cup is **parked** (LINED UP) and the rail is within 5 studs of the ring lane, then pours. The untimed bot pours as soon as its spray is centred.

| Deck, stack | Untimed / min | Timed / min | Timed ÷ untimed (run 1, run 2) | Timed jackpots (both runs) | LINED UP wait, average / max |
|---|---|---|---|---|---|
| Low, 1 | 1,965 | 3,144 | 0.98, **1.60** | 5 / 160 | 22 s / 120 s |
| Low, 40 | 33,309 | 26,349 | 0.66, **0.79** | 5 / 160 | 21 s / 91 s |
| Mid, 1 | 4,187 | 1,032 | 3.23, **0.25** | 4 / 160 | 20 s / 91 s |
| Mid, 40 | 141,903 | 139,714 | 0.59, **0.98** | 7 / 160 | 18 s / 109 s |
| Top, 1 | 8,967 | 12,233 | 1.17, **1.36** | 4 / 160 | 17-19 s / 57 s |
| Top, 40 | 215,023 | 304,903 | 0.77, **1.42** | 8 / 160 | 21-22 s / 111 s |

What this shows:
- **Timed play doesn't reliably pay.** Across both runs, timed earned between 0.25× and 1.6× what untimed earned; the target is ≥ 1.4× everywhere. The spread is mostly jackpot luck, with 0-5 jackpots per 80-trip cell.
- **Live timed jackpots are about 1 in 29** (33 / 960), outside the 1/15-25 band. `SimulateDrops` timed says 1 in 17-18, so the sim's timing model is still optimistic (QA-04 is open).
- **The gold shot often misses the ring.** It turns gold 54-58% of the time on Low and only 6-21% on Mid and Top.
- **Waiting for LINED UP takes about 20 s on average, with a worst case of 120 s.** The targets are ≤ 8 s on average and ≤ 24 s worst.
  - The cup's schedule is fine: LINED UP 32% of the time, windows average 7.4 s (8 s maximum), gaps average 15.8 s (46.6 s maximum).
  - The cause is the rail. It only crosses a lane at the ends of the board twice per 14.3 s round trip, and those two crossings are 0.7 s and 13.6 s apart. An 8 s window can fall entirely inside the 13.6 s gap.
  - The gdd's statement "8 s > one 7.1 s leg, so the rail always crosses" is only true for the centre lane (QA-10).
- **Untimed jackpots by stack size** (`SimulateDrops`):
  - Low: 1/400, 1/400, under 1/200 for 1 / 10 / 40 balls.
  - Mid: 1/154, 1/133, 1/200.
  - Top: 1/80, **1/44**, **1/40**.

  The one-shot rule did stop big stacks winning by volume on Low and Mid. On Top, stacks of 10 or more go past the new ≤ 1/60 target (QA-12).

## 4. Tutorial (one account, trips 1-4)

- Trip 1 pays 75 (12 of it is the tutorial bonus) after a 7.4 s wait.
- Trips 2 and 3 were forced to miss. Each gave a gold ball, no jackpot and the NextTimeLinedUp toast, after waits of 13.6 and 13.8 s.
- Trip 4 hit the guaranteed jackpot for **11,726** after a 31.0 s wait.
- Across 8 cup starts, the trip-4 wait averages **17.4 s** with a worst case of **30.5 s** (the 24 s cap plus one rail pass). This used to be 21.8 / 52.1 s.
- The engineer's test 20 had a trip-2 jackpot of 8,000 after a 6.5 s wait.

## 5. Audio

- `AudioIds` is wired and the AudioIds test (in 50) now passes.
- I checked moderation for all 25 SFX IDs with `upload_asset.py --status`: **every one is Approved**, including the reused Whoosh 108235262990383.
- `Music.Main = 0` is planned for 4B, so the game has no music yet. That's silent-safe.
- Every planned sound is triggered in the client: Bin* is played as `"Bin" .. kind` and Whump from `Carry`. `WaitTick` is correctly not made.
- Volumes are unchanged and sane (0.15-0.9), and the music duck is in place.

## 6. Regression check of round 1

| ID | Status on v28 |
|---|---|
| QA-01 no audio | **Fixed.** 25 SFX are Approved and the test passes. Music is 4B |
| QA-02 the twist doesn't change play | **Still open, in a new form.** It's now rule-based, but timed play is break-even or worse in 4 of 6 cells (QA-10, QA-11) |
| QA-03 trip times | **Fixed.** Low 11.6 s, Top 20.9 s |
| QA-04 live vs sim timed jackpot rate | **Open.** Live is about 1 in 29, the sim says 1 in 17 |
| QA-05 trip-4 wait | **Fixed.** Average 17.4 s, worst 30.5 s |
| QA-06 level-up curve | **Fixed.** Trips 1, 2, 4, 6 asserted |
| QA-07 pacing | Changed: now too fast. The 20th upgrade comes at 3.5 min (QA-13) |
| QA-08 search jobs blocking the queue | **Fixed.** `searchQueue` is round-robined (`Balls.luau`, `simStep`); caps and four-player tests pass |
| QA-09 silent "climb" refusal | **Fixed.** `Trips.luau:236-240` toasts `Onboarding.Climb`, at most once every 5 s |

## 7. New and open issues

| ID | Sev | Owner | File:line | Repro | Expected fix |
|---|---|---|---|---|---|
| QA-10 | **MAJOR** | game-designer + gameplay-engineer | `src/shared/Config.luau` (`Cup.Park` 8, `Ring.Lanes` 1-10, `Rail.Speed` 14); gdd §8.2 | `85 :: LINED UP schedule` plus the timed bots: waits average about 20 s with a worst case of 120 s (targets ≤ 8 / ≤ 24) | Rail crossings of edge lanes are 13.6 s apart, longer than the 8 s park. Options: (a) park for ≥ 14.5 s, one full rail round trip; (b) limit lanes to \|x\| ≤ 25, where the largest gap is 10.7 s, and park for about 11 s; (c) make the gold shot the first ball released while LINED UP *within reach of the ring*, with the drop line guiding the aim |
| QA-11 | **MAJOR** | game-designer | gdd §8.1 / §2; `Config.Cup.OpenChance` | `85 :: twist deck 1-3` | Timed play earns 0.25-1.6× (target ≥ 1.4×), and live timed jackpots are about 1 in 29 (band 1 in 15-25). The gold-shot ring hit rate is low on Mid and Top (6-21%). After fixing QA-10, re-measure, then raise the ring hit rate (a wider ring or lane choice on Mid and Top) or the open chance. Judge it by the live timed bot, not by `SimulateDrops` |
| QA-12 | MAJOR | gameplay-engineer (+ Producer) | `tests/30_ge_load_odds.luau` (≤ 1/150 assertion); `decisions.md` | Test 30 fails at Top 1/73; 85 measures Top untimed at 1/44 (10 balls) and 1/40 (40 balls) | Update test 30 to ≤ 1/60 on Top as decided, and add `balls = 40` for every deck. The decision only checked 1 ball, and stacks of 10-40 break ≤ 1/60 |
| QA-13 | MINOR | game-designer | gdd §2 / §12 | `80_qa_pacing`: the 20th upgrade at 3.5 min (band 5-8) and the 30th at 9.3 min (12-18) | The trip-2 tutorial jackpot (8,250) pays for about 10 upgrades at once. Either accept it and widen the band, or scale the tutorial jackpot down |
| QA-14 | MINOR | gameplay-engineer | `tests/40_ge_pacing.luau` (`REV3` walks) | Compare with `Anchors` | The 40 test leaves out the 17 studs from the slide exit to the stair foot, so its trip times are about 0.8 s optimistic. Trip times are still in band with those studs included |

No new softlocks, exploits or double payouts. Test 70 passes in full on v28: spam, teleport, double payout, death or reset, a mid-drop join, AFK, 0 players and 4 players.
