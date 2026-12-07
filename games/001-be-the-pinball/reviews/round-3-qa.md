# Round 3 QA: Be the Pinball: Ghost Rex (Phase 4B build)

Build: commit daf302a. `check.sh` reported 0 errors; `publish.py --saved` gave **version=46**. Every group was run on the
headless server as its own command. **Not all green: 61 passed, 3 failed, all in `21_seam`.** So version 46 shouldn't
become lastGoodVersion yet; see QA-13.

| Group | Pass | Fail |
|-------|------|------|
| `00_boot` | 8 | 0 |
| `10_sim_checks` | 13 | 0 |
| `11_sim_tunnel` | 3 | 0 |
| `12_sim_bot` | 5 | 0 |
| `13_sim_kickback` | 2 | 0 |
| `20_server` | 20 | 0 |
| `21_seam` | 5 | **3** |
| `22_hunt` | 5 | 0 |

## Key numbers
- **Boot:** World 1,768 parts (budget 4,500). It's idempotent with every anchor present. The client Table, Bus and Wire modules (14 now) all load headlessly.
- **rampWindow (recorded only):** L 2 steps (8.3 ms, delays 29–30, 2 of 145); R 0 steps (0 of 145).
- **Bot (200 balls each unless stated):**

  | Policy | meanLife | reachTop | perfectRate | Stuck / rescues | Notes |
  |--------|----------|----------|-------------|-----------------|-------|
  | None | 12.0 s (≤ 12.5) | – | – | – | |
  | Competent | 85.3 s (40–120) | 0.71 | 0.263 | 0 / 0 | ramps 11; outlane drains 119 of 195 |
  | Random (50 balls) | 51.4 s | – | 0.106 | – | |

  Jitter sensitivity (80 balls): 0.05 gives perfectRate 0.242 (life 80.5 s); 0.07 gives 0.205 (life 70.4 s).
- **Kickback:** 0 of 10 loops on each side.
- **Server:** these new checks pass:
  - **Game-1 best score:** game 1 leaves bestScore and the Best attribute at 0 and isn't added to recentGames. Game 2 then gives `isNewBest = true`, stores the best and adds one recentGames entry.
  - **Echo bonk:** game 1's unlimited kickbacks end there with `KickbackArmed(false)`, and the next fire is NotArmed.
  - **Refused beats:** a far TutorialCatch and an off-table TutorialGrow each send `TutorialAck{ok=false}`, and the beat re-arms (the valid claim then succeeds). A repeated Catch returns "Done" with no ack.
  - All earlier tests pass, including the cap-240 fallback, the kickback cap and the no-score unlight.
- **Seam:** every run has 0 rejected claims, 0 strikes, 0 resets, `Sys.errors` empty, and ends with GameOver "Over".

  | Run | Sim time | Score | Gulps | Echo |
  |-----|----------|-------|-------|------|
  | Normal, seed 1 | 303 s | 22,750 | 9 | – |
  | Normal, seed 2 | 192 s | 13,900 | 3 | – |
  | Normal, seed 3 | 229 s | 13,200 | 6 | – |
  | Game 1, no beats, seed 11 | **471 s** | 58,950 | – | – |
  | Game 1, no beats, seed 12 | 383 s | 95,950 | – | – |
  | Game 1 + beats, seed 21 | **449 s** | 109,950 | – | 88 s |
  | Game 1 + beats, seed 22 | **371 s** | 114,200 | – | 88 s |

  In both beat runs, Catch was acked at 30 s, Grow at 78 s and the Echo at 88 s.

## Issues

### QA-13: MAJOR, DESIGN ISSUE for game-designer (the Producer's targets): game 1 is longer than the targets (3 seam fails)
- **Targets:** ≤ 5 min with tutorial beats (Echo at about 90 s), and ≤ about 6 min with none.
- **Measured:** 371 s and 449 s with beats; 383 s and 471 s without.
- **Cause:** after the Echo (or the 240 s fallback), game 1 is a full 3-ball game.
  - With the outlane gates, balls now last much longer: Competent meanLife went from 48 s to 85 s and Random from 31 s to 51 s.
  - In the seam, the 3 post-Echo balls took 283–361 s. Normal 3-ball games with the same naive policy take 192–303 s.
  - The 20 s game-1 ball save adds a little.
