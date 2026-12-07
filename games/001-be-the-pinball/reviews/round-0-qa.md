# Round 0 QA: Be the Pinball: Ghost Rex (M1 gate: table sim + game flow + ghost reveal/catch)

Build: `scripts/check.sh` 0 errors / 0 warnings / 0 parse errors; `publish.py --saved` **version=22**.
Every group was run on a real headless server: `python3 scripts/luau_test.py 001-be-the-pinball --version 22 tests/<file>`.
No client modules were tested (headless rule). The real client runtime (`src/client/Table/`) was in progress and not in scope.

## Test results (version 22)

| Group | File | Pass | Fail | Wall time |
|-------|------|------|------|-----------|
| Boot | `tests/00_boot.luau` | 7 | 0 | < 5 s |
| Sim checks | `tests/10_sim_checks.luau` | 12 | 0 | ~6 s |
| Tunnel | `tests/11_sim_tunnel.luau` | 3 | 0 | ~23 s |
| Bot | `tests/12_sim_bot.luau` | 3 | **1** | ~36 s |
| Server | `tests/20_server.luau` | 12 | 0 | < 5 s |
| Seam (draft) | `tests/21_seam.luau` | 2 | **1** | ~10 s |
| Hunt | `tests/22_hunt.luau` | 4 | **1** | < 5 s |

**Total: 43 passed, 3 failed.**

Key numbers:
- **Boot:**
  - Shared 25, Lib 5, Server.Game 29 and Server.World 8 modules all `require` cleanly.
  - World: 1,342 parts (budget 4,500). It's idempotent, has every contract-9 anchor and table piece, 0 unanchored parts, 1 Atmosphere and a HeroCamera.
  - AudioIds: 20 entries, all numbers. Content: 232 dotted `Content.*` paths from a grep of `src` all resolve.
- **Checks:**
  - layout clear; fallTime 2.638 s; relaunch 0.904 / 1.004 s.
  - camera minimum margins: 4:3 0.17, 16:9 0.19, 19.5:9 0.14.
  - reach L tip/pivot 315/315, R 315/216; cradle L/R 1.467 s.
  - skill shots for lanes 2, 3 and 4 pass, and the Config SkillSpeeds sit inside the calibrated runs. Lane 1 is unreachable (the known DESIGN ISSUE).
  - stuck: 0 of 1,000 drops (longest slow 2.50 s); perf 0.0149 ms per 60 Hz frame.
- **Tunnel:** 0 failures out of 10,000 balls at r = 4, 12 and 1.6.
- **Bot:**

  | Policy | Balls | meanLife | median | reachTop | perfectRate | stuckKicks | rescues | Other |
  |--------|-------|----------|--------|----------|-------------|------------|---------|-------|
  | None | 200 | 11.3 (target ≤ 12) | – | – | – | 0 | 0 | |
  | Competent | 200 | 45.4 | 31.1 | 0.61 | **0.440** (target 0.25–0.35) | 0 | 0 | ramps 7; drains: 158 outlane, 42 centre |
  | Random | 50 | 31.8 | – | – | – | 0 | 0 | |

- **Server:** every required scenario passes:
  - a wrong-place bumper claim is rejected (Far and Inconsistent);
  - a right-place claim scores 100 x multiplier (x1 and x3), and a bumper inside its cooldown is dropped;
  - the 13th hit in a second is dropped;
  - 3 drains give BallReady 2 and 3, then GameOver and FossilsEarned;
  - ball save works once per ball;
  - R-O-A-R takes the multiplier from x1 to x2, arms the kickback and resets on a drain;
  - the kickback fires once per arming;
  - Play again works;
  - game 1 saves every drain until EchoBonk, and Echo points stay out of the best score;
  - Flip spam is capped and a remove mid-game is clean;
  - `Sys.errors` is empty throughout.
- **Seam (draft):** a real `Sim` with a simple flip policy plays full games through `Test.Play`, with strict 15 Hz `Test.Report` on the fake clock.
  - It uses a local contract-4.3 mapping until `Wire.playFromEvent` exists, and it already handles Gulp, GulpSpit, RexRescue, Impulse and BallReset.
  - Seeds 2 and 3 are clean: 0 rejections, 0 strikes, GameOver after 3 balls, scores 24,100 and 2,150.
  - **Seed 1 fails on QA-01.**
- **Hunt:**
  - SpawnGhost → RevealRequest → GhostCatch scores tier points x species x multiplier, and sends GhostReveal (witness "full"), GhostCatch and GhostGone.
  - Hidden, far and double catches are rejected, and the server reveals from the ball track.
  - Assists work.
  - The ambient population fills to its target, and the frame decodes.
  - **One fail: QA-02.**

## Issues (prioritised)

### QA-01: BLOCKER: every Spine Ramp ride strikes the ball and resets it (points rolled back). Owner: WP-Server
- **Where:** `src/server/Game/Track.luau:114` (`Geo.inBounds(sample.x, sample.y, 4)` applied to every report state), with `Geo.bounds` x0 = −90 (`src/server/Game/Geo.luau:16`).
- **Evidence:** `21_seam` seed 1.
  - Reports in state Ramp at (−100.8, 237.0) and (−107.4, 245.8) fail the bounds check. The ramp path goes out to x −108 (`Layout.rampPath`).
  - The result is 2 visible strikes, then a third strike, then `BallReset{reason="Strikes"}` and `Score.rollback` of the last 10 s.
  - The ramp is the only part of the table outside the playfield box.
