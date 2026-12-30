# Tech contract: Spud Gets Up (M1 plan; at most 400 lines)

Owner: gameplay-engineer. Sources: `gdd.md` (f653d0f: reach rules R1-R4, shortcuts, zone lines 0/172/308),
`sheet.md`, `plan.md`, `advice.md` (both blocks binding), `style.md` (models, budgets), the binding rules in
`owner-notes.md`, and `decisions.md` 7-15 (the advisor's M1 review, binding). M0 (the fork sim, Verify, the feel-test
client) is built: Saved v66, 68/68.

## 0. Measured: how far a fling carries (`tests/14_fling.luau`, offline search 2026-12-30, Tuning.Id 2)
A fling = dig into the launch ledge, drive the chair off it, let go of HOLD; **cleared** = the chair comes to rest on
the landing ledge with HOLD up (no hook on landing). Gap = open span from the launch edge to the landing edge.
- **Standing dig:** the chair rests at the edge, digs between its wheels, one stroke (5-12 blocks, under 0.2 s).
- **Running swing:** the chair rests 7.5-9 back, digs AHEAD near the edge, hauls in and vaults on over the dig in one
  arc (pole vault, about 0.35 s). Needs **9 studs of runway**: impossible from a 4-wide lid or step.
- **Perfect** = best gesture and release block of a grid search (13,824 gestures). **Ordinary** = the widest gap that
  at least half of 117 sloppy copies clear (release +-0.1 s, stroke end +-0.5 studs), best of the 8 widest gestures.

| Landing (rise) | Standing perfect | Standing ordinary | Running perfect | Running ordinary |
|---|---|---|---|---|
| 8 down | 25.0 | 23.0 | 34.25 | 34.0 |
| 4 down | 21.25 | 20.0 | 30.75 | 30.0 |
| level | **16.5** | **15.0** | **26.0** | **25.5** |
| 3 up | 12.25 | 10.5 | 21.5 | 21.0 |
| 4 up | 10.75 | **unreliable** (under half land at any gap) | 20.75 | 20.0 |
| 8 up | none lands | none | none lands | none |

Reading it: one stroke and a wide release window make "ordinary" close to perfect, except standing flings upward
(a 5-block stroke: timing-critical). **Nothing lands 8 up without hooking** (a vault gains 7.3). Running beats
standing by 10 studs but needs 9 studs of runway. F4's 14-stud cap binds every running fling. Not measured: a
fling that ends in a hook (adds up to 9 of reach on arrival) and mid-air fork pogo; the bot proves those per obstacle.
Recommended (target 70-80 % of the best fling the launch spot allows):
- **Prologue cake 4** (step 2 top 8 to the trim top 6, a 4-wide step, standing, 2 down): **12** (about 70 %; the
  ordinary 15 at level clears it: right for the first fling).
- **1-7 Drawer Fling** (18-wide high shelf: running possible): **14** (F4 cap; 67 % of a running +4) **if** the drawer
  floor is at most 4 above the shelf and its lip is no higher than the floor; with the lip at (18, 138), 8 up, it is
  a fling-and-hook, which this table doesn't cover (the bot proves it in B0).
- **2-4 Treacle Gap** (J3 is a 4-wide lid: standing only, 3 up): **9** (73 % of 12.25). The placeholder 12 is 98 % of
  perfect and above the ordinary 10.5: an expert-only jump on a route move.

## 1. Reuse
**Kit (`lib/Kit`, configured in `src/server/Game/KitConfig.luau`, never forked):**
| Kit part | M | Use and settings |
|---|---|---|
| `Server` Start + `Store` / `Lib.Data` | M1 | blob `Spud_v1`, `saveOptions = { sessionLock = true, loadFail = "kick" }` (006), autosave 60 s, BindToClose |
| `Net` | M1 | every game remote in `KitConfig.remotes()` (006 pattern); `ForkSegment`/`ForkState` stay raw (array args) |
| `Prestige` | M1 | generation: `base 0, growth 0, bonus 0`, `busy(h)` = phase ~= "Summit", `reset(h, data)` = Rebirth.reset |
| `Clock`, `RateLimit`, `Hooks` | M1 | every server timer runs on Clock (tests step it) |
| `UI.HudLayout`, `Tooltip`, `Feed`, `Format` | M1 | every HUD element a slot (`src/client/HudSlots.luau`); hints; toasts |
| `UI.ProgressMap` | M1 | height bar, ticks at `Course.zoneLines()`, YOU and BEST |
| `Currency` | M2 | Golden Crumbs, no round payout; `Shop` M2 (kinds chair, fork, variety via `shop.kinds`) |
| `Milestones` + `UI.Goals` | M2 | Height, Notes, Rebirths tracks (gdd 9) |
| `Boards` + `UI.BoardWall` | M2 | Best Height (max), Rebirths (max), **Fastest Climb (min)** |
| Cut | | Rounds, Lives, Score, Daily, Offers, Robux, Stations, Events, Invites, Podium, Lobby (owner rules) |

