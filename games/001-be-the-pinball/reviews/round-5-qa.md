# Round 5 QA: full redesign pass (T1 + T2 + S1 + S2)

Build: commit b75fc74. `check.sh` reported 0 errors; `publish.py --saved` gave **version=74**. Every group was run on the
headless server as its own command. **77 passed, 1 failed** (`21_seam`, the 2-player seed 5, from QA-17). So version 74 isn't
all green, and lastGoodVersion stays 53.

| Group | Pass | Fail |
|-------|------|------|
| `00_boot` | 9 | 0 |
| `10_sim_checks` | 14 | 0 |
| `11_sim_tunnel` | 4 | 0 |
| `12_sim_bot` | 6 | 0 |
| `13_sim_kickback` | 2 | 0 |
| `20_server` | 15 | 0 |
| `21_seam` | 5 | **1** |
| `22_hunt` | 5 | 0 |
| `23_round` | 6 | 0 |
| `24_s2` | 11 | 0 |

(`24_s2` first failed 10/1 on a test bug, then passed 11/0 after the fix; see "Test changes".)

## Key numbers
- **Tunnel:** 0 failures out of 10,000 balls each at r = 4, 7.2 (GROW), 8.8 (MegaGrow) and 1.6.
- **rampWindow:** L 6 steps (25 ms, delays 32–37; ≥ 6 passes, but with no margin); R 0.
- **`Checks.rivalBump`:** all 6 cases pass:
  - equal head-on −89.3 (want −90);
  - GIANT mass ratio 3.24;
  - Iron Shell x0.70;
  - minimum separation 24.9;
  - no pass-through;
  - the no-rival baseline is identical for 8 s.
- **Bot:**

  | Policy | Balls | meanLife | Target | reachTop | perfectRate | Stuck |
  |--------|-------|----------|--------|----------|-------------|-------|
  | None | 200 | 12.0 s | ≤ 13 | – | – | – |
  | Competent | 200 | 50.4 s | 38–52 | 0.58 | 0.253 | 0 kicks |

  - **Ramp:** 34 of 180 Competent balls (**18.9%**, target 8–25%) across seeds 11, 12 and 13 (60 balls each).
  - **Outlane share** (recorded only): 0.550.
  - **Kickback loops:** 0 out of 10 on each side.
- **Seam (Wire.playFromEvent, strict 15 Hz reports, 1 frame = 1/60 s):**
  - **Solo, seeds 1–3:** 0 rejections and 0 strikes. Out after 3 lost balls (drains and gulps), then an early end to Results. Scores 9,925 / 6,025 / 5,150.
  - **New, 2 players with rival collisions, seeds 4–5:** each sim treats the other ball as a rival (exact position, view time = now), and RivalBump becomes a Bump claim. Both players go Out, then Results.
    - Seed 4: 0 bumps, clean.
    - Seed 5: 2 bumps, **both rejected as `Far`** (QA-17).
- **Server:** S1 and S2 are unchanged and green:
  - Balls / Out / entry / early end / LOBBY / podium;
  - Rex loss and rescue;
  - Bump and KNOCKOUT;
  - every-hit scoring and the 15/s cap;
  - ghost tier stream and callouts;
  - the potion cap, abilities and migration.

## Issues

### QA-17: MAJOR: fast rival bumps are rejected as `Far`, so KNOCKOUT credit is lost on the hits that matter. Owner: WP-Server
- **Where:** `src/server/Game/Pvp.luau`, `tryBump`, in two places:
  - `sampleNear` picks the victim's nearest tracked sample, up to `SAMPLE_SLACK` = 0.12 s from vt (line 28);
  - the distance check then allows only `rA + rB + PosSlack` (16 for two normal balls), with no allowance for how far the victim moved between that sample and vt.
- **Evidence:** in `21_seam` 2-player seed 5, P2's two RivalBumps at t = 1.72 and 1.98 (both balls just launched, moving about 200+ studs/s) came back `Far`.
  - With 15 Hz reports, the nearest sample can be 0.033 s off, which is 7–10 studs at those speeds. Touching balls are already 8 apart, so the claim lands just over 16.
  - The seam is the best case (exact rival positions, no network delay), so real clients will see this more often.
- **Fix:** interpolate the victim's position at vt between the two bracketing samples. Or add `speed × |s.t − vt|` to the allowed distance, keeping `PosSlack`.

