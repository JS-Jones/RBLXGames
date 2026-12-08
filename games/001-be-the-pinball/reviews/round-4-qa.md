# Round 4 QA: Be the Pinball: Ghost Rex

Build: main at aaba2cd. `check.sh` reported 0 errors; `publish.py --saved` gave **version=52**. Every group was run on the
headless server as its own command. **68 passed, 2 failed (both in `21_seam`, same cause: QA-16).** So version 52 isn't
all green, and lastGoodVersion stays 47.

| Group | Pass | Fail |
|-------|------|------|
| `00_boot` | 9 | 0 |
| `10_sim_checks` | 13 | 0 |
| `11_sim_tunnel` | 3 | 0 |
| `12_sim_bot` | 6 | 0 |
| `13_sim_kickback` | 2 | 0 |
| `20_server` | 23 | 0 |
| `21_seam` | 7 | **2** |
| `22_hunt` | 5 | 0 |

## Key numbers
- **World:**
  - 1,859 parts, idempotent.
  - The Haunts folder has 4 models.
  - The client Table, Bus and Wire modules (14) load headlessly.
- **New: Models builders:** all 49 calls (every builder, with representative arguments) build a Model with a PrimaryPart, 1–400 parts, and every part anchored. This would have caught the `Theme.Potions.PedestalEmpty` bug, which the World hid behind its fallback builders.
- **rampWindow:** L 8 steps (33 ms, delays 29–36; asserted ≥ 6); R 0 steps (recorded only).
- **Bot (200 balls each):**

  | Policy | meanLife | reachTop | perfectRate | Ramps per ball | Outlane share | Stuck / rescues |
  |--------|----------|----------|-------------|----------------|---------------|-----------------|
  | None | 12.1 s (≤ 12.5) | – | – | – | – | – |
  | Competent | 73.3 s (40–120) | 0.67 | 0.252 | **0.210** (8–25%) | 0.687 | 0 / 0 |

  Outlane share across 3 seeds of 40 balls each: **0.576** (68 of 118). This is recorded only; the baseline is about 0.64.
- **Kickback:** 0 of 10 loops on each side.
- **Server (new tests):**
  - **OTHERS_GAME:**
    - not counted for a solo game;
    - counted (progress 1, done, ChallengeTick) when the game ends with 2 non-AFK players;
    - not counted for a leave.
  - **Retired ids:** RAMP_3 and FRIEND_GAME re-roll the day to a fresh set of 3 outside a game.
  - **Warm flag:**
    - not sent for a warm-tier ghost or the Rex out of TintRange + PosSlack;
    - sent just inside that range;
    - sent at any range once the ghost is revealed;
    - the Rex is warm inside range.
- **Seam:**

  | Run | Rejections | Strikes | Ending | Details |
  |-----|------------|---------|--------|---------|
  | Normal games | 0, except seed 1 | 0 | GameOver "Over" | seed 1: 1 rejection |
  | Game 1, no beats | 0, except seed 11 | 0 | GameOver "Over" | switch at 240.0 s; seed 11: 1 rejection |
  | Game 1 + beats | 0 | 0 | GameOver "Over" | switch at 88.0 s |

  - No BallReady comes after the switch, so the first lost ball after the switch ends game 1.
  - Game-1 durations: 242, 245, 311 and 326 s; median 278 s.
  - Ramps now happen in seam play (RampEnter 1–4 per game).

## Issues

### QA-16: MINOR (fails the seam's "0 rejections"): the server's per-bumper cooldown drops a legal hit. Owner: WP-Server
- **Where:** `src/server/Game/TableRules.luau:278`, `RateLimit.window(ps, "Bumper" .. id, 1, Config.Bumper.Cooldown)`.
  - It measures **arrival** time (`Clock.now()`).
  - The sim allows a re-hit exactly `Bumper.Cooldown` (0.12 s) of **sim** time later (`Sim/init.luau:549`).
