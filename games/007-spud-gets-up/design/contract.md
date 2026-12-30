# Tech contract: Spud Gets Up (M1 plan; at most 400 lines)

Owner: gameplay-engineer. Sources: `gdd.md` (f653d0f: reach rules R1-R4, shortcuts, zone lines 0/172/308),
`sheet.md`, `plan.md`, `advice.md` (both blocks binding), `style.md` (models, budgets), the binding rules in
`owner-notes.md`. M0 (the fork sim, Verify, the feel-test client) is built: Saved v66, 68/68. This plan is for the
advisor's review; nothing of M1 is built yet.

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
| `src/server/Game/Verify.luau` | gameplay-engineer | M0 verifier + course "house", start cp, `onBlock` hook | 1 |
| `src/server/Game/Flow.luau` | gameplay-engineer | phases and their transitions (section 3) | 1 |
| `src/server/Game/Observe.luau` | gameplay-engineer | per-block: height, cakes, start line, zones, rest, falls, summit, claims | 1 |
| `src/server/Game/Rebirth.luau` | gameplay-engineer | Prestige reset, generation content, test summit | 1 |
| `src/server/Game/Beacon.luau` | gameplay-engineer | 006 copy | 1 |
| `src/server/Game/Lore.luau` | gameplay-engineer | notes found, fall notes, crumbs (claims through Observe) | 2 |
| `src/server/Routes/*.json` | gameplay-engineer | recorded bot logs per zone and obstacle (generated) | 1 |
| `src/shared/Config.luau` | gameplay-engineer | non-physics numbers (gdd 15): save every 5 s, fall note 40/60 s, WIGGLE 1.5/90 s ... | 1 |
| `src/shared/Fork/Sim, Collide, Bot, Tuning` | gameplay-engineer | M0 + `Sim.place`, dynamic-only poly state | 1 |
| `src/shared/Fork/Course.luau` | gameplay-engineer | schema, `merge`, `zoneLines`, `hash`, validator R1-R3, F3-F7 | 1 |
| `src/shared/Fork/Checks.luau` | gameplay-engineer | the bot checks as pure functions (section 7) | 1 |
| `src/shared/Course/house.json` | gameplay-engineer | zone list + lines, start line, summit (the ONE source) | 1 |
| `src/shared/Course/prologue.json, zone1.json, zone2.json` | game-designer | polygons and markers per gdd 5/7 | 1 |
| `src/shared/Course/zone3..6.json` | game-designer | | 2 |
| `src/shared/Scenery/*.json` | world-builder | non-colliding props per zone (model, x, y, z, scale, rot) | 1 |
| `src/shared/Content.luau` | game-designer | all words: notes, hints, turn, summit, toasts | 1 |
| `src/shared/Theme.luau` | art-director | looks; **drops `Theme.ZoneLines`** (reads `Course.zoneLines()`) | 1 |
| `src/shared/AudioIds.luau` | audio-composer | ids, 0 = silent (Sfx) | 3 |
| `src/shared/Models/*` (+ `Course.luau`, `Kitchen.luau`, `Pantry.luau`, `Note.luau`, `Mum.luau`) | world-builder | builders, mesh skins from the polygons | 1 |
| `assets/course/build.py` | world-builder | zone skin GLBs from the same JSON | 1 |
| `src/client/*` (App, Loop, Input, Cam, Hud, Fx, Avatar, CourseView, ...) | ui-engineer | the client | 1 |
| `src/client/Flow.luau, Turn.luau, Summit.luau, Zones.luau, Notes.luau` | ui-engineer | new client modules (section 3, 6) | 1 |
| `tools/offline.py`, `tools/build_luau.sh`, `tools/plot.py` | gameplay-engineer | the offline loop (section 7) | 1 |
| `tests/01-14, 20-29` | gameplay-engineer | sim, course, bots, flow, save | 1 |
| `tests/13_client_smoke.luau`, `tests/3x_*` | ui-engineer | client smoke, HUD layout | 1 |
| `tests/4x_*` | qa-playtester | flow edge cases, noisy bot bands | 1 |
| `lib/Kit/Server/Boards.luau`, `scripts/kitdemo/tests/180_boards_min.luau` | gameplay-engineer (kit, via REQUEST) | min mode | 2 |

