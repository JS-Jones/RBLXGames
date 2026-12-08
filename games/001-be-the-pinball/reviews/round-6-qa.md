# Round 6 QA: the round-5 fixes

Build: commit 0c093ec. `check.sh` reported 0 errors; `publish.py --saved` gave **version=77**. Every group was run on the
headless server as its own command.

| Group | Pass | Fail |
|-------|------|------|
| `00_boot` | 9 | 0 |
| `10_sim_checks` | 14 | 0 |
| `11_sim_tunnel` | 4 | 0 |
| `12_sim_bot` | 6 | 0 |
| `13_sim_kickback` | 2 | 0 |
| `20_server` | 15 | 0 |
| `21_seam` | 6 | **1** (new 2-player sweep, QA-21) |
| `22_hunt` | 5 | 0 |
| `23_round` | 6 | 0 |
| `24_s2` | 11 | 0 |

**Total: 78 passed, 1 failed.** Every group that existed in round 5 is green on v77. The one failure is the new
2-player sweep I added to confirm QA-17, and it found a new desync (QA-21). **I did not set lastGoodVersion**
(it stays 53): the Producer decides whether QA-21 blocks it.

## Fixes confirmed
- **QA-17 (bump interpolation):**
  - The 2-player seam has 0 rejected Bumps.
  - Seed 4: 2 bumps, both accepted.
  - Seed 5: no longer bumps at all. Both early bumps were launch-lane bumps, which the launch grace now ignores, so seed 5 can't show a KO.
  - So a sweep over seeds 6–15 (2 players each) confirms it instead: **22 bumps, all accepted, 2 KNOCKOUTs credited**, 0 strikes.
- **QA-20:** `RoundResults.podiumFossils` is 50 for 1st, 30 for 2nd and 0 for 3rd (below PodiumMinPoints), and 0 in a solo round. This is a new assertion in `23_round`.
- **QA-18 and QA-19:** these are client-side, so the headless server can't run them. The code read: CONTINUE is on the results card, the card closes after a panel closes, and lobby walking sends a throttled `Input`. Not re-verified at runtime.
- **The rest is unchanged:**
  - None 12.0 s, Competent 50.4 s, perfectRate 0.253;
  - ramp balls 18.9% (34 of 180);
  - rampWindow L 6 (exactly at the minimum, no margin);
  - rivalBump all cases pass;
  - 0 tunnelling at 4 / 7.2 / 8.8 / 1.6; 0 kickback loops.

## Issues

### QA-21: MINOR: a rival bump at the top of the launch lane causes a plunger desync (GateReturn "Late", relaunch "State"). Owners: WP-Table and WP-Server
- **Repro:** `21_seam` sweep, seed 7 after seed 6. Player Seam1:
  - It launches at sim t 28.40 and reaches the top of the launch lane, (98, 274) at 30.52.
  - A `RivalBump` there (the rival is at the lane exit) knocks it back down the lane. It falls to the plunger, bounces once, and settles.
  - The sim emits `GateReturn` at 35.74, which is 7.3 s after the launch. The server refuses it as `Late` (`TableRules.onGateReturn`: ≤ `SkillShotTime` 4 s after the launch, and no scoring since).
  - The client relaunches at 36.67; the server refuses that as `State`, because it still has the run in Play.
- **Effect:**
  - The server's `launchAt` stays at the old launch, which skews the ball save window, KO launch grace and skill-shot eligibility for this ball.
  - There are no strikes, and the ball keeps playing, so this is a desync, not a softlock.
- **Fixes (either):**
  - **WP-Table:** also ignore rivals while either ball is inside the launch-lane box (including its top, y ≥ 250 at x > 90), not only while it's in the plunger.
  - **WP-Server:** accept a `GateReturn` whenever the server track's latest samples are in the launch lane and below the gate, regardless of the 4 s limit (no points involved, so there's no exploit). Or have the sim auto-relaunch instead of emitting GateReturn after 4 s.

## Test changes
- **`23_round`:** podium test asserts `RoundResults.podiumFossils` (50 / 30 / 0, and 0 solo).
- **`21_seam`:** new test "2-player sweep, seeds 6-15": every Bump accepted, no strikes or rejections; KOs counted.