- **Evidence:** `21_seam` seed 1 rejected `BumperHit(L) Rate` at t = 445.03, and game-1 seed 11 at t = 245.22. Both came from frame quantisation alone (events batch per 1/60 s frame). Real network jitter makes it more frequent.
- **Effect:** a lost 100 x multiplier point hit. There's no strike or reset.
- **Fix:** give the window jitter slack, for example `Config.Bumper.Cooldown - 0.05`. Or key the cooldown on the claim's `t` (already clamped to [now − 2, now + 0.25]) and keep the 12-per-second cap on arrival.
- The `BumperAll` 12/s window may need the same slack.

## Play-through review: game 1 up to the Echo bonk (client code read)
- **"BALL N OF 3": OK.** The banner is suppressed when `p.game1` or the Game1 attribute is set (`UI/Events.luau:144-155`). The Launch prompt has a 1.3 s fallback if Hunt/Tutorial never prompts.
- **LAST BALL: OK.** `watchGame1LastBall` (`UI/Events.luau:116-133`) fires once, on a Balls change from more than 1 down to 1. It's delayed 0.4 s so the priority bonk banner doesn't clear it, and it resets on GameStart.
  - **Edge (MINOR, UI):** with an extra ball, the switch sets `1 + extraBalls` = 2, so the banner shows later, at the 2 → 1 drain. That's correct. But this path doesn't show a plain "BALL 2 OF 3" either (suppressed in game 1), so the extra ball isn't announced. Acceptable.
- **Jackpot banner: OK.** It's shown only on `TutorialAck{step="Echo", ok=true}` (`UI/Events.luau:309-312`). The local RexEchoBonk keeps the shake and sound.
  - **MINOR:** on a refused Echo, the bonk shake and sound already played, with no points. The Echo is re-armed (`Hunt/Tutorial.luau:561-567`). If the refusal is "Size" (GROW ran out), the re-armed Echo can't be bonked, and the server fallback (GROW end + 20 s) closes the beat. That's not a softlock; it could prompt GROW again sooner.
- **Refused beats: OK.**
  - Catch: the Raptor re-spawns at the last position or the rescue waypoint, the stale GROW prompt is cleared, and the flask is removed.
  - Grow: the director spawns a fresh flask and the Echo and rumble are cleared.
  - Every beat keeps its fallback timer, and out-of-order or "Done" claims get no ack and need none (QA-15).
- **No new softlocks found.** Every game-1 seam run reaches GameOver ("Over").

## Test changes
- **`00_boot`:** builds every Models builder; Haunts must have 4 models.
- **`10_sim_checks`:** rampWindow L ≥ 6 is now asserted (R recorded only).
- **`12_sim_bot`:** Competent ramps per ball 0.08–0.25; outlane share recorded (single run and 3 seeds).
- **`20_server`:** OTHERS_GAME (solo, two players, leave), the retired-id re-roll, and the warm flag for ghosts and the Rex.

---

## R4b (QA-16 fix: the per-bumper cooldown runs on the claim's t, with 0.03 s slack, and claims must move forward in t)

Build: commit 8e07a0f. `check.sh` reported 0 errors; `publish.py --saved` gave **version=53**. Since v52, `src` changed only in
`TableRules.luau`, `Registry.luau` and `MetaTuning.luau` (the QA-16 fix), so I reran only the affected groups.

| Group | Pass | Fail |
|-------|------|------|
| `20_server` | 24 | 0 |
| `21_seam` | 9 | 0 |

- **`20_server` (new test):**
  - rejected as `Rate`: a back-dated claim (t − 0.5 s) and a claim inside cooldown − slack;
  - accepted: a claim just inside the slack, and the other bumper on its own;
  - the arrival-time cap holds: ≤ BumperMaxPerSec hits accepted in one tick, even with claims spaced out in t.
- **`21_seam`:**
  - all 7 games have 0 rejections and 0 strikes, and end with GameOver "Over" (the two QA-16 rejections are gone);
  - game 1 switches to its last ball at 88 s with beats and at 240 s without;
  - median game-1 duration 278 s.
- **QA-16: fixed.** The other groups (`00`, `10`, `11`, `12`, `13`, `22`) were green on v52 and their code is unchanged.

**All green: status.json lastGoodVersion = 53.**