## 3. Game state (solo server: one Session)
**Server Session** (`Game.sessions[h]`): `{ h, run (Verify.Run), phase, gen, free, turnSeen, cakesEaten,
startedRun, runSteps, lastRest = { x, y, c, s, step }, lastRestHeight, airSteps, bestHeight, verifiedBest,
summitThisGen, idleMoved, dirty }`.
**Phases** (player attribute `Phase`; the server decides, the client follows):
| Phase | Enter when | Sim | Leave when |
|---|---|---|---|
| `Loading` | join | none | Profile ready |
| `Prologue` | not `free` (gen 0: 5 cakes; gen 1+: the grey cake only) | course house, `pinned` until a cake is eaten | the last cake eaten (Observe sees cake state 1) |
| `Turn` | the last cake eaten, or rejoin with `free` and not `turnSeen` | paused: no segments accepted | `TurnDone` (first view: at least 10 s after the start, by Clock; later 0.5 s) |
| `Climb` | after the turn; rejoin with `turnSeen` | free | summit box reached |
| `Summit` | Observe: verified-or-plausible chair in the summit box, touching | paused | `KitAction Prestige` (PLANT ME). STAY A WHILE is client-only (phase stays) |
| `Planting` | Prestige reset ran | none | 3 s by Clock, then `Prologue` of gen + 1 |
- First cake eaten in a generation: `free = true` (saved at once), `Sim.setMode(free)` on both sides at the **same
  block**: the server applies it in Observe and sends `GameEvent RootsOut { block }`; the client sim switches at that
  block (Loop keeps a mode-change list by block, so replay stays bit-identical).
- **Start line:** first block in `Climb` with the chair base (cy - RestHeight) above `house.startLine.y` (6.5) and
  x in `startLine.x0..x1`: `startedRun = true`, `runSteps` counts from there (stepN deltas, summed across sessions).
- **Summit (M1 test summit):** `house.summit` = a soil bed at the laundry floor (x 44..58, top 308) with a closed bud
  (Mum's M1 stand-in). M2 moves it to 900 by editing house.json only.
**Client** (`Client/Flow`, ui-engineer) mirrors `Phase`: Prologue = the M0 loop + cake HUD + hints; Turn = the 11 s
sequence (`Client/Turn`, local only, its end fires `TurnDone`); Climb = loop + height HUD + zone banners; Summit =
the 12 s scene + PLANT ME / STAY (`Client/Summit`); Planting = the seed camera; then a `Restart` cp.
**What is saved and when** (Profile, kit blob `data.game`; durable on 60 s autosave, leave, BindToClose):
| Key | Written | Rule |
|---|---|---|
| `pose = { x, y, c, s }` | into the cache at most every 5 s when `lastRest` changed, and on leave | only a **verified-or-adopted rest pose** (advice 7: touching, under 0.5 studs/s for 0.5 s, not dug). A full checkpoint is never saved (Tuning.Id changes would orphan it) |
| `free`, `turnSeen`, `cakesEaten` | at once (cache) and `Store.saveNow` for `free` | |
| `runSteps`, `startedRun` | with the pose | |
| `bestHeight` (any run), `verifiedBest`, `bestSteps` | on change | boards read `verifiedBest` and `bestSteps` only |
| `summitThisGen`, `gardenPlants`, `notesFound`, `fallNoteIx`, `crumbsThisGen`, `settings`, `hintsSeen` | on change | M2 except settings, hints |
**Leaving (`Profile.onLeave`, also the idle kick and shutdown):**
1. Dug in, or on the ground and not more than 6 studs below `lastRest`: save `lastRest` (already in the cache).
2. **Airborne** (`airSteps` >= 72 = 0.3 s, or cvy < -8), or more than 6 below `lastRest` (slid): save the **highest
   catcher directly below the chair**: `Course.catcherBelow(data, x, y)` = the highest `rests[]` entry with
   `catcher = true`, x inside `x0+2.5 .. x1-2.5` (clamped) and top below the chair's base; pose = (clamped x, top +
   RestHeight, upright). Quitting never undoes a fall and never lifts you (`catcherBelow` only looks down; a test
   samples 500 fall states per zone and asserts every one has a catcher below inside the shaft).
