# Tech contract: Be the Pinball: Ghost Rex

**Rev 4 (2026-12-08): section 16 (owner playtest redesign) is AUTHORITATIVE and wins over every earlier section.**

Owner: gameplay-engineer (tech lead). Phase 3, 2026-12-07. Inputs: `design/pitch.md` (with every Producer note,
including the M1 verification note), `design/decisions.md`, `design/gdd.md` (the mechanics truth), `design/audio.md`
(code dependencies), and early drafts of `design/story.md` and `src/shared/Content.luau`.

Sections 10 (Model names) and 11 (Content keys) are synced with `design/style.md` and `src/shared/Content.luau` as they stood on 2026-12-07; the art-director's final pass may still move a name, and the Producer forwards any mismatch. Everything else is binding
for Phase 4. If code and this contract disagree, fix the code or ask the tech lead through the Producer. Don't fork
the protocol.

**Baseline files written in Phase 3** (they build, and their names are binding):
- `default.project.json`
- `src/shared/Config/init.luau`, `Config/TableTuning.luau` and `Config/MetaTuning.luau` (GDD 24, split by owner;
  see 3.1)
- `src/server/Main.server.luau` (the final bootstrap)
- `src/client/.gitkeep` (keeps the folder for Rojo; delete it once `Main.client.luau` exists)

---

## 0. Architecture on one page

```
 OWNING CLIENT (per player)                               SERVER (authoritative)
 ┌─────────────────────────────────────────┐              ┌────────────────────────────────────────────┐
 │ Input ─► Sim (shared, pure, 1/240 s) ─► │ BallReport   │ Track: validates reports, strikes           │
 │   own flippers, own ball, own lane lights│ ───15 Hz───► │ TableRules + Score: balls, lanes, ROAR,     │
 │ Sim events ─► Bus (local juice, instant) │ Play(kind..) │   ball save, points (never from the client) │
 │            └► Play remote (claims + x,y) │ ───────────► │ Ghosts, Rex, Potions, Nest, Cycle, Crown,   │
 │ Camera, own orb + avatar, remote orbs    │ ◄─OrbStream─ │   Economy, Collection, Shop, Daily, Data... │
 │ Hunt: ghost/Rex/prints/flasks rendering, │ ◄GhostStream │ per-viewer ghost frames (rarity only after  │
 │   reveal/catch/touch detection, tutorial │ ◄──Event──── │   reveal; no server Rex for game-1 viewers) │
 │ UI: HUD, hub, shop, Index, juice, audio  │ ◄attributes─ │ Player + GameState attributes               │
 └─────────────────────────────────────────┘              └────────────────────────────────────────────┘
```

