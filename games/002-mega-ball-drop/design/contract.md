# Tech contract: Mega Ball Drop (owner: gameplay-engineer; at most 400 lines)

Inputs: `design/owner-notes.md` (binding), `gdd.md`, `sheet.md`, `style.md`. Numbers live in `src/shared/Config.luau`;
geometry lives in `src/shared/Layout.luau`. Both are pure data that every agent reads. Nobody hard-codes a number.

## 1. Key decisions

### 1.1 Ball physics: server-precomputed 2D paths, replayed on every client (no physics parts)
| Option | Feel | Cost at 120 balls | Exploit safety | Verdict |
|---|---|---|---|---|
| Server Parts, network owner nil | Replication jitter at 20-60 Hz, worst exactly in the camera close-up; Touched misses at speed; stuck balls are real | 120 assemblies + Touched on the server, and streams CFrames to every client | Good | No |
| Client physics, server checks | Best | Cheap | Payouts can't be trusted | No |
| **Server 2D sim → path events → clients replay** | **60 fps on every client with zero jitter; exact peg hits for plinks and flashes** | One pure sim per ball at release (about 1 ms); a few hundred bytes per ball | **The server knows the bin and the pay before the client sees the ball** | **Chosen** |

- The board is a plane (a 6-stud channel between the back wall and the glass), so the fall is 2D. `Shared/Sim` (adapted
  from 001's `Sim` + `Sim/Collide`) runs a fixed 1/240 s step with **exact ballistic integration**
  (`p += v·dt + ½·a·dt²`). Between two contacts a ball's motion is a closed-form parabola.
- The sim records an **event** at every contact: `{ t, x, y, vx, vy, ax, kind, id }`. A client rebuilds the position at
  any time from the last event analytically, with no drift and no divergence. The client's ball lands in exactly the bin the server paid.
- **Other players' balls:** the same `Balls` message goes to everyone. Every client renders every live ball (pooled Parts,
  `workspace:BulkMoveTo`), so you can watch the other storms while you climb or shop. Only your own balls drive the camera, tally and screen effects.
- **Timing:** clients render at `GetServerTimeNow() − Config.Net.RenderDelay (0.12 s)`, so a ball never pops in mid-air.
  A pour's **first ball is sent immediately** (not batched). A path that arrives late plays from event 0 and catches up
  to real time within 0.3 s (time-scaled), never skipping. On load, a joining player gets every live `BallMsg`.
- **Server cost:** sims are queued and run across frames with a budget of about 4 ms per frame (`Config.Sim.FrameBudgetMs`). The tutorial search
  (≤ 32 sims) is spread over frames too, never in one frame. QA measures ms per ball in test 1.
  The owner's stack pops locally the moment DROP is held, so the input feels instant.
- **Wins:** stuck balls become a sim rule (a nudge event at 6 s, then settle at 10-15 s), never a physics bug. The tutorial
  steering is just a search over seeds or steering gains. QA can run 10,000 drops headlessly in seconds to tune the jackpot rate.
  There's no ball-ball or ball-player collision, which the GDD already specifies.

### 1.2 The carry: a procedural Motor6D pose on every client, with a client-rendered stack
- `Shared/CarryPose.transforms(rig, t, carry)` returns Motor6D `Transform` CFrames: both upper arms up about 165°,
  elbows bent about 35°, hands touching the ball's lower sides. It covers R15 (`LeftShoulder/RightShoulder/LeftElbow/RightElbow`) and
  R6 (`Left Shoulder/Right Shoulder`). It adds a ±3° walk bob.
- Every client applies the pose to **every** character whose player has `Carry > 0`, in `RunService.PreSimulation`,
  after the Animator, so legs still walk. `Transform` doesn't replicate, which is why each client poses every character.
  There's no animation asset and nothing to upload.
- The stack (up to 6 balls, 0.9× each, with a "×N" badge beyond 6, sway, and the Supersize size and tier) is client-local Parts positioned from the
  Head every frame. The server places nothing on characters, so there's no welding and no physics mass.

### 1.3 Decks, the Drop Rail and the slide: server time plus a formula, with the client moving its own character
- **Entering a deck:** the server polls each carrying player's HRP against the `Layout.Decks` zones at 10 Hz (no Touched).
  Entry is allowed only if this trip's capped climb counter (§6 Training) has reached that deck's height − 2, so teleports and flings don't count.
  When an unlocked player enters, the server sets `Deck`, `RailT0`, `RailX0` and `RailDir`. From then on the rail position is the pure
  `Motion.railX(RailX0, RailDir, now − RailT0)`, a 14 studs/s ping-pong over x −50..50.
- **Pouring:** the server pours at its **own** `railX(now)`. Client positions are never trusted.
- **Moving the character:** the owning client drives its own HRP to the rail pose every PreSimulation (unanchored, `PlatformStand`,
  CFrame plus AssemblyLinearVelocity). The character is client-owned, so other players see it slide smoothly.