3. Mid-Turn: `turnSeen` stays false; mid-Summit: `summitThisGen` true, the summit replays; mid-Prologue: pose + cakes.
**Rejoin:** Profile ready -> `Verify.new("house", { mode, place = pose, gen, cakesEaten })` builds the server sim
with `Sim.place(sim, x, y, c, s)` (chair at rest, fork at its rest offset, every velocity, dig and rot timer zero).
The client's `GameSync` answer carries that sim's **checkpoint and block**, so the client restores the exact same
state (bit-identical start). Then a 1 s settle (input ignored by the client, aim held) and the toast "Back where you
left off: %d m". Unknown or out-of-shaft pose (data from an older course): `catcherBelow` of it, else the hearth.

## 4. Remotes (`ReplicatedStorage.Remotes`, created at startup; Net validation + rate limits)
| Name | Dir | Args | Server validation |
|---|---|---|---|
| `ForkSegment` | in (raw) | startBlock int, xs/ys {int}, hs {0/1}, endCp {num} | M0 rules (Verify header): types, lengths 1..120, aims within +-288, cp length, 4/s burst 6, in order; refused in Loading/Turn/Summit/Planting |
| `ForkState` | out (raw) | verdict { ok, verified, reason, block, correction? } | |
| `GameSync` | function | none | 1/s burst 3; waits for ready (10 s timeout, then `{ loading = true }`); returns `{ phase, gen, free, turnSeen, cakesEaten, cp, block, mode, modeChanges, bestHeight, verifiedBest, runSteps, settings, hintsSeen, notesFound }` |
| `GameEvent` | out | `{ kind, ... }` | kinds: `Phase {phase}`, `RootsOut {block}`, `Cake {n}`, `Zone {n}`, `NewBest {m}`, `StartLine`, `Summit {steps, verified}`, `Restart {cp, block, mode}`, `Back {m}`, `Unverified`, M2: `Note {id}`, `FallNote {id, x, y}`, `Crumb {id}` |
| `TurnDone` | in | none | phase Turn, the Clock rule of section 3, 1/s |
| `ResetClimb` | in | `{ t = "enum", values = { "confirm" } }` | phase Climb or Summit; 1 per 5 s; new sim at the hearth floor, free, runSteps 0, `Restart` |
| `Wiggle` | in | none | the server's own record: chair moved < 1.5 studs during the last 90 s of blocks with input changes; moves to `Course.restBelow` (never higher), `Restart`, Beacon QA line |
| `SetSetting` | in | `id` (enum of gdd 12 keys), `scalar` | per-key range from Config.Settings (step-rounded), 4/s |
| `HintSeen` | in | `id` (enum Content.Hints keys) | 2/s, set only |
| `ClientError` | in | str <= 300 | 006 Beacon, 1/s burst 5, `needsLoaded = false` |
| `KitAction` | function | kit | Prestige (PLANT ME: `busy` unless Summit), M2: Shop buy/equip, Milestones claim |
**Nothing is claimed by the client.** Cakes, roots out, start line, zone lines, height, rests, falls, summit, notes
and crumbs are all derived on the server from its own replayed sim (section 5); no remote can say "I got it".

## 5. How Verify feeds the game
- `Verify.new(name, opts)` gains `opts.place`, `opts.cakesEaten`, `opts.onBlock: (run) -> ()`. `Verify.submit` calls
  `onBlock` after every replayed block (4 steps) and once after an adopted mismatch (with `run.adopted = true`).
