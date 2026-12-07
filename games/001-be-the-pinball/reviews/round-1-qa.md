# Round 1 QA: Be the Pinball: Ghost Rex (M1)

Build: commit 1dc80fa. `check.sh` reported 0 errors; `publish.py --saved` gave **version=23**. Every group was run on the
headless server as its own `luau_test.py` command.

## Results (version 23)

| Group | File | Pass | Fail |
|-------|------|------|------|
| Boot | `00_boot` | 8 | 0 |
| Sim checks | `10_sim_checks` | 12 | 0 |
| Tunnel | `11_sim_tunnel` | 3 | 0 |
| Bot | `12_sim_bot` | 4 | **1** |
| Kickback (new) | `13_sim_kickback` | 1 | **1** |
| Server | `20_server` | 16 | 0 |
| Seam | `21_seam` | 4 | **1** |
| Hunt | `22_hunt` | 5 | 0 |

**Total: 53 passed, 3 failed.**

### What changed this round
- **Boot:** the 13 client modules (Bus, Wire and every module under `Client.Table`) now `require` headlessly with no failures and no yields. The claim holds: nothing touches LocalPlayer or Workspace at require time.
- **Fixes verified:**
  - **QA-01 fixed:** a ramp ride along `Layout.Default.rampPath` with strict reports gives 0 strikes and 0 BallResets. A Play report at x −106 is still rejected.
  - **QA-05 fixed (server side):** game 1 with no GROW ends normally after `EchoFallbackGameCap`, and with GROW but no Echo it ends after `EchoFallbackAfter`. Both give a GameOver and gamesPlayed = 1, and inputs keep the player active.
  - **QA-02 fixed:** a far RevealRequest no longer uses up the flag.
  - **QA-06 fixed:** an injected handler error reaches `Sys.errors`.
  - **QA-07 fixed:** `growAt` now uses `Clock.now()`.
- **Seam:** it now uses the real `Wire.playFromEvent`.
  - Seeds 1–3 give 0 rejections, 0 strikes and GameOver ("Over") after 3 balls, with scores 30,900 / 24,100 / 2,150 and 2–6 gulps handled.
  - The `playFromEvent` mapping checks pass: local-only events give nil, a bad bumper id gives nil, FlipHit args are correct, and `reportFlags` is a number.
  - **The game-1 seam fails on QA-08.**
- **Bot:** at `PerfectWindow` 0.045, Competent (200 balls): meanLife 48.2, reachTop 0.63, perfectRate **0.430**, 0 stuck, 0 rescues. None: meanLife 11.3.
  - Sensitivity runs (80 balls): jitter 0.05 gives perfectRate 0.394; jitter 0.07 gives 0.431.

## Issues (prioritised)

### QA-08: BLOCKER: the right kickback loops forever (WP-Table)
- **Where:** the R kickback shot, `Sim/init.luau:841-847` with `Layout` `kickback.R = box(77, 90, 18, 34)`. The shot is straight up at `Game.KickbackSpeed`.
- **Evidence:** `13_sim_kickback`, 10 of 10 trials loop. With unlimited kickback the ball goes up the right outlane to about y 296, comes back down the right side (|x| never below 53), and refires: 14 kicks per 60 s with 0 scoring events. The left kickback returns to the playfield in 10 of 10 trials.
- **In play:** `21_seam` game-1 seed 11 got 181 KickbackFire in 900 s, the score was frozen at 8,700, there were no drains and no GameOver.
- **Why it's a blocker:** game 1 (`kickbackUnlimited`) can't drain, so the QA-05 fallback never fires. A new player watches a ball loop forever, and their flips keep them out of AFK. In later games the right kickback just wastes the shot.
- **Fix:** aim the R shot (a small inward vx, as on the left, or a deflector at the top of the right outlane) so it reaches the playfield. Add a Checks case. `13_sim_kickback` is the acceptance test.

### QA-03 (still open): DESIGN ISSUE for game-designer, investigated by WP-Table: perfectRate doesn't respond to the window
- 0.06 gives 0.44, and 0.045 gives 0.43. More press jitter doesn't lower it in a straight line either (0.05 gives 0.39, 0.07 gives 0.43). So the rate isn't driven by `PerfectWindow`.
- The likely cause is the bot's look-ahead plan. It presses at contact − lead, so most hits land within the window by construction. It may also be how "carried" hits after the press are counted.
- **Ask:** WP-Table should log a histogram of (hitT − pressT) in `Bot.play`. Then either set the window from that histogram (≤ 0.03 looks needed) or accept that the Competent bot is more precise than a phone player and tune against `Random` (0.29).

### QA-09: MINOR: the client has no Held timeout (WP-Table)
- **Where:** `Table/init.luau:194-213`. If a `GulpSpit` or `RexRescue` is ever missed, for example when the hold is ended by `Rex.step`'s `not h.run` path or by the server game ending, the sim stays Held. The verdict timeout only covers Draining.
- **Fix:** if the sim has been Held for more than `Rex.GulpHold` + 3 s, send `Play("Resync")`.

### QA-10: MINOR: a Gulp that arrives while the sim isn't in Play is ignored (WP-Table)
- **Where:** `Table/init.luau:195`. Latency races (for example a just-launched ball, or a Ramp entry) leave the server holding the ball while the client reports Play. After `HeldGrace` that gives strikes and then a BallReset.
- **Fix:** hold whenever the state isn't Off, Draining or Nest, or let the server skip gulps for balls whose last sample isn't Play (it may already do this).

### QA-04 (still open): DESIGN observation
Competent makes 8 ramps in 200 balls, and 79% of its drains are outlanes. Unchanged.

## Client Table review (read as a player)
- **Same-frame flip: OK.**
  - `Input` and `TouchControls` call `Sim.setFlip` in their InputBegan and InputEnded handlers.
  - One `BindToRenderStep` at Camera priority runs `Sim.advance`, then `Flippers.update`, then the camera.
  - Each touch InputObject is tracked separately, and a focus loss releases every press.
- **Intro: no softlock.** The callback always runs once: at the end, on a skip, on `stop`, or from a safety timer (duration + 1.5 s).
- **Nest: no softlock.**
  - A missing NestEnter or NestDenied is caught by a tunnel timeout plus a hard timeout.
  - The exit is sent ≥ 1.05 s after entry (the server needs 1.0 s), and a GameOver or reset aborts the visit.
- **Verdicts: OK.**
  - BallReady, BallSave and GameOver set the sim verdict.
  - A Drain with no verdict sends a Resync every 3 s.
  - GameState resyncs the ball and lanes.
  - After GameOver the camera goes back to the hub once 2.1 s pass (guarded by a token).
- **Gulp handling:** Gulp holds the ball and GulpSpit / RexRescue release it, but only for the victim. Impulse, BallReset and the size events are applied. See QA-09 and QA-10.
- **Camera:** `Checks.camera` passes at 4:3, 16:9 and 19.5:9 (minimum margin 0.14). I didn't run the client camera itself; it can't run headlessly.

## Test notes
- `21_seam` now sends `Play("Input")` every 10 s of sim time, to stand in for a real player's screen taps. Without it, a looping game-1 ball ended by AFK, which hid QA-08.
- `13_sim_kickback.luau` is new: 10 seeded outlane drops per side with unlimited kickback; a trial with more than 4 kicks and no scoring event counts as a loop.