- **The slide:** when the stack is empty, the server sets `SlideT0` and `SlideDeck`, and the client follows
  `Motion.slidePos(deck, t)` along `Layout.Slides[deck]`. At the end the server `PivotTo`s the character to `Layout.SlideExit`
  (the authoritative finish) and clears the attributes.
- **A locked deck:** the bar is visual only. A locked player who steps onto a deck gets a toast and is moved back to `Layout.Decks[d].Bounce`.
- **The Gold Ring and Jackpot Bin:** neither is a physics object. Both are pure functions of server time and a few workspace
  attributes (§4). Each client moves its own copy every frame, and the server sim queries the same functions.
  That keeps every client in sync with no per-frame replication.

### 1.4 Best Drop without editing lib/
`Kit.Score`'s best is the best round score, and `Score.add` only works inside a round. On every slam we do this instead:
`Store.update(h, d.best = max(d.best, dropTotal))`, then `Score.commitBest(h, force)`.
`commitBest` re-reads `d.best`, publishes `KitBest` and feeds the memory top 10 and the OrderedDataStore.
`force` is true at most once per 30 s per player (the ODS budget) and false otherwise. A "best not yet written" flag
per player forces the write at the next 30 s window and on leave, so no best is ever lost.
**Leaderstats:** the kit's stat names are fixed ("Coins", "Best"), so `score.leaderstats = {}`. `Game/Stats` makes its own
`leaderstats` IntValues named **"Tickets"** and **"Best Drop"** and mirrors them on every credit and slam.

## 2. Reuse list
**Kit (`lib/Kit`), configured in `Game/KitConfig.luau`:**
| Module | Use |
|---|---|
| `Server` init, `Handles`, `Store`, `Clock`, `Hooks`, `RateLimit` | Players and fakes, one saved blob (`storeName = "MegaBallDrop_v1"`, game keys in §6), the only clock, rate limits |
| `Net` | Every game remote (§3); validation and limits come from the spec |
| `Currency` | name "Tickets", `perPoint = 0`, `minimum = 0`, `winBonus = 0`; the game calls `Currency.credit(h, n, "drop")` |
| `Score` | `leaderstats = {}`, `live = false`, `top = { store = "MBD_BestDrop_v1", size = 10, refresh = 60, writeEvery = 30 }`; Best per §1.4 |
| `Rounds` | Golden Hour (M2): `lobby 240, countdown 5, roundTime 60, results 5, minPlayers 1, entry "auto", earlyEnd "none", lateJoin true, lateJoinUntil 60`. The same settings in M1 are inert (attributes only) |
| `Shop` (M2) | GDD §9 skins and trails, starter `skin_classic`; `onEquip` sets the player attributes `BallSkin`/`BallTrail` (balls, not avatars) |
| `Daily`, `Social`, `NextGoal` (M2) | GDD §9 pool, 10%/friend with a 30% cap, game goal sources first |
| `Lives`, `Collection`, `Podium` | Off (`podium = false`; lives and collection are nil) |
| `UI.Format`, `UI.Feedback`, `UI.Client`, `UI.Shop` (M2), `lib/HudKit` | Numbers, toasts, pops and shake; the kit state cache; the shop panel |
| `World.Lobby` | The plaza: `include = { EntryPad = false, Podium = false, Walls = false, Collection = true }`, origin (0, 0, 10), size (180, 130), Theme floors. `CollectionStand` is repurposed as the **UpgradeBooth** (§5) |
| `World.NeonSign`, `World.Util` | TitleSign, the "×1,000 JACKPOT" sign, deck signs and lock bars; every part |
| `lib/Sfx` | Every sound, by `AudioIds` names; a missing ID stays silent |

**Catalog (`studio/catalog/001-be-the-pinball.md`):**
| 001 element | Use here |
|---|---|
| `src/shared/Sim/init.luau`, `Sim/Collide.luau` | **Adapted** into `Shared/Sim` (circle and capsule colliders, the broadphase grid, the fixed step); no flippers, plus path events |
| `src/shared/Sim/Checks.luau`, `Sim/Bot.luau` | Adapted into `Sim.stats` (batch drops for QA) |
| `src/shared/Layout.luau` | Pattern: all geometry as data |
| `src/server/World/Sky.luau`, `client/UI/LightingFx.luau` | Adapted (world-builder / ui-engineer) to apply `Theme.Lighting` presets |
| `src/shared/Models/Scenery.luau` | Adapted (world-builder) for trees and hills |
| `client/UI/Juice.luau`, `UI/Audio.luau` | Superseded by Kit `Feedback` / `lib/Sfx` |