- **Not a code defect.** Every rule behaves as specified; the targets and the new ball lengths don't fit together.
- **Options:**
  - game 1 gets 2 balls after the Echo (or its remaining balls are capped);
  - a shorter game-1 ball save after the Echo;
  - or accept about 6–7.5 min for game 1 and change the target.
- I kept the seam assertions (≤ 300 s with beats, ≤ 390 s without) as the Producer's targets, so this stays red until there's a decision.

### QA-14: MINOR, DESIGN observation for game-designer: the right flipper can't make the ramp from a cradle
`Checks.rampWindow`: R has 0 of 145 release timings and L has 2 of 145 (8 ms). This is unchanged and was decided as acceptable by the Producer; recorded only. Competent made 11 ramps in 200 balls.

### QA-15: NOTE (server, no change needed): out-of-order beats answer "Done" with no ack
A TutorialGrow sent before the Catch returns "Done" and gets no `TutorialAck{ok=false}`. The client sequences its beats, so this is fine. Recording it so Hunt/Tutorial doesn't wait for an ack in that case.

## Test changes this round
- `10_sim_checks`: rampWindow L and R are now printed only, never failed.
- `12_sim_bot`: None ≤ 12.5 s; Competent meanLife 40–120 s.
- `20_server`:
  - the game-1 test now checks best, Best, recentGames and game 2 isNewBest;
  - new: the kickbacks end at the Echo, and refused beats send an ack and re-arm.
- `21_seam`:
  - two game-1 runs with stand-in beats (Catch about 30 s, Grow about 78 s, Echo about 88 s), each ≤ 300 s;
  - the no-beat game-1 runs must finish in ≤ 390 s;
  - it now applies PotionGrow, PotionShrink and SizeEnd to the sim radius, and records TutorialAck.

---

## R3b (QA-13 fix: after the Echo or the fallback, game 1 sets ballsLeft = 1)

Build: commit fd7e1a1, which includes 0fae6bb. `check.sh` reported 0 errors; `publish.py --saved` gave **version=47**.
**60 passed, 1 failed.**

| Group | Pass | Fail |
|-------|------|------|
| `00_boot` | 8 | 0 |
| `10_sim_checks` | 13 | 0 |
| `11_sim_tunnel` | 3 | 0 |
| `12_sim_bot` | 5 | 0 |
| `13_sim_kickback` | 2 | 0 |
| `20_server` | 20 | 0 |
| `21_seam` | 7 | **1** |
| `22_hunt` | 5 | 0 |

Every seam run has 0 rejected claims, 0 strikes and 0 resets, and ends with GameOver "Over".

| Run | Sim time | Target | Result | Notes |
|-----|----------|--------|--------|-------|
| Game 1, no beats, seed 11 | 318 s | ≤ 360 (asserted ≤ 375) | pass | |
| Game 1, no beats, seed 12 | 262 s | ≤ 360 (asserted ≤ 375) | pass | |
| Game 1 + beats, seed 21 | **307 s** | ≤ 300 | **fail** | Echo at 88 s; 2 drains (1 saved) |
| Game 1 + beats, seed 22 | 112 s | ≤ 300 | pass | |
| Normal, seeds 1–3 | 303 / 192 / 229 s | – | – | unchanged from R3 |

### QA-13: fixed structurally; the one remaining fail is a skill outlier
- Every game-1 run now ends on the first lost ball after the Echo or the fallback.
- In seed 21 that final ball lived 219 s (from 88 s to 307 s). That's player skill (Competent max life is 300 s), not a rule gap.
- No wall-clock cap can hold for a player who keeps one ball alive.
- **Recommendation (Producer decides):** replace the "≤ 300 s" wall-clock assert with a structural one: after the Echo, the first non-saved drain is GameOver. Keep the time only as a printed metric.
- I didn't loosen the assertion myself. With the current targets, version 47 is **not all green**.

### QA-15: closed
Per the Producer, the client never waits for an ack.

### R3b rerun (Producer decision: the game-1 check is now the rule, not a time limit)
- `21_seam` on v47: **9 passed, 0 failed**.
- The new check: in every game-1 run the switch (Echo or fallback) happens by 240 s, and there's no BallReady after it, so the first drain that isn't saved is GameOver.
  - Switches: 240.0 s and 240.0 s without beats; 88.0 s and 88.0 s with beats.
- Game-1 durations (printed only): 112, 262, 307 and 318 s; median 285 s.
- Together with the other groups on v47 (all green above): **all groups are green, and status.json lastGoodVersion = 47.**