- **Repro:** Run `tests/21_seam.luau` and look at the "strike" lines for seed 1. Or: StartGame, then `Test.Report(ps, -100, 237, 0, 0, "Ramp", true)` three times. The result is a BallReset.
- **Fix:** skip the bounds check (or use a ramp-path box) for Ramp, Tunnel, Nest and Held states, and keep it for Play and Plunger.

### QA-02: MINOR: a rejected RevealRequest burns the once-per-ghost flag. Owner: WP-Server
- **Where:** `src/server/Game/Ghosts.luau:291-294`. `ps.revealRequested[id] = true` is set before the existence, state and range checks.
- **Evidence:** `22_hunt` "RevealRequest from out of range…" gives Far, then an in-range request gives `Once`.
- **Impact:** small. Server-side track reveals (`Ghosts.step`) still reveal the ghost when the ball is within RevealRange. But a lagging client's early request loses the "reveal by request" path for that ghost (the PosSlack margin is wasted).
- **Fix:** set the flag only after the request passes, or only on a Far result once the ghost was in range.

### QA-03: DESIGN ISSUE for game-designer: Competent perfectRate is 0.44 (target 0.25–0.35). Owner: game-designer, tuned by WP-Table
- **Evidence:** `12_sim_bot`, 200 Competent balls (reaction 0.07, jitter 0.035): 537 perfects out of 1,221 flip hits. Every other 12.2 target passes.
- **Proposal:** narrow `Flipper.PerfectWindow` from 0.06 to about 0.045 and re-run `12_sim_bot`. Game 1 keeps 0.12. Not tuned silently.

### QA-04: DESIGN observation for game-designer / WP-Table: the Spine Ramp is almost never made, and outlanes take most balls
- **Evidence:** Competent: 7 ramps in 200 balls (about 9,000 s of play); Random: 2 in 50 balls. 79% of Competent drains are outlanes (158 of 200); None: 33 of 200.
- **Caveat:** the bot doesn't aim, so humans will make more ramps. But ramps and combos are a main score source (2,500 / 5,000), and the M1 "feels good" proxy says the ramp is hard to find.
- **Ask:** a reachability check (for example, the share of flip hits whose trajectory enters the ramp channel) and a look at the outlane width and inlane guides.

### QA-05: MAJOR (risk): game 1 can't end unless the client's Echo bonk arrives. Owner: WP-Server (with the game-designer)
- **Where:** `src/server/Game/TableRules.luau:451-457`. `echoPending` saves every drain, with no limit, until `tutorialEchoDone`.
- **Intent:** this is the GDD's design (rule 355). But if `Hunt/Tutorial` fails, errors, or the player never grows or bonks, a new player's first game never ends. AFK ends it only after 180 s with no input, and flipping counts as input. That is a first-session softlock on the client's beat.
- **Fix:** a server fallback, for example after N saved drains, or about 6 minutes in game 1, or if TutorialGrow was never sent X s after TutorialCatch, stop the infinite save (or let the server grant the Echo).

### QA-06: MINOR: Play and Hub handler errors are invisible to tests. Owner: WP-Server
- **Where:** `src/server/Game/Net.luau:264-267` and `:288-291`. A thrown handler error only calls `warn` and returns "Error". It isn't added to `Sys.errors`, so `expect(#Sys.errors == 0)` can't catch handler crashes.
- **Fix:** append to `Sys.errors`, the same way `safe()` does.

### QA-07: MINOR: `Onboarding.tryTutorialGrow` stores `os.clock()` in `ps.tutorial.growAt`. Owner: WP-Server
- **Where:** `src/server/Game/Onboarding.luau:59`. The value is unused today, but it's inconsistent with `Clock.now()`, which breaks under the fake test clock if it's ever used. Use `Clock.now()`.

### Note for WP-Table (client runtime, not a bug yet)
The seam shows the client **must** apply these for its own ball, as contract 6.4 says:
- `Gulp` → `Sim.hold("Held")`;
- `GulpSpit` / `RexRescue` → `Sim.release`;
- `Impulse` → `Sim.impulse`;
- `BallReset` → `placeInPlunger`.

Without them, every gulp (2–6 per game, in every phase) gives strikes → BallReset. Gulps start within about 30 s of the first launch, even in Calm.

## Play-through review (server scope only)
- **Join → Play → 3 balls → GameOver → Play again:** the flow works through `Hub("Play")`, as covered by `20_server`.
- **Remove mid-game:** clean.
- **Spam:**
  - Flip spam is capped (≤ 20 per second, 60 per second in total).
  - Unknown kinds, a string charge, NaN and future t are all rejected without errors.
- **Not covered yet** (needs the client, or not in M1 scope):
  - the intro;
  - mobile input;
  - character-load races;
  - UI hide paths;
  - `SimulateCycle`, the Crown, Potions, the Nest and Shop/Economy scenarios from 12.4. These are planned for the M2 round.

## Test notes
- `21_seam.luau` is a DRAFT. It uses `Wire.playFromEvent(ev, serverT)` when that exists, and accepts either `(kind, {args})` or `(kind, a1, a2, …)` returns. Otherwise it falls back to the local contract-4.3 map.
- Headless budgets are comfortable. Run each file as its own `luau_test.py` command; together they need well under 300 s.