**New:** the deck rail and slide motion, the carry pose and stack, the path wire format, the drop and pour scheduler, training, upgrades, the tutorial steering, and the fall camera and effects.
## 3. Remotes (`ReplicatedStorage.Remotes`, created by Kit `Net.Start`; specs in `Game/KitConfig.luau`)
| Name | Kind / dir | Args | Validation / limits |
|---|---|---|---|
| `Pour` | event, in | `on: bool` | Loaded; `Deck > 0` and on the rail; `Carry > 0`; not sliding. 10/s, burst 12. Holding = pour 8/s until `on = false`, the stack is empty, or you leave the deck |
| `Upgrade` | function, in | `id: enum { ballValue, pegBonus, binPower, goldRing }` | Loaded; level < max; `Currency.spend(cost)`; `goldRing` is rejected in M1 (`off`). 6/s, burst 10. Returns `{ ok, reason?, level, balance }` |
| `GameSync` | function, in | none | 2/s. Returns `GameState` (§4.3) |
| `Supersize` (M2) | function, in | `confirm: bool` | Balance ≥ cost; not carrying, not on a deck. 1/s |
| `GameEvent` | event, out (one player) | `(name: string, payload: table)` | Names in §4.4 |
| `Balls` | event, out (all, or one on join) | `(packet: buffer)` | `Wire.encode` batches flushed every 0.1 s; each pour's first ball is sent at once (§4.2). Target < 20 KB/s per client at peak |
| `Fx` | event, out (all) | `(name: string, payload: table)` | `Jackpot { userId, name, amount }`; M2 adds `Fever { endsAt, by }`, `Supersize { userId, name, level }` |
Training doesn't need a remote: the station ProximityPrompts (`HoldDuration 5`) are handled on the server
(PromptButtonHoldBegan time; Triggered accepted when 4.5 s or more have passed since then, within 12 studs). Kit `KitAction` handles Sync, Buy, Equip and ClaimDaily.

## 4. Replicated state
### 4.1 Attributes
**`workspace`** (shared, readable by everyone):
- Ring: `RingLane` (1..11), `RingNextLane`, `RingMoveAt` (server time; blink 3 s before, then slide 1.5 s), `RingWidth` (9).
- Cup: `CupT0`, `CupX0`, `CupDir` (±1), `CupSpeed` (2.4), plus `CupNextAt` and `CupNextSpeed` (a speed change scheduled
  at least 15 s ahead, so sims already in flight and clients agree; used by Golden Hour in M2). `Motion.cupX` honours the schedule.
- Load: `LiveBalls` (int).
- M2: `Hype`, `HypeTarget`, `FeverEndsAt`, `GoldenHour` (bool), plus the kit's `KitPhase*`.

**Player, public** (needed to render other players):
- Stack and rail: `Carry` (int 0..40), `Deck` (0..3), `RailT0`, `RailX0`, `RailDir`, `Pouring` (bool), `Busy` (bool).
- Slide: `SlideT0`, `SlideDeck` (0 = not sliding).
- Looks (M2): `BallSkin`, `BallTrail`, `BallTier` (Supersize tier).
- Kit attributes as the kit sets them.

**Private** (pushed only to the owner through `GameEvent "State"`): levels, XP, upgrades, PUMPED, tutorial, stats.

### 4.2 The `Balls` wire format (`Shared/Wire`)
`Wire.encode({ BallMsg }) -> buffer` and `Wire.decode(buffer) -> { BallMsg }`. Numbers are little-endian; times are f64 server time.
```lua
export type PathEvent = { t: number (f32 OFFSET from msg.t0), x: number, y: number, vx: number, vy: number, ax: number,
	kind: number, id: number } -- kind: 1 Spawn, 2 Peg(id = peg id), 3 Wall, 4 Kicker(id), 5 RingPass(gold),
	-- 11 Key (a 30 Hz keyframe during sustained contact: rolling/sliding on a peg, wall, divider or cup),
	-- 6 CupRim(near-miss touch), 7 Jackpot, 8 Land(id = bin 1..11), 9 Nudge, 10 Settle(id = bin)
export type BallMsg = { t0: number (f64 server time), ballId: number, owner: number (UserId), dropId: number, deck: number, gold: boolean,
	jackpot: boolean, nearMiss: boolean, bin: number, landT: number, pay: number, pegPts: number,
	events: { PathEvent } }
```
Each event takes 27 bytes (f32 × 6 + u8 kind + u16 id), and a typical ball has 10 to 30 events, **capped at 64**
(beyond that, Settle). Event times are f32 offsets from the ball's f64 `t0`, because an absolute time of about 1.7e9 has no sub-second precision in f32. With 40 balls in one pour the message is about 25 KB, spread over 5 s.
`pegPts` is the tally increment the client shows for each of this ball's peg hits, and `pay` is the final value of the ball.
The client adds `pegPts` on each hit, then on Land replaces that ball's share with `pay`.
The sum of `pay` equals the server credit exactly.
`Motion.sample(msg, t) -> (x, y, landed)` evaluates the path: an analytic parabola after a contact event, and a
Hermite interpolation between consecutive `Key` frames (from their positions and velocities). It's pure and shared, so the client and QA use the same code.

### 4.3 `GameState` (from GameSync and the `GameEvent "State"` push)
```lua
{ upgrades = { ballValue: number, pegBonus: number, binPower: number, goldRing: number },
  costs = { [id]: number? }, -- nil = max level
  strength = { level, xp, need }, speed = { level, xp, need }, carryCap: number, walkSpeed: number,
  pumped = { strength: number, speed: number }, -- trips left
  decks = { true, boolean, boolean }, tutorial: number, supersize: number,
  stats = { drops, balls, jackpots }, best: number }
```