### QA-18: MAJOR: the results card can get stuck on screen, hiding the lobby buttons. Owner: ui-engineer
- **Where:** `src/client/UI/Hub.luau:924-930`. The 12 s auto-hide is skipped if a panel (Shop/Squad) is open at that moment, and nothing hides the card later: `PanelClosed` only calls `Hub.refresh()`. The results card has no PLAY or close button (line 552).
- **Impact:** `UI/Round.luau:177` hides the lobby column (PLAY/SHOP/SQUAD) while `Ctx.hubVisible`. A player who opened the Shop during Results is left with a card they can't dismiss and no PLAY button. They recover only by being auto-entered into the next round (which needs input within 60 s) or by rejoining.
- **Fix:** on `PanelClosed`, hide the card if its 12 s are up. Also add a CONTINUE/close button to the results card.

### QA-19: MINOR: lobby walking doesn't count as activity, so a player who only walks misses the next round start. Owners: WP-Server and ui-engineer
- **Where:**
  - `src/server/Game/Cycle.luau:277`: candidates need `lastInputAt` within `IdleStayInLobby` (60 s);
  - `src/client/Table/Input.luau:217-223`: `Play("Input")` is only sent while `Ctx.inGame` (nudges) or for UI taps (`Ctx.input`). Character movement in the lobby sends nothing.
- **Impact:** a player who goes Out early, presses LOBBY and walks around the terrace isn't auto-entered when the next round starts. In Intermission there's no PLAY button (`Round.luau:179` shows it only while Playing), so they wait for the round to start and then late-join. That's not a softlock, but they miss the start of the core loop.
- **Fix:** send a throttled `Input` while `Humanoid.MoveDirection` isn't zero in the lobby, or show "JOIN NEXT ROUND" during Intermission.

### QA-20: MINOR: the podium Fossils don't appear on the results card. Owner: WP-Server / ui-engineer (to verify)
`Cycle.snapshot` credits the podium Fossils (`Economy.credit`) after `endGame`'s `FossilsEarned`, which the card shows. No FossilsEarned or line is sent for the podium bonus, so the card's total is lower than the balance change for the top 3. Suggest a podium line in `RoundResults`.

### Observation (game-designer / WP-Table): rivals collide in the shared plunger lane at round start
Both QA-17 bumps came about 1.7–2.0 s after a simultaneous launch. Every player launches at round start into the same plunger lane, so start-of-round bumps are frequent. Consider ignoring rivals until the ball leaves the plunger lane (or for the first ~2 s after a launch). The KNOCKOUT launch grace (3 s) already ignores them for KOs.

## Play-through review (code read): lobby → PLAY → round → Balls 3→0 → OUT → spectate → LOBBY → results → next round
- **Lobby → round:**
  - Candidates (input ≤ 60 s) are auto-entered at round start.
  - PLAY late-joins while Playing with ≥ 90 s left; otherwise it shows a "Wait" toast with the countdown.
  - Busy guards stop double taps.
  - Issue: QA-19.
- **Round:**
  - `BallLost` / `BallReady` / `GameOver{Out}` work, and Balls is server truth (tested).
  - A drain while held is refused, so gulp plus drain is one loss (tested).
  - No double count found: `loseBall` is idempotent per ball, and the KO is paid once (tested).
- **OUT → spectate:**
  - The OUT card with LOBBY appears; `Ctx.idleCameraMode` gives Spectate while InRound and Out without InLobby.
  - `SpectateTarget` names the leader.
  - A solo Out ends the round at once, so the card is replaced by Results (tested).
- **LOBBY:** `Hub "Lobby"` sets Out and InLobby, moves the avatar to the terrace and sends the personal `RoundResults`. Re-entry is blocked ("Entered", tested).
  - At round end the card opens a second time with the final rank. That's intended, but the player may be mid-walk; acceptable.
- **Results → next round:**
  - The card auto-hides after 12 s (except QA-18).
  - Out and InRound reset at Results; Intermission lasts 20 s, then auto-entry with 3 fresh balls (tested).
- **No softlocks found in the server loop.** The UI dead end is QA-18.

## Test changes
- **`10_sim_checks`:** + `Checks.rivalBump` (every case printed).
- **`11_sim_tunnel`:** radii 4, 7.2, 8.8 and 1.6.
- **`12_sim_bot`:** None ≤ 13; Competent meanLife 38–52. The ramp test is now `rampBalls / balls` over 3 seeds × 60 balls, 8–25%, with the outlane share recorded.
- **`21_seam`:** a multi-player engine (`playRound(seed, n, cap)`), with solo seeds 1–3 and 2-player rival seeds 4–5. Knockout and bump counts are reported.
- **`24_s2`:** the 15/s-cap test reuses elements when the table has fewer than 16, since RampPostR is gone. A repeat comes ≥ 0.28 s later, past every element cooldown. This was a test bug.
