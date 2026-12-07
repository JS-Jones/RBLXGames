# Round 2 QA: Be the Pinball: Ghost Rex (M1)

Build: commit 5c4a91d. `check.sh` reported 0 errors; `publish.py --saved` gave **version=25**. Every group was run on the
headless server as its own command.

## Results (version 25)

| Group | Pass | Fail |
|-------|------|------|
| `00_boot` | 8 | 0 |
| `10_sim_checks` | 12 | 0 |
| `11_sim_tunnel` | 3 | 0 |
| `12_sim_bot` | 5 | 0 |
| `13_sim_kickback` | 2 | 0 |
| `20_server` | 18 | 0 |
| `21_seam` | 6 | 0 |
| `22_hunt` | 5 | 0 |

**Total: 59 passed, 0 failed.**

- **QA-08 fixed:** the right kickback loops in 0 of 10 trials (the left in 0 of 10).
- **QA-03 fixed:** Competent perfectRate is 0.300 (200 balls, jitter 0.05), with meanLife 48.5 and reachTop 0.62. None: meanLife 11.3. Random: 0.106. Jitter sensitivity: 0.05 gives 0.311, 0.07 gives 0.213.
- **New server tests:**
  - **Game-1 kickback cap:** 6 shots are accepted, the 7th is NotArmed and `KickbackArmed(false)` is sent. A saved drain and relaunch relights the kickback, and it fires again.
  - **No-score unlight:**
    - Nothing is sent before `NoScoreDrainAfter`.
    - At 60 s without score, `KickbackArmed(false)` is sent and a fire is NotArmed.
    - A bumper score relights it with `KickbackArmed(true)`, and it fires again.
- **Seam:** this uses real `Wire.playFromEvent`, strict 15 Hz reports, and an `Input` every 10 s to stand in for a player. The client sim applies `KickbackArmed`.

  | Run | Rejections | Strikes | Ending | Scores | Gulps | Sim time |
  |-----|------------|---------|--------|--------|-------|----------|
  | Normal games, seeds 1–3 | 0 | 0 | GameOver "Over" | 11,400 / 14,450 / 28,150 | 8 / 14 / 23 | – |
  | Game 1, seed 11 | 0 | 0 | GameOver "Over" | 70,300 | 0 | 595 s |
  | Game 1, seed 12 | 0 | 0 | GameOver "Over" | 206,050 | 0 | 738 s |

  The two game-1 runs fired 15 and 18 kickbacks.

## Issues

### QA-11: MAJOR, DESIGN ISSUE for game-designer (implemented by WP-Server): game 1's saved play sets an unbeatable best score
- **Where:** `src/server/Game/TableRules.luau`, `endGame`. In game 1, `isNewBest` is only hidden from the event, but `data.bestScore = gameScore` is still written. Only the Echo points are subtracted.
- **Evidence:** in the seam, game 1 (every drain saved until the 360 s fallback) scores 70,300 and 206,050 table points. Normal games with the same policy score 11,400–28,150.
- **Impact:** from game 2 on, "X from your best" and NEW BEST are out of reach for hours. That's the same problem GDD change 8 fixed for Echo points.
  - With the real tutorial the Echo comes earlier, so game 1 will be shorter than here. It still runs with unlimited saves until then.
- **Proposal:** don't write `bestScore` from game 1 (or cap it at the median of ball-1 scores), and start the best at game 2.

### QA-12: MINOR, DESIGN observation for game-designer: the gulp rate in Calm
The seam saw 8, 14 and 23 gulps in 149, 245 and 321 s, roughly one every 14–19 s. Every gulp wipes the lit lanes, so R-O-A-R may be hard to finish. Worth checking against the intended Calm-phase rate.

### Still open
QA-04: the ramp is rare (Competent 6 in 200 balls), and 74% of drains are outlanes.

## Notes
- `20_server` gained the two round-2 tests; `21_seam` now runs two game-1 seeds (11 and 12).
- The seam's flip policy is naive, so the game-1 lengths (10–12 min) are upper bounds for a player whose tutorial never fires the Echo.