**Kit gap, decided: add `mode = "min"` to `Kit.Server.Boards`** (package K1), not a workaround. A stored
`BIG - steps` in a "max" board would show nonsense on the wall, break the int64 clamp and need inverse formatting
everywhere. `min`: lower wins, 0 or nil = no entry, `UpdateAsync(math.min)`, `top()` sorts ascending,
`GetSortedAsync(true, ...)`; BoardWall already takes `format` (we pass `m:ss.ss` of steps / 240). Kitdemo test
`scripts/kitdemo/tests/180_boards_min.luau` (memory and fake store: order, only-falls, 0 ignored, two servers).
**Catalog and earlier games:**
- 001 `src/shared/Sim/Bot.luau`, `Sim/Checks.luau` (adaptable): already adapted as `Fork/Bot` + `Fork/Collide`;
  `Checks` is the model for `Fork/Checks` (section 7).
- 006 `src/server/Game/KitConfig.luau`, `Profile.luau` (ready gate, clamp on load, session lock), `Beacon.luau`
  (client error beacon, copied as is), `tests/120_client_smoke.luau` (recorded-event client smoke; 007's 13 is its child).
- 002 environment-by-height (client lighting by zone) as the pattern for `Client/Zones`; 002/005 height map (kit ProgressMap).
- 006 `Models/Mesh.luau` loader (already in), `assets/meshlib.py` + `scripts/mesh_glb.py` for the zone skins.
**New:** the course data pipeline (one JSON, three readers), the game flow (prologue, turn, climb, summit, rebirth),
the leave-mid-fall catcher rule, the offline bot loop, the zone streamer.

## 2. File tree and owners (each file has exactly one owner)
| Path | Owner | Purpose | M |
|---|---|---|---|
| `default.project.json` | gameplay-engineer | maps per RULES; adds `src/server/Routes` (bot routes, server only) | 1 |
| `src/server/Main.server.luau` | gameplay-engineer | requires Models (mesh load) and `Game`, calls `Game.Start()` | 1 |
| `src/server/Game/init.luau` | gameplay-engineer | `Game.Start`, the per-player Session, test hooks | 1 |
| `src/server/Game/KitConfig.luau` | gameplay-engineer | Kit.Start config, remotes, save defaults | 1 |
| `src/server/Game/Profile.luau` | gameplay-engineer | load / clamp / ready gate / save of section 4 | 1 |
| `src/server/Game/Verify.luau` | gameplay-engineer | the authority: replay, corrections with epochs, casual, fixture, landing | 1 |
| `src/server/Game/Flow.luau` | gameplay-engineer | phases and their transitions (section 3) | 1 |
| `src/server/Game/Observe.luau` | gameplay-engineer | per-block: height, cakes, start line, zones, rest, falls, summit, claims | 1 |
| `src/server/Game/Rebirth.luau` | gameplay-engineer | Prestige reset, generation content, test summit | 1 |
| `src/server/Game/Beacon.luau` | gameplay-engineer | 006 copy | 1 |
| `src/server/Game/Lore.luau` | gameplay-engineer | notes found, fall notes, crumbs (claims through Observe) | 2 |
| `src/server/Routes/*.json` | game-designer (decision 15) | recorded bot logs per zone and obstacle (`offline.py --search`) | 1 |
| `src/shared/Config.luau` | gameplay-engineer | non-physics numbers (gdd 15): save every 5 s, fall note 40/60 s, WIGGLE 1.5/90 s, casual 3 per 1,200 blocks ... | 1 |
| `src/shared/Fork/Sim, Collide, Bot, Tuning` | gameplay-engineer | M0 + Id 3: fixed dynamic records, frame-local digs, `pinned`/`frozen` rules, `Sim.place`, `fixtureDigest` | 1 |
| `src/shared/Fork/House.luau` | gameplay-engineer | the house course per generation, sim options and pose placement (server and client) | 1 |
| `src/shared/Fork/Course.luau` | gameplay-engineer | schema, `merge`, `zoneLines`, `hash`, validator R1-R3, F3-F7 | 1 |
| `src/shared/Fork/Checks.luau` | gameplay-engineer | the bot checks as pure functions (section 7) | 1 |
| `src/shared/Course/house.json` | gameplay-engineer | zone list + lines, start line, summit (the ONE source) | 1 |
| `src/shared/Course/prologue.json, zone1.json, zone2.json` | game-designer | polygons and markers per gdd 5/7 | 1 |
| `src/shared/Course/zone3..6.json` | game-designer | | 2 |
| `src/shared/Scenery/*.json` | world-builder | non-colliding props per zone (model, x, y, z, scale, rot) | 1 |
| `src/shared/Content.luau` | game-designer | all words: notes, hints, turn, summit, toasts | 1 |
| `src/shared/Theme.luau` | art-director | looks; **drops `Theme.ZoneLines`** (reads `Course.zoneLines()`) | 1 |
| `src/shared/AudioIds.luau` | audio-composer | ids, 0 = silent (Sfx) | 3 |
| `src/shared/Models/*` (+ `Course.luau` (decision 15: takes over CourseView's code), `Kitchen.luau`, `Pantry.luau`, `Note.luau`, `Mum.luau`) | world-builder | builders, mesh skins from the polygons | 1 |
| `assets/course/build.py` | world-builder | zone skin GLBs from the same JSON | 1 |
| `src/client/*` (App, Loop, Input, Cam, Hud, Fx, Avatar, ...) | ui-engineer | the client (Loop's sync rules: section 5) | 1 |
| `src/client/Flow.luau, Turn.luau, Summit.luau, Zones.luau, Notes.luau` | ui-engineer | new client modules (section 3, 6) | 1 |
| `tools/offline.py`, `tools/build_luau.sh`, `tools/plot.py` | gameplay-engineer | the offline loop (section 7) | 1 |
| `tests/01-14, 20-29` | gameplay-engineer | sim, course, bots, flow, save | 1 |
| `tests/13_client_smoke.luau`, `tests/3x_*` | ui-engineer | client smoke, HUD layout | 1 |
| `tests/4x_*` | qa-playtester | flow edge cases, noisy bot bands | 1 |
| `lib/Kit/Server/Boards.luau`, `scripts/kitdemo/tests/180_boards_min.luau` | gameplay-engineer (kit, via REQUEST) | min mode | 2 |

## 3. Game state (solo server: one Session)
**Server Session** (`Game.sessions[h]`): `{ h, run (Verify.Run), phase, gen, cakesEaten, lastRest = { restId, dx, x,
y, c, s }, trusted, trustY, climb = { startN, clean }?, bestHeight, verifiedBest, verifiedRebirths, idleMoved, dirty }`.
**The simulation decides; phases follow it (decision 9).** These flags live in `Fork/Sim` and its checkpoint (Tuning.Id 3):
- `pinned`: set by `Sim.new(c, { mode = "pinned" })` at a generation start. **Cleared inside `Sim.step` on the step the
  first cake is eaten** (event `RootsOut`), so the client and the server switch on the same step with no message.
- `frozen` (0, 1 turn, 2 summit), `frozenAt`, `turnSeen`, `rules`: rules bit 1 (the prologue sim) freezes the sim on the
  step that eats the last live cake; rules bit 2 freezes it on the step the touching chair's centre enters the summit
  box (house.json, stored in the sim's `summit` fields). While frozen nothing moves; only `stepN` and the input latch run.
  The freeze ends inside the sim: the turn on a HOLD press (rising edge) after `TurnMinFirst` 10 s (`turnSeen` 0) or
  `TurnMinSeen` 0.5 s, or by itself at `TurnLength` 11 s, then `turnSeen = 1`; the summit on a HOLD press after
  `SummitMin` 12 s (STAY A WHILE). The client's SKIP and STAY buttons hold for one block. Events `Freeze`/`Thaw {why}`.
- `worldN`: steps simulated while not frozen. Moving surfaces (`Sim.polyFrame(sim, poly)`) and wind (`Sim.wind(sim)`)
  are pure functions of `worldN` and course data. M1 returns the rest frame and no wind; M2 adds the behaviour without
  touching the checkpoint layout (section 5). The Fastest Climb timer counts `worldN`.
**Phases** (player attribute `Phase`, set by Observe from the server sim after each block; GameEvent `Phase` for the UI):
| Phase | Enter when | Leave when |
|---|---|---|
| `Loading` | join | Profile ready and the fixture digest answered (`GameSync`), or 10 s (then casual) |
| `Prologue` | the sim has live cakes left this generation (gen 0: 5, gen 1+: the grey cake) | sim `frozen == 1` |
| `Turn` | sim `frozen == 1` | sim thaws |
| `Climb` | the thaw; a rejoin with every cake eaten | sim `frozen == 2` |
| `Summit` | sim `frozen == 2` | `KitAction Prestige` (PLANT ME). STAY thaws the sim, the phase stays (garden roam) |
| `Planting` | the Prestige reset ran | 3 s by Clock, then a new pinned sim, `Prologue` of gen + 1 |
- **Start line:** first step in `Climb` with the chair base (cy - RestHeight) above `house.startLine.y` (6.5) and x in
  `startLine.x0..x1`: `climb = { startN = worldN, clean = true }`. **Fastest Climb (decision 12): one session.** The
  time is `worldN(summit) - startN`, counted only if `clean` is still true: it turns false on casual, `ResetClimb`,
  `Wiggle`, and a rejoin starts with `climb = nil` (no time for that climb; a reset or a rebirth starts a new one).
  Nothing about the timer is saved. Best Height and rebirths are unaffected.
- **Summit (M1 test summit):** `house.summit` = a soil bed at the laundry floor (x 44..58, top 308) with a closed bud
  (Mum's M1 stand-in). M2 moves it to 900 by editing house.json only.
**Client** (`Client/Flow`, ui-engineer) mirrors `Phase` and its own sim's flags: Prologue = the loop + cake HUD +
hints; Turn = the 11 s sequence over the frozen sim; Climb = loop + height HUD + zone banners; Summit = the 12 s scene
+ PLANT ME / STAY; Planting = the seed camera; then the `Restart` checkpoint.
**Casual mode (decision 8).** A session goes casual when the loading fixture digest differs from the server's (or never
arrives), or when 3 **mismatch** corrections fall within 1,200 blocks (20 s of sim). Resyncs for missing segments never
count. GameEvent `Casual` once; toast "Casual climb: no boards this time" (Content). Nobody is stuck or punished:
- The server stops correcting the physics. Each segment's claim is **adopted if plausible** against the last adopted
  state: Tuning.Id and untuned, `stepN` = last + 4 n, chair moved at most ChairSpeedCap * dt + 1, no chair circle
  inside terrain, inside the shaft, a pinned chair hasn't moved, a cake newly eaten only within MouthRadius + 2 of the
  claimed mouth, `frozen` only as the rules allow. A failed claim isn't adopted and the client gets one correction to
  the last adopted state (the glitch rule of gdd 12).
- Progress saves: rest poses, cakes, roots out, turn seen, notes and crumbs (M2), the summit and rebirth (`gen`).
- **Never a board:** `verifiedBest`, `verifiedRebirths` and `bestSteps` don't move; `climb.clean = false`.
- **Trust carries across sessions.** A pose saved in casual is `trusted = false` with `trustY` = the base height of the
  last trusted rest. A later verified session from an untrusted pose adds nothing to `verifiedBest` until its server
  sim rests at or below `trustY + 1` (back where trust ended); from then it is trusted again. A summit reached from an
  untrusted pose bumps `gen` (content) but not `verifiedRebirths`. `ResetClimb` and rebirth start at the hearth: trusted.
- It ends with the session; the next session runs the fixture again and starts verified.
- **Why it can't cheat a board:** every board number comes from the server's own simulation of the player's inputs, in
  a session that stayed verified, from a trusted pose. Casual raises only the player's own HUD best and `gen`.
  Forcing casual on purpose (a wrong digest) gains nothing; a tampered claim in verified play is just corrected.
**What is saved and when** (Profile, kit blob `data.game`; durable on 60 s autosave, leave, BindToClose):
| Key | Written | Rule |
|---|---|---|
| `pose = { restId, dx, x, y, c, s, trusted, trustY }` | into the cache at most every 5 s and on entering a zone, when `lastRest` changed; on leave | **decision 11:** `restId` + `dx` (chair x - the rest's x0) are the truth. Load: `Sim.place` on that rest's current top (x clamped to x0+2.5..x1-2.5, top + RestHeight, upright). Unknown id (map edit): `Course.restBelow(x, y)`, else the hearth. A rest = Verify's rule on the server sim (touching, under 0.5 studs/s for 0.5 s, not dug) mapped by `Course.restAt`, else `restBelow`. A checkpoint is never saved |
| `free`, `turnSeen`, `cakesEaten` | at once (cache), `Store.saveNow` for `free` | from the server sim's flags and events |
| `bestHeight` (any run), `verifiedBest`, `verifiedRebirths`, `bestSteps` | on change | boards read the verified three only |
| `summitThisGen`, `gardenPlants`, `notesFound`, `fallNoteIx`, `crumbsThisGen`, `settings`, `hintsSeen` | on change | M2 except settings, hints |
**Leaving (`Profile.onLeave`, also the idle kick and shutdown), decision 10:**
1. Dug in, or at rest: save `lastRest`.
2. Otherwise (airborne, sliding, swinging): `Verify.landing(run)` simulates forward from the server's newest state with
   HOLD up and the aim held, up to 30 s (7,200 steps, about 50 ms), and the rest it comes to is saved. If it never
   rests, `Course.catcherBelow` of where it ended. So quitting never undoes a fall and never banks a jump in mid-air.
3. **Withheld input:** if the last segment arrived more than `Verify.LeaveLagMax` (2.5 s) before the leave, the unseen
   time counts as a fall: save `Course.catcherBelow` of `lastRest` (an honest client sends every 1 s).
4. Mid-Turn: `turnSeen` is still 0 in the sim, so the turn plays again; mid-Summit: the summit replays.
**Rejoin:** Profile ready -> `Verify.new(house, { mode, place = pose, gen, cakesEaten, turnSeen, rules, summit })`
builds the server sim with `Sim.place(sim, x, y, c, s)` (chair at rest, fork at its rest offset, every velocity, dig
and dynamic record zero). The `GameSync` answer carries that sim's **checkpoint, block and epoch**, and the client
restores exactly that (bit-identical start). Then a 1 s settle (input ignored by the client, aim held) and the toast
"Back where you left off: %d m".

## 4. Remotes (`ReplicatedStorage.Remotes`, created at startup; Net validation + rate limits)
| Name | Dir | Args | Server validation |
|---|---|---|---|
| `ForkSegment` | in (raw) | startBlock int, xs/ys {int}, hs {0/1}, claim {num} = `Sim.checkpoint` followed by the epoch | types; lengths 1..120; aims within +-288; claim length checkpointSize + 1, finite; epoch int; 4/s burst 6; **elapsed-time budget**: blocks accepted <= 60 x seconds since the run began + 300 (a 5 s resend after a correction), over budget dropped (it becomes a resync); refused in Loading and Planting |
| `ForkState` | out (raw) | `{ ok, reason, block, epoch, verified, casual, correction? }` | reason: match, mismatch, resync, stale, duplicate, held, casual, implausible, budget, bad |
| `GameSync` | function | `digest` (int 0..2^32-1: the fixture) | 1/s burst 3; waits for ready (10 s, then `{ loading = true }`); returns **Sync** (below) |
| `GameEvent` | out | `{ kind, ... }` | **Events** (below) |
| `ResetClimb` | in | `{ t = "enum", values = { "confirm" } }` | phase Climb or Summit; 1 per 5 s; `Sim.place` at the hearth floor (free, trusted), `climb.clean = false`, `Restart` |
| `Wiggle` | in | none | the server's record: chair moved < 1.5 studs in the last 90 s of blocks with input changes; `Sim.place` on `Course.restBelow` (never higher), `climb.clean = false`, `Restart`, Beacon QA line |
| `SetSetting` | in | `id` (enum of gdd 12 keys), `scalar` | per-key range from Config.Settings (step-rounded), 4/s |
| `HintSeen` | in | `id` (enum Content.Hints keys) | 2/s, set only |
| `ClientError` | in | str <= 300 | 006 Beacon, 1/s burst 5, `needsLoaded = false` |
| `KitAction` | function | kit | Prestige (PLANT ME: `busy` unless Summit), M2: Shop buy/equip, Milestones claim |
**Nothing is claimed by the client.** Cakes, roots out, the turn, the start line, zone lines, height, rests, falls,
the summit, notes and crumbs come from the server's own sim (section 5). There is no `TurnDone`: the turn is a sim rule.
`Restart` (place, reset, wiggle, rebirth) bumps the epoch like a correction.
**Final shapes (S2; the client builds against these).** All heights in studs (1 stud = 1 m on the HUD).
- **Sync** = `{ phase, gen, cp, block, epoch, casual, cakesEaten = { int }, turnSeen, turnDone, free, bestHeight,
  verifiedBest, verifiedRebirths, bestSteps?, settings = { [key]: scalar }, hintsSeen = { [id]: true }, back? }`.
  The client builds its sim with `House.course(gen)` and `House.simOpts(sync)` (`src/shared/Fork/House.luau`), then
  `Loop.resync(L, cp, block, epoch, true)`. `back` = metres when a saved pose was restored (the toast).
- **Events** (`GameEvent` payloads): `{ kind = "Phase", phase }` | `{ kind = "Restart", cp, block, epoch, gen,
  why = "reset" | "wiggle" | "rebirth" | "glitch" }` (snap: `Loop.resync(L, cp, block, epoch, true)`, after a rebirth
  build the sim for `gen` first) | `{ kind = "Zone", n, first }` | `{ kind = "NewBest", m }` | `{ kind = "StartLine" }`
  | `{ kind = "Summit", steps?, counted }` | `{ kind = "Casual" }` | `{ kind = "Cake", n, of }` | M2: `Note {id}`,
  `FallNote {id, x, y}`, `Crumb {id}`.
- Phases: `Loading`, `Prologue`, `Turn`, `Climb`, `Summit`, `Planting` (player attribute `Phase` too).

## 5. How Verify feeds the game (decision 7: the server's simulation is the authority)
- `Verify.new(course, opts)`: opts `{ mode, place, cakesEaten, turnSeen, rules, summit, onBlock: (run) -> () }`.
  `Verify.submit(run, startBlock, xs, ys, hs, claim, now)`, `Verify.fixture(run, digest)`, `Verify.landing(run)`,
  `Verify.place(run, x, y, c, s)` (a Restart), `Verify.tick(run, now)` (expires held segments).
- **Per segment, in order:** epoch older than `run.epoch`: dropped (`stale`), no penalty. Fully before `run.block`:
  dropped (`duplicate`); partly before: trimmed. After `run.block`: held (up to 4 segments, 0.5 s); when the hole fills
  they run in order; when it expires, a **resync**. In line: the server replays the inputs on its own sim, calls
  `onBlock` after every block, and compares its checkpoint with the claim (every field within 1e-3). Match: nothing
  sent back but the ack. Mismatch: a **correction** = `{ epoch = run.epoch + 1, block = run.block, cp = its own }`.
  The client's state is never adopted, so the run stays verified: the board numbers are the server's own.
- **Resync** (a missing segment): a correction with the server's state at `run.block`; no penalty, never counts toward casual.
- **The client** (`Client/Loop`) keeps 4 s (240 blocks) of its own input. A correction with a newer epoch: restore the
  checkpoint, replay its input from that block to now, and re-send it in the new epoch. An honest client therefore
  moves by exactly the correction's difference at that block (0 for a resync). A correction older than its buffer
  snaps the client to the server's state (its sim time rewinds to that block). Older epochs' verdicts are ignored.
- **Loading fixture (advice 9):** `Sim.fixtureDigest(Course.get("test"), 600)` runs 10 s of scripted input (an
  integer LCG: pushes, digs, a cake, a fall) and returns a 32-bit FNV-1a digest of the exact bytes of the checkpoint.
  The server computes it once at start; the client computes it while loading and sends it in `GameSync`. Different
  = casual at once.
- **Casual** (section 3): no replay; plausibility on the claim; `onBlock` once per adopted claim (Observe checks end
  states only). Refusals send a correction to the last adopted state.
- **Observe.block(session)** per block, O(1) or grid lookups: height (`bestHeight`; `verifiedBest` only if verified
  and trusted); the sim's events (`RootsOut`, `CakeEaten`, `Freeze`, `Thaw`) -> cakes, `free`, phases; start line;
  `Course.zoneAt(y)` (banner on first entry per session, save on entry); rest detection -> `lastRest`; falls: on a new
  rest `drop = lastRestHeight - restHeight` (>= 40: fall note, M2); M2 claims: crumb within 6 / note within 8 of the
  server sim's chair centre (marker grid in `Course`).
- Inside terrain or outside the shaft (x < 8 or x > 72 above y 6) on the server sim: `Verify.place` at `lastRest`.
- **Checkpoint layout (Tuning.Id 3, decision 14, final):** header `[1] Id, [2] tuned, [3] nCakes, [4] nDyn`, then the
  scalar fields (`stepN` at [5], `worldN`, `pinned`, `frozen`, `frozenAt`, `turnSeen`, `rules`, the chair, the tip,
  the drive, the input latch, the dig: `digPoly` and the anchor and normal **in the polygon's own frame**, the load
  window, contacts), then 8 per cake, then **4 per dynamic polygon** (class rot, spring or root, in course order):
  `rotT, rotOff, sag, sagV`. Static polygons carry nothing, so 1,500 polygons don't make a 3,000-number checkpoint.
  Wind and root swings have no state (functions of `worldN`); springs use `sag`/`sagV`.

## 6. Course data (one source, three readers: Sim/Verify, the client view, `assets/course/build.py`)
`house.json` (gameplay-engineer): `{ "zones": [ { "n": 0, "file": "prologue", "y0": -10, "y1": 0, "title": "Kitchen" },
{ "n": 1, "file": "zone1", "y0": 0, "y1": 172 }, { "n": 2, "file": "zone2", "y0": 172, "y1": 308 } ],
"startLine": { "x0": 16, "x1": 56, "y": 6.5 }, "summit": { "x0": 44, "x1": 58, "y": 308 }, "shaft": [8, 72] }`.
**Zone lines exist only here.** `Course.zoneLines()` returns `{ y0 of 1..n, y1 of n }`; Theme, ProgressMap,
Observe and the zone banners read it; `tests/04_course` fails if any other source file holds a zone-line literal
list (grep test on `src/`).
Zone file additions (to the M0 schema in `Fork/Course.luau`; all coordinates world, studs):
| Key | Shape | Meaning, checks |
|---|---|---|
| `polys[].route` | bool | a route hold (F3 visibility, the ladder check's chain) |
| `polys[].tag` | string? | obstacle id it belongs to (1-4 ...): falls and tests by obstacle |
| `rests` | `[{ id, x0, x1, y, catcher?, obstacle?, next = { ids } }]` | flat stand surfaces (top y); `catcher = true` = a designed landing (F5: at least 6 wide, lip or wall end); `next` = the rests the route reaches from here |
| `shortcuts` | `[{ from, to, how }]` | the R4 list (gdd); the skip test allows exactly these plus `next` |
| `falls` | `[{ obstacle, from = { x, y, ax, ay } , lands = restId, max }]` | each obstacle's failure (gdd "A failure lands"); signature falls too |
| `notes` | `[{ id, x, y, kind = "pinned" \| "rebirth" \| "prologue", gen? }]` | text in Content by id |
| `crumbs` | `[{ id, x, y }]` | M2 |
| `cakes` | `[{ x, y, kind, gens = "first" \| "later" \| "all" }]` | prologue.json only; replaces the M0 `[x, y]` |
| `obstacles` | M0 shape + `start = restId`, `goal = restId` | the bot sections; a goal box is derived from the rest |
`Course.merge({ names })` concatenates zone files into one Data (ids prefixed by file, polys in file order) for one
Sim per player: the whole house is one course (Collide's grid makes the size free).
`Course.hash(name)`: FNV-1a 32 over the polygons printed `%.3f`; the same function in `assets/course/build.py`.
**Streaming (client, `Client/Zones`, ui-engineer):** the server workspace stays empty (our physics is data). The
client builds each zone once (`Models.Course.buildZone(n)` + scenery) into a Folder and parents in only the
camera's zone and its neighbours (prologue = zone 0); the others are kept built but parented to nil. Swap with a 40-stud hysteresis band (style.md). Budget test: at every
camera height 0..308 (step 4) the parented parts stay under 6,000 and the frame tri estimate under 250k.
**Visual meshes from the same polygons:** `assets/course/build.py zone1` reads `src/shared/Course/zone1.json`,
extrudes every polygon z -3..3 with its class look, writes the GLB and its hash into `MeshIds.Course.zone1 =
{ id, hash }`. `buildZone` uses the mesh only if `hash == Course.hash("zone1")`, else the part fallback built from
the polygons (CourseView's M0 code moved into `Models.Course`). So an edited polygon can never show a stale mesh:
it shows parts until the world-builder re-runs the build.

## 7. Bot proofs, and the offline loop
`Fork/Checks` (pure, used by tests and the offline tool). Each returns `{ ok, failures = { string }, stats }`.
| Check | What it proves | Where |
|---|---|---|
| `Checks.static(zone)` | `Course.validate` errors; R1 (route `next` holds within 11 of the stand surface), R2 (13-17), **R3** (every grip point not in `next`/`shortcuts` is >= 20.5 above the rest, or > 9 from every pivot reachable on it: pivot band = the rest top + 2.9 .. + 2.9 + pogo(material) over x0..x1), F3 (next hold within 22 up / 20 across), F4 (fling gaps <= 14), F6 (gaps under 2 or over 5; ceilings >= 7 over grip), F7 ladder check as an **error** for zone files | server + offline, ms |
| `Checks.routes(zone)` | replays `Routes/<zone>.json`: each obstacle's log from its `start` rest reaches its `goal` rest and holds 0.5 s; then the **chained** log from the zone's first rest to its last, one sim | server, seconds |
| `Checks.skips(zone, budget)` | from every rest, a skip-seeking Bot.search (path = straight up, beam 14, 40 segments) records every rest it reaches; any rest not in `next`, `shortcuts` or below is a **course bug** (R4) | offline full; server samples 3 rests per zone |
| `Checks.falls(zone)` | each `falls[]` entry: from that pose, release -> rest on `lands`, loss <= `max`; the listed signature falls land where the gdd says | server |
| `Checks.catchers(zone, n)` | n sampled airborne states (from route checkpoints with random releases, seeded) all have `catcherBelow` inside the shaft, and the sim lands within 60 of it (320 signature) | offline 500, server 50 |
| `Checks.softlock(zone, n)` | F6: from n sampled rest poses the bot climbs 3 studs or reaches a route rest within 20 s | offline 200, server 20 |
| `Checks.noisy(zone, obstacle, n)` | aim noise 0.3, timing 0.1 s; fail rate bands (signature 30-70 %, ordinary 5-30 %) | offline only; QA reports |
**Noisy-bot gate (decision 13):** `Checks.noisy` is a gate, not a report: ordinary obstacles at least 70 % success,
signature ones at least 30 %; a move only the scripted bot makes needs 50 % or is redesigned. The skip search also
starts from checkpoints along every route, and the reach rule counts flings and pogo.
**Designer-first checks (the designer asked):** the 2-1 hole (no grip within 9 of any pivot over the Cookbook top,
pogo included; the skip search from the top book must not reach the pantry floor), the T2 pogo (T1 -> T2 and T2 ->
T3 pogo-only clear; T2 -> jar lip is listed as an expert shortcut and must stay above 90 % of a metal pogo), and the
2-3 clearances (standing room x 40..44 under the jar shelf: no wedge; shelf underside 13 above T3 leaves the fork room).
**Offline loop (`tools/`, gameplay-engineer):** `tools/build_luau.sh` builds the open-source Luau CLI once into
`~/.cache/luau` (cmake; 2 min). `python3 games/007-spud-gets-up/tools/offline.py <test files | --check zone1 [obstacle]
| --search zone1 1-4 | --skips zone1>` bundles the pure Fork modules + course JSON with a test shim (the M0 scratch
bundler, made permanent) and runs them locally at about **3 us per step** (a whole zone's static + route checks in
seconds, a skip search in about a minute). `--search` writes the found route into `src/server/Routes/zone1.json` (the designer runs it and owns the file).
`tools/plot.py zone1 [--trace log]` draws the polygons by class, rests, catchers, reach circles and a bot trace to a
PNG (PIL) for the designer. The designer's loop: edit `zone1.json` -> `offline.py --check zone1` (seconds) -> fix ->
`--search` the touched obstacle -> commit; the server suite then proves the same numbers on Roblox.

## 8. Test hooks (server, headless; fakes are ids < 0 through the kit Test API, memory store)
- `Game.Test.join(id?, blob?): h` / `leave(h)` / `rejoin(h): h` (same memory store; the leave rule runs).
- `Game.Test.feed(h, log, opts?)`: cuts a recorded input log into `ForkSegment` calls through `Net.handle` (or straight
  into `Verify.submit` with `opts.direct`); `opts.tamper = fn(cp)` makes mismatches.
- `Game.Test.session(h)`: the Session table; `Game.Test.events(h)`: the outbox of GameEvents.
- `Game.Test.place(h, x, y)`: `Verify.place` on the server sim (a Restart; `climb.clean = false`).
- `Game.Test.clock(dt)`: steps Kit Clock (save cadence, WIGGLE window, held-segment expiry).
- `Game.SimulateClimb(names, log): { reached, steps, verified, events, lastRest }` pure (no players).
- `Flow.force(h, phase)` for UI tests only (flagged unverified).
S1 and Verify tests (built): `06_determinism` (+ layout, place, pinned and frozen rules), `08_verify` (authority,
epochs, budget, casual, tamper, landing, fixture), `10_sync` (Loop + Verify over a faulty network; pinned-to-free and
the freeze on both sides). Server tests (M1): `20_course_static`, `21_routes_z0_z1_z2`, `22_falls`, `23_catchers`, `24_flow_prologue_turn`
(recorded cake route: roots out and the freeze on the same step on both sides -> Turn -> the thaw), `25_save_leave`
(rest pose cadence; leave dug, grounded, airborne, slid, withheld input, mid-turn, mid-summit; a moved rest; rejoin bit-identical; casual trust),
`26_summit_rebirth` (recorded summit route -> Summit -> Prestige -> gen 1, Fastest Climb only in one clean session, pinned at the hearth, one grey cake,
resets and keeps per gdd 8), `27_remotes` (every remote: bad types, ranges, wrong phase, rate limits, the elapsed-time budget, no claims),
`28_verify_scale` (checkpoint size, 2 s segments on the merged house under 2 ms server time).
**Client smoke growth (`tests/13_client_smoke.luau`, ui-engineer):** after the M0 part, a fake `GameSync` answer and a
recorded `GameEvent` script drive `App` through Prologue (recorded cake route; the sim's own `RootsOut`), the Turn
(skip and full, by a one-block HOLD), Climb (a recorded zone-1 route segment, a `Zone` banner, `NewBest`), Summit (PLANT ME fires the
Prestige action stub), `Restart`; zero errors or warnings; `HudLayout.check` on the 5 devices in every phase;
`Client/Zones` swaps at the hysteresis edges and stays under the part budget.

## 9. M1 / M2 split (gdd sheet, plan.md)
**M1:** prologue (5 cakes, pinned -> free, hints), the turn, zones 1-2 to the gdd tables, saving and rejoin (pose,
catcher rule), the test summit + rebirth (gen 1 kitchen, one grey cake), height HUD + ProgressMap + zone banners,
settings, WIGGLE, the offline loop, the bot proofs for zones 0-2, the zone streamer, kitchen and pantry art.
**M2:** zones 3-6 (springs, roots, rot, wind as Sim moving-surface work), all 96 notes + Notebook + fall notes,
crumbs + Currency + Shop + skins, Milestones, the three Boards (K1), the full summit garden and Mum, rot creep.

## 10. M1 work packages (file-disjoint; order and dependencies)
| # | Package | Owner | Files | Depends on | Done when |
|---|---|---|---|---|---|
| **B0** | **Course pipeline + bot proofs (FIRST, before any art on the new geometry)** | gameplay-engineer | `Fork/Course` (schema, merge, zoneLines, hash, catcherBelow, validator R1-R3), `Fork/Checks`, `tools/*`, `house.json`, tests 04, 20-23 | the designer's JSON | offline + server: static, routes (every obstacle + chained), falls, catchers pass for prologue, zone 1, zone 2; the skip search finds only listed shortcuts; the 3 designer-first checks reported |
| D1 | Zone data + routes | game-designer | `Course/prologue.json`, `zone1.json`, `zone2.json`, `Routes/*.json`, `Content.luau` (M1 words) | B0's schema (day 1, header only) | the JSON matches gdd 5/7; fixes from B0 failures go into the JSON and the gdd together |
| S1 | Sim layout (Id 3) | gameplay-engineer | `Fork/Sim`, `Fork/Tuning`, test 06 | none | section 5's layout, `Sim.place`, pinned/frozen rules, fixture digest; M0 tests pass. **Before any route is recorded** |
| V1 | Authority sync | gameplay-engineer | `Game/Verify`, `client/Loop` (lent by ui-engineer), tests 08, 10 | S1 | section 5; an honest player on a faulty network is never moved |
| S2 | Server game | gameplay-engineer | `Game/*` but Verify, `Config`, `KitConfig`, `Main.server`, `default.project.json`, tests 24-27 | V1, B0 (house) | the flow, save, leave and rejoin tests pass headless |
| C1 | Client game | ui-engineer | `src/client/*`, `tests/13`, `tests/3x` | section 4 (stub events at once), S2 for live play | the grown smoke test passes; plays on a Saved version end to end |
| W1 | Zone skins + scenery | world-builder | `Models/Course, Kitchen, Pantry, Note, Mum(bud)`, `Scenery/*`, `assets/course/*`, `MeshIds` | B0 green for that zone (part fallback may start on the prologue now) | Kitchen + Zone 1 quality sample passes style.md's checklist; zone 2 after |
| A1 | Zone looks | art-director | `Theme.luau` (ZoneLines removed, lighting presets Kitchen, Turn, Pantry) | B0 (`Course.zoneLines`) | grep test passes; renders reviewed |
| Q1 | Edge cases + noisy bands | qa-playtester | `tests/4x_*` | S2, C1 | leave/rejoin matrix, every phase on phone and desktop, noisy bot bands for zones 1-2 |
| K1 | Boards min | gameplay-engineer (kit REQUEST) | kit Boards + kitdemo 180 | none (M2 user) | kitdemo suite green |
Order: **B0 + D1 + S1 in parallel on day 1** (D1 writes, B0 checks, both iterate offline); A1 and C1 (on stubs) start
at once; V1 and S2 after S1; W1's zone skins only after B0 is green for that zone; Q1 last; K1 any time before M2.
Merge rule: one package, one commit, only its files; `check.sh` 0 errors; `luau_test.py --affected`.

## 11. Risks
1. **The bot proves routes the player can't feel** (the bot plays perfectly on 60 Hz blocks). Mitigation: the noisy
   bands, the fling "ordinary" numbers, and the owner's feel notes; gaps sized at 70-80 % of perfect.
2. Geometry churn invalidates recorded routes: routes are regenerated by `--search` in the offline loop; the chained
   test catches drift.
3. Verify cost on the merged house (Collide grid): test 28 measures it; segments cap at 2 s; forward landing 30 s max.
4. Rejoin bit-identity: the client restores the server's cp, never its own guess.
5. A modified client can try a move locally and send a different input inside the ~2.5 s it may lag (a "branch").
   That is a practice aid, not a height gain: every board number is still the server's own simulation.
6. Devices whose floating point differs (FMA, codegen) go casual on the fixture: they play fully but stay off boards.