### 4.4 `GameEvent` names
- `State` — `GameState`.
- `LevelUp` — `{ stat: "strength"|"speed", level, effect: number }`.
- `DeckUnlocked` — `{ deck }`.
- `Slam` — `{ dropId, total, balls, hits, gold, jackpot, newBest, mega, balance }`.
- `Toast` — `{ key, params? }`, with keys from `Content`.
- `Tutorial` — `{ step, gate: boolean }`.
- `Upgraded` — `{ id, level }`.
- `Pumped` — `{ stat, trips }`.
- `Busy` — `{ on }`.

## 5. World anchors (world-builder; `World.Build()` is idempotent and returns `workspace.World`)
Coordinates are in **world space** and come from `Layout`.
- **The plaza** is at y = 0. The machine faces **+Z (south)**. The board plane (the ball centres) is at **z = −60**, the channel runs
  from z −63 (the back wall) to −57 (the glass), and the playfield spans **x −55..55, y 0..121**.
- **Board x is world X:** as you look at the board from the plaza, +x is to your right (east). The spawn is at about (0, 3, 70), facing −Z.
| Anchor (under `workspace.World`) | Type | Contract |
|---|---|---|
| `Machine` | Model | The cabinet: the playfield plus 12-wide towers on both sides (outer width 134), height 126 including the crown |
| `Machine.Pegs.Peg_<id>` | Part (cylinder, axis Z, Ø1.6, length 6) | One per `Layout.Pegs` entry, with attribute `PegId`; clients flash them |
| `Machine.Kickers.Kicker_<id>` | Part | The side deflectors from `Layout.Kickers` (capsules), visual only, with attribute `PegId` |
| `Machine.Bins.Bin_<1..11>` | Part (floor slab) | Attribute `Bin`, plus a SurfaceGui with a TextLabel named `Value`; dividers in `Machine.Bins.Dividers` |
| `Machine.JackpotBin` | Model, PrimaryPart `Cup` | Built at x = 0; the **client** pivots it to `Motion.cupX` each frame. It has a PointLight and a `×1,000` BillboardGui |
| `Machine.GoldRing` | Model, PrimaryPart `Ring` | A **camera-facing ring** (in the XY plane), 9 wide × ≤ 5 tall, tube ≤ 0.6, centred at y 34 (clear of the rows at 30 and 38); CanCollide off; clients pivot it to the lane. `Machine.RingGuide` is a beam part |
| `Machine.Glass` | Part | Transparency 0.9, CanCollide on (it keeps players off the board) |
| `Machine.Decks.Deck_<1..3>` | Part (1 thick) | x −55..55, z −57..−49, top at y 40 / **71.5** / 115 |
| `Machine.Decks.Lock_<2..3>` | Part + NeonSign | A bar at the deck's west entry (x −56); visual; the client hides it once that deck is unlocked |
| `Machine.Signs` | NeonSign models | `TitleSign`, `JackpotSign` (blinks: the client sets the rate) |
| `Machine.Fountain` | Part on the crown | Ticket fountain emitter anchor |
| `Stairs` | Model | Switchbacks on the **west** side (x −87..−67), rising to each deck's west end at x −60; 10+ wide, no obstacles |
| `Slide` | Model | On the **east** side: an entrance at x +60 on each deck, down the east tower, then a low **run-out** trough west along z ≈ −44 to `Layout.SlideExit` (−28, 0, −30), within about 15 studs of the Pile. The visual path must follow `Layout.Slides[d]` within 1 stud |
| `BallPile` | Model | Centred at `Layout.Pile.Center` (−40, 0, −35), radius 8; it includes a "CLIMB!" arrow sign |
| `UpgradeBooth` | Model | The kit `CollectionStand`, moved to (−18, 0, −22), next to the slide exit and the Pile, and renamed; its `KitPrompt` gets attribute `KitAction = "Upgrades"` (the UI opens the panel) |
| `LiftBench`, `Treadmill` (M2) | Models | Each has a `TrainPrompt` ProximityPrompt (HoldDuration 5, attribute `Station = "Lift"/"Run"`), at (−70, 0, −20) / (−70, 0, 0) |
| `KitLobby` | the kit Lobby | `Spawn`, `ShopStand` (M2 skins), `BoardWall.BoardFace` (M2 Biggest Drops) |
| `HypeMeter` (M2) | Model with a `Fill` Part | On the east tower; the client scales `Fill` |
| `SupersizePad` (M2) | Part + prompt `KitAction = "Supersize"` | Beside the booth |