- `Observe.block(session)` per block, all O(1) or grid lookups: height (`bestHeight`; `verifiedBest` only while
  `run.verified`); cake states 0 -> 1 (Prologue); start line; zone index from `Course.zoneAt(y)` (banner on first
  entry per session); rest detection (Verify's rest rule) -> `lastRest`; falls: on a new rest,
  `drop = lastRestHeight - restHeight` (>= 40: fall note, M2); summit box; M2 claims: crumb within 6 / note within 8
  of the **chair centre of the server sim** (marker grid in `Course`).
- **Adopted (plausible) mismatches** jump the server sim: Observe then checks the jump's end state only (no
  per-block history), height counts for the HUD but never for `verifiedBest`; the run's Fastest Climb is void.
- Verified until summit: `Summit { steps, verified }`; `bestSteps = min` only if verified and untuned.
- Refused claims send the correction (M0). Inside terrain or outside the shaft (x < 8 or x > 72 above y 6) on the
  server sim: correction to `lastRest`.
- **Sim change for scale (P0):** the checkpoint carries per-poly state only for dynamic polys (rot, spring, root),
  in course order, so 1,500 polys don't make 3,000-number checkpoints (now 2 per poly). Tuning.Id 3.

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
**Designer-first checks (the designer asked):** the 2-1 hole (no grip within 9 of any pivot over the Cookbook top,
pogo included; the skip search from the top book must not reach the pantry floor), the T2 pogo (T1 -> T2 and T2 ->
T3 pogo-only clear; T2 -> jar lip is listed as an expert shortcut and must stay above 90 % of a metal pogo), and the
2-3 clearances (standing room x 40..44 under the jar shelf: no wedge; shelf underside 13 above T3 leaves the fork room).
**Offline loop (`tools/`, gameplay-engineer):** `tools/build_luau.sh` builds the open-source Luau CLI once into
`~/.cache/luau` (cmake; 2 min). `python3 games/007-spud-gets-up/tools/offline.py <test files | --check zone1 [obstacle]
| --search zone1 1-4 | --skips zone1>` bundles the pure Fork modules + course JSON with a test shim (the M0 scratch
bundler, made permanent) and runs them locally at about **3 us per step** (a whole zone's static + route checks in
seconds, a skip search in about a minute). `--search` writes the found route into `src/server/Routes/zone1.json`.
`tools/plot.py zone1 [--trace log]` draws the polygons by class, rests, catchers, reach circles and a bot trace to a
PNG (PIL) for the designer. The designer's loop: edit `zone1.json` -> `offline.py --check zone1` (seconds) -> fix ->
`--search` the touched obstacle -> commit; the server suite then proves the same numbers on Roblox.

## 8. Test hooks (server, headless; fakes are ids < 0 through the kit Test API, memory store)
- `Game.Test.join(id?, blob?): h` / `leave(h)` / `rejoin(h): h` (same memory store; the leave rule runs).
- `Game.Test.feed(h, log, opts?)`: cuts a recorded input log into `ForkSegment` calls through `Net.handle` (or straight
  into `Verify.submit` with `opts.direct`); `opts.tamper = fn(cp)` makes mismatches.