- **The ball is client-simulated** by a pure-Luau 2D sim in `src/shared/Sim` (the Producer's note 1). Balls never
  collide. The server never runs the sim live. It validates claims by geometry (Layout), the ball track and rates.
- **Every claim carries the sim position and time** of the moment it happened (`x, y, t`). That is stricter than
  GDD 19's "last reported centre + 8". At 15 Hz a 300 studs/s ball is up to 20 studs from its last report, so the
  report alone can't validate a bumper hit. The server checks the claim's position against the Layout element (tight)
  and against the ball track (speed-bounded).
- **Ghosts and the Rex are client-rendered from per-viewer server frames.** The server never creates ghost models.
  That gives per-viewer visibility for free: rarity is hidden until the reveal, the server Rex is omitted for game-1
  viewers, Lures are private, and the LANTERN is a private look.
- **Characters are parked** in a sealed room. Every client renders every avatar as an anchored local clone inside
  that player's orb (section 7.2).
- **One client event bus** (`Bus`) carries both client-sim events and server events under the GDD 20 names.
  UI, audio and juice subscribe to it and never touch the sim.

---

## 1. Project and runtime tree

`default.project.json`:

| Rojo path | Instance |
|-----------|----------|
| `src/shared` | `ReplicatedStorage.Shared` |
| `../../lib` | `ReplicatedStorage.Lib` |
| `src/server` | `ServerScriptService.Server` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` |
| (properties) | `Workspace.StreamingEnabled = false` (the whole table must always exist on every client). `StarterPlayer.DevTouchMovementMode = Scriptable`, `DevComputerMovementMode = Scriptable` (no default thumbstick, jump button or WASD walking; we own all input). `EnableMouseLockOption = false`. |

**Created at runtime** (never in the project file):

| Instance | Created by | When |
|----------|------------|------|
| `workspace.World` (Model) | `World.Build()` (environment-artist) | server start, and in tests |
| `ReplicatedStorage.Remotes` (Folder) | `Game.Start()` → `Net.Start()` (WP-Server) | server start |
| `ReplicatedStorage.GameState` (Folder with attributes) | `Game.Start()` (WP-Server) | server start |
| `workspace.PodiumAvatars` (Folder) | `Podium` (WP-Server) | first Podium |
| `workspace.ClientFX` (Folder, client-local) | `Table.Start()` (WP-Table). Subfolders `Orbs`, `Avatars`, `Ghosts`, `Prints`, `Flasks`, `Fx` | client start |

Clients wait for `Remotes` and `GameState` with `WaitForChild(name, Config.Net.RemotesTimeout)`. On a timeout they
warn once and retry every 5 s. They never error and never block the UI thread.

---

## 2. Work packages and file owners

Every file has exactly one owner. **Nobody edits a file they don't own.** Ask for changes with
`REQUEST for <role>: ...`.

### 2.1 Why this split (Table vs. Server, as vertical slices)
- **WP-Table** owns the table layer end to end: geometry, the sim, its tests and bots, the camera, input, every orb
  and avatar (own and remote), the orb wire format (both ends), the Nest and ramp sequences, and the client event bus.
  It's the M1 critical path, and it touches no server file.
- **WP-Server** owns every server system **plus their client mirrors in `src/client/Hunt`**: ghost, Rex, footprint and
  flask rendering, reveal/catch/touch detection, and the game-1 tutorial director. The ghost wire format then has one
  author at both ends, and WP-Table stays free for M1. This differs from the Producer's sketch, which left the client
  ghost renderer unassigned. Giving it to the UI engineer would split one protocol across three agents.
- The **ui-engineer** owns all screen-space UI, the cliff board displays, screen juice (shake, punch, slow motion,
  flashes) and all sound playback. **Sound is played only by `UI/Audio`**, driven by Bus events. No other module calls
  `Sfx.Play`.

### 2.2 File tree

| Path | Owner | Purpose |
|------|-------|---------|
| `default.project.json` | WP-Server | Rojo mapping (section 1) |
| **src/shared** | | |
| `Config/init.luau` | WP-Server | re-exports both tuning files as `Config.<Section>` |
| `Config/TableTuning.luau` | WP-Table | Table, Ball, Physics, Flipper, Nudge, Bumper, Sling, ShrinkKickMult, Plunger, Game, Roar, Ramp, Nest, Camera, Net |
| `Config/MetaTuning.luau` | WP-Server | Potion, Eggs, Rarity, Species, SpeciesOrder, Ghost, Rex, Reveal, Cycle, Crown, Social, Economy, Index, Pity, Shop, Streak, Challenges, Lantern, Onboarding, Afk, Validation, Data |
| `Layout.luau` | WP-Table | all table geometry, waypoints, pedestals, the table↔world mapping (3.2). **The first WP-Table deliverable.** |
| `Sim/init.luau` | WP-Table | the 2D sim (3.3) |
| `Sim/Collide.luau` | WP-Table | collision primitives and the broadphase (internal) |
| `Sim/Checks.luau` | WP-Table | M1 acceptance checks as functions (12.1) |
| `Sim/Bot.luau` | WP-Table | the bot-play harness (12.2) |
| `CameraMath.luau` | WP-Table | pure camera solve and projection (3.6) |
| `Wire.luau` | WP-Table | state codes, report flags, orb frame encode/decode (3.7) |
| `HuntWire.luau` | WP-Server | ghost frame encode/decode (3.8) |
| `Protocol.luau` | WP-Server | remote names, Play kinds, Hub actions, event names, shared payload types (3.9) |
| `Models/init.luau`, `Models/<Name>.luau` | modeler | builders (section 10) |
| `Content.luau` | narrative-designer | all player-facing text (section 11) |
| `Theme.luau`, `ImageIds.luau` | art-director | palette, materials, lighting, rarity/skin/trail presets, UI tokens; image ids |
| `AudioIds.luau` | audio-composer | audio ids (0 = silent) |
| **src/server** | | |
| `Main.server.luau` | WP-Server | thin bootstrap: `World.Build()`, then `Game.Start()` |
| `World/init.luau`, `World/*.luau` | environment-artist | `World.Build(): Model`, idempotent; the anchors in section 9 |
| `Game/init.luau` | WP-Server | `Game.Start`, `Game.Step`, `Game.Test` (5.1) |
| `Game/Clock.luau`, `Registry.luau`, `Net.luau`, `RateLimit.luau`, `Track.luau`, `Save.luau`, `TableRules.luau`, `Score.luau`, `Rarity.luau`, `Ghosts.luau`, `Rex.luau`, `Potions.luau`, `Nest.luau`, `Cycle.luau`, `Crown.luau`, `Podium.luau`, `Economy.luau`, `Collection.luau`, `Shop.luau`, `Daily.luau`, `NextGoal.luau`, `Social.luau`, `Lantern.luau`, `Onboarding.luau`, `Boards.luau` | WP-Server | the server systems (section 5). WP-Server may add private helper modules under `Game/`. |
| **src/client** | | |
| `Main.client.luau` | ui-engineer | thin bootstrap (4.6) |
| `Bus.luau` | WP-Table | the client event bus (4.1) |
| `Table/init.luau` | WP-Table | `TableClient` runtime and its public API (4.2) |
| `Table/Input.luau`, `Table/TouchControls.luau`, `Table/Camera.luau`, `Table/Orbs.luau`, `Table/Avatars.luau`, `Table/Companions.luau`, `Table/Flippers.luau`, `Table/Props.luau` (plunger rod, lane letters, kickback lights, bumper/sling glow), `Table/Reporter.luau`, `Table/Ramp.luau`, `Table/Nest.luau`, `Table/Intro.luau` | WP-Table | the internals of the table runtime (4.2) |
| `Hunt/init.luau`, `Hunt/Ghosts.luau`, `Hunt/Prints.luau`, `Hunt/Rex.luau`, `Hunt/Flasks.luau`, `Hunt/Lantern.luau`, `Hunt/Tutorial.luau` | WP-Server | client mirrors of the server's hunt systems (4.4) |
| `UI/*.luau` (including `UI/Audio.luau`, `UI/Juice.luau`, `UI/Boards.luau`) | ui-engineer | HUD, hub, shop, Index, prompts, banners, toasts, reveal screen layers, cliff board displays, the audio wrapper (4.5) |
| **lib** (studio-wide) | | |
| `lib/Sfx.luau`, `lib/Data.luau` | WP-Server | the backward-compatible additions in section 13. Run `scripts/check.sh scripts/selftest` after editing. |
| **Other** | | |
| `tests/*.luau` | qa-playtester | headless tests. Engineers run ad-hoc test files from their scratchpad, never in `tests/`. |
| `audio/*` | audio-composer | |

---

## 3. Shared modules

Every shared module is `--!strict`. `Sim/*`, `CameraMath`, `Wire` and `HuntWire` are also `--!native` and
`--!optimize 2`. **Shared modules must not read `Players.LocalPlayer` or call any service at require time.**
QA requires them on a headless server. Units are studs, seconds and table coordinates (GDD 4.1) unless stated.

### 3.1 Config
`require(ReplicatedStorage.Shared.Config)` returns `Config.<Section>.<Key>` exactly as in GDD 24, with these
contract changes:
- `Config.Table.Origin: CFrame` = `CFrame.new(0, 30, 160)`: table (0, 0) on the playfield surface, before the tilt.
- `Config.Nest.Rewards` and `Config.Nest.EggPoints` moved to `Config.Eggs.Rewards` and `Config.Eggs.Points`.
- New keys:
  - `Ball.CompanionOrbitExtra`, `CompanionOrbitPeriod`, `CompanionScale`; `Bumper.SoftRestitution`
  - `Game.VerdictTimeout`; `Camera.FramingMargin`
  - `Net.OrbStreamHz`, `ExtrapolateMax`, `SnapDistance`, `RemotesTimeout`
  - `Ghost.AiHz`, `StreamHz`, `InterpDelay`, `RexFlagExtraRange`
  - `Onboarding.FlipPromptDist`, `TutorialGhostWaypoints`, `ValidationSlack`
  - `Validation.TrackWindow`, `EventTimeFuture`, `EventTimePast`, `ElementSlack`, `HeldGrace`, `JumpGrace`,
    `ReportMaxPerSec`, `PlayMaxPerSec`, `HubMaxPerSec`, `FlipMaxPerSec`
  - `Shop.IndexItems`; `SpeciesOrder`; `Eggs.OverflowFossils`
  - `Data` (store names, version, load timeout, best-score write interval, global refresh)
- The section split by owner is in section 2.2. `Config/init.luau` lists every section explicitly, so types survive.

### 3.2 Layout (WP-Table)
All geometry from GDD 4.3 and 4.4 as data. The sim, the World builder, the server validators, Hunt and the checks all
read it, so geometry has one source of truth. The engineer may move elements up to ±4 studs to remove snags (GDD 4.3).
Record the change in Layout and tell the game-designer.

```lua
export type Kind = "Wall" | "Post" | "Bumper" | "Sling" | "Gate" | "NestSkull" | "FlipperGuard"
export type Seg = { id: string, ax: number, ay: number, bx: number, by: number, r: number, kind: Kind,
	restitution: number, kickNX: number?, kickNY: number? }   -- capsule; kickN* only on a slingshot's kicking face
export type Circle = { id: string, x: number, y: number, r: number, kind: Kind, restitution: number }
export type Arc = { id: string, cx: number, cy: number, r: number, fromDeg: number, toDeg: number, kind: Kind,
	restitution: number }                                      -- solid on its inner face; degrees CCW from +x
export type Box = { x0: number, x1: number, y0: number, y1: number }
export type FlipperDef = { side: "L" | "R", px: number, py: number, length: number, pivotR: number, tipR: number,
	restDeg: number, upDeg: number }                           -- table-frame degrees; R is mirrored: rest 208, up 148
export type Lane = { id: "R1" | "O" | "A" | "R2", index: number, x0: number, x1: number, cx: number }
export type Eye = { index: number, x: number, y: number, angleDeg: number, halfWidthDeg: number }
export type Pedestal = { id: string, x: number, y: number, when: "Always" | "Crowd" | "Rampage" }
export type LayoutData = {
	segments: { Seg }, circles: { Circle }, arcs: { Arc },
	flippers: { L: FlipperDef, R: FlipperDef },
	bumpers: { L: Circle, R: Circle, Nest: Circle },
	slings: { L: { a: Vector2, b: Vector2, c: Vector2, kickNormal: Vector2 }, R: { a: Vector2, b: Vector2, c: Vector2, kickNormal: Vector2 } },
	lanes: { Lane }, rolloverY: number, guides: { Seg },
	rampChannel: Box, rampMakeY: number, rampExit: { pos: Vector2, vel: Vector2 },
	rampPath: { Vector3 },                     -- table coords (x, y, h) of the 3D ramp ride (section 9)
	outlanes: { L: Box, R: Box }, kickback: { L: Box, R: Box }, inlanes: { L: Box, R: Box },
	eyes: { Eye }, nestMouth: Vector2,
	plungerRest: Vector2, laneGate: Seg, launchLane: Box, drainY: number,
	bounds: Box, playHalfWidth: number,
	pedestals: { [string]: Pedestal },          -- P1, P2, P3, RP1, RP2, RP3
	waypoints: { Vector2 }, edges: { { number } }, expectedEdges: { { number } },
	rexArea: Box,
}

Layout.Default: LayoutData
Layout.Empty: LayoutData                          -- bounds only, no colliders (the fall-time check)
Layout.tableCFrame(): CFrame                      -- Config.Table.Origin * CFrame.Angles(math.rad(Config.Table.TiltDeg), 0, 0)
Layout.toWorld(x: number, y: number, h: number?): Vector3          -- tableCFrame() * Vector3.new(x, h or 0, -y)
Layout.toWorldCFrame(x: number, y: number, h: number?, yawDeg: number?): CFrame
	-- yaw is in the table plane, CCW from table +x; a model whose local +X is its "forward" ends up pointing along yawDeg
Layout.toTable(world: Vector3): (number, number, number)           -- x, y, h
Layout.distanceToSolid(layout: LayoutData, x: number, y: number): number  -- to the nearest static collider surface (flippers excluded)
Layout.computeEdges(layout: LayoutData): { { number } }             -- the GDD 4.4 linking rule
```

### 3.3 Sim (WP-Table)
A pure, deterministic 2D ball sim. It uses no services, `task`, `tick` or `os.clock`. Its only randomness is a
`Random.new(seed)` it owns (the stuck-kick spread). Same seed, same inputs and same step sequence give the same result
on the same machine. Cross-machine bit equality isn't promised.

```lua
export type SimState = "Off" | "Plunger" | "Play" | "Ramp" | "Tunnel" | "Nest" | "Held" | "Draining"
export type Verdict = "Save" | "Next" | "Over"
export type SimEventKind = "ChargeStart" | "ChargeInWindow" | "Launch" | "GateReturn" | "Flip" | "FlipRelease"
	| "FlipHit" | "BumperHit" | "SlingHit" | "LaneRoll" | "RampEnter" | "RampExit" | "KickbackFire" | "EyeEnter"
	| "Drain" | "StuckKick" | "BallRescue" | "SizeApplied" | "PlungerReady" | "AutoLaunch"
export type SimEvent = {
	kind: SimEventKind, t: number, x: number, y: number,     -- sim time and ball centre at the event
	side: ("L" | "R")?, id: ("L" | "R" | "Nest")?, lane: number?, eye: number?,
	charge: number?, inWindow: boolean?, perfect: boolean?, param: number?, speed: number?, radius: number?,
}
export type Rules = {
	perfectWindow: number,            -- Config.Flipper.PerfectWindow or PerfectWindowGame1
	chargeTime: number,               -- Config.Plunger.ChargeTime or ChargeTimeGame1
	skillLane: number,                -- 0 = none, 1..4
	skillWindow: { number }?,         -- { lo, hi } of charge
	skillSpeed: number?,              -- snapped launch speed when released inside the window
	kickbackL: boolean, kickbackR: boolean, kickbackUnlimited: boolean,
	nestOpen: boolean,                -- false during the per-player Nest cooldown (the eyes act as bumper)
}
export type SimStats = { flips: number, flipHits: number, perfects: number, bumpers: number, slings: number,
	lanes: number, ramps: number, stuckKicks: number, rescues: number, maxY: number }
export type Sim = {
	-- read-only outside Sim (mutate only through the functions below)
	t: number, x: number, y: number, vx: number, vy: number,
	radius: number, targetRadius: number,
	state: SimState, stateT: number,                 -- time spent in the current state
	charge: number, charging: boolean,
	flipHeld: boolean, pressT: number,               -- sim time of the last press
	flipperDeg: number,                              -- left-flipper convention, RestDeg..UpDeg; the right flipper's table angle is 180 - flipperDeg
	touchingFlipper: boolean,
	inputLockedUntil: number,                        -- sim time; Plunger input ignored before this
	rules: Rules, stats: SimStats,
	outbox: { SimEvent },
}

Sim.new(opts: { layout: Layout.LayoutData?, seed: number?, rules: Rules? }?): Sim   -- state Off
Sim.setRules(sim: Sim, patch: { [string]: any }): ()     -- shallow-merges into sim.rules
Sim.placeInPlunger(sim: Sim, lockFor: number?): ()      -- state Plunger at plungerRest, v = 0, charge 0
Sim.setFlip(sim: Sim, down: boolean): ()
	-- Play: down swings both flippers up (the target is set immediately), records pressT, emits Flip/FlipRelease.
	-- Plunger: down starts charging (ChargeStart); release launches (Launch) if charge >= MinCharge; else nothing.
	-- Other states: recorded only (the flippers still swing visually).
Sim.setNudge(sim: Sim, sx: number, sy: number): ()      -- the raw stick; Nudge.Deadzone applied inside
Sim.launch(sim: Sim, charge: number, auto: boolean?): () -- direct launch (ball-save and AFK auto-launch; no skill snap when auto)
Sim.step(sim: Sim): ()                                   -- exactly one Config.Physics.Step
Sim.advance(sim: Sim, dt: number): number               -- accumulator; at most MaxStepsPerFrame steps; excess time dropped; returns steps run
Sim.setRadius(sim: Sim, r: number): ()                   -- pending until it fits (GDD 5.11); emits SizeApplied
Sim.hold(sim: Sim, state: "Held" | "Tunnel" | "Nest", x: number?, y: number?): ()  -- freezes the ball (no gravity, no collisions)
Sim.release(sim: Sim, x: number, y: number, vx: number, vy: number): ()           -- back to Play at x, y
Sim.impulse(sim: Sim, vx: number, vy: number, mode: "add" | "set"): ()            -- ignored unless Play
Sim.setAttractor(sim: Sim, x: number, y: number, range: number, accel: number): ()  -- the tutorial GROW-flask magnet
Sim.clearAttractor(sim: Sim): ()
Sim.setVerdict(sim: Sim, verdict: Verdict): ()
	-- after Drain: Save -> Plunger at drain+BallSaveRelaunchAt, auto-launch (charge BallSaveCharge) at BallSaveAutoLaunchAt;
	-- Next -> Plunger at drain+BallReadyAt, input from drain+RelaunchReady (PlungerReady); Over -> Off at drain+DrainAnimTime.
	-- A verdict that arrives late applies at once. With no verdict, the sim waits in Draining (the runtime times out).
Sim.takeEvents(sim: Sim): { SimEvent }                   -- returns the outbox and replaces it with an empty table
Sim.flipperGeometry(sim: Sim, side: "L" | "R"): (number, number, number, number)  -- pivot x, y, tip x, y now
Sim.clone(sim: Sim): Sim                                 -- a deep copy for bot look-ahead and tests
Sim.reset(sim: Sim): ()                                  -- to Off, clears events and stats
```

**Behaviour the sim owns** (GDD 5): gravity, drag and the speed clamp; walls, posts, arcs and the one-way gate;
flipper sweeps with sub-steps (tip travel ≤ `FlipperMaxTipTravelPerCheck` per check); flip hits, Perfect Flip and the
cradle; bumper and sling kicks with cooldowns; SHRINK and GIANT multipliers; lane rollovers; the ramp trigger, the 1.1 s
ride (state Ramp) and re-entry at `rampExit`; kickback firing when armed; eye-sector entry when
`radius ≤ Nest.MaxRadiusToEnter` and `rules.nestOpen` (state Tunnel, then the runtime drives the Nest); drain; stuck
kick; rescue (out of bounds or inside a solid → Plunger, `BallRescue`); the plunger charge, skill snap and gate
return; pending size changes. **The ROAR letters, multiplier, ball save, points and ball count are not in the sim.**
They're server state, mirrored to the client by events.

**Flipper hit details (for tests):** `FlipHit.param` = t (0 at the pivot, 1 at the tip). `speed` = the outgoing speed.
`perfect` follows GDD 5.3 exactly, using `rules.perfectWindow`.

### 3.4 Sim/Checks and 3.5 Sim/Bot (WP-Table)
Specified as test hooks in section 12.1 and 12.2.

### 3.6 CameraMath (WP-Table)
A pure solve of GDD 7, so headless tests can check the framing.

```lua
export type CamMode = "Auto" | "Plunger" | "Low" | "Up"
export type CamInput = { ballX: number, ballY: number, ballVY: number, touch: boolean, aspect: number, mode: CamMode }
export type CamTarget = { focusX: number, focusY: number, pitchDeg: number, halfWidth: number, distance: number, vFov: number }
CameraMath.target(input: CamInput): CamTarget        -- GDD 7 before smoothing (blend, lead, clamps, distance from hFov)
CameraMath.cframe(target: CamTarget): CFrame          -- world camera CFrame, using Layout.tableCFrame()
	-- pitch = the angle below the table plane, looking up-table (+y) at the focus point (focusX, focusY, h = 0)
CameraMath.project(cam: CFrame, vFovDeg: number, aspect: number, world: Vector3): (number, number, boolean)
	-- normalised screen u (0 left .. 1 right), v (0 top .. 1 bottom), inFront
CameraMath.springStep(pos: number, vel: number, goal: number, hz: number, dt: number): (number, number)  -- critically damped
```

### 3.7 Wire (WP-Table)
```lua
Wire.State = { Off = 0, Plunger = 1, Play = 2, Ramp = 3, Tunnel = 4, Nest = 5, Held = 6, Draining = 7 }
Wire.StateName: { [number]: Sim.SimState }
Wire.ReportFlag = { FlipHeld = 1, Nudging = 2, TouchFlipper = 4, Charging = 8 }
Wire.OrbFlag = { FlashBumperL = 1, FlashBumperR = 2, FlashNest = 4, FlashSlingL = 8, FlashSlingR = 16, FlipHit = 32, FlipHeld = 64 }
export type OrbSample = { slot: number, x: number, y: number, vx: number, vy: number, radius: number, state: number, flags: number }
Wire.encodeOrbs(serverTime: number, orbs: { OrbSample }): buffer
Wire.decodeOrbs(b: buffer): (number, { OrbSample })
```
**Orb frame layout** (little-endian): `f64 serverTime, u8 count`, then per orb 12 bytes:
`u8 slot, i16 x*10, i16 y*10, i16 vx*10, i16 vy*10, u8 radius*10, u8 state, u8 flags`. Values are clamped to the type
range. 12 orbs = 153 bytes (the UnreliableRemoteEvent limit is 900). Flash flags are OR-ed over the report interval.

### 3.8 HuntWire (WP-Server)
```lua
HuntWire.Flag = { Warm = 1, Revealed = 2, Fleeing = 4, Fading = 8, Rex = 16, RexVisible = 32, Private = 64, Frozen = 128 }
export type GhostSample = { id: number, x: number, y: number, flags: number, tier: number, species: number }
	-- tier 0 = unknown, 1..7; species 0 = unknown, 1 = Raptor, 2 = Trike (Config.SpeciesOrder)
HuntWire.encode(serverTime: number, list: { GhostSample }): buffer
HuntWire.decode(b: buffer): (number, { GhostSample })
```
**Ghost frame layout:** `f64 serverTime, u8 count`, then per entity 8 bytes:
`u16 id, i16 x*10, i16 y*10, u8 flags, u8 info` with `info = tier | (species << 3)`. 20 entities = 169 bytes.

### 3.9 Protocol (WP-Server)
Names and shared types only, no logic: `Protocol.Remotes`, `Protocol.PlayKinds`, `Protocol.HubActions`,
`Protocol.Events` (string lists matching section 6), and these types:

```lua
export type HubResult = { ok: boolean, reason: string?, profile: ProfileView? }
	-- reason: "Busy" | "NotLoaded" | "InGame" | "Locked" | "Owned" | "NotOwned" | "TooPoor" | "Unknown" | "BadArg" | "NotClaimable"
export type NextGoal = { kind: "Shop" | "Afford" | "Index" | "Mastery" | "Medal" | "Best",
	itemId: string?, entryId: string?, star: number?, n: number?, medal: string?, owned: number?, best: number? }
export type ChallengeView = { id: string, progress: number, target: number, done: boolean, reward: number, diff: string }
export type ProfileView = {
	fossils: number, best: number, gamesPlayed: number, dataSaves: boolean,
	index: { [string]: number }, stars: { [string]: number }, companions: { string }, squadPct: number,
	owned: { [string]: boolean }, equippedOrb: string, equippedTrail: string, lanterns: number,
	streak: { day: number, total: number, claimable: boolean, nextDay: number, nextReward: { fossils: number, lanterns: number?, rareLure: boolean? } },
	challenges: { ChallengeView }, challengesResetAt: number,   -- server time
	nextGoal: NextGoal, friendBoostPct: number,
	unlocked: { shop: boolean, streak: boolean, invite: boolean, challenges: boolean, lantern: boolean, cycleBar: boolean, autoReplay: boolean },
}
export type FossilLine = { id: string, amount: number, count: number?, pct: number? }
	-- ids, in hub order: "Score","Catches","Assists","RexBonk","Squad","FriendBoost","FirstGame","Welcome","Minimum","Total" (= Content.Hub.Lines keys)
export type FossilsEarned = { lines: { FossilLine }, extras: { FossilLine }, total: number, balance: number, companionsEarned: number }
	-- extras ids: "Medals","Stars","Eggs","Podium","Challenges","Streak"
```

**The server never sends player-facing sentences.** It sends ids, numbers and player names. The UI formats them with
`Content`.

---

## 4. Client modules

### 4.1 Bus (WP-Table)
```lua
Bus.On(name: string, fn: (payload: { [string]: any }) -> ()): () -> ()   -- returns a disconnect function
Bus.Fire(name: string, payload: { [string]: any }?): ()                 -- synchronous; each handler is pcall-wrapped
Bus.Last(name: string): { [string]: any }?                               -- the last payload (late subscribers: Profile, GameState)
Bus.Start(): ()   -- connects Remotes.Event: every (name, payload) from the server is Fire'd unchanged
```
Event names are exactly GDD 20's (sections 4.3 and 6.4), plus the additions marked in those tables.

### 4.2 TableClient (`Table/init.luau`, WP-Table)
```lua
TableClient.Start(): ()
TableClient.GetBall(): { x: number, y: number, vx: number, vy: number, radius: number, state: string, inGame: boolean }
TableClient.GetRemoteBall(userId: number): { x: number, y: number, radius: number, state: string }?   -- interpolated, view time
TableClient.GetOrbPart(userId: number?): BasePart?      -- the orb glass part (own orb if nil); for BillboardGuis and arrows
TableClient.OnFrame(fn: (dt: number) -> ()): () -> ()  -- called every frame after the sim step, before the camera
TableClient.SetTimeScale(scale: number, seconds: number?): ()   -- slow motion (reveals, first-flip assist); nil = until reset
TableClient.GetViewTime(): number                       -- server time minus the interp delay, slow-motion aware (Hunt interpolates with it)
TableClient.SetAttractor(x: number, y: number, range: number, accel: number): ()
TableClient.ClearAttractor(): ()
TableClient.SetCameraMode(mode: "Intro" | "Hub" | "Play" | "Nest" | "Ramp"): ()
TableClient.Shake(amplitude: number, seconds: number): ()
TableClient.Punch(fovDeg: number, seconds: number): ()
TableClient.SetRumble(c: number): ()                    -- 0..1 continuous shake (GDD 7: 0.05 + 0.45c); 0 = off
TableClient.IsTouch(): boolean
TableClient.SetInputEnabled(enabled: boolean): ()       -- UI panels open: no FLIP or nudge from screen taps
```

**Frame order** (one `RunService:BindToRenderStep("BTP_Table", Enum.RenderPriority.Camera.Value, ...)`):
1. Input is applied in the `InputBegan`/`InputEnded`/touch handlers by calling `Sim.setFlip` directly. That's the
   same-frame flip (M1 criterion 1). Touch zones (right 40% = FLIP, left 40% = dynamic stick) and the FLIP button are
   built by `TouchControls` with `HudKit` and Theme tokens. Keyboard: Space/LMB (FLIP), WASD/arrows (nudge).
   Gamepad: A/R2/L2 (FLIP), left stick (nudge).
2. `Sim.advance(sim, dt * timeScale)`.
3. `Reporter` drains `Sim.takeEvents` and publishes them (4.3). It sends `BallReport` at `Net.BallReportHz`.
4. Visuals: own orb, avatar and companions; flippers; plunger rod; lane letters and kickback lights (own state);
   bumper glow.
5. Remote orbs (interpolated).
6. `OnFrame` subscribers (Hunt, UI).
7. Camera (`CameraMath.target`, then springs, shake, punch).

**Other WP-Table runtime duties:**
- The plunger idle rules: an 8 s prompt (`Bus.Fire("PlungerIdle")`), and the 20 s auto-launch if any input
  happened in the last 90 s (GDD 8.2).
- The verdict timeout: no verdict `Game.VerdictTimeout` seconds after a Drain → `Play("Resync")`.
- The Ramp ride along `Layout.rampPath` (orb and camera).
- The Nest sequence (`Table/Nest.luau`: camera cut, rolling to each egg, FLIP taps crack early via
  `Play("EggCrack", i)`, exit).
- The intro swoop (`Table/Intro.luau`: a camera path through `Anchors.IntroPath` (`Cam1..Cam3`), blending into the Plunger camera; a client-only `Models.DemoOrb` rides
  `Layout.rampPath`; a client-only `Models.GhostRex` with `Theme.RexEcho` flickers beside it; fires `IntroSwoop`; skippable by a tap after
  `IntroSkipAfter`).
- GIANT contact claims: own ball GIANT and within `12 + rOther + 2` of an interpolated remote orb →
  `Play("GiantTouch", slot, x, y, t)` (at most 1 per second per target).
- The hub camera (a 30 s ping-pong drift between `Anchors.HubCameraA` and `HubCameraB`).
- The `CameraFade` tag: `Table/Camera` fades tagged parts to 0.65 transparency while they sit between the camera and the ball (style.md), restoring them after.
- **Could:** a faint "ghost flipper" flash (0.15 s) when a remote orb's frame has `FlipHit`, so other balls don't seem to
  bounce off flippers that didn't move on your screen (section 7.6).

### 4.3 How the runtime publishes sim events (`Table/Reporter.luau`)
For every `SimEvent`, in order, in the same frame: first `Bus.Fire` (instant local juice), then the `Play` remote with
the event's `x, y` and `t` converted to server time (`workspace:GetServerTimeNow()` at the start of the frame, minus
the sim time elapsed since that event; no sub-frame precision is needed).

| Sim event | Bus event (payload) | Play remote |
|-----------|---------------------|-------------|
| ChargeStart | `ChargeStart {}` | – |
| ChargeInWindow | `ChargeInWindow {charge}` | – |
| Launch | `Launch {charge, inWindow}` | `Launch(charge, inWindow)` |
| AutoLaunch | `Launch {charge, inWindow=false, auto=true}` | `Launch(charge, false)` |
| GateReturn | `GateReturn {}` *(addition)* | `GateReturn()` |
| PlungerReady | `PlungerReady {}` *(addition)* | – |
| Flip / FlipRelease | `Flip {}` / `FlipRelease {}` | `Flip(true)` / `Flip(false)` |
| FlipHit | `FlipHit {side, perfect}` *(addition)*; if perfect, also `PerfectFlip {streak}` (a local count of consecutive Perfect flip hits) | `FlipHit(side, perfect, x, y, t)` |
| BumperHit | `BumperHit {bumperId, giant, tiny}` | `BumperHit(id, x, y, t)` |
| SlingHit | `SlingHit {side}` | `SlingHit(side, x, y, t)` |
| LaneRoll | `LaneRoll {lane}` *(addition; the lit-letter juice waits for the server's `LaneState`)* | `LaneRoll(lane, x, y, t)` |
| RampEnter / RampExit | `RampEnter {}` / `RampExit {}` *(addition)* | `RampEnter(x, y, t)` / – |
| KickbackFire | `KickbackFire {side, silent}` | `KickbackFire(side, x, y, t)` |
| EyeEnter | `EyeEnter {eye}` | `EyeEnter(eye, x, y, t)` |
| Drain | `Drain {ballsLeft}` (ballsLeft from the last `BallReady`, minus 1) | `Drain(x, y, t)` |
| StuckKick | `StuckKick {}` | – |
| BallRescue | `BallRescue {}` | `Rescue()` |
| SizeApplied | `SizeApplied {radius}` *(addition)* | – |

`Table/Nest.luau` also fires `NestExit {}` and sends `NestExit()`. `Table/Intro.luau` fires `IntroSwoop {}`.

**Server events the runtime consumes** (through the Bus): `GameStart`, `BallReady`, `BallSave`, `GameOver`,
`GameState`, `KickbackArmed`, `LaneState`, `Gulp`, `GulpSpit`, `RexRescue`, `Impulse`, `PotionGrow`,
`PotionShrink`, `PotionMegaGrow`, `SizeEnd`, `NestEnter`, `NestDenied`, `EggCrack`, `BallReset`. The table in 6.4
says what each one does to the sim.

### 4.4 Hunt (`Hunt/*`, WP-Server)
```lua
Hunt.Start(): ()                 -- after TableClient.Start; subscribes to GhostStream, Bus and TableClient.OnFrame
Hunt.GetVisible(): { { id: number, x: number, y: number, species: string?, tier: number?, rex: boolean } }  -- revealed or lantern-lit, for UI
```
- **Ghosts.** Decode `GhostStream`; buffer per id; interpolate at `TableClient.GetViewTime()` minus
  `Ghost.InterpDelay - Net.InterpDelay`. Render nothing for unrevealed entities. Revealed ones get a pooled
  `Models.GhostRaptor`/`Models.GhostTrike` with `Models.ApplyGhostLook(model, Theme.Tiers[tier])`: a bob, yaw to heading, the 0.5 s freeze, then flee and fade.
- **Detection** (own ball only, every frame, distances from the ball's surface):
  - entering 25 → `Bus.Fire("RevealAnticipation", {id})` + `Play("RevealRequest", id, x, y, t)` (once per id);
  - centre within `r + body` of a revealed ghost → `Play("GhostCatch", id, x, y, t)`.
- **Prints** (`Hunt/Prints.luau`): the GDD 10.3 trail for every entity, including Rex entities. Tint at ≤ 60 if
  `Warm`, with `Bus.Fire("FootprintsNear", {id, warm, x, y})` (x, y = the newest print) once per id.
- **Rex** (`Hunt/Rex.luau`): when an entity has `Rex`, compute the rumble
  `c = 1 − dist / GameState.RumbleRange` and call `TableClient.SetRumble(c)` and `Bus.Fire("RexRumble", {c})` at
  ≤ 10 Hz. Render `Models.GhostRex` (`Theme.Rex` look) when `Revealed` or `RexVisible`; play its jaw (`Models.SetJaw`) on `Gulp`/`RexBonk`/`RexReveal`.
- **Flasks** (`Hunt/Flasks.luau`): render `Models.Flask(kind)` with its GROW/SHRINK label above each `PotionPad_<id>` from the `GameState.Potion_<id>`
  attributes. Touch (centre within `r + Potion.TouchRadius`) → `Play("PotionTouch", pedestalId, x, y, t)` (once per
  flask instance until denied or taken).
- **Lantern** (`Hunt/Lantern.luau`): on `LanternUse` (self), outline the listed ghosts and the Rex for 5 s.
- **Tutorial** (`Hunt/Tutorial.luau`, only while the Player attribute `Game1` is true): the GDD 18.2 beats. They are
  driven by Bus events (`Launch`, `FlipHit`, `GhostCatch`, `PotionGrow`, `TutorialAck`) and timers:
  - the first-flip assist: `TableClient.SetTimeScale(0.5)` until the first `FlipHit` or 2.0 s;
  - the private Bone Raptor, client-only; its catch → `Play("TutorialCatch", gx, gy, x, y, t)`;
  - the private GROW flask with `TableClient.SetAttractor`; its touch → `Play("TutorialGrow", x, y, t)`;
  - the Rex Echo, client-only `Models.GhostRex` with `Theme.RexEcho`; its bonk → `Play("EchoBonk", ex, ey, x, y, t)`;
  - prompts via `Bus.Fire("TutorialPrompt", {id})`, with ids from `Content.Onboarding.Game1Ids`
    (`Launch`, `Flip`, `Footprints`, `Potion`, `Giant`);
  - local juice for the private reveal via `Bus.Fire("GhostReveal", {..., private = true})`, then
    `RexEchoAppear` / `RexEchoBonk`.
- **Every beat has its GDD fallback timer.** No beat waits forever.

### 4.5 UI (`UI/*`, ui-engineer)
- It consumes the Bus, the Player attributes (7.4), the `GameState` attributes (7.5), `Content` and `Theme`. It sends
  only `Hub` requests and the `Play` kinds `LanternUse` and `Input`.
- **It owns:**
  - the 5-item mobile HUD budget, *except* the FLIP button and stick (WP-Table);
  - the hub stages (GDD 17.5), the Index, the shop, the streak chest, the challenges card, INVITE
    (`SocialService` on the client, then `Hub("Invite")`), the AFK tag;
  - prompts, banners, toasts, the reveal nameplates and full-screen layers;
  - screen juice: it calls `TableClient.Shake/Punch/SetTimeScale` from the Bus events per GDD 7 and 10.5;
  - the crown edge arrow (`TableClient.GetRemoteBall(GameState.CrownHolder)`);
  - the potion timer ring (a BillboardGui on `TableClient.GetOrbPart()`);
  - the cliff boards: SurfaceGuis in PlayerGui adorned to the board anchors, client-rendered so the jackpot line can
    be hidden for game-1 viewers;
  - `StarterGui:SetCore("ResetButtonCallback", false)` (pcall, retried).
- **`UI/Audio.luau`** is the only `Sfx` caller. It handles the caps, the minimum gaps, the `Sfx.Has` fallbacks and the
  game-1 filter from `design/audio.md`. Music follows the cycle per audio.md, using `Sfx.SetMusic`.
- **Game 1:** while the Player attribute `Game1` is true, the UI shows only the 5 tutorial prompts and the
  GDD 18.1 essentials.

### 4.6 `Main.client.luau` (ui-engineer), exact order
```lua
local Client = script.Parent
require(Client.Bus).Start()
require(Client.Table).Start()
require(Client.Hunt).Start()
require(Client.UI).Start()
```
Each `Start` returns quickly. Waits happen in `task.spawn` with timeouts.

---

## 5. Server modules (WP-Server, `src/server/Game`)

### 5.1 Game (`Game/init.luau`)
```lua
Game.Start(): ()        -- Net.Start (remotes), GameState folder, Save.Start, Registry hooks, Social, Boards, Cycle;
                        -- then one Heartbeat connection calling Game.Step(dt). Idempotent.
Game.Step(dt: number): ()   -- one server tick: Track, TableRules, Potions, Ghosts (Ghost.AiHz), Rex, Crown, Cycle,
                            -- streams (OrbStream at Net.OrbStreamHz, GhostStream at Ghost.StreamHz), attributes at 1 Hz.
                            -- Each subsystem's step is pcall-wrapped: an error warns once per 10 s and never stops the others.
Game.Test: TestHooks        -- section 12.4
```

### 5.2 Player state (`Registry.luau`)
```lua
export type SizeName = "Normal" | "Giant" | "Shrink"
export type Sample = { t: number, x: number, y: number, vx: number, vy: number, radius: number, state: number, flags: number, recvAt: number }
export type GameRun = {
	number: number, game1: boolean, startedAt: number,
	score: number, echoPoints: number, ballNumber: number, ballsLeft: number, extraBalls: number,
	multiplier: number, lit: { boolean }, skillLane: number, roarThisBall: number, bestRoarInBall: number,
	kickbackArmed: boolean, kickbackUnlimited: boolean,
	state: "Plunger" | "Play" | "Draining" | "Over", launchAt: number, ballSaveUsed: boolean,
	skillEligible: boolean, lastRampAt: number, flips: number, perfectStreak: number,
	catches: number, catchFossils: number, assists: number, assistFossils: number, rexBonks: number,
	reactionFossils: number, maxFriends: number, giantBumpers: number, extrasPaid: { [string]: number },
}
export type PState = {
	id: number, player: Player?, name: string, slot: number,       -- fakes: id < 0, player = nil
	data: { [string]: any }, loaded: boolean, canSave: boolean,
	attrs: { [string]: any },                                      -- mirror of the Player attributes (the only copy for fakes)
	outbox: { { name: string, payload: any } }?,                   -- fakes only: every event sent to them
	run: GameRun?, track: { Sample }, jumpUntil: number,
	size: SizeName, sizeEndsAt: number, sizePaused: boolean,
	heldUntil: number, gulpImmuneUntil: number, shieldUntil: number,
	lastInputAt: number, afk: boolean,
	cyclePoints: number, medal: number,
	nestCooldownUntil: number, nest: { enteredAt: number, rewards: { string }, cracked: { boolean } }?,
	lanternUntil: number, lanternCooldownUntil: number,
	friends: { [number]: boolean }, strikes: { number },
}
Registry.add(player: Player): PState
Registry.addFake(opts: { name: string?, data: { [string]: any }? }): PState
Registry.remove(ps: PState, reason: "Leave" | "Shutdown" | "Test"): ()   -- pays the running game (as a leave) BEFORE the save
Registry.get(player: Player): PState?
Registry.byId(id: number): PState?
Registry.bySlot(slot: number): PState?
Registry.all(): { PState }
Registry.nonAfkCount(): number
Registry.setAttr(ps: PState, name: string, value: any): ()   -- writes ps.attrs and, if real, the Player attribute
```
**Characters:** see section 7.2.

### 5.3 The other server modules
Each module exposes `step(dt)` where relevant, plus these functions. Every `try*` returns `(ok: boolean, reason: string?)`
and is the exact code path the remote uses, so tests exercise the real validation.

| Module | Public API |
|--------|-----------|
| `Clock` | `now(): number` (`workspace:GetServerTimeNow()` or the fake); `useFake(t0: number?)`, `advance(dt)`, `useReal()`. **Every server module reads time only through `Clock.now()`.** |
| `RateLimit` | `allow(ps, key: string, perSecond: number, burst: number?): boolean` (a token bucket per player and key) |
| `Net` | `Start()`; `send(ps, name, payload?)`; `broadcast(name, payload?, filter: ((PState) -> boolean)?)`; `broadcastNotGame1(name, payload?)`; `handlePlay(ps, kind, ...): (boolean, string?)`; `handleHub(ps, action, arg): HubResult`; `handleReport(ps, ...): boolean` |
| `Track` | `accept(ps, sample: Sample): boolean` (GDD 19 report rules; strikes; 3 in 10 s → `BallReset`); `consistent(ps, t, x, y): boolean` (the claim position vs the nearest sample: `|Δp| ≤ MaxSpeed·|Δt|·MoveTolerance + MoveSlack`); `latest(ps): Sample?`; `allowJump(ps, seconds)` |
| `Save` | `Defaults`; `Version`; `migrate(data): data` (pure: fills nested defaults, upgrades older versions); `Start()` (a Lib.Data store with the `OnLeaving` hook, section 13); `submitBest(ps)` (OrderedDataStore, at most once per 60 s, only on improvement) |
| `TableRules` | `startGame(ps)`, `onLaunch(ps, charge, inWindow)`, `onGateReturn(ps)`, `onFlip(ps, down)`, `onFlipHit(ps, side, perfect, x, y, t)`, `onBumper(ps, id, x, y, t)`, `onSling(ps, side, x, y, t)`, `onLane(ps, lane, x, y, t)` (infers the skill shot: the lit lane, ≤ 4 s after a launch with `inWindow`, no bumper/sling/flip hit since), `onRamp(ps, x, y, t)`, `onKickback(ps, side, x, y, t)`, `onDrain(ps, x, y, t)` (decides save/next/over), `onRescue(ps)`, `resync(ps)`, `wipeLanes(ps)`, `addExtraBall(ps): boolean`, `endGame(ps, reason: "Over" \| "Afk" \| "Leave" \| "Shutdown"): FossilsEarned`, `step(dt)` (AFK and the 180 s end) |
| `Score` | `add(ps, base, source: string, opts: { giant: boolean?, noMult: boolean?, noSurge: boolean?, echo: boolean?, x: number?, y: number? }?): number` applies GIANT (bumpers), the ROAR multiplier and the Surge, adds to the game score and the cycle points (not for echo), enforces `TablePointsPerSecMax`, fires `ScoreUpdate` and `NewBest`, feeds Cycle medals. `addCycle(ps, delta)` (crown steals). |
| `Rarity` (pure) | `roll(rng: Random, minTier: number?): number`; `rollSpecies(rng): string`; `entryId(species, tier): string` (`"Raptor_Fog"`); `parseEntry(id): (string?, number?)`; `allEntries(): { string }` (14); `afterCredit(pity: { epic: number, legendary: number, everEpic: boolean }, tier): (newPity, lure: ("Epic" \| "Legendary")?)` |
| `Ghosts` | `step(dt)`; `spawn(opts: { species: string?, tier: number?, waypoint: number?, x: number?, y: number?, owner: PState?, minTier: number?, surge: boolean? }): number`; `get(id)`; `list()`; `targetCount(): number`; `reveal(id, by: PState?): boolean`; `tryRevealRequest(ps, id, x, y, t)`; `tryCatch(ps, id, x, y, t)` (with assists); `frameFor(ps): buffer`; `clear()` |
| `Rex` | `step(dt)` (wander, lunge, Rampage hunting, gulps from the tracks, spit, respawn, jackpot growth); `tryBonk(ps, x, y, t)`; `jackpot(): number`; `state(): { x: number, y: number, mode: string, visible: boolean, holding: number? }`; `place(x, y)` (tests) |
| `Potions` | `step(dt)`; `tryTouch(ps, pedestal, x, y, t)`; `applySize(ps, kind: "Grow" \| "Shrink" \| "MegaGrow", duration: number?)`; `radiusOf(ps): number`; `tryGiantTouch(ps, targetSlot, x, y, t)` (shove, or a crown steal through Crown); `setRampageFlasks(on: boolean)` |
| `Nest` | `tryEnter(ps, eye, x, y, t)` (rolls the 3 rewards); `tryCrack(ps, i)`; `tryExit(ps)`; `rollRewards(rng): { string }` (pure) |
| `Cycle` | Built on **`lib/Rounds`**: `roundTime = 300`, `resultsTime = 8`, `intermission = 0`, `minPlayers = 0`; stepped from `Game.Step` with `rounds:Step(dt)`, never `Run()`. An error ends the cycle with reason `"error"` and a new Calm starts, so it can't freeze. API: `step(dt)`, `time(): number` (0..308), `phase(): string`, `setTime(t)` (tests), `pointsMult(): number`, `rumbleRange(): number`, `onPoints(ps, newTotal)` (medals). |
| `Crown` | `step(dt)`; `holder(): PState?`; `trySteal(thief, victim): (boolean, number)` |
| `Podium` | `show(top3: { PState })` (the avatars at `Anchors.PodiumSpot1..3`, via `CreateHumanoidModelFromUserId` in a pcall, in a `task.spawn`; 3x scale; fallback `Models.Mannequin("Cheer", "Statue")`; a `Models.Crown(3)` on each); `clear()` |
| `Economy` | `gameFossils(input: FossilInput): FossilsEarned` (pure, GDD 16.1); `credit(ps, amount, reason: string)` (live, with lifetime); `payGame(ps, run, how: "Over" \| "Afk" \| "Leave" \| "Shutdown"): FossilsEarned` |
| `Collection` | `credit(ps, species, tier, kind: "Catch" \| "Assist"): { fossils: number, reactions: { Reaction }, newEntry: boolean, star: number? }` (index, stars, pity, lures, index skins, challenges); `reactions(companions: { string }, species, tier): { Reaction }` (pure, GDD 13.3); `squadPct(data): number`; `setCompanions(ps, ids): (boolean, string?)` |
| `Shop` | `buy(ps, itemId)` (auto-equips on success); `equip(ps, itemId)`; `cheapestUnowned(data): { id: string, price: number }?` |
| `Daily` | `onJoin(ps)`; `claimStreak(ps)`; `count(ps, id: string, amount: number, mode: ("add" \| "max")?)`; `pick(userId: number, day: number): { string }` (pure, seeded); `streakAdvance(lastDay, today, day): number` (pure) |
| `NextGoal` | `pick(input): NextGoal` (pure, GDD 17.3 with its overrides) |
| `Social` | `onJoin(ps)`; `friendCount(ps): number`; `setFriendCheck(fn: ((a: PState, b: PState) -> boolean)?)` (tests stub it; nil restores `IsFriendsWith` in a pcall) |
| `Lantern` | `tryUse(ps)`; `give(ps, n: number, reason: string)` |
| `Onboarding` | `stage(ps): number`; `tryTutorialCatch(ps, gx, gy, x, y, t)`; `tryTutorialGrow(ps, x, y, t)`; `tryEchoBonk(ps, ex, ey, x, y, t)`; `afterGame(ps, run)` |
| `Boards` | leaderstats `Best` and `Cycle`; `GameState.GlobalTop` (refreshed every `Data.GlobalRefresh` s, in a pcall); `GameState.CycleBest`, `CycleBestName` |

`FossilInput` = `{ gameScore, echoPoints, catchFossils, assistFossils, serverRexBonks, squadPct, reactionFossils,
maxFriends, flips, gameNumber, balanceBefore, how: "Over" | "Afk" | "Leave" | "Shutdown" }`. "Leave" and "Shutdown"
get no minimum and no onboarding bonus; "Afk" gets no minimum.

`Reaction = { slot: number, kind: "Sparkle" | "Chirp" | "SquadMatch", fossils: number }`.

**Saved data** = GDD 22 exactly, plus `version = Config.Data.Version`, in store `Config.Data.Store`.
`Save.migrate` fills the nested defaults (`stats`, `owned`), because Lib.Data only fills top-level keys. **No game
may start before the player's data has loaded:** `Hub("Play")` returns `NotLoaded` until `Lib.Data` fires `OnLoaded`
or `Data.LoadTimeout` passes. Otherwise a late load would overwrite the live table.

---

## 6. Remotes

### 6.1 Instances (`ReplicatedStorage.Remotes`, created by `Net.Start()`)

| Name | Class | Direction | Signature |
|------|-------|-----------|-----------|
| `BallReport` | UnreliableRemoteEvent | C→S | `(seq: number, t: number, x: number, y: number, vx: number, vy: number, radius: number, state: number, flags: number)` |
| `Play` | RemoteEvent | C→S | `(kind: string, a: any?, b: any?, c: any?, d: any?, e: any?, f: any?)` |
| `Hub` | RemoteFunction | C→S | `(action: string, arg: any?) -> HubResult` (the server never invokes the client) |
| `Event` | RemoteEvent | S→C | `(name: string, payload: { [string]: any })` |
| `OrbStream` | UnreliableRemoteEvent | S→all | `(frame: buffer)`: Wire orb frame of every non-Off ball |
| `GhostStream` | UnreliableRemoteEvent | S→each | `(frame: buffer)`: a HuntWire frame built per viewer |

**Generic validation for every inbound message:**
- The sender has a PState.
- Every argument's type is exactly as listed. Numbers must be finite (`x == x` and `math.abs(x) < 1e6`). Strings
  must be from the listed set.
- A claim's `t` must lie in `[now − Validation.EventTimePast, now + Validation.EventTimeFuture]`.
- A claim's `(x, y)` must be inside the table bounds and pass `Track.consistent`.
- Anything that fails is dropped silently and doesn't score. A failed track-consistency check is also a strike.
- **Rate limits:** `BallReport` ≤ 20/s (extras dropped); `Play` ≤ 60/s in total per player, plus the per-kind caps
  below; `Hub` ≤ 5/s (beyond that it returns `Busy`).

### 6.2 Play kinds (C→S)

| Kind | Args | Server accepts if… (GDD 19) | Per-kind cap |
|------|------|------------------------------|--------------|
| `Launch` | `charge: number, inWindow: boolean` | run.state = Plunger; `MinCharge ≤ charge ≤ 1` | 1 per plunger visit |
| `GateReturn` | – | run.state = Play; ≤ 4 s after the launch; no scoring since | 1 per launch |
| `Flip` | `down: boolean` | always (AFK, flip count, Perfect check) | 20/s |
| `FlipHit` | `side: "L"\|"R", perfect: boolean, x, y, t` | within the flipper's pivot + 34; if perfect: a `Flip(true)` ≤ 0.15 s earlier, 1 per press | 10/s |
| `BumperHit` | `id: "L"\|"R"\|"Nest", x, y, t` | distance from (x, y) to the bumper centre ≤ r_bumper + r_ball + `ElementSlack` | 1 per `Bumper.Cooldown` per bumper; 12/s total |
| `SlingHit` | `side, x, y, t` | (x, y) within 10 of the kicking face | 1 per 0.15 s per side |
| `LaneRoll` | `lane: 1..4, x, y, t` | x in the lane's range ± 4, y ∈ [260, 300] | 1 per 0.5 s per lane |
| `RampEnter` | `x, y, t` | (x, y) in the ramp channel box, y ≥ 150; run.state = Play | 1 per `Ramp.RideTime` |
| `KickbackFire` | `side, x, y, t` | armed (server-known) and (x, y) in that kickback box ± 6 | 1 per arming (unlimited in game 1) |
| `EyeEnter` | `eye: 1\|2, x, y, t` | server size = Shrink; (x, y) within 6 of that eye; the Nest cooldown is over | 1 per `Nest.Cooldown` |
| `EggCrack` | `i: 1..3` | in the Nest (a validated EyeEnter ≤ 4 s ago); egg i not yet cracked | 3 per visit |
| `NestExit` | – | ≥ 1.0 s after EyeEnter | 1 per visit |
| `Drain` | `x, y, t` | run.state = Play; always accepted (the server decides ball save from its own launch time) | 1 per launch |
| `Rescue` | – | run.state = Play; allows one position jump | 1 per 5 s |
| `RevealRequest` | `ghostId: number, x, y, t` | the ghost exists, is visible to ps, and is within 25 + PosSlack of the ball's surface | once per ghost per player |
| `GhostCatch` | `ghostId, x, y, t` | the ghost is revealed; distance ≤ r_ball + r_body + PosSlack, using the **server** ghost position | 3/s |
| `PotionTouch` | `pedestal: string, x, y, t` | a flask is present; within r_ball + TouchRadius + 6; first one wins | 4/s |
| `RexBonk` | `x, y, t` | server size Giant; within 24 + PosSlack of the server Rex; not game 1 | 1 per Rex life |
| `GiantTouch` | `targetSlot: number, x, y, t` | server size Giant; the target's latest sample within 12 + r_other + 10; the target is in Play and not in game 1. Crowned target → crown steal; otherwise a shove | 1 per 1.0 s per pair |
| `TutorialCatch` | `gx, gy, x, y, t` | the Game1 attribute; not yet done; the ball within TutorialGhostBody + r + ValidationSlack of (gx, gy); (gx, gy) inside the tutorial area (y ∈ [88, 260]) | once per account |
| `TutorialGrow` | `x, y, t` | Game1; after TutorialCatch; not yet done | once per account |
| `EchoBonk` | `ex, ey, x, y, t` | Game1; server size Giant; within 12 + EchoBonkBody + ValidationSlack of (ex, ey); not yet done | once per account |
| `LanternUse` | – | charges > 0; the cooldown is over; in Play | 1 per 10 s |
| `Input` | – | marks activity (UI taps, nudge) for AFK | 2/s |
| `Resync` | – | replies `GameState` | 1/s |

### 6.3 Hub actions (RemoteFunction, ≤ 5/s)

| Action | Arg | Validation | Effect |
|--------|-----|------------|--------|
| `Profile` | – | – | `{ok = true, profile}` |
| `Play` | – | loaded (or LoadTimeout passed); not in a game | starts a game: `GameStart`, then `BallReady` |
| `Buy` | `itemId: string` | stage ≥ ShopStage; a `Config.Shop.Items` id; not owned; fossils ≥ price | buys and equips |
| `Equip` | `itemId: string` | owned | equips into the orb or trail slot |
| `SetCompanions` | `{ string }` (≤ 3, distinct, each with an index count ≥ 1) | – | sets the companions |
| `ClaimStreak` | – | stage ≥ StreakStage; claimable today | pays the day; `StreakClaim` |
| `Invite` | – | – | records `InviteOpened` (the client prompts through SocialService itself) |

Every successful mutating action returns the new `profile` and also sends `Profile`.

### 6.4 Server → client events (`Event`)
Recipients: **self** = that player; **all**; **¬g1** = everyone except clients whose `Game1` attribute is true. Payloads
use userIds for players and table coordinates for positions. "Effect" is what the owning WP-Table runtime does to the sim.

| Event | Payload | To | Effect on the owning client |
|-------|---------|----|-----------------------------|
| `GameStart` | `{gameNumber, game1, balls}` | self | camera Play |
| `BallReady` | `{ballNumber, ballsLeft, totalBalls, litLane, skillWindow?, chargeTime, perfectWindow, ballSave, game1}` | self | `setRules`, `setVerdict("Next")` (or `placeInPlunger` if not draining) |
| `BallSave` | `{}` | self | `setVerdict("Save")` |
| `GameOver` | `{score, best, isNewBest, echoPoints}` | self | `setVerdict("Over")`; hub camera after 2.1 s |
| `FossilsEarned` | `FossilsEarned` | self | – |
| `GameState` | `{inGame, state, ballNumber, ballsLeft, score, multiplier, lit, litLane, kickback, size}` | self | resync |
| `ScoreUpdate` *(addition)* | `{score, delta, source, mult, x?, y?}`; `mult` is the effective multiplier applied (ROAR × GIANT × Surge) | self | – |
| `LaneState` *(addition)* | `{lit: {boolean}, multiplier}` | self | own lane letters |
| `LaneLit` | `{letterIndex}` | self | – |
| `RoarComplete` | `{newMultiplier}` | self | – |
| `SkillShot` | `{lane}` | self | – |
| `RampRun` | `{combo, points}` | self | – |
| `KickbackArmed` *(addition)* | `{armed, unlimited, silent}` | self | `setRules({kickbackL, kickbackR, kickbackUnlimited})` |
| `ExtraBall` | `{}` | self | – |
| `NewBest` | `{score}` | self (from game 2) | – |
| `BallReset` *(addition)* | `{reason: "Strikes" \| "Rescue"}` | self | `placeInPlunger` (no ball lost) |
| `Impulse` *(addition)* | `{vx, vy, mode: "add"\|"set", reason}` | self | `Sim.impulse` |
| `GhostReveal` | `{id, species, tier, by, x, y, witness: "full"\|"lite"\|"none"}` | all (per viewer; the Rex is never in it) | – |
| `GhostFlee` / `GhostFade` | `{id}` | all | – |
| `GhostGone` *(addition)* | `{id, reason: "Catch"\|"Fade"\|"Surge", by?}` | all | – |
| `GhostCatch` | `{id, species, tier, points, fossils}` | catcher | – |
| `Assist` | `{id, species, tier, fossils, by}` | assister | – |
| `IndexNew` | `{entryId, count, owned}` | self (the UI queues it in game 1) | – |
| `CompanionSparkle` / `CompanionChirp` / `SquadMatch` | `{player, slot, tier?, fossils}` | all (others see the spin) | – |
| `MasteryStar` | `{entryId, star, fossils}` | self | – |
| `LureSpawn` | `{kind}` | self | – |
| `ServerBanner` | `{kind: "Golden"\|"Shadow"\|"RexBonk"\|"CrownSteal", playerName, species?, amount?}` | ¬g1 | – |
| `RexReveal` / `RexLunge` / `RexRespawn` | `{x, y}` | ¬g1 | – |
| `Gulp` | `{victim, x, y}` | ¬g1 | victim: `hold("Held", x, y)` |
| `GulpSpit` | `{victim, x, y, vx, vy}` | ¬g1 | victim: `release(...)` |
| `RexBonk` | `{player, jackpot, rampage}` | ¬g1 | – |
| `RexRescue` | `{rescuer, rescued, x, y, vx, vy}` | ¬g1 | rescued: `release(...)` |
| `PotionSpawn` | `{pedestal, kind}` | all | – |
| `PotionGrow` / `PotionShrink` / `PotionMegaGrow` | `{player, duration, endsAt}` | all | owner: `setRadius(12 / 1.6)` |
| `PotionDenied` | `{pedestal}` | self | – |
| `SizeWarning` | `{}` | self | – |
| `SizeEnd` | `{player}` | all | owner: `setRadius(4)` |
| `GiantShove` / `Shoved` | `{giant, target}` | giant + target | (the target also gets `Impulse`) |
| `NestEnter` *(addition)* | `{}` | self | runs the Nest sequence |
| `NestDenied` *(addition)* | `{}` | self | `release` at the eye with a bumper kick outward |
| `EggCrack` | `{index, reward: "Fossils"\|"Lantern"\|"MegaGrow"\|"ExtraBall", amount?, overflow?: "Lantern"\|"ExtraBall"}` | self | – |
| `CyclePhase` | `{phase: "Calm"\|"Surge"\|"Rising"\|"Rampage"\|"Podium", endsAt}` | all | – |
| `SurgeStart` / `SurgeEnd` | `{}` | all | – |
| `RampageWarning` / `RampageStart` / `RampageEnd` | `{}` | ¬g1 | – |
| `MedalEarned` | `{tier, fossils}` | self | – |
| `CycleEnd` | `{myPoints, myMedal, cycleBest, cycleBestName, solo}` | all (per player) | – |
| `Podium` | `{top3: {{userId, name, points, fossils}}}` | ¬g1 | – |
| `CrownAppear` / `CrownGain` / `CrownLost` | `{holder}`; for `CrownLost`, `holder` is the old (losing) holder | all | – |
| `CrownSteal` | `{thief, victim, amount}` | all | – |
| `CrownShield` | `{victim, untilT}` | all | – |
| `FriendBoost` | `{pct}` | self | – |
| `Profile` *(addition)* | `{profile: ProfileView}` | self | – |
| `ShopUnlocked`, `IndexSkinUnlocked {itemId}`, `StreakClaim {day, fossils, lanterns?, rareLure?}`, `ChallengeTick {id, progress, target}`, `ChallengeDone {id, fossils}`, `ChallengesAllDone {}`, `LanternGain {charges}`, `OnboardStep {stage}`, `AfkOn {}`, `AfkOff {}` | as listed | self | – |
| `LanternUse` | `{charges, untilT, ghosts: {{id, x, y, species, tier, rex}}}` | self | – |
| `TutorialAck` *(addition)* | `{step: "Catch"\|"Grow"\|"Echo", ok}` | self | – |

**`JackpotUpdate` isn't an event.** The UI watches the `GameState.Jackpot` attribute (1 Hz) and hides it for game-1
viewers. **C-source events** (GDD 20 "C") are fired only on the Bus by the client (4.3 and 4.4). The server never
sends them.

---

## 7. Replication

### 7.1 Other players' orbs
- The server builds one orb frame at `Net.OrbStreamHz` (15 Hz) from each player's latest accepted sample, OR-ing the
  flash flags reported since the last frame. It fires `OrbStream:FireAllClients(frame)`. Players in the hub (no
  running game) aren't included, and their orbs hide.
- **Clients** buffer the samples per slot and render at `GetViewTime() = GetServerTimeNow() − Net.InterpDelay` (0.1 s)
  with Hermite interpolation (positions plus velocities):
  - extrapolate at most `Net.ExtrapolateMax` past the newest sample;
  - snap when two samples are more than `Net.SnapDistance` apart (plunger reset, ramp exit, Nest exit);
  - **Ramp:** the orb follows `Layout.rampPath` by state time;
  - **Tunnel / Nest:** hidden;
  - **Held:** shown at the reported point (the Rex's jaws).
- Remote orbs within `Ball.OtherOrbFadeRange` (30) of your ball render at `Ball.OtherOrbTransparency`. AFK orbs
  render at `Afk.OrbTransparency` with an "AFK" tag. Your own orb has the outline below. Every remote orb has a small
  name tag (BillboardGui, the display name truncated to 12).
- **Orb looks** come from the attributes `OrbSkin`, `Trail`, `Companions`, `CompanionStars` and `Size`, plus the
  slot's radius from the stream. They are built by `Models.Orb(radius)`, `Models.ApplyOrbSkin` and `Models.ApplyTrail`.
  Own orb only: the outline Highlight (white; Grow red while GIANT; Shrink cyan while tiny; Glow during ball save) and
  the ball-save halo (style.md).
  Companions orbit at `radius + 3`, one turn every 2.5 s, at 0.25 scale, and play their reaction on the
  `Companion*` events. The crown (`Models.Crown` plus a gold Beam pillar) sits on `GameState.CrownHolder`'s orb.
- **The avatar is upright inside every orb.** A local anchored clone (7.2) is pivoted at the orb centre, scaled to
  `0.7 × diameter`, with yaw only toward the velocity, smoothed over 0.15 s. The same code runs for your own orb and
  for remote orbs.

### 7.2 The character while it is "in the orb"
- **Server, on CharacterAdded** (Registry):
  - wait for the HumanoidRootPart (10 s timeout);
  - set `character.Archivable = true`;
  - pivot it to `Anchors.CharacterPark` and anchor the HumanoidRootPart;
  - set Humanoid `WalkSpeed = 0`, `JumpPower = 0` and `DisplayDistanceType = None`;
  - wait for `player:HasAppearanceLoaded()` or `CharacterAppearanceLoaded` (8 s timeout), then increment the Player
    attribute `AvatarVersion`.
- The game never depends on the character. Dying, resetting and respawning don't affect the ball. The new character
  is parked again.
- **Clients** (`Table/Avatars.luau`), when a player's `AvatarVersion` changes:
  - clone `player.Character`;
  - strip scripts, sounds, ForceFields and tools; anchor every BasePart with `CanCollide = CanQuery = CanTouch = false`;
  - keep the Humanoid (it renders clothing), with `EvaluateStateMachine = false` and `DisplayDistanceType = None`;
  - parent the clone under `workspace.ClientFX.Avatars`;
  - if the clone fails or takes more than 8 s, use `Models.Mannequin("Stand", "Kid")`;
  - move it with `workspace:BulkMoveTo` or `PivotTo` every frame, and rescale (`Model:ScaleTo`) only while the size
    tween runs.
- The camera is always scripted (`CameraType = Scriptable`), so the parked character is never seen.

### 7.3 Ghosts and the Rex (per viewer)
- **Server truth:** ghosts and the Rex are positions in table coordinates, stepped at `Ghost.AiHz` (10 Hz).
- **Per-viewer frames:** at `Ghost.StreamHz` the server builds one HuntWire frame per player, including players in the
  hub (they see prints from the hub camera), and sends it with `GhostStream:FireClient`. A frame contains:
  - **every shared ghost**, with `Warm`. `Revealed`, `Fleeing`, `Fading` and `Frozen` when they apply. `tier` and
    `species` **only once it's revealed**, or while that viewer's LANTERN is active and it's within 60 of their ball;
  - **the server Rex**, but **never for viewers whose `Game1` attribute is true**:
    - flagged `Rex` only if it's revealed, Rampage is on, or it's within `rumbleRange + Ghost.RexFlagExtraRange` of
      the viewer's ball;
    - otherwise it's sent as an anonymous warm entity;
    - its id is re-rolled from the same random 1..65535 id space on every respawn, so ids leak nothing;
    - `RexVisible` during Rampage;
  - **that viewer's private Lure**, flagged `Private`.
- **Reveals:** a ghost becomes revealed (for everyone) when the server sees any ball's surface within 25 in its tracks,
  or when it accepts a `RevealRequest`, whichever comes first. The server then sends each viewer `GhostReveal` with
  that viewer's witness level (full ≤ 25, lite ≤ 60, otherwise none).
- **Game 1:** the server Rex doesn't exist for the player. It's omitted from their frames, and they get no ¬g1
  events. They can't gulp, bonk or be gulped. Their only Rex is the client-only Rex Echo.
- **Exploit note:** the client knows unrevealed ghost positions and warmth (it needs them for the prints). Rarity
  isn't known before the reveal. The Rex is only distinguishable inside the rumble band. This is accepted.

### 7.4 Player attributes (set only by the server, through `Registry.setAttr`)

| Attribute | Type | Meaning |
|-----------|------|---------|
| `Slot` | number | 1..255, the orb-stream slot |
| `DataReady` | boolean | data loaded (or timed out) |
| `DataSaves` | boolean | false → the hub shows "Progress can't be saved right now" |
| `GamesPlayed` | number | the onboarding stage |
| `Game1` | boolean | `GamesPlayed == 0` (the first game in progress or still to come) |
| `InGame` | boolean | a game is running |
| `Score` | number | the current game score (includes Echo points) |
| `Balls` | number | balls left, including the current one |
| `Multiplier` | number | 1..5 |
| `Best` | number | the best score (Echo excluded) |
| `CyclePoints` | number | |
| `Medal` | number | 0..3 this cycle |
| `Fossils` | number | the balance |
| `Size` | string | "Normal", "Giant" or "Shrink" |
| `SizeEndsAt` | number | server time, 0 = none |
| `Afk` | boolean | |
| `ShieldUntil` | number | server time |
| `OrbSkin` / `Trail` | string | the equipped item ids |
| `Companions` | string | comma-separated entry ids (≤ 3) |
| `CompanionStars` | string | comma-separated 0..3, matching `Companions` |
| `Lanterns` | number | 0..3 |
| `FriendBoost` | number | 0..30 (percent) |
| `AvatarVersion` | number | incremented when the avatar is ready to clone |

### 7.5 `ReplicatedStorage.GameState` attributes

| Attribute | Type | Meaning |
|-----------|------|---------|
| `CyclePhase` | string | Calm, Surge, Rising, Rampage or Podium |
| `CycleStart` | number | server time of cycle t = 0 |
| `PhaseEndsAt` | number | server time |
| `RumbleRange` | number | 50 or 65 |
| `Jackpot` | number | updated at 1 Hz |
| `CrownHolder` | number | userId, 0 = none |
| `NonAfkPlayers` | number | |
| `Potion_P1` … `Potion_P3`, `Potion_RP1` … `Potion_RP3` | string | "", "Grow" or "Shrink" |
| `GlobalTop` | string | JSON `[{userId, name, score}]`, at most 10 |
| `CycleBest` / `CycleBestName` | number / string | |

### 7.6 Per-client world state
- Each client simulates **only its own flippers**. `Table/Flippers.luau` CFrames the World's anchored `FlipperL` and
  `FlipperR` models locally. The server never moves them. Model yaw (`Layout.toWorldCFrame`): left = `flipperDeg`; right =
  `−flipperDeg`, because `Models.Flipper("R")` points along local −X (its table angle is 180 − flipperDeg).
- The R-O-A-R letters, kickback lights and plunger rod show **your own** state, set locally from the server events.
- Bumper and sling glows flash for your own hits and for remote orbs' flash flags.
- Visual consequence: a remote orb can seem to bounce off a flipper that didn't move on your screen. The Could-tier
  "ghost flipper" flash covers it. That fits the haunted theme.
- **Surge fog** is server-side: `Cycle` tweens `Lighting.Atmosphere.Density` × `Cycle.SurgeFogMult` and back.

---

## 8. Key sequences

1. **Join, first time:**
   - Server: `Registry.add`, `Save` load, then attributes (`DataReady`, `Game1 = true`).
   - Client: `Table.Start` waits for `DataReady` (15 s timeout), plays the Intro (4 s, skippable after 3 s), then
     calls `Hub("Play")`.
   - Server: `GameStart {game1 = true}`, `KickbackArmed {unlimited, silent}`, then
     `BallReady {litLane = 2, skillWindow = {0.45, 0.85}, chargeTime = 1.6, perfectWindow = 0.12, ballSave = 20}`.
2. **Join, returning:** a 2 s swoop, then the hub camera. `Bus.Fire("ShowHub")` *(addition)*, and the UI shows the
   hub. PLAY AGAIN → `Hub("Play")`.
3. **Ball:** FLIP down/up in the Plunger → `Launch` → Play → … → `Drain` → the server answers with exactly one of
   `BallSave`, `BallReady` or `GameOver`. After `GameOver`: `FossilsEarned`, `Profile`, then `OnboardStep` when the
   stage changes.
4. **Gulp:**
   - The server sees a non-GIANT, non-immune Play ball within `r + 10` of the revealed Rex → sends `Gulp`, sets
     `heldUntil`, and wipes the lanes (`LaneState`).
   - After 1.5 s → `GulpSpit` toward (±18, 40) at 160. The server allows the jump.
   - A bonk while holding → `RexRescue`.
5. **Potion:**
   - The client touches → `PotionTouch`.
   - The server checks first-touch-wins → `PotionGrow` to all, then the owner runs `setRadius`. The losers get
     `PotionDenied`.
   - The timers pause while the latest sample's state is Ramp, Tunnel, Nest or Held. Then `SizeWarning` (2 s left),
     then `SizeEnd`.
6. **Nest:**
   - The sim emits `EyeEnter` (state Tunnel) → Play `EyeEnter` → server `NestEnter`, or `NestDenied` (the client
     releases with a kick).
   - The client runs the 3.3 s sequence, sending `EggCrack(i)` at the GDD times or on FLIP taps (≥ 0.3 s apart). The
     server answers `EggCrack {reward}`.
   - Then `NestExit()`. The client releases at (0, 210). A MegaGrow reward is applied by the server after `NestExit`.
7. **Leave mid-game:** `Registry.remove` → `TableRules.endGame(ps, "Leave")` pays the formula (no minimum, no bonus)
   and updates the best score. The Lure is saved as `lurePending`. Then the crown is re-evaluated and the Podium
   excludes the player. This all runs inside `Lib.Data`'s `OnLeaving`, so it happens before the final save.
8. **Shutdown:** the same as a leave, for every player, through `OnLeaving` in BindToClose.

---

## 9. World anchors (environment-artist; exact names)

`World.Build(): Model` returns `workspace.World` and is idempotent. Everything below is anchored.
- Positions come from `Layout` and `Layout.toWorld`, with table coordinates and `Config.Table.Origin = CFrame.new(0, 30, 160)`.
- **style.md's few world-space numbers** (for example "the Overlook at world ≈ (0, 6, 60)") predate this origin.
  Convert its table-coordinate placements with `Layout.toWorld`, and put the Overlook just south of the Tar Pit (table
  y < 0), below every play camera.
- Anchor parts are `Transparency = 1`, `CanCollide = CanQuery = CanTouch = false`, size 1, unless stated.

**Attributes on `workspace.World`:** `HeroCamera` (CFrame, per style.md "HeroCamera") and, optionally, `HeroCameraAlt`.

**`workspace.World.Anchors` (Folder):**

| Name | Class | Rule |
|------|-------|------|
| `TableOrigin` | Part | CFrame exactly `Config.Table.Origin` (untilted). Code uses `Layout.tableCFrame()`; this anchor is for tools and tests. |
| `Spawn` | SpawnLocation | the `SpawnLocation` inside `Models.SpawnPad()` on the Overlook (style.md); `Neutral`, `Duration = 0`. Characters stand here for a moment only. |
| `CharacterPark` | Part | inside a **sealed** box no camera ever sees, for example inside the Rim cliff next to the Nest room. The server pivots and anchors characters here (7.2). |
| `HubCameraA`, `HubCameraB` | Part | the hub drift's two eye poses: table (−50, 360, h 70) and (50, 360, h 70), both looking at table (0, 150, 0). The client ping-pongs between them over 30 s. |
| `IntroPath` | Folder | Parts `Cam1`, `Cam2`, `Cam3`: the style.md intro keyframes S0, S1, S2 as CFrames (eye + look). The swoop ends by blending into the live Plunger camera (CameraMath). |
| `NestRoom` | Part | the centre of the hidden Egg Nest room (style.md: table (0, 380, h −120)) |
| `NestEntry` | Part | where the orb appears (at the room's entry tunnel) |
| `NestEgg1`, `NestEgg2`, `NestEgg3` | Part | at the `Models.NestRoom()` egg Attachments; the orb stops here to crack each egg |
| `NestCamera` | Part | at the room's `CameraAnchor` Attachment (the fixed Nest camera CFrame) |
| `PodiumSpot1`, `PodiumSpot2`, `PodiumSpot3` | Part | at `Models.Podium()`'s `Anchor1..3`: the feet position and facing (LookVector toward the table) for the 1st, 2nd and 3rd place avatars (3x scale) |

**`workspace.World.Boards` (Model):** four `Models.Board(kind, w, h)` instances named exactly `BoardLive`
(kind "Live"), `BoardGlobal` (kind "Top"), `BoardJackpot` (kind "Jackpot") and `BoardCycle` (kind "Cycle"), at the
style.md positions. The UI adorns one SurfaceGui to each board's `Face` part on **`Enum.NormalId.Front`**, so the
modeler must orient `Face` with its Front toward the table. The World puts no text on them.

**`workspace.World.Table` (Model), built from `Layout.Default` with the style.md table kit:**
- `Fence`, `Post` and `LaneGuide` on every 2D collider;
- the playfield surface, `TarPit`, `RampArrow`, `SpineRamp(Layout.rampPath)` and `RexSkullGate`.

Every table part is anchored with `CanCollide = CanQuery = CanTouch = false`, because no Roblox physics touches the
ball. Parts the camera fades are tagged `CameraFade` (style.md list). The named children are below.

| Name | Builder and placement | Animated by |
|------|-----------------------|-------------|
| `FlipperL`, `FlipperR` | `Models.Flipper("L")` / `Models.Flipper("R")`, pivoted at `Layout.toWorldCFrame(px, py, 0, yaw)` with yaw = RestDeg for L and **−RestDeg** for R (the "R" model points along local −X) | Table/Flippers (client) |
| `BumperL`, `BumperR` | `Models.SkullBumper()` at the bumper centres, facing local +Z (down-table) | Table/Props (`KickRing`, `EyeL`, `EyeR` flash) |
| `NestSkull` | `Models.NestSkull()` at (0, 228) | Table/Props (`KickRing`; the eye frames pulse while your ball is tiny) |
| `SlingL`, `SlingR` | `Models.RibSlingshot("L")` / `("R")` (built in table coordinates) | Table/Props (`Band` flash) |
| `Plunger` | `Models.Catapult()` | Table/Props (`Spring1..3` compress with charge; `Chevron1..3` chase on launch) |
| `LaneR1`, `LaneO`, `LaneA`, `LaneR2` | `Models.LanePlate("R" / "O" / "A" / "R")` at (lane cx, 280) | Table/Props (`Plate` and `Arrow` lit, unlit or skill-blink; your own state) |
| `KickbackL`, `KickbackR` | `Models.Kickback()` in each outlane, y 18–34 | Table/Props (Glow when armed, Tar otherwise, Tar in game 1) |
| `PotionPad_P1`, `PotionPad_P2`, `PotionPad_P3`, `PotionPad_RP1`, `PotionPad_RP2`, `PotionPad_RP3` | `Models.PotionPad()` at the Layout pedestals | Hunt/Flasks (the `Ring` colour shows the flask type) |
| `SpineRamp`, `RexSkullGate`, `RampArrow` | the ramp visuals; the vertebrae follow `Layout.rampPath` | Table/Props (`RexSkullGate` `EyeL`/`EyeR` flash on `RampRun`; `RampArrow` chases during a combo window) |

- **`workspace.World.Nest` (Model):** `Models.NestRoom()`, plus `Egg1`, `Egg2`, `Egg3` (`Models.Egg()`) at the egg
  Attachments. Table/Nest hides and cracks them locally (`Top` flies off), and restores them for each visit.
- **`workspace.World.Podium` (Model):** `Models.Podium()` at table (0, 345).
- **`Lighting`:** exactly one `Atmosphere` named `Atmosphere` (Cycle scales its Density during the Surge), plus the
  Theme lighting preset.
- **Signs:** `Content.Signs` text on static SurfaceGuis built by World.

**`Layout.rampPath`** (an addition to 3.2, WP-Table) is the single source of truth for the Spine Ramp, shared by the
World build, the client ride and the intro demo orb. It's `{ Vector3 }` in table coordinates `(x, y, h)`, the
style.md points P0…P7 followed by the exit:
(−66,194,2), (−66,204,22), (−69,211,31), (−84,226,42), (−104,240,48), (−108,256,50), (−92,263,44), (−60,257,32),
(−52,256,4). The orb's centre follows a Catmull-Rom spline through them, at radius height, in `Ramp.RideTime`.

---

## 10. Model names and builders (synced with style.md "Model list", 2026-12-07)

**Rules** (from style.md):
- Every builder returns a Model with `PrimaryPart` set and no side effects (QA and store art require them headlessly).
- Parts are Anchored, CanCollide/CanQuery/CanTouch false, and named as listed.
- Table pieces are built in table-local space: origin at the element's 2D centre on the surface, +Y = the table normal,
  +X = table +x, **−Z = table +y**. Dinos and characters face −Z with their origin on the ground under the body.
  Scenery is world-upright with its origin at the base centre.
- **Code moves models with `PivotTo` / `BulkMoveTo` (anchored).** Builders don't need welds for animation; named parts
  are offset relative to the PrimaryPart.
- **Highlight budget:** Roblox renders at most 31 Highlights at once. Only *revealed* ghosts, the Rex, lantern-lit ghosts
  and your own orb's outline may use one. Companions, flasks, prints, skins and remote orbs never do. Hunt caps the live
  ghost Highlights at 24, nearest first.

| Model | Builder | Named parts | Used by | Animated by |
|-------|---------|-------------|---------|-------------|
| Ghost Raptor | `Models.GhostRaptor()` | `Body` (Primary), `Head`, `Jaw`, `EyeL`, `EyeR`, `Crest`, `Tail2`, `FootL`, `FootR` | Hunt (ghosts, the tutorial Bone Raptor) | Hunt: bob, yaw, freeze, flee, fade |
| Ghost Trike | `Models.GhostTrike()` | `Body`, `Head`, `Frill`, `EyeL`, `EyeR` | Hunt | Hunt |
| Ghost Rex | `Models.GhostRex()` | `Body`, `Head`, `Jaw` (hinge-pivoted), `EyeL`, `EyeR`, `TeethTop`, `TeethBottom` | Hunt (the server Rex and the Rex Echo), Table/Intro (flicker) | Hunt, via **`Models.SetJaw(model, open: number)`** (0..1 → 0..35°; requested from the modeler) |
| Companion Raptor / Trike | `Models.CompanionRaptor()`, `Models.CompanionTrike()` | `Body`, `EyeBar`, `Ring` | Table/Companions (0.25 scale is built in) | Table/Companions: orbit, spin, sparkle; `Ring` colour = Mastery star |
| Ghost look | `Models.ApplyGhostLook(model, look, isCompanion: boolean?)` with `look = Theme.Tiers[tier]`, `Theme.Rex`, `Theme.RexEcho` or `Theme.Lantern` | – | Hunt, Table/Companions, Table/Intro | – |
| Mannequin | `Models.Mannequin(pose: "Cheer" \| "Stand", look: "Kid" \| "Statue")` | `Head` (Primary), `Mouth` | Table/Avatars fallback (`"Stand", "Kid"`), Podium fallback (`"Cheer", "Statue"`) | – |
| Orb | `Models.Orb(radius: number)`, `Models.ApplyOrbSkin(orb, skinId)`, `Models.ApplyTrail(orb, trailId)` | `Shell` (Primary), `Sheen`, `Sheen2`, `AccentA`, `AccentB`, `Light` (a PointLight) | Table/Orbs (every orb) | Table/Orbs: `ScaleTo(r / 4)` during the 0.25 s size tween, sheen spin with the roll, the outline Highlight (own orb), halo, aura, name tag |
| Demo orb | `Models.DemoOrb(skinId?)` | – | Table/Intro, store art | Table/Intro |
| Potion pad | `Models.PotionPad()` | `Ring` | World | Hunt/Flasks (ring colour) |
| Flask | `Models.Flask("Grow" \| "Shrink")` | `Bulb`, `Liquid` | Hunt/Flasks | Hunt/Flasks: bob, spin, glug; **Hunt also adds the GROW/SHRINK BillboardGui label** (`Content.Signs.PotionGrow/PotionShrink`, Theme UI tokens), because the flask is client-created |
| Egg | `Models.Egg()` | `Top`, `Bottom` | World (Nest) | Table/Nest |
| Footprint | `Models.Footprint()` | – | Hunt/Prints (pooled, colour FootPlain/FootWarm set by code) | Hunt/Prints |
| Bone Flipper | `Models.Flipper("L" \| "R")` | `Pivot` (Primary), `Spine` | World places; Table/Flippers moves | client; `Spine` glows on a press, white on PERFECT |
| Skull Bumper | `Models.SkullBumper()` | `KickRing`, `EyeL`, `EyeR` | World | Table/Props |
| Nest Skull | `Models.NestSkull()` | `KickRing`, `EyeL`, `EyeR`, `HornL`, `HornR` | World | Table/Props |
| Rib Slingshot | `Models.RibSlingshot("L" \| "R")` | `Band` | World | Table/Props |
| Fence / Post / Lane guide | `Models.Fence(a, b, radius, height)`, `Models.Post(radius)`, `Models.LaneGuide()` | – | World | – |
| Lane plate | `Models.LanePlate(letter)` | `Plate`, `Arrow` | World | Table/Props |
| Tar Pit | `Models.TarPit()` | `Glow` | World | – |
| Catapult | `Models.Catapult()` | `Paddle`, `Spring1..3`, `Chevron1..3` | World | Table/Props |
| Kickback | `Models.Kickback()` | `Plate`, `Arrow` | World | Table/Props |
| Ramp arrow | `Models.RampArrow()` | – | World | Table/Props |
| Spine Ramp | `Models.SpineRamp(points: { Vector3 })` (`Layout.rampPath`) | `Vertebra1..n` | World | – |
| Stone Rex skull | `Models.RexSkullGate()` | `JawLower`, `EyeL`, `EyeR` | World | Table/Props (the eyes flash on `RampRun`) |
| Egg Nest room | `Models.NestRoom()` | egg Attachments, `CameraAnchor` | World | – |
| Crown | `Models.Crown(scale)` | `Band` | Table/Orbs (crowned orb), Podium (server) | Table/Orbs adds the pillar Beam and the 5 s shield Ball on `CrownShield` |
| Podium | `Models.Podium()` | `Step1..3`, `Anchor1..3` | World | – |
| Cliff board | `Models.Board(kind: "Live" \| "Top" \| "Jackpot" \| "Cycle", width, height)` | `Face` | World | UI/Boards (SurfaceGui) |
| Scenery | `Models.CliffChunk(size, seed)`, `DeadTree(height, seed)`, `Fern(size)`, `FossilArch(span)`, `Rock(size)`, `Moon()`, `SpawnPad()` | – | World | – |

---

## 11. Content keys (synced with `Content.luau` and story.md, 2026-12-07)

- Code reads text only from `Content`, using the keys and `%` placeholders in `Content.luau` and story.md's
  "Event → Content key map". That map is binding for UI, Hunt and World.
- **The server sends ids and numbers, never sentences.** Its only text reads are `Content.Leaderstats` (Boards) and
  player display names.
- The ids below must exist as Content keys, and QA greps for them.
- Renames that change no id: the shop is the "Fossil Shop" (`Content.Shop.Title`), and `orb_ivory` displays as
  "Pearl Orb".

| Code use | Content key | Ids the server or code sends |
|----------|-------------|-----------------------------|
| The 5 game-1 prompts | `Onboarding.Game1[1..5]`, `Onboarding.Game1Ids` | `TutorialPrompt.id` ∈ `Launch`, `Flip`, `Footprints`, `Potion`, `Giant`. **`Potion`** (new) fires when the private GROW flask appears. The order is fixed. |
| Later onboarding | `Onboarding.Game2Cycle`, `CrownIntro`, `Hub1Index`, `Hub1IndexTap`, `Hub2Shop`, `Hub3Challenges`, `Hub3Lantern`, `Hub3LanternHow`, `PlungerIdle` | `OnboardStep.stage`, `CrownAppear`, the Bus `PlungerIdle` |
| Input labels | `Input.Hold / Tap / Lantern[device]` | device ∈ `Touch`, `Keyboard`, `Gamepad` (from `UserInputService`) |
| HUD | `Hud.*` | attributes `Score`, `Multiplier`, `Balls`, `Best`; `GameState.Jackpot` |
| Tiers and species | `Tiers[1..7]` (`Name`, `Rarity`, `RarityCaps`), `Species.Raptor / Trike / Rex`, `EntryName` | tier 1..7; species "Raptor" or "Trike"; entry ids `Raptor_Fog` … `Trike_Shadow` |
| Reveal | `Reveal.Nameplate`, `Reveal.Rex`, `Reveal.Card[6/7]`, `Reveal.Assist`, `Reveal.NewEntry` … | `GhostReveal`, `GhostCatch`, `Assist`, `IndexNew` |
| Rex lines | `Rex.Roar / Gulp / Spit / Bonk / Rampage / Respawn` | the Rex events |
| Banners | `Banners.*` | `BallReady`, `BallSave`, `ExtraBall`, `GameOver`, `NewBest`, `SkillShot`, `PerfectFlip`, `RoarComplete`, `RampRun`, potions, `Gulp`, `GulpSpit`, `RexBonk`, `CrownSteal`, `CrownGain`, `MedalEarned` |
| Server banners | `Banners.Server.Golden / Shadow / RexBonk / CrownSteal` | `ServerBanner.kind` ∈ `Golden`, `Shadow`, `RexBonk`, `CrownSteal` |
| Toasts | `Toasts.*` | `KickbackArmed`, `KickbackFire`, `PotionDenied`, `SizeEnd`, `GiantShove`, `Shoved`, `RexRescue`, `BallRescue`, `LureSpawn` … |
| Egg Nest | `Nest.Enter`, `Nest.TapHint`, `Nest.Crack`, `Nest.Rewards.*`, `Nest.LanternOverflow`, `Nest.ExtraBallOverflow` | `EggCrack.reward` ∈ `Fossils`, `Lantern`, `MegaGrow`, `ExtraBall` (overflow is `Fossils` with `overflow = "Lantern"` or `"ExtraBall"`) |
| Cycle | `Cycle.Phases.*`, `Cycle.Bar.*`, `Cycle.Countdown`, `Cycle.NextMedal`, the announcement keys, `Medals.*`, `Podium.*`, `Crown.*` | phase ∈ `Calm`, `Surge`, `Rising`, `Rampage`, `Podium`; medal `Bronze`, `Silver`, `Gold` |
| Hub lines | `Hub.Lines.<id>` | `FossilLine.id` ∈ `Score`, `Catches`, `Assists`, `RexBonk`, `Squad`, `FriendBoost`, `FirstGame`, `Welcome`, `Minimum`, `Total`; extras `Medals`, `Stars`, `Eggs`, `Podium`, `Challenges`, `Streak` |
| Next Goal | `NextGoal.<kind>` | `NextGoal.kind` ∈ `Shop`, `Afford`, `Index`, `Mastery`, `Medal`, `Best` |
| Come back tomorrow | `ComeBackTomorrow.*` | `ProfileView.streak`, `challengesResetAt` |
| Streak, challenges | `Streak.*`, `Challenges.<id>`, `ChallengeCard.*` | the 12 pool ids |
| Index, squad, lantern | `Index.*`, `Squad.*`, `Lantern.*` | |
| Shop | `Shop.*`, `Shop.Items[itemId]` | every `Config.Shop.Items` id plus `orb_classic`, `trail_none`, `orb_fern`, `orb_wisp`, `orb_spectral` |
| Boards and signs | `Boards.*`, `Signs.*`, `Leaderstats.*` | |
| Errors | `Errors.*` | `HubResult.reason` (`TooPoor` → `Errors.NotEnough`; `DataSaves = false` → `Errors.DataNotSaved`) |

---

## 12. Test hooks (headless; read by QA)

**General rules:**
- QA owns `tests/*.luau`.
- The tests run in **one** Luau execution with a 300 s limit and **no players**.
- They never `require` anything under `StarterPlayer` (client modules read `LocalPlayer`). Everything testable is in
  `ReplicatedStorage.Shared` or `ServerScriptService.Server.Game`.
- **Long checks yield:** every function that takes `opts.yield = true` calls `task.wait()` whenever it has used 0.2 s
  of CPU since its last yield, so the engine's script watchdog never fires.
- **Budget:** M1 sim checks ≤ 120 s in total, the bot ≤ 60 s, the server hooks ≤ 30 s. If a run is slow, QA splits it
  across test files using the `seed`/`balls` arguments.

### 12.1 M1 table checks (`require(Shared.Sim.Checks)`, WP-Table)
Each check returns a result table with `ok: boolean` and `detail: string`, plus the fields below. GDD 2.2 criteria:

| Function | Criterion | Pass rule |
|----------|-----------|-----------|
| `Checks.tunnelSweep({balls = 10000, radius = 4, seed = 1, simTime = 0.5, yield = true})` → `{failures, examples, steps}` | 2: no tunnelling | **0 failures.** Run it for radius 4, 12 and 1.6. Each ball starts at a random free point at a random direction at 300 studs/s, while the flippers cycle press/release on a random 0.05–0.3 s pattern. A failure is (a) the centre leaving the bounds; (b) the centre's step motion crossing a wall, rail, flipper or post axis (excluding a valid one-way-gate pass going up); or (c) a residual penetration > 0.25 × radius after resolution. |
| `Checks.reach({side = "L"})` → `{tipBestY, pivotBestY}` | 3: reach | The ball drops onto the resting flipper at t = 0.95 (tip) or t = 0.2 (pivot) at 60 studs/s. 41 press timings over ±0.1 s are scanned; the best max y counts. `tipBestY ≥ 280`, `pivotBestY ≥ 120`. |
| `Checks.fallTime()` → `{seconds}` | 4: fall time | `Layout.Empty`, from (0, 300) at rest to y = 40: 2.4–2.9 s |
| `Checks.relaunch()` → `{toPlunger, toLaunchable}` | 5: relaunch | Drain, then the verdict `Next` at +0.15 s: `toPlunger ≤ 1.0`, `toLaunchable ≤ 1.1` |
| `Checks.camera()` → `{cases = {{aspect, fov, minMargin, ok}}}` | 6: camera | With ball y ∈ {20, 60, 99} and x ∈ {−60, 0, 60}, both flipper tips and pivots project inside the viewport with margin ≥ `Camera.FramingMargin` at 4:3 (touch), 16:9 (desktop) and 19.5:9 (touch) |
| `Checks.stuck({drops = 1000, seed = 2, yield = true})` → `{stuckBalls, longestSlow}` | 7: no stuck ball | 0 balls with speed < 6 for > 3 s outside a held flipper or the plunger (each drop runs until it drains, or 15 s) |
| `Checks.calibrateSkill()` → `{[lane] = {speed, lo, hi, reachable}}` | 8 (setup) | Sweeps the launch speed from 140 to 300 in steps of 0.25. Records which lane each speed rolls over within 4 s with no contact. WP-Table copies the centre speed of the widest run into `Plunger.SkillSpeed`, and sets `Plunger.SkillLanes` to the reachable lanes. |
| `Checks.skillShot(lane)` → `{ok}` | 8: skill shot | A release at the window centre rolls over that lane (deterministic, so one run is 100%) |
| `Checks.cradle()` → `{stopTime}` | 9: cradle | With FLIP held and the ball placed at rest at t = 0.9 on the up flipper: speed < 3, in contact with the flipper, within 1.5 s |
| `Checks.layout()` → `{problems: {string}}` | GDD 4.3 clearances | Gaps between 3.4 and 8 studs exist only at the eye sectors. Waypoints are ≥ 10 from solids. `computeEdges == expectedEdges`. Potion pads are ≥ 14 from geometry. `rampPath` stays above h 26 over the open playfield. A normal ball fits every lane, inlane, outlane, the orbit and the ramp channel. |
| `Checks.perf({seconds = 60})` → `{msPerSimSecond, msPerFrameAt60}` | 10 (proxy) | `msPerFrameAt60 ≤ 0.5` on the server, so a phone at ~2-3x slower stays under 1 ms |
| `Checks.runAll({quick: boolean?})` → `{[name] = result}` | – | `quick` runs 1/10 of the sweeps |

Criterion 1 (the same-frame flip) is code review: the input handler calls `Sim.setFlip`, which sets the flipper target
directly, and the flipper CFrame updates in the same `BindToRenderStep` callback. Criterion 11 ("feels good") is
replaced by 12.2, per the Producer's M1 note.

### 12.2 Bot-play harness (`require(Shared.Sim.Bot)`, WP-Table)
```lua
export type BotOptions = {
	balls: number, seed: number?, policy: ("None" | "Competent" | "Random")?,
	reaction: number?,        -- the mean press latency in s (default 0.07: a phone player)
	jitter: number?,          -- the press timing standard deviation in s (default 0.035)
	radius: number?,          -- ball radius (default 4)
	maxBallTime: number?,     -- the cap per ball (default 300 s)
	launch: ("Random" | "Skill")?, yield: boolean?,
}
export type BotReport = {
	balls: number, meanLife: number, medianLife: number, minLife: number, maxLife: number,
	reachTopRate: number,     -- the fraction of balls that reached y >= 280 after a flip at least once
	meanMaxY: number, flips: number, flipHits: number, perfects: number, perfectRate: number,   -- perfects / flipHits
	bumpers: number, slings: number, lanes: number, ramps: number, stuckKicks: number, rescues: number,
	drainsCenter: number, drainsOutlane: number, skillShots: number, cpuMsPerSimSecond: number,
}
Bot.play(opts: BotOptions): BotReport
```
- The **Competent** policy uses a `Sim.clone` look-ahead (≤ 0.25 s) to predict when the ball enters the upper face
  of the flipper sweep while it's moving down. It then presses at that predicted time minus the swing lead, plus
  `reaction` noise, and releases 0.25 s later. It never nudges.
- **None** never flips.
- **Random** presses at random, at 2 Hz.
- No ball save and no kickback (a pure ball life).

**Targets** (GDD 2.1 and 24.1):
- `None.meanLife ≤ 12`;
- `Competent.meanLife ≥ 40`;
- `Competent.perfectRate` in 0.25–0.35;
- `reachTopRate ≥ 0.5`;
- `stuckKicks / balls < 0.05`;
- `rescues == 0`.

A miss is reported to the game-designer with the numbers, and a proposed Config change, as a DESIGN ISSUE. A miss is
never silently tuned away.

### 12.3 Camera
`CameraMath` (3.6) is pure. `Checks.camera()` is the test, and QA may add more cases with `CameraMath.project`.

### 12.4 Server hooks (`require(ServerScriptService.Server.Game).Test`, WP-Server)
```lua
Test.Init(opts: { seed: number? }?): ()       -- builds the systems WITHOUT the Heartbeat loop, with a fake clock at 0;
                                               -- stops the loop if Game.Start ran; safe to call again (resets everything)
Test.AddFake(opts: { name: string?, gamesPlayed: number?, data: { [string]: any }? }?): PState  -- data goes through Save.migrate
Test.Remove(ps: PState, reason: ("Leave" | "Shutdown")?): ()
Test.Advance(seconds: number, dt: number?): ()                  -- steps Clock and Game.Step (default dt 0.05)
Test.Report(ps: PState, x: number, y: number, vx: number?, vy: number?, state: string?): boolean  -- a ball report at Clock.now()
Test.Play(ps: PState, kind: string, ...: any): (boolean, string?)   -- the same path as the remote (t defaults to now)
Test.Hub(ps: PState, action: string, arg: any?): HubResult
Test.Outbox(ps: PState, name: string?): { { name: string, payload: any } }   -- events sent to a fake (filtered by name)
Test.ClearOutbox(ps: PState): ()
Test.StartGame(ps: PState): ()                 -- Hub("Play") and puts the ball in Play at (0, 150)
Test.SetSize(ps: PState, size: "Normal" | "Giant" | "Shrink", seconds: number?): ()
Test.SetCycleTime(t: number): ()
Test.SpawnGhost(opts: { species: string?, tier: number?, x: number, y: number, revealed: boolean? }): number
Test.PlaceRex(x: number, y: number, revealed: boolean?): ()
Test.SetFriends(a: PState, b: PState, friends: boolean): ()  -- the stubbed friend check
Test.SimulateCycle(opts: { players: number, seconds: number?, script: ((t: number, fakes: { PState }) -> ())? }?): CycleReport
	-- CycleReport = { phases: { { phase: string, t: number } }, medals: { [number]: number }, podium: { number }, crownChanges: number, errors: { string } }
Test.Snapshot(ps: PState): { [string]: any }   -- a deep copy of the saved data
```
**Pure functions QA calls directly:** `Rarity.roll` (distribution over 200,000 rolls within ±10% relative of
`Config.Rarity` odds for tiers 1–5), `Rarity.afterCredit` (Epic pity at 12, Legendary at 150), `Economy.gameFossils`,
`Collection.reactions`, `NextGoal.pick`, `Daily.pick`, `Daily.streakAdvance`, `Save.migrate` and `Nest.rollRewards`.

**Required server scenarios (QA):**
- **Fake players reporting events:** a bumper hit at the wrong place is rejected; the right place scores 100 ×
  multiplier; the 13th bumper in 1 s is dropped.
- **A cycle stepper:** `SimulateCycle({players = 4})` runs 308 s and sees every phase in order, the Rex visible only in
  Rampage, `RampageStart` never in a game-1 fake's outbox, and a Podium with ≥ 2 non-AFK players (none solo).
- **Ghost spawn rarity distribution and bad-luck counters:** a forced Epic Lure at catch 12; a Legendary Lure at 150.
- **The Fossils formula:**
  - game 1 lands in 160–180;
  - game 2 guarantees 200;
  - a leave gets no minimum;
  - GDD 13.3's worked example pays +5.
- **Shop purchase validation:** locked before stage 2, too poor, owned, success with auto-equip.
- **Data defaults and migration:** `migrate({})` equals the Defaults; an older table gets its nested keys filled.
- **Crown steal:** `max(500, 10%)`, the shield, the same-thief cooldown, no crown with one non-AFK player.
- **Assists:** a fake within 25 of the catch gets an `Assist` with no points.
- **Friend Boost:** with `SetFriends`, 2 friends → `FriendBoost` 20% and a `FriendBoost` line.
- **Game-1 isolation:** no ¬g1 events or Rex entities in a game-1 fake's outbox or frames; `EchoBonk` is accepted once.
- **Leave mid-game** pays the formula, and **everyone leaving** leaves the cycle running with no errors.

---

## 13. lib changes (WP-Server; backward compatible; selftest must still pass)

**`lib/Sfx.luau`:**
- `Sfx.SetMusic(opts: { speed: number?, volume: number?, fade: number? }?)`:
  - tweens the current music's `PlaybackSpeed` and/or `Volume` over `fade` (default 0.5; ≤ 0 = instant);
  - cancels any previous SetMusic tween;
  - does nothing if no music is playing or `opts` is nil.
- `Sfx.GetMusic(): { name: string, volume: number, speed: number }?`: the current track and its *target* values
  (for ducking math).
- `Sfx.PlayMusic(name, opts)` accepts an optional `speed` (default 1). A new track always starts at its own speed.
- `Sfx.Play` with a `BasePart` parent sets `RollOffMode = Enum.RollOffMode.InverseTapered`,
  `RollOffMinDistance = 15` and `RollOffMaxDistance = 120`. Optional `opts.rollMin` / `opts.rollMax` override them.
  Non-BasePart parents are unchanged.
- Update the header comment.

**`lib/Data.luau`:**
- `store:OnLeaving(fn: (Player, { [string]: any }) -> ())`: runs synchronously (each fn pcall-wrapped) in
  PlayerRemoving and in BindToClose, **before** the final save and before the cache is cleared.
- `store:IsLoaded(player): boolean`: the load attempt finished.
- `store:CanSave(player): boolean`.
- No other behaviour changes. Update the header.

---

## 14. Code rules for this game
- **Never yield without a timeout:** `WaitForChild(name, t)`, deadline loops, and `task.delay` for every fallback.
- Every per-frame and per-tick callback is pcall-wrapped by its owner's loop. A thrown error warns, at most once per
  10 s per site. **No debug prints ship.**
- **The server never trusts client numbers for outcomes:** points, Fossils, sizes, rarity, gulps, rewards and ball
  save are all server-decided. The client sends claims; the server recomputes.
- Remote orbs, ghosts, prints, flasks, companions and avatars are pooled. Nothing is created per frame.
- Client parts are created under `workspace.ClientFX`, anchored, with `CanCollide = CanQuery = CanTouch = false`.
- Part budget: World ≤ 4,500 parts, leaving room for client FX and avatars under the 6,000 rule. Prints, ≤ 120 parts,
  are pooled.
- Only `UI/Audio` plays sounds.
- Only `Table/Camera` writes `workspace.CurrentCamera`.
- Only `Table/Flippers` moves the flippers.

---

## 16. Rev 4: owner playtest redesign (AUTHORITATIVE, frozen 2026-12-08)

Source: gdd.md 26 and `design/redesign-plan.md`. **This section wins over every earlier section.** Earlier text that
mentions game 1 hiding the Rex, the Rex Echo, the tutorial ghost/flask, hub stages, `CycleEnd`, PLAY AGAIN or the
Podium phase is superseded. Items marked **(S2)** are specified now and built after M1.

### 16.1 The round (`Cycle`, on `lib/Rounds`)
- `Rounds.new{ intermission = Cycle.Intermission (20), roundTime = Cycle.RoundLength (300), resultsTime =
  Cycle.ResultsTime (12), minPlayers = 1 }`, stepped from `Game.Step`. `getCandidates` = loaded players with no run,
  not Out-locked for this round, and input within `Round.IdleStayInLobby` (60 s). With no candidate the Intermission
  re-checks every 1 s (an empty server never starts a round).
- Phases run on **round time** r (0..300): Calm, Surge 120, Rising 140, Rampage warning 265, Rampage 270. Outside a
  round the phase is `Intermission` or `Results`.
- **Early end:** `onTick` returns `{}` (reason "finished") when no non-AFK entered player who is still present has a
  run. Results then start at once.
- **onEnd order:** `TableRules.endGame(ps, "RoundEnd")` for every run → snapshot → rank every entered player who is
  still present (Out included) by round points → medals already paid → top-3 Fossils (2+ entered players,
  `PodiumMinPoints`) → `RoundEnd` to all → `RoundResults` to each entered player → `FossilsEarned` per player.
- **Entry** (`Cycle.enter(ps)`): `round.entered[UserId] = true` (survives leave/rejoin) → `TableRules.startGame(ps)`
  (3 balls) → attributes `InRound = true`, `Out = false`. Allowed if the state is Playing, r ≤ 300 −
  `Round.LateJoinMinRemaining` (90) for a late entry, the player has no run and isn't in `entered`.
- **GameState attributes (new):** `RoundState` "Intermission" | "Playing" | "Results"; `RoundEndsAt` server time the
  current state ends (Intermission: round start; Playing: start + 300, unchanged by an early end until it happens;
  Results: results end); `RoundStartedAt` server time of r = 0 (also written to `CycleStart`); `RoundNumber`.
  `CyclePhase` ∈ Intermission, Calm, Surge, Rising, Rampage, Results (`Podium` retired); `PhaseEndsAt` as before.
- **Events (all):** `RoundStart {round, startedAt, endsAt}`; `RoundEnd {round, reason: "Time" | "AllOut" | "Error",
  winner: {userId, name, points}?, solo: boolean}`. `CycleEnd` is retired. `CyclePhase`, `SurgeStart/End`,
  `Rampage*`, `Podium` stay (the ¬g1 filter is gone: everyone gets them).
- **Event (self):** `RoundResults {round, points, place, of, medal, best, isNewBest, out: boolean}`. A player who
  presses LOBBY while Out gets it early (personal card, `place` = current rank), and again at round end.

### 16.2 Balls, OUT and the lobby
- `Registry.setBalls(ps, n)` is the **only** writer: player attribute `Balls` **and** leaderstat `Balls` (IntValue).
  Leaderstats are created in this order: `Points` (round points), `Balls`, `Best`. (`Cycle` → `Points`.) Fakes keep the
  mirror in `ps.stats` (`{ Points, Balls, Best }`).
- `TableRules.loseBall(ps, cause: "Drain" | "Rex", t): (lost: boolean)` — idempotent per `run.ballNumber`.
  - Saved (server-timed save from the validated launch: 15 s on the account's first ball ever, else 8, or 12 with
    Long Save; one per ball) → relaunch as before (`BallSave`; Rex: `GulpSpit`, S2) and Balls unchanged.
  - Else Balls − 1, multiplier and lanes reset, `BallLost {cause, ballsLeft}` (self). ballsLeft > 0 → `BallReady`;
    0 → OUT.
- **Rejections:** `Drain` while `heldUntil > now` ("State"); any `Drain` or score claim with `t > RoundEndsAt + 0.3`
  while Playing ("Late").
- **OUT:** `endGame(ps, "Out")` → attributes `Out = true`, `InGame = false`, `InRound` stays true until the round
  ends; `GameOver {score, best, isNewBest, reason = "Out"}` (the WP-Table verdict) and `PlayerOut {final, round}`
  (self). The orb leaves `OrbStream`. Out players spectate (client camera) until LOBBY or the round end.
- Round end for a live run: `GameOver{reason = "RoundEnd"}`. `InRound = false` and `Out = false` for everyone at
  Results start.
- `Round = { Balls = 3, MaxBalls = 4, LateJoinMinRemaining = 90, IdleStayInLobby = 60 }` (MetaTuning). The Nest extra
  ball is capped at `MaxBalls`; overflow pays 25 Fossils.
- **Avatars (Registry):** while `InRound` and not Out → parked as in 7.2. Otherwise (Intermission, Results, Out after
  LOBBY, not entered) → unanchored, `WalkSpeed 16`, `JumpPower 50`, pivoted once to `World.Anchors.LobbySpawn`
  (a SpawnLocation the environment-artist adds on the terrace; fallback: the `Terrace` part + 4 studs up). The old
  Overlook SpawnLocation is disabled (`Enabled = false`). The client camera switches to a Lobby mode (Custom on the
  Humanoid) when `InRound` is false or `Out` is true and the player pressed LOBBY (attribute `InLobby = true`).
- **Player attributes (new):** `Balls` (now server-truth, also a leaderstat), `Out`, `InRound`, `InLobby`, `Ability`
  (equipped ability id or ""). `Game1` now only means "first round ever" (prompts, 15 s first-ball save, wide skill
  window); it hides nothing. `Score` = this run's score; `CyclePoints` = round points.

### 16.3 Hub actions (rev 4)
| Action | Rule | Result |
|--------|------|--------|
| `Play` | late entry (16.1) | ok, or reason `Wait` (with `nextAt`: the next round start, server time), `Entered` (already entered this round), `InGame` |
| `Lobby` | in a run → quit (`endGame(ps, "Quit")`, counts as Out); then `InLobby = true`, avatar to the terrace, `RoundResults` (personal) | ok |
| `Equip` | also takes an ability id; refused while `InRound` and not Out (`InRound`) | as before |
Reasons added to `Protocol.HubReasons`: `Wait`, `Entered`, `InRound`.

### 16.4 Play kinds (rev 4)
- Removed: `TutorialCatch`, `TutorialGrow`, `EchoBonk`.
- `BumperHit` ids: `L`, `R`, `C` (BumperC), `Nest` (the Nest Skull: 250 points).
- `PostHit (id: string, x, y, t)`: id is the `Layout` circle id of kind `Post`; centre within r + r_ball +
  `ElementSlack`; per-post cooldown `Post.Cooldown` on the claim's t with `BumperCooldownSlack`; 25 points.
- Every hit claim (bumper, post, sling, skull) counts toward `Validation.HitMaxPerSec = 15` (arrival time).
- **(S2)** score claims also need the server track speed ≥ 25 at t.
- **(S2)** `Bump (otherSlot: number, x, y, t, vt)`: vt = the rival's view time; checks `Track.consistent(reporter, t,
  x, y)`, the victim's track at vt within rA + rB + `PosSlack`, vt ∈ [t − 0.5, t], both in Play, ≤ 4/s per pair; either
  side may report; the contact is recorded on both runs.

### 16.4b Lobby props (wired by `Game/Lobby.luau`, live servers)
- Models tagged `KioskShop` / `KioskSquad` with ProximityPrompt `KioskPrompt` → Event `OpenPanel {panel: "Shop" |
  "Squad"}` (self). The UI opens the panel.
- Part tagged `PlayPad` (touch) → the Hub `Play` path → Event `PlayPad {ok, reason?, nextAt?}` (self).
- `Anchors.Spawn` is the terrace SpawnLocation (the avatar's lobby position; `Anchors.LobbySpawn` wins if present).
- Event `BallLost {cause: "Drain" | "Rex", ballsLeft}` (self) on every real loss (16.2).

### 16.5 S2 (built 2026-12-08)
- **Rex (always visible):** every frame carries the Rex with `Rex + Revealed + RexVisible`; no Rex prints. It stalks the
  nearest non-GIANT, non-immune ball in Play within `Rex.StalkRange`, lunges inside `LungeRange` (2.0 s Calm / 2.5 s
  Rising, then `LungeCooldown`), and gulps on any contact. `Gulp {victim, x, y, saved}` (all); the save is checked at
  gulp time and is used up by it. After `GulpHold`: saved → `GulpSpit` as before; else `RexLoss {victim, x, y}` (all)
  and `TableRules.loseBall(ps, "Rex")` (Balls −1, `BallLost`, then `BallReady` or OUT) — the victim's client drops the
  held ball. Gulp immunity `Rex.GulpImmunity` (10 s) after every launch, rescue and saved spit.
- **Bump:** Play `Bump (otherSlot, x, y, t, vt)` as in 16.4 (pair cap shared by both reporters). **KNOCKOUT** in
  `loseBall` on a real loss: `Knockout {bumper, victim, points, bumperName, victimName}` to both players.
- **Hits:** `PostHit`, `BumperHit C` (100, x2 GIANT) and `BumperHit Nest` (Nest Skull 250, no GIANT x2) share
  `HitMaxPerSec` with bumpers and slings, and are refused as `Slow` when every tracked sample within 0.35 s of t is
  below `HitMinSpeed` (25).
- **Ghosts:** frame `tier` = tier ≥ 3 at any range, revealed, inside the viewer's tint range (+ PosSlack) or LANTERN;
  `species` only when revealed or LANTERN; `Warm` is never set. `GhostCallout {tier, private}` on a tier ≥ 5 spawn (to
  players with `InRound`; a Lure's to its owner). Beacons are client-side (Hunt/Ghosts) from the frame tier.
  RevealRange 32, FadeAfterReveal 16, AssistRange 32.
- **Abilities:** `Shop.Abilities` items (kind "ability"); `Equip` toggles it, refused in a run (`InRound`). Locked into
  `run.ability` at entry (attribute `Ability`). Ghost Sense: tint 85 + reveal 40 (server: tier stream and reveals).
  Long Save: ball save 12. Iron Shell: the client sim multiplies rival pushes on its own ball by
  `Abilities.IronShellKnockMult` when its `Ability` attribute is `ab_ironshell` (WP-Table).
- **Potions:** `RespawnTime` 40, at most `MaxOnTable` (2) shared flasks; a due pad waits.
- **Round board:** `RoundBoard {top = {{userId, name, points, balls, out}}}` to everyone at `Pvp.BoardHz` (2 Hz) while
  Playing, best first (all entered players still here). The attributes stay as a fallback.
- **First round:** the Rare Lure spawns `Onboarding.FirstLureDelay` (5 s) after the first launch.

### 16.6 Test hooks (rev 4, `Game.Test`)
```lua
Test.StartRound(): ()                          -- Intermission/Results → Playing now (everyone eligible enters)
Test.EndRound(): ()                            -- Playing → Results now (reason "Time")
Test.RoundState(): { state: string, round: number, r: number, endsAt: number, entered: { number } }
Test.EnterRound(ps): (boolean, string?)        -- starts a round if none is Playing, then enters ps (no time check)
Test.StartGame(ps)                             -- EnterRound + Launch + ball in Play at (0, 150) (as before)
Test.Balls(ps): (number, number)               -- (attribute, leaderstat mirror)
```
**Required real-server scenario (QA):** EnterRound → Launch → after the save window, Drain ×3 (relaunching between)
→ Balls attribute and leaderstat 3 → 2 → 1 → 0, `Out = true`, `PlayerOut` sent; a Drain inside the save leaves Balls
unchanged; a second fake keeps 3; when every entered player is Out the round ends early → `RoundState` Results →
after 12 s Intermission.

---

## 15. Production order

**Start immediately (all in parallel against this contract):**

| Agent | First deliverables (in order) | Then |
|-------|-------------------------------|------|
| WP-Table | `Layout.luau` (**within the first hour**: World, the server validators and Hunt read it), `Wire.luau`, `Sim`, `Sim/Checks`, `CameraMath` | `Sim/Bot`, calibration (`SkillSpeed`), then `Bus`, `Table/*` (input, camera, orbs, avatars, flippers, props, reporter), then Ramp, Nest, Intro, GIANT touches |
| WP-Server | `lib/Sfx` and `lib/Data` changes, `Protocol.luau`, `HuntWire.luau`, `Game` core (`Clock`, `Registry`, `Net`, `RateLimit`, `Track`, `Save`, `TableRules`, `Score`) with `Game.Test` | M2: `Rarity`, `Ghosts`, `Rex`, `Potions`, `Nest`, `Onboarding`. M3: `Collection`, `Economy`, `Shop`, `NextGoal`, `Boards`. M4: `Cycle`, `Crown`, `Podium`, `Social`, `Daily`, `Lantern`. The client `Hunt/*` after `TableClient` exists. |
| environment-artist | the valley, cliffs, Overlook spawn, sealed `CharacterPark`, Nest room, boards, Podium and anchors | the table dressing from `Layout.Default` once it lands, then the models as they arrive |
| modeler | `Flipper`, `SkullBumper`, `NestSkull`, `RibSlingshot`, `Fence`, `Post`, `LaneGuide`, `LanePlate`, `Catapult`, `Kickback`, `TarPit`, `Orb`, `Mannequin` (M1 needs these) | `GhostRaptor`, `GhostTrike`, `GhostRex` + `SetJaw`, `ApplyGhostLook`, companions, `Flask`, `PotionPad`, `Footprint`, `Crown`, `Egg`, `NestRoom`, `Podium`, `Board`, `SpineRamp`, `RexSkullGate`, `RampArrow`, `DemoOrb`, scenery |
| ui-engineer | the HUD and banners against the Bus names, `UI/Audio` (needs `Sfx.SetMusic`), boards | the hub, Index, shop, streak, challenges and juice; `Main.client.luau` |
| audio-composer | compose and upload in tier order | – |

**Milestone gates:**
- **M1 gate**, before any M2 integration build is judged: a saved build where QA (or WP-Table, with scratch tests)
  runs `Checks.runAll()` and `Bot.play` on the headless server and every 12.1 and 12.2 target passes. The game
  shell must already load: Main.client with only Bus and Table started is acceptable for the M1 build.
- **M2 integration:** Hunt plus the server hunt systems, the tutorial, and scoring with UI feedback.
- **M3 and M4:** the collection and meta, then social and daily, then the Could tier.
- The Producer's scope guard applies throughout: the core feel (flip, launch, camera, nudge, reveal) always wins.