**Model names** (`src/shared/Models`, from the style.md list): `buildCabinet, buildPegs, buildBins,
buildJackpotBin, buildGoldRing, buildDropRail, buildStairs, buildSlide, buildBallPile, buildMegaBall(tier),
buildCarryStack(n, tier)` (the client calls the last two), `buildLiftBench, buildTreadmill, buildTicketFountain, buildTree(seed),
buildHill, buildCloud, buildLamp`, and in M2 `buildHypeMeter`. The Drop Rail is a visual track on each deck; the client draws the drop line.
Collision groups (created by `Game.Start`): `Players` don't collide with `Players`. There are no ball parts on the server.

## 6. Locked geometry and numbers (`Layout` / `Config`)
- **Pegs:** 13 rows at y = 110 − 8(r − 1), from 110 down to 14. Odd rows sit at x = −45..45 every 10 (10 pegs) and even rows at
  x = −40..40 every 10 (9 pegs), which makes **124 pegs**. `PegId = r·100 + c`. Each peg is Ø1.6 and spans the channel (6 long).
- **Kickers** (needed so a ball can't slide down a wall untouched): on each even row there are two capsules from
  (±55, y + 3) to (±47, y − 1), radius 0.6. That's 12 kickers, ids 9001-9012, and each one scores like a peg.
- **Clearances with a 5-stud ball:**
  - Between pegs in a row: 8.4.
  - On the diagonal: 7.83.
  - Between an odd-row peg and the wall: 9.2.
  - Between a kicker tip and the even-row peg: 5.4.
  All are greater than 5, so no ball can wedge.
- **Bins:** 11, centred at x = −50..50, each 10 wide, floor at y 0, dividers 6 tall at x = ±5, ±15 ... ±45. A ball
  **lands** when its centre drops below y 6, and its bin is chosen by x.
- **Deck spawn:** a ball spawns at y = deck + 2.5, at **42.5 / 74 / 117.5** (the Mid deck is at **71.5**, so the spawn sits mid-gap between
  rows 78 and 70), and x = railX clamped to −50..50. The rows below the spawn point are 4 / 8 / 13.
  No spawn may overlap a collider (a test covers this).
- **Ring:** in lanes at x = −50..50, with the pass test `|x − laneX| ≤ RingWidth/2` when the ball crosses y = 34 going down, outside the move window.
- **Cup:** opening 7, outer width 9, walls y 7..11 (its centre at y 9), x range −48..48. Only gold balls collide with it.
  A jackpot is a gold ball whose centre is inside the opening below y 10.5. A rim touch without a jackpot is a near miss.
- **Sim (starting values, QA tunes them):** `Gravity 70`, `Restitution 0.45`, `PegJitter 0.08` rad, `MaxSpeed 70`
  (clamped at contacts only), `Step 1/240`. Stuck handling: speed below 1.5 for 6 s triggers a Nudge, and a ball still alive at 15 s Settles into the nearest bin.
- **Rail:** x −50..50 at 14 studs/s, a 7.1 s leg. **Pour:** 8 balls/s. **Caps:** 40 balls per player and 120 per server, shared round robin.
  The `Busy` flag shows after 1 s blocked. AFK auto-pour starts 20 s after rail entry.
- **Training:** a station hold is 4.5 s or more; climb XP counts only **new max height this trip** (so going up and down doesn't farm). Each 0.1 s sample's
  gain is capped at `0.1 × WalkSpeed + 1` (teleports don't count).
- **Tutorial (GDD §14 rev 1; `Game/Tutorial`).** `GameEvent Tutorial { step, gate, wait }` drives the DROP button's "WAIT…" / "NOW!" label.
  While the gate is closed, `Pour(true)` is held as intent and isn't refused.
  Steering (§9 `Steer`, invisible apart from a sparkle) is chosen by a seed/gain search of at most 32 sims, spread across frames.
  - **Trip 1 (tutorial 0):** the gate opens when railX is within 5 studs of the ring lane (one pass, about 8 s or less). The ball is steered gold into a ×6 bin
    and must pay at least 75; if it pays less, a "Tutorial bonus" line tops it up.
  - **Trips 2-3 (tutorial 1-2):** the gate opens at a **reachable window**: railX is within 5 studs of the ring lane AND
    `|Motion.cupX(tArrive) − laneX| ≤ R` (`Config.Tutorial.Reach`, start at 12; QA measures it).
    The 20 s auto-pour is off. The wait is capped at **10 s**, after which "NOW!" shows anyway: the ball still turns gold, and if the jackpot misses, the next trip is the next tutorial step.
  - **Trip 4 (tutorial 3), guaranteed:** no cap and no auto-pour. The client shows the cup's distance from the payload.
    While any player has a pending trip 4, the ring's **normal** 60 s move (`Machine`) picks the lane nearest `cupX(moveAt + 10)`, never an early move.
  - A jackpot on any trip sets `tutorial = 4` (done). The next trip shows "Wait for LINED UP!".
- **Saved data** (`saveDefaults`, under `data.game`): `upgrades { ballValue = 1, pegBonus = 1, binPower = 1, goldRing = 1 }`,
  `strength { level = 1, xp = 0 }`, `speed { level = 1, xp = 0 }`, `supersize = 0`, `tutorial = 0`,
  `stats { drops = 0, balls = 0, jackpots = 0 }`, `last10 = {}` (drop totals, for "MEGA DROP"). The kit keeps `coins` and `best`.

## 7. File tree and owners
| Path | Owner | Purpose |
|---|---|---|
| `default.project.json` | gameplay-engineer | Rojo mapping (src/server, src/client, src/shared, ../../lib → ReplicatedStorage.Lib) |
| `src/server/Main.server.luau` | gameplay-engineer | `World.Build()` then `Game.Start()` |
| `src/server/Game/init.luau` | gameplay-engineer | `Start`, `Step`, `Test` (§9) |
| `src/server/Game/KitConfig.luau` | gameplay-engineer | The `Kit.Start` cfg: remotes, store, currency, score, rounds, shop items (M2) |
| `src/server/Game/Players.luau` | gameplay-engineer | Per-player state, characters (WalkSpeed, collision group, death returns the stack), loading |
| `src/server/Game/Trips.luau` | gameplay-engineer | Pile pick-up, deck zones and locks, rail, pour intent, AFK, slide |
| `src/server/Game/Balls.luau` | gameplay-engineer | Pour scheduler, caps, sim calls, gold-per-drop, `Balls` batching, slam credit and leave |
| `src/server/Game/Machine.luau` | gameplay-engineer | Ring lane schedule, cup state, LinedUp, Golden Hour hooks (M2) |
| `src/server/Game/Training.luau` | gameplay-engineer | Climb XP, levels, deck unlocks (M1); stations and PUMPED (M2) |
| `src/server/Game/Upgrades.luau` | gameplay-engineer | Buy upgrades, costs, the Upgrade remote |
| `src/server/Game/Tutorial.luau` | gameplay-engineer | Tutorial steps, pour gate, steering targets |
| `src/server/Game/Stats.luau` | gameplay-engineer | Leaderstats Tickets / Best Drop, Best via Score (§1.4) |
| `src/server/Game/Supersize.luau`, `Hype.luau`, `GoldenHour.luau` | gameplay-engineer | M2 |
| `src/shared/Config.luau` | gameplay-engineer | Every tunable number (GDD §12 + §6 above) |
| `src/shared/Layout.luau` | gameplay-engineer | Geometry: pegs, kickers, bins, decks, rail, slides, pile, stations, cup, ring |
| `src/shared/Sim/init.luau`, `Sim/Collide.luau` | gameplay-engineer | The pure 2D drop sim (adapted from 001) |
| `src/shared/Motion.luau` | gameplay-engineer | Pure: `sample`, `railX`, `slidePos`, `cupX`, `ringAt`, `linedUp` |
| `src/shared/Formula.luau` | gameplay-engineer | Pure: ball pay, jackpot, costs, XP need, walk speed, carry cap |
| `src/shared/Wire.luau` | gameplay-engineer | `Balls` buffer encode/decode |
| `src/shared/CarryPose.luau` | gameplay-engineer | Pure Motor6D pose transforms |
| `src/shared/Theme.luau` | art-director | Palette, lighting presets, UI tokens (exists) |
| `src/shared/Content.luau` | game-designer | Every player-facing string (exists) |
| `src/shared/AudioIds.luau` | audio-composer | `{ Music, Sfx }`, with 0 = silent. **M1 needs it** for the fall sounds |
| `src/shared/Models/*` | world-builder | Model builders (§5) |
| `src/server/World/*` | world-builder | `World.Build()`, the plaza, machine, stairs, slide, stations, scenery, sky |
| `src/client/Main.client.luau` and `src/client/*` | ui-engineer | Every client module (§8) |
| `tests/*.luau` | qa-playtester | Real-server tests against §9 |
| `audio/*` | audio-composer | `compose.py`, ogg files |

## 8. Client modules (ui-engineer; names are suggestions, the APIs they consume are fixed)
- `Fall/Balls`: decodes `Balls`, keeps a pool of 160 Parts, and every frame runs `Motion.sample` + `BulkMoveTo`. It fires local signals
  `PegHit(msg, ev)`, `Land`, `Gold`, `Jackpot` and `NearMiss` when render time passes each event. It drops a leaving owner's balls.
- `Fall/Camera`, `Fall/Fx`, `Fall/Audio`: the GDD §10 and style "Fall visual effects" tables, driven by your own balls only.
  Other balls get the peg flash and quiet 3D plinks (8/s cap).
- `Carry`: the pose (`CarryPose`) and stack for every character with `Carry > 0`.
- `Rail`: drives your own HRP along the rail and slide, and draws your drop line.
- `Machine`: pivots `JackpotBin` and `GoldRing` from the attributes; LinedUp; peg flash; lock bars.
- `Hud`: Tickets, Strength/Speed bars, the tally and the combo ladder, the **DROP** button (hold → `Pour(true/false)`; E / R2 / mouse),
  the upgrades panel (`Upgrade` remote), toasts, and tutorial arrows (`GameEvent Tutorial`).
- M2: shop, board, Hype, FEVER, Golden Hour, Supersize.

## 9. Module APIs (server; `Handle` = Kit handle)
```lua
-- Game (src/server/Game/init.luau)
Game.Start(): ()                                   -- Kit.Start(KitConfig), systems, Heartbeat -> Game.Step
Game.Step(dt: number): ()                          -- one tick of every system (rail, pour, slam, training, ring)
Game.state(h: Handle): GameState
Game.SimulateDrop(p: DropParams): BallMsg          -- pure, no players (wraps Sim.drop + Formula)
Game.SimulateDrops(n: number, o: { deck: number, x: number?, timed: boolean?, seed: number?, balls: number? }):
	{ avgBin: number, binHist: { number }, avgHits: number, avgFall: number, jackpots: number, gold: number,
	  nudges: number, settles: number, avgPay: number }
type DropParams = { deck: number, x: number, t0: number, seed: number, goldEligible: boolean,
	ring: { laneX: number, width: number }?, cup: { x0: number, dir: number, speed: number, t0: number }?,
	upgrades: { ballValue: number, pegBonus: number, binPower: number }?, steer: Steer? }
type Steer = { ringX: number?, targetX: number?, targetCup: boolean?, accel: number }

-- Game.Test (headless; built on Kit.Server.Test; no task.wait)
Test.start(): ()                       -- Kit Test.start(cfg) + game systems in manual mode on the fake Clock
Test.reset(): ()                       Test.step(dt: number?): ()   -- calls Kit Test.step: ONE fake clock     Test.run(seconds: number): ()
Test.addFake(name: string?): Handle    -- loaded fake with GameState
Test.pickUp(h): number                 -- as if walking into the Pile; returns Carry
Test.climb(h, studs: number): ()       -- applies climb XP as the HRP samples would
Test.enterDeck(h, deck: number, x: number?): (boolean, string?)   -- rail entry (respects locks)
Test.pour(h, seconds: number): { BallMsg }   -- Pour(true) via Kit Test.remote, steps, Pour(false)
Test.runTrip(h, deck: number, o: { wait: boolean? }?): TripResult
	-- pick-up, climb, rail (wait = until LinedUp), pour all, step until slam + slide end
type TripResult = { balls: number, total: number, hits: number, gold: boolean, jackpot: boolean,
	slamAt: number, xp: { strength: number, speed: number }, tickets: number }
Test.train(h, station: "Lift" | "Run", held: number): boolean
Test.upgrade(h, id: string): { ok: boolean, reason: string?, level: number, balance: number }
Test.grant(h, tickets: number): ()     Test.setLevel(h, stat: "strength" | "speed", level: number): ()
Test.setRing(lane: number): ()         Test.setCup(x: number, dir: number): ()
Test.leave(h): ()                      -- mid-drop leave: landed balls credited, rest dropped
Test.liveBalls(): number               Test.outbox(h, name: string?): { any }

-- Shared pure modules
Sim.drop(layout, cfg, p: DropParams): BallPath   -- events, bin, landT, hits, gold, jackpot, nearMiss
Formula.ballPay(c: { ballValue, pegValue, hits, bin, binPower, deck, gold, supersize, fever, friendPct }): number
Formula.jackpotPay(c): number          Formula.cost(id, level): number?   Formula.xpNeed(level): number
Formula.walkSpeed(level): number       Formula.carryCap(strength): number
Motion.railX(x0, dir, dt): number      Motion.slidePos(deck, dt): (Vector3, boolean)
Motion.cupX(t0, x0, dir, speed, t): number   Motion.ringAt(attrs, t): (laneX: number?, width: number)
Motion.linedUp(t): boolean             Motion.sample(msg: BallMsg, t): (x: number, y: number, landed: boolean)
Wire.encode({ BallMsg }): buffer       Wire.decode(buffer): { BallMsg }
CarryPose.transforms(rig: "R15" | "R6", t: number, carry: number): { [string]: CFrame }
```
Rules the server code follows:
- Every system ticks from `Game.Step` on Kit `Clock`. Nothing waits on a condition without a timeout.
- Per-drop work runs in a `pcall`. If an error occurs, the balls that drop hasn't paid return to the stack.
- Slam: when the stack is empty and every ball has landed (or 1.2 s after 90% have), the server credits
  `floor(Σ pay)`, updates Best, and sends `Slam`.
- Leaving mid-drop: balls that already landed are credited. Death or a reset while carrying returns the stack to the Pile.
- Solo play: everything works with one player.

## 10. Test hooks QA must cover (M1)
1. **Sim sanity and cost:** `SimulateDrops(2000, { deck = 1, x = 0 })` gives an average bin between 8 and 14, fewer than 1 in 200 settles,
   and no ball outside the board. Report **ms per ball** (Top deck too). Repeat for decks 2 and 3, checking settles, events per ball (≤ 64) and fall time.
2. **Payout:** every `BallMsg.pay` equals `Formula.ballPay` for its events.
3. **Wire:** an encode/decode round trip with real clock values (`t0` about 1.7e9) keeps event times within 1 ms, and
   `Motion.sample` (including `Key` frames) reaches `landT` at the landing bin's x. A spawn test checks that for each of the 3 decks and x in
   −50..50 (step 1), the spawned ball overlaps no peg, kicker or wall.
4. **Trip:** a fresh fake's trip 1 is steered gold, pays at least 75, and allows `Upgrade ballValue` (balance 0 → spend 75).
   Trips 2-3 open the window within 10 s. A fake that misses on trips 2-3 gets a **guaranteed jackpot on trip 4** (the ring lane follows the cup).
5. **Tickets:** they persist across `removeFake` / re-add. Best Drop equals the largest single drop. Leaderstats show "Tickets" and "Best Drop".
6. **Validation:** `Pour` is rejected off-deck, with an empty stack, or while sliding; an unknown `Upgrade` id is rejected; insufficient funds are rejected; the rate limit holds.
7. **Training (M1):** climbing 40 studs gives Strength 2 and Speed 2, sends `LevelUp` events, and the next pick-up carries 2 balls with a higher WalkSpeed.
   Speed 5 unlocks the Mid deck. Up-and-down farming gives no XP. (M2: a 3 s station hold fails, and a 5 s hold gives PUMPED ×2 for 2 trips.)
8. **Caps:** 4 fakes × 40 balls never put more than 120 live balls in play; every pour finishes; nothing hangs.
9. **Odds** (via `SimulateDrops`, not live trips): untimed jackpots are 1 in 150 or rarer; timed trips (`wait = true`) give 1 jackpot per 15-25 trips.
   Measure the ring hit rate per lane on each deck. If the ±50 lanes are almost never reached, drop them from the lane pool (`Config.Ring.Lanes`).
   Measure peak `Balls` bytes/s per client with 4 fakes each pouring 40 balls: it must stay under 20 KB/s.
10. **Visuals:** `World.Build()` is idempotent, uses at most 6,000 parts, and every §5 anchor exists by name.

## 11. Milestones (they match gdd.md §15)
**M1 (core, Gate C):**
- The world (plaza, machine, 3 decks with Speed locks, stairs, slide, Pile, booth).
- Carry pose and stack.
- Rail and DROP.
- Sim, paths and caps, including stuck handling.
- Peg scoring and bins.
- Gold Ring and Jackpot Bin, with LinedUp.
- Slam, Tickets and Best Drop.
- Ball Value, Peg Bonus and Bin Power.
- **Visible climb training:** XP bars with "+1" pops, a level-up popup and chime, the stack growing on the next pick-up, WalkSpeed rising with a speed-lines puff,
  and the deck locks opening at Speed 5 and 12.
- Tutorial trips 1-4 (§6).
- The full fall feedback (camera, effects, synth sounds).
- Saving.
- The `Fx Jackpot` banner and the fountain everyone sees.
**M2:**
- The training stations (Lift Bench, Treadmill) and PUMPED.
- The Gold Ring upgrade.
- Supersize.
- Hype and FEVER.
- Golden Hour (kit Rounds effects).
- Shop skins and trails.
- The Biggest Drops board.
- Daily, Social and NextGoal.
- Music.
- The store page.

## 12. Conflicts resolved (GDD vs style.md); art-director and world-builder please follow
1. **Board width.** The GDD says 110; style.md says a 104-wide cabinet with an 88-wide peg field.
   **Resolved:** 110 playfield plus towers = 134 outer, because the GDD's 11 bins × 10 need it.
2. **Peg spacing.** The GDD says 10; style.md says about 8.
   **Resolved:** 10 horizontally, rows 8 apart, as locked in §6. Pegs are **6 long** (the full channel), not 3.
3. **Stair and slide sides.** The GDD puts the stairs on the right and the slide on the left; style.md puts the stairs west and the slide east.
   **Resolved:** style.md wins (stairs west, slide east), which keeps the clockwise loop.
4. **The Gold Ring.** style.md hangs it "below the Drop Rail". The GDD puts it at y = 34.
   **Resolved (advisor):** a camera-facing ring at y 34, 9 wide × ≤ 5 tall, with a tube ≤ 0.6; the pass test is unchanged.
   The Mid deck moves from 75 to **71.5** so its spawn is mid-gap. The slide gets a run-out to (−28, 0, −30) near the Pile,
   and the booth moves there too (the art-director is informed).
5. **The Jackpot cup.** style.md says 6 wide; the GDD says a 7-stud opening.
   **Resolved:** a 7 opening and 9 outer width.
6. **The Drop Rail.** style.md has one rail across the top; the GDD has one per deck.
   **Resolved:** the GDD's three deck rails.
7. **Cabinet height.** style.md says 120.
   **Resolved:** 126, since the Top deck spawns at 117.5 and the crown sits above that.
8. **Rail travel.** The GDD says 110 studs, about 7.9 s per leg.
   **Resolved:** 100 studs, about 7.1 s, because the ball must clear the walls.