- `Game.Test.session(h)`: the Session table; `Game.Test.events(h)`: the outbox of GameEvents.
- `Game.Test.place(h, x, y)`: a Sim.place on the server sim (marks the run unverified, like a jump).
- `Game.Test.clock(dt)`: steps Kit Clock (turn timers, save cadence, WIGGLE window).
- `Game.SimulateClimb(names, log): { reached, steps, verified, events, lastRest }` pure (no players).
- `Flow.force(h, phase)` for UI tests only (flagged unverified).
Server tests (M1): `20_course_static`, `21_routes_z0_z1_z2`, `22_falls`, `23_catchers`, `24_flow_prologue_turn`
(recorded cake route: pinned -> roots out at the same block on both sides -> Turn -> TurnDone timing), `25_save_leave`
(rest pose cadence; leave dug, grounded, airborne, slid, mid-turn, mid-summit; rejoin restores the cp bit-identically),
`26_summit_rebirth` (recorded summit route -> Summit -> Prestige -> gen 1, pinned at the hearth, one grey cake,
resets and keeps per gdd 8), `27_remotes` (every remote: bad types, ranges, wrong phase, rate limits, no claims),
`28_verify_scale` (checkpoint size, 2 s segments on the merged house under 2 ms server time).
**Client smoke growth (`tests/13_client_smoke.luau`, ui-engineer):** after the M0 part, a fake `GameSync` answer and a
recorded `GameEvent` script drive `App` through Prologue (recorded cake route, `RootsOut` at its block), the Turn
(skip and full), Climb (a recorded zone-1 route segment, a `Zone` banner, `NewBest`), Summit (PLANT ME fires the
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
| **B0** | **Course pipeline + bot proofs (FIRST, before any art on the new geometry)** | gameplay-engineer | `Fork/Course` (schema, merge, zoneLines, hash, catcherBelow, validator R1-R3), `Fork/Checks`, `tools/*`, `house.json`, `Routes/*`, tests 04, 20-23 | the designer's JSON | offline + server: static, routes (every obstacle + chained), falls, catchers pass for prologue, zone 1, zone 2; the skip search finds only listed shortcuts; the 3 designer-first checks reported |
| D1 | Zone data | game-designer | `Course/prologue.json`, `zone1.json`, `zone2.json`, `Content.luau` (M1 words) | B0's schema (day 1, header only) | the JSON matches gdd 5/7; fixes from B0 failures go into the JSON and the gdd together |
| S1 | Sim for scale | gameplay-engineer | `Fork/Sim`, `Fork/Tuning` (Id 3), tests 06, 08, 28 | none | dynamic-only poly state, `Sim.place`, mode change by block; 68 M0 tests still pass; routes regenerated |
| S2 | Server game | gameplay-engineer | `Game/*`, `Config`, `KitConfig`, `Main.server`, `default.project.json`, tests 24-27 | S1, B0 (house) | the flow, save, leave and rejoin tests pass headless |
| C1 | Client game | ui-engineer | `src/client/*`, `tests/13`, `tests/3x` | section 4 (stub events at once), S2 for live play | the grown smoke test passes; plays on a Saved version end to end |
| W1 | Zone skins + scenery | world-builder | `Models/Course, Kitchen, Pantry, Note, Mum(bud)`, `Scenery/*`, `assets/course/*`, `MeshIds` | B0 green for that zone (part fallback may start on the prologue now) | Kitchen + Zone 1 quality sample passes style.md's checklist; zone 2 after |
| A1 | Zone looks | art-director | `Theme.luau` (ZoneLines removed, lighting presets Kitchen, Turn, Pantry) | B0 (`Course.zoneLines`) | grep test passes; renders reviewed |
| Q1 | Edge cases + noisy bands | qa-playtester | `tests/4x_*` | S2, C1 | leave/rejoin matrix, every phase on phone and desktop, noisy bot bands for zones 1-2 |
| K1 | Boards min | gameplay-engineer (kit REQUEST) | kit Boards + kitdemo 180 | none (M2 user) | kitdemo suite green |
Order: **B0 + D1 + S1 in parallel on day 1** (D1 writes, B0 checks, both iterate offline); A1 and C1 (on stubs) start
at once; S2 after S1; W1's zone skins only after B0 is green for that zone; Q1 last; K1 any time before M2.
Merge rule: one package, one commit, only its files; `check.sh` 0 errors; `luau_test.py --affected`.

## 11. Risks
1. **The bot proves routes the player can't feel** (the bot plays perfectly on 60 Hz blocks). Mitigation: the noisy
   bands, the fling "ordinary" numbers, and the owner's feel notes; gaps sized at 70-80 % of perfect.
2. Geometry churn invalidates recorded routes: routes are regenerated by `--search` in the offline loop; the chained
   test catches drift.
3. Verify cost on the merged house (Collide grid): test 28 measures it; segments cap at 2 s.
4. Rejoin bit-identity: the client restores the server's cp, never its own guess.
5. **Board trust (DESIGN ISSUE for game-designer, proposed):** gdd 4 lets unverified runs feed Best Height. An adopted
   "plausible" claim may move at the 70 studs/s cap through open air, so the Best Height board reads `verifiedBest`;
   the player's own HUD best and Goals keep `bestHeight`. Until the designer agrees, Boards stay M2 and nothing breaks.
