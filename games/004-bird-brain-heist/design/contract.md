# Tech contract v1: Bird Brain Heist (game 004)

Owner: gameplay-engineer. Binding: `owner-notes.md` (binding block), `pitch.md` **Producer decision** (the M1/M2 split),
`gdd.md` v1, `sheet.md`, `style.md` (models, nodes, layout), `decisions.md`. Every number lives in
`src/shared/Config.luau` (GDD §5-§12, §17 1:1), every string in `Content.luau`, every look in `Theme.luau`.
"§n" = GDD section. **M1** = core build (4A, the loop QA proves), **M2** = full build (4B).

## 1. Reuse first
### 1.1 Kit v2 (configured in `src/server/Game/KitConfig.luau` from Config; pattern `scripts/kitdemo`)
| Kit | Use | M |
|---|---|---|
| `Rounds` | `lobby 15, countdown 5, roundTime 150, results 8, minPlayers 1, entry "auto", earlyEnd "none", lateJoin true, lateJoinUntil 120`. Loaf home → `Rounds.endNow("loaf")`, called from `Game.tick` only; clock → kit `timeout`; no pigeons left → `endNow("empty")`. Headline from `reason`, never the kit `winner` | M1 |
| `Lives` | **off** (a poof costs the card and the wave wait) | - |
| `Score` | round score = §11 points via `Scoring.award` only; `leaderstats { "Coins", "Score" }` with label Coins → "Crumbs" (kit fix K2); top `BBH_TopScore_v1` | M1 |
| `Currency` | `name "Crumbs", perPoint 0.25, minimum 10, winBonus 25, maxPerRound 400` + `won`/`qualifies` (kit fix K1) | M1 |
| `Podium` | anchor `PodiumAnchor` (kit lobby on the balcony), top 3 round scores | M1 |
| `NextGoal` | kit defaults ("Best", "Play"); M2 adds shop/daily/collection sources | M1 |
| `Net`, `Announce`, `Clock`, `Hooks`, `RateLimit` | every game remote (§4); Announce "VAULT CRACKED!", "{name} GOT THE LOAF!", "ALARM MALFUNCTION!" | M1 |
| `Shop` | kinds `skin` (feather Color), `hat`, `trail`, `ammo`; `onEquip = Look.apply` (kit fix K3) | M2 |
| `Collection` | Loaf Crumb Hats, tiers C60/R28/E10/L2, 1 slot (hat override) | M2 |
| `Boards` | `FastestHeist` (`bestHeist`, max), `MostPoofs` (`turretPoofs`), `LoavesHome` (`loavesHome`) | M2 |
| `Daily`, `Milestones`, `Social`, `Invites` | §15 tables, fed by `Kit.count` from `Scoring` | M2 |
| `Robux`, `Offers`, `Events` | §15 keys, ids 0 until the owner says go; `Events { order = {}, feverMult = 2 }` (paid FEVER only: BreadRain grant = `Events.queueFever`, returns true) | M2 |
| `Prestige`, `Stations` | off | - |
| UI | `HudLayout` (every always-on element is a slot), `RoundHud`, `Results`, `Leaderboard`, `Feedback`, `Feed` (M1); `Shop`, `Collection`, `Robux`, `Goals`, `Invite`, `Daily`, `BoardWall`, `Tags` (M2) | M1/M2 |
| `Kit.World.Lobby` | the balcony lobby at `(0, 30, 300)` facing -Z (world-builder); `include.EntryPad = false` (auto entry) | M1 |
| `lib/Sfx` | every sound by `AudioIds` name (0 = silent) | M1 |

### 1.2 Kit fixes (in `lib/Kit`, each with a kitdemo test; never forked; gameplay-engineer at the start of 4A)
| # | Fix | Hit by 004 | Test |
|---|---|---|---|
| K1 | `cfg.currency.won(h, reason, entry) -> boolean?` replaces "rank 1" for the Winner line, `d.wins` and `Kit.count wins` when set; `cfg.currency.qualifies(h) -> boolean` gates the Minimum line; Results payload gains `you.won` | M1 (team win, min only with ≥ 1 action) | `scripts/kitdemo/tests/150_kit_fixes.luau` |
| K2 | `score.labels = { Coins = "Crumbs" }` → `Handles.setStatLabels` (leaderstat display names; 003 open item) | M1 | same file |
| K3 | Shop: `onEquip` returning `false` falls through to `Shop.defaultLook`; `Shop.apply` applies every kind in the catalog, not only skin/trail (003 advisor #2 item 8) | M2 | same file |
| - | 003's Robux "grant false retried forever" and Offers "grant overrides amount": **not hit** (every 004 grant returns true; packs are amount-only). Left open in `003/design/kit-requests.md` | - | - |

### 1.3 Catalog and earlier games (adapt, by path)
- **003** `src/server/Game/Assets.luau` (LoadAsset, 3 tries, `Status_<name>` attrs, fallback at once, swap on flip) → `Game/Assets` for
  `MeshIds { Pigeon, Snowcone, VaultDoor, Loaf }` · `Game/Ctx.luau` + `KitConfig.luau` split (002 pattern) · `Game/Bots.luau`
  structure (virtual movers, seeded policies, `simulate*`) · `Game/Actors.luau` pos abstraction + ring buffer (real = root,
  fake = virtual body) · `Game/Blockout.luau` (grey-box anchors for tests before the world lands) · contract §14 / advice #2:
  everything on `Clock.now()`, judge at event time with buffered positions, no `task.wait` in gameplay. **Not reused:** shot
  rewind/FK (004 pellets are server-simulated projectiles, so the server's own positions are the truth, §5.3).
- **002** `World/Sky.luau` (Theme lighting presets), `Models/Scenery.luau` (pines), `client/App.luau` (pcall-guarded Start).
- **001** `Models/Ghosts` primitive style (pigeon fallback), `Pickups` float/bob (cards).
- **New:** pigeon flight (`Shared/Flight`), waves + catapult arc, cards/vault/loaf, turret seat + Minigun, pellet sim, SNOWCONE AI, poop/jam.

## 2. File tree and owners (every file has exactly one owner)
| Path | Owner | Purpose |
|---|---|---|
| `default.project.json` | gameplay-engineer | Rojo map (§10) |
| `src/server/Main.server.luau` | gameplay-engineer | `require(script.Parent.Game).Start()` only |
| `src/server/Game/init.luau` | gameplay-engineer | wiring, Kit start, hooks, tick order, `Game.Test` (§9) |
| `src/server/Game/KitConfig.luau`, `Ctx.luau` | gameplay-engineer | Kit cfg; shared state, `Ctx.now/emit/emitAll/attr/solidParams` |
| `src/server/Game/Assets.luau` | gameplay-engineer | mesh loading (§1.3) |
| `src/server/Game/Actors.luau` | gameplay-engineer | per-handle state, pigeon character shell + dress, position source, 2 s buffer, guard checks (§5.2) |
| `src/server/Game/Waves.luau` | gameplay-engineer | wave clock, queue, holding, catapult launch, protection |
| `src/server/Game/Pigeons.luau` | gameplay-engineer | feathers, regen, poof, reset/death, AFK, lone-pigeon rule |
| `src/server/Game/Cards.luau` | gameplay-engineer | pads, spawn/refill, pickup, drops, delivery |
| `src/server/Game/Vault.luau` | gameplay-engineer | need, points, open, malfunction, Golden Loaf (carry, fumble, return, home) |
| `src/server/Game/Turret/init.luau` | gameplay-engineer | mode, aim/yaw/pitch, heat, firing, blind/jam, takeover |
| `src/server/Game/Turret/Seat.luau` | gameplay-engineer | rotation pick (§6.1) |
| `src/server/Game/Turret/Snowcone.luau` | gameplay-engineer | NPC brain (§6.3) |
| `src/server/Game/Pellets.luau` | gameplay-engineer | server pellet sim, hits, batch replication (§5.3) |
| `src/server/Game/Poop.luau` | gameplay-engineer | droppings sim, splat, jam |
| `src/server/Game/Scoring.luau` | gameplay-engineer | every point (§11), stats, `Kit.count`, round result |
| `src/server/Game/Bots.luau`, `Blockout.luau` | gameplay-engineer | headless bots + sims (§9); test-only grey box with the §7 anchors |
| `src/server/Game/Monetization.luau` (M2) | gameplay-engineer | Robux/Offers config + grants |
| `src/character/Animate.client.luau`, `Health.server.luau` | gameplay-engineer | empty overrides: no default R15 animations or regen on the pigeon rig |
| `src/shared/Config.luau`, `Rules.luau`, `Flight.luau` | gameplay-engineer | numbers; PURE rules (§3.1); PURE flight (§3.2) |
| `store/products.json` (M2) | gameplay-engineer | passes/products (+ icons by art-director) |
| `src/shared/Content.luau` | game-designer | all text (exists) |
| `src/shared/Theme.luau`, `ImageIds.luau` | art-director | looks (exists) / uploaded images (M2) |
| `src/shared/MeshIds.luau` | world-builder | `{ Pigeon, Snowcone, VaultDoor, Loaf }`, 0 = fallback |
| `src/shared/AudioIds.luau`, `audio/*` | audio-composer | names → ids, M1 stub all 0 |
| `src/shared/Models/*`, `assets/*` | world-builder | models (§7.2) and mesh generators |
| `src/server/World/*` | world-builder | `World.Build()` idempotent (§7.1), Sky, Lobby (kit) |
| `src/client/*` | ui-engineer | App, Ctx, Pilot, Cam, PigeonView, TurretView, TurretControls, PelletView, Pickups, Fx, Hud, HudSlots, Onboarding, Snowfall (§8) |
| `tests/*.luau` | qa-playtester | headless suite (§9) |

## 3. Shared pure modules (gameplay-engineer; required by server, client and bots)
### 3.1 `Shared/Rules`
```lua
Rules.vaultNeed(n: number): number               -- clamp(5 + 3*(n-1), 5, 40)
Rules.jamAt(n: number): number                   -- 5 / 6 / 7 / 8 at n < 9 / >= 9 / >= 13 / >= 17
Rules.whiteCount(n): number  Rules.goldCount(n): number   -- clamp(3+n,4,10); 1 / 2 (n>=6) / 3 (n>=12)
Rules.maxFeathers(n: number, humanTurret: boolean, loaf: boolean): number   -- 3, 4 lone (n<=2 vs human), +2 loaf
Rules.nextWave(now: number, roundStart: number, minWait: number): number    -- first k*5 tick >= now + 3
Rules.tier(elapsed: number, loafOut: boolean): "CADET" | "SERGEANT" | "ANGRY"
Rules.restMult(n: number): number  Rules.fireRate(n: number): number         -- max(0.5, 1-0.06(n-1)); 8 / 10
Rules.arc(a: CFrame, peak: Vector3, b: Vector3, t: number): (Vector3, Vector3)  -- catapult pos, vel at t in [0, 2]
Rules.muzzle(pivot: CFrame, yaw: number, pitch: number): CFrame              -- barrel tip (Config.Turret.Muzzle offset)
Rules.aimAngles(pivot: CFrame, dir: Vector3): (number, number)               -- yaw, pitch (clamped -10..85)
Rules.turnToward(cur: number, want: number, maxDelta: number): number        -- wrapped angle step
Rules.spread(dir: Vector3, deg: number, rng: Random): Vector3                -- uniform in a cone
Rules.segSphere(p0: Vector3, p1: Vector3, c: Vector3, r: number): number?    -- first contact fraction 0..1
Rules.lead(from: Vector3, pos: Vector3, vel: Vector3, speed: number, frac: number): Vector3   -- aim point
Rules.heat(h: { heat: number, over: number, idle: number }, dt: number, shots: number, now: number) -> same
Rules.inBox(cf: CFrame, size: Vector3, p: Vector3, pad: number): boolean
Rules.pickTurret(c: { { id: number, turns: number, lastTurn: number, eligible: boolean } }, rng: Random): number?
Rules.pickTarget(c: { { id: number, rank: number, dist: number, los: boolean, last: boolean } }): number?
    -- rank: loaf 4 > gold 3 > card 2 > none 1; nearest within rank; skips `last` when another LOS target exists
Rules.speedCap(carrying: string, boost: boolean): (number, number)          -- (horizontal, climb) caps for Guard
```
### 3.2 `Shared/Flight` (THE feel: client Pilot, bots and Guard use the same numbers)
```lua
export type Body = { pos: Vector3, vel: Vector3, grounded: boolean, heading: Vector3 }
export type Input = { move: Vector3, flap: boolean, flapPressed: boolean }   -- move: world XZ, |move| <= 1
export type Mods = { maxH: number, climb: number, sink: number, accelH: number }
Flight.mods(carrying: "" | "white" | "gold" | "loaf", boost: boolean?): Mods   -- 42/37/28, +30/+28/+20, -16
Flight.target(b: Body, i: Input, m: Mods, bounds: { min: Vector3, max: Vector3 }): Vector3
    -- desired velocity: steer (turn <= 360°/s), no-stick drift 10 along heading, flapPressed → vy = max(vy, 18),
    -- held → climb, else glide sink; ceiling Y 110 (vy <= 0 above); soft wall: +30 studs/s inward past the edge
Flight.step(b: Body, i: Input, m: Mods, dt: number, bounds): Body
    -- accel-limited velocity (80 h, 90 up, 45 down) toward target; integrates pos (bots only; ground y >= 0 →
    -- grounded, waddle 16). The client feeds the returned vel into its LinearVelocity, physics moves the root.
```

## 4. Remotes (Kit `Net`, server-created in `ReplicatedStorage.Remotes`; all inbound need a loaded player)
| Name | Dir | Args | Rate | Server validation |
|---|---|---|---|---|
| `TurretAim` | C→S unreliable | `dir vec3`, `firing bool`, `assist bool` | 22/s, burst 26 | sender is the current human turret; `|dir|` in 0.98..1.02 (else ignored); sets want yaw/pitch, `firing`, assist flag; refreshes turret AFK |
| `Poop` | C→S event | none | 2/s, burst 3 | Playing, role pigeon, state `fly`, not loaf carrier, `RateLimit.cooldown(id, "poop", 3)`; spawns at the SERVER position |
| `Active` | C→S event | none | 1/s, burst 2 | stamps `lastInput` (pigeon AFK 45 s; any real input on the client) |
| `TurretOptOut` | C→S event | `on bool` | 1/s, burst 2 | sets the seat opt-out (server memory by UserId) |
| `GameEvent` | S→C out | `kind str, data table?` | - | §4.1 |
| `PelletBatch` | S→C out | `spawns { {id, o: Vector3, d: Vector3, t0} }, ends { {id, p: Vector3, hit: number?} }` | ≤ 1 per Heartbeat | only when non-empty |
Sit Out / Play = kit `SitOut` / `Enter` actions. **No remote carries a position, pickup, delivery, hit, damage or point
value**: pickups, deliveries, loaf grabs, home, splats and hits are all detected by the server from its own positions.

### 4.1 GameEvent kinds (to one = own client; all = everyone)
own: `points {n, key, pos?}`, `pickup {kind, saved}`, `deliver {kind, pts}`, `hint {id}`, `edge`, `turretNext`,
`welcome {first}`, `dodged`, `hitYou`, `wave {at}`, `afk` · all: `poof {id, pos, by?}`, `ruffle {id}`, `drop {kind, pos}`,
`poopDrop {id, p, v, t0}`, `poopEnd {id, p, splat}`, `splat {by}`, `jam`, `vaultOpen {malfunction}`, `loafGrab {name}`,
`loafDrop {pos}`, `loafReturn`, `loafHome {name}`, `lostYou {id}`, `takeover`, `taunt {key}`, `roundResult` (§6.6).

## 5. Pigeons
### 5.1 Character (option chosen: **a custom Humanoid StarterCharacter, client-owned physics, server-validated**)
- `Game.Start` builds `StarterPlayer.StarterCharacter` before any player joins: `HumanoidRootPart` (2.6³ invisible Block,
  CanCollide true, the hitbox centre), `Humanoid` (RigType R15, HipHeight `Config.Pigeon.HipHeight`, WalkSpeed 16,
  JumpPower 0 so the Roblox jump button hides, `BreakJointsOnDeath false`, NameDisplay Occluded), no limbs.
  `LoadCharacterAppearance = false`. `src/character` overrides `Animate`/`Health`.
- **Dress:** `Actors.dress(h, char)` welds `Look` = clone of `ReplicatedStorage.Assets.Pigeon` (mesh, Status `mesh`) or
  `Models.Pigeon.fallback(skin)`, pivot at `Config.Pigeon.LookOffset` from the root; all Look parts CanCollide/
  CanQuery/CanTouch false, Massless. Re-dressed when `Status_Pigeon` flips, on skin equip (M2), hidden for the turret.
- **Why:** the owner's client moves its own pigeon (zero input lag, the make-or-break feel), Roblox replicates and
  interpolates it for free, the thumbstick + ControlModule still work, and the lobby waddle is a normal Humanoid. A
  server-simulated body would add a full ping of lag to every flap. Cost: we must police speed (§5.2).
- **Flight on the client (`client/Pilot`, ui-engineer):** in states `fly`: `Humanoid.PlatformStand = true`, a
  `LinearVelocity` (Vector mode, MaxForce 1e6) on a root attachment fed `Flight.step(...).vel` every RenderStepped, an
  `AlignOrientation` facing the heading (pitch ±25° from vy, bank ±30° from turn). On the ground (`grounded`) the
  Humanoid walks; a FLAP press takes off. Input: ControlModule `GetMoveVector()` made camera-relative; FLAP = Space /
  ButtonA / custom 128 px touch button (sinks the action); POOP = F / LMB / ButtonX / 96 px button. Others see poses
  from the replicated velocity (vy > 4 = flap). Network owner = the player (re-set by the server after every un-anchor).
- **Collision groups** (Game.Start, guarded by `IsCollisionGroupRegistered`): `Pigeons` (no pigeon-pigeon collision),
  `Solid` (world), `Ghost` (Look parts, nothing). Pigeons collide with `Solid`: cover is physical.

### 5.2 States, positions, guard (`Actors`, `Pigeons`, `Waves`)
- Player attribute `PigeonState`: `lobby` (balcony) → `waiting` (root anchored at `Silo.Holding`, silo cam) → `launch`
  (2.0 s arc) → `fly` → `poofed` (0.6 s FX, then `waiting`) · `turret` · `afk` (balcony, out of the round).
- **Position source:** `Actors.pos(h)`/`vel(h)`: real = root `Position`/`AssemblyLinearVelocity`; fake = the virtual
  `Flight.Body`. A 2 s ring buffer at 10 Hz (`{t, pos}`) feeds lead prediction and Guard.
- **Launch:** at the wave tick the server PivotTos the root to `Silo.LaunchRing`, un-anchors, `SetNetworkOwner(player)`,
  sets `LaunchAt`, `ProtectedUntil = LaunchAt + 2.5`, state `launch`. The client runs `Rules.arc(LaunchRing.CFrame,
  ArcPeak.Position, ArcEnd.Position, t)` by CFrame (no input) then hands over to Pilot. Fakes follow the same arc.
- **Guard (10 Hz, `fly` only, skipped 0.5 s after any server teleport):** horizontal displacement over the last 0.5 s ≤
  `cap.h x 1.2 x 0.5 + 4`, rise ≤ `40 x 0.5 + 4` (`Rules.speedCap`); during `launch` within 15 studs of `Rules.arc`.
  Violation → PivotTo the last good buffered position, zero velocity, `stats.guard += 1`. Outside `Bounds` + 25 →
  snap inside; Y < -10 → poof (no credit); root inside a `Solid` part for > 1 s → lift above its bounding box + 3.
- **Feathers:** attrs `Feathers`, `MaxFeathers` (`Rules.maxFeathers`, recomputed on join/leave/loaf); hit → -1,
  `ruffle`; regen +1 per 2.5 s after 3 s without a hit. 0 → `Pigeons.poof(h, by?)`: card/loaf drop at the server position,
  `poof` event, state `poofed` → `waiting` with `NextWaveAt = Rules.nextWave(...)`.
- **Reset / death** (Humanoid.Died, CharacterRemoving in a round) = poof with no credit; CharacterAdded → dress, then
  `waiting` (in round) or `lobby`. **AFK:** no `Active` for 45 s while in the round → `afk`, balcony, not counted in
  need, no Minimum (K1 `qualifies`). A new `Active` puts them back through the next wave.

### 5.3 Pellets (`Pellets`; option chosen: **server-owned projectiles, client-drawn**)
- `Pellets.fire(origin, dir, opts { owner: "human"|"npc", assist: boolean, burst: number? })`: id, `t0 = Clock.now()`,
  speed 240, life 1.15 s; queued in this frame's `PelletBatch.spawns`.
- **Step (every tick, also at dt 0.25 in sims):** segment `p(tPrev) → p(tNow)`; first contact among (a) every pigeon in
  `fly`/`launch` with `now >= ProtectedUntil`, sphere at `Actors.pos` with r = 2.2 + 0.8 (+1.0 if assist), via
  `Rules.segSphere`; (b) one `workspace:Raycast` against `World.Solid`. Hit pigeon → `Pigeons.hit(h, "pellet")`,
  `Scoring` turret points; wall/expiry → end. Ends go into `PelletBatch.ends`.
- **Why it's cheap and fair:** ≤ 10 pellets/s, ≤ 12 alive, ~20 sphere tests + 1 ray each per tick (< 0.05 ms). The server
  tests against its own replicated positions (no rewind needed: travel time dominates and the pigeon's server position
  is ~half a ping behind its own view, which the +0.8 tolerance covers). Clients draw pellets from `o + d*240*(now-t0)`
  with `GetServerTimeNow`, so every screen agrees and nobody can claim a hit.

## 6. Turret, NPC, objectives
### 6.1 Seat (`Turret/Seat`)
At `Phase → Lobby`: candidates = queued, present, not AFK, flown ≥ 1 round as a pigeon this server session, not opted
out; only if ≥ 2 queued players. `Rules.pickTurret` (fewest turns by UserId → oldest last turn → random). workspace
`TurretNext` (UserId, 0 = SNOWCONE) + own `turretNext`. Re-picked if they leave/opt out before the countdown ends. At
`RoundStart`: still valid and ≥ 1 pigeon remains → human; else SNOWCONE. Turn counts live in server memory.

### 6.2 Turret core (`Turret/init`; one gun for both drivers)
- workspace attrs: `TurretMode` ("npc"|"human"), `TurretPlayer` (UserId), `TurretYaw`, `TurretPitch` (20 Hz, on change),
  `TurretHeat` (0-100, 10 Hz), `OverheatUntil`, `BlindUntil`, `JamUntil`, `WipedUntil`, `Splats`, `JamAt`, `TurretTier`.
- Human: the character root is anchored inside `Tower.Cab` (Look hidden, state `turret`, never targetable, can't touch
  pickups). Yaw ≤ 270°/s and pitch -10..85° toward the last `TurretAim.dir` (`Rules.turnToward`). Fire while `firing`
  after 0.3 s spin-up at `Rules.fireRate(n)`, `Rules.spread(barrelDir, 1.0)`, from `Rules.muzzle`; heat +3.5/shot,
  cool 45/s after 0.25 s idle, 100 → overheat 1.8 s. No fire while blind/jammed/overheated.
- **Takeover:** turret player leaves, or no `TurretAim` change for 20 s → `TurretMode = "npc"` at the current tier,
  `takeover` event; an AFK turret player becomes a pigeon at the next wave. Score kept.
- **Camera (client `Cam`, ui-engineer):** Scriptable, 12 behind/above `Rules.muzzle` along the client's own predicted
  aim (instant feel), FOV 70; mouse locked; touch = drag on the right 2/3 + FIRE; gamepad right stick + RT. Assist
  (touch/gamepad): 4° sticky (drag x0.5), lead dot on the pigeon nearest the reticle within 10° (`Rules.lead`), and
  `assist = true` (+1.0 hit radius server-side; a spoofed flag gains 1 stud, accepted risk).

### 6.3 SGT. SNOWCONE (`Turret/Snowcone`, 10 Hz brain + per-tick aim; Clock deadlines only)
States (workspace `LaserState`, `LaserTarget` id, `LockEndsAt`): `scan` → `sweep` (0.3 s, turn at tier speed) →
`lock` (0.5 s; tracks; LOS raycast muzzle → target every tick against `Solid`) → `burst` (n pellets at 10/s toward
`Rules.lead(muzzle, pos, vel, 240, tierLead)` + tier spread) → `rest` (tier rest x `Rules.restMult(n)`). Target =
`Rules.pickTarget` over `fly` pigeons with LOS, not protected. LOS lost in `lock` → `lostYou`, `dodged` +5, rest.
A burst whose pellets all end with 0 hits → `dodged` +5 to its target. Blind/jam → stays in `rest`. Taunts every 8-12 s
and on events (`taunt {key}`, keys from `Content.Taunts`). Lobby demo sweep is client-only (`TurretView`).

### 6.4 Cards (`Cards`)
Pads `World.Pads.W1..W10`, `G1..G3`; pad attr `Card` = "" | "white" | "gold". Active counts `Rules.whiteCount/goldCount`
(recomputed on join/leave); W1/W2 first at round start and on refill; refill 5 s / 12 s at a random empty pad. Pickup
(10 Hz): a `fly`/`launch` pigeon within 7 (+3 tolerance) and not carrying → attr `Carrying`, `pickup`; drops live in
`World.Drops` as invisible anchored Parts (attrs `Kind`, `ExpiresAt`), 8 s, "SAVED!" +5 on grab, fizzle → refill.
Delivery: carrier inside `Rules.inBox(Vault.Slot, pad 3)` → `deliver`, `Vault.add(1|3)` (only while shut), points.

### 6.5 Vault and Golden Loaf (`Vault`)
workspace `VaultPoints`, `VaultNeed` (grows on join only in the first 60 s; shrinks on leave/AFK any time),
`VaultOpen`, `Malfunction`, `LoafState` ("none"|"pedestal"|"carried"|"dropped"), `LoafCarrier`, `LoafPos`,
`LoafReturnAt`. Points ≥ need → open; elapsed ≥ 100 s shut → malfunction open (loaf bonus x0.5). Loaf grab within 7 of
`Vault.Pedestal` or the dropped loaf (dropper blocked 1 s) drops any card; carrier mods `Flight.mods("loaf")`, +2
feathers, no poop. Fumble on poof/leave; 15 s untouched → pedestal + `loafReturn`. Loaf inside `Silo.Home` (r 22) →
`Scoring.loafHome`, `Rounds.endNow("loaf")` from the tick (home beats the clock in the same step).

### 6.6 Scoring and the round result (`Scoring`)
`Scoring.award(h, key, n?)` → `Score.add` + `points` event; keys = `Config.Points` (§11 table 1:1; loaf carry +2/s
accrued per tick). Stats (saved `data.game`): `cards`, `splats`, `turretPoofs`, `loavesHome`, `roundsPigeon`,
`roundsTurret`, `bestHeist` (tenths), `hintsDone` (bool). `Kit.count` per stat (M2 consumers). `actions[h]` → K1
`qualifies`. Round end (`onRoundEnd`): `roundResult { side = "pigeons"|"turret"|"none", reason, malfunction, mvp =
{id, name, score} (top pigeon), turret = { name, hits, poofs }, seconds }`; K1 `won` = pigeons side on "loaf", the human
turret on "timeout"; "empty" → nobody. `AnalyticsService` custom events: reason, seconds, n, vaultOpenAt.

### 6.7 Poop (`Poop`)
Dropping at the server position with `v = 0.5 x horizontal vel`, gravity 120; stepped like pellets. Contact with the
sphere `Tower.Dome` (r 10) → splat: `BlindUntil = max(BlindUntil, now + 1.5)` (no extension if already blind), splat +25,
`Splats += 1` unless `now < WipedUntil`; `Splats >= Rules.jamAt(n)` → `JamUntil = now + 4`, `WipedUntil = JamUntil + 6`,
`Splats = 0`, JAM +50. Hit `Solid` or y ≤ 0 → `poopEnd {splat = false}` (client "MISS" puff).

## 7. World and models (world-builder)
### 7.1 Anchors (`World.Build()` → `workspace.World`, idempotent; ground y 0; runway Silo +Z → Vault -Z; style layout)
| Path | Kind | Notes | M |
|---|---|---|---|
| `World.Solid` | Folder | EVERY collidable world part (ground, cover, tower, vault, silo, fences) | M1 |
| `World.Bounds` | Part (invisible, no collide/query/touch) | play box 420 x 120 x 520, bottom at y 0 | M1 |
| `World.Silo.Holding` | Part (invisible) | hidden spot inside the silo for waiting roots | M1 |
| `World.Silo.LaunchRing` / `ArcPeak` / `ArcEnd` | Parts (invisible) | arc start (LookVector = launch dir), peak, end (~y 55, z 120) | M1 |
| `World.Silo.Home` | Part (invisible ball, Size 44) | the loaf delivery zone in the nest bowl | M1 |
| `World.Silo.SiloCam` | Part (invisible) | camera CFrame while waiting | M1 |
| `World.Pads.W1..W10`, `G1..G3` | Parts (invisible, 1³) | card centre points. **W1, W2 within 5 studs of `Rules.arc`** (QA test); G within 40-70 of the tower | M1 |
| `World.Drops` | Folder | empty; the game fills it | M1 |
| `World.Vault.Slot` | Part (invisible) | delivery box 20 x 14 x 10 at the slot ring (style y 23; see §12) | M1 |
| `World.Vault.Pedestal` | Part | the loaf rest point (top centre) | M1 |
| `World.Vault.Door`, `LockLights.L1..L12` | Model, Neon Balls | client-animated (door swing, lights by `VaultPoints/VaultNeed`) | M1 |
| `World.Tower.Pivot` | Part (invisible) | dome centre; LookVector = rest forward; yaw/pitch pivot | M1 |
| `World.Tower.Dome` | Part (invisible ball, Size 20) | the splat sphere | M1 |
| `World.Tower.Cab` | Part (invisible) | sealed spot for the turret player's root | M1 |
| `World.Tower.Snowcone` | Model | nodes `Ring`, `Dome`, `Nose`, `Beret`, `Mount`, `Barrels`, `EyeL`, `EyeR` (mesh or fallback); client-posed | M1 |
| `World.Lobby` (kit `KitLobby` at (0,30,300)), `World.Lobby.Balcony` | kit Model, Part | Spawn, PodiumAnchor; Balcony = AFK/late-join spot | M1 |
| `World.Lobby.ShopStand`, `BoardWall.BoardFace`, booths | kit | | M2 |
Muzzle: `Config.Turret.Muzzle = CFrame.new(0, -1.5, -9)` from `Pivot` after yaw/pitch (the Snowcone model must match).
### 7.2 Models (`src/shared/Models`, names exact; style.md model list)
`Models.Pigeon.build(src: Model?, skin?)` / `.fallback(skin?)` → Model, PrimaryPart `Body`, nodes `Body, Head, WingL,
WingR, Tail, Bulb`, Motor6Ds `Head, WingL, WingR, Tail` (part0 Body) · `Models.Pigeon.pose(m, s: { flap: boolean, vy,
speed, turn, carrying, idle, t })` (Motor6D.Transform, pure table, style "Poses") · `Models.Card.build(kind)` /
`.carried(kind)` · `Models.Loaf.build(src?)` / `.fallback()` / `.beacon()` · `Models.Snowcone.build(src?)` / `.fallback()`
/ `.laser(eye)` / `.jamShell()` · `Models.Vault.*`, `Silo.*`, `Tower`, `Cover.*`, `Scenery.*`, `Fence`, `Ground`, `Barn`
(World only) · `Models.Fx.poof/poopDrop/pellet()`. Mesh and fallback use the same node names (`Assets.verify`).

## 8. Replicated state and client (ui-engineer builds on these)
**workspace:** kit `KitPhase`, `KitTimeLeft`, `KitPhaseEndsAt`, `KitRound`; game `RoundStartAt`, `WaveAt`, §6.2, §6.3,
§6.5 attrs, `TurretNext`. **Pad parts:** `Card`. **Drops:** `Kind`, `ExpiresAt`. **Player (public):** `Role`
("pigeon"|"turret"|""), `PigeonState`, `Feathers`, `MaxFeathers`, `Carrying` (""|"white"|"gold"|"loaf"), `LaunchAt`,
`ProtectedUntil`, `NextWaveAt`, `PoopReadyAt`. Private data (owned items, stats, hints) via kit State only.
Client modules: `Pilot` (flight, arc, edge push), `Cam` (pigeon 14/5/12°/FOV 75, 0.25 s heading lag, right-drag orbit
recentres 1.5 s; silo cam; turret cam), `PigeonView` (poses, carried card/loaf, gold Highlight, overhead feathers),
`TurretView` (dome/mount/barrels from attrs, eyes, laser + lock ring, splats, jam shell, lobby sweep), `TurretControls`,
`PelletView`, `Pickups` (pads, drops with ring timer, loaf + beacon, vault lights/door), `Fx`, `Hud` + `HudSlots` (§13),
`Onboarding` (§14; first join from `welcome.first`, hints once while `hintsDone` is false), `Snowfall`. Every module
Start in a pcall (002 `App`). `Active` fires on any real input (≤ 1/s).

## 9. Test hooks (`Game.Test`; headless: tests require modules and call these; no server script runs)
```lua
Game.Test.boot(seed: number?)   -- World.Build() (Blockout if World is missing) + Game.Start({ manual = true, seed })
                                -- + Kit.Test.reset(); skips Assets (fallbacks); fake Clock
Game.Test.add(name: string, opts: { role: ("pigeon" | "turret")?, pos: Vector3? }?): Handle   -- fake + virtual body
Game.Test.remove(h)   toRound(): boolean   run(seconds: number, dt: number?)   events(h?): { any }   stats(): Stats
Game.Test.place(h, pos: Vector3, vel: Vector3?)   pos(h): Vector3   state(h): { state: string, feathers: number,
    maxFeathers: number, carrying: string, protectedUntil: number, nextWaveAt: number }
Game.Test.fly(h, input: Flight.Input, seconds: number)   -- Flight.step on the virtual body at the run dt
Game.Test.launch(h)   finishLaunch(h)                    -- force this wave / jump to the arc end
Game.Test.hit(h, n: number?)   poof(h, cause: string?)   -- the real Pigeons paths
Game.Test.poop(h): (boolean, string?)                    -- exact `Poop` remote path (Kit.Test.remote)
Game.Test.setTurret(mode: "npc" | "human" | "aimer", h: Handle?)
Game.Test.aim(h, dir: Vector3, firing: boolean, assist: boolean?): (boolean, string?)   -- exact `TurretAim` path
Game.Test.fire(origin: Vector3, dir: Vector3, opts: { assist: boolean? }?): number      -- one pellet, returns id
Game.Test.turret(): { mode: string, yaw: number, pitch: number, heat: number, overheatUntil: number, blindUntil: number,
    jamUntil: number, wipedUntil: number, splats: number, jamAt: number, tier: string }
Game.Test.snowcone(): { state: string, target: number?, lockEndsAt: number, bursts: number, zeroHit: number }
Game.Test.cards(): { pads: { [string]: string }, drops: { { kind: string, pos: Vector3, expiresAt: number } } }
Game.Test.vault(): { points: number, need: number, open: boolean, malfunction: boolean, openAt: number?,
    loaf: { state: string, carrier: number?, pos: Vector3? } }
Game.Test.seat(): number?                                 -- runs the lobby pick now; UserId or nil (SNOWCONE)
Game.Test.bot(h, policy: "still" | "straight" | "juke" | "card" | "novice")
Game.Test.simulateRound(names: { string }, seed: number, opts: { policy: string?, turret: ("npc" | "aimer")?,
    maxSeconds: number?, dt: number? }?) : { reason: string, seconds: number, vaultOpenAt: number?, malfunction: boolean,
    loafCarries: number, side: string, pigeons: { [string]: { score: number, delivered: number, poofs: number,
    lives: { number }, dodges: number, splats: number, firstSlotAt: number? } }, turret: { hits: number, poofs: number,
    bursts: number, zeroHitBursts: number } }
```
**Bots (`Game/Bots`, virtual bodies via `Flight.step`, seeded):** `straight` (straight line at y 50 in the open),
`juke` (reverses lateral direction within 0.3 s of `LockEndsAt - 0.5`), `card` (nearest card → slot at y ≥ 35, poops
when within 15 of the dome horizontally), `novice` (card bot + 0.6 s reaction, 25 % wrong steers, flaps in bursts: the
core-gate stand-in), `still`. Turret `aimer`: nearest LOS target, 150 ms reaction, 70 % lead, spread 1.0°, real
`TurretAim` path. Sims at dt 0.25, ≤ 10 seeds per file, `--per-file --jobs 3`.
**M1 must-pass:** every Rules formula (need, jam, counts, feathers, nextWave 3-8 s, tiers, restMult); Flight numbers
(ground → y 40 < 2 s holding flap; glide -16; caps 42/37/28; drift 10; ceiling 110; edge push); arc passes W1/W2 ≤ 5;
wave wait 3-8 s and protection 2.5 s (pellets pass through); pickup radius, one card each, first touch wins, drop 8 s +
SAVED +5, fizzle refill; delivery adds 1/3 and points; need grows ≤ 60 s only, shrinks on leave; open at need;
malfunction at 100 s with x0.5; loaf grab/fumble/1 s dropper block/15 s return/home ends the round "loaf"; timeout →
turret side; pellet hit -1 feather, 3 → poof, card drops at the server position; heat/overheat 1.8 s; blind 1.5 s no
fire; 5th splat jams 4 s, wiped 6 s doesn't count; Poop cooldown 3 s and refusals (not flying, loaf carrier, bad args);
TurretAim refusals (not the turret, non-unit, NaN, > 22/s); seat pick order, re-pick on leave, takeover on leave/AFK 20 s;
Guard snaps a 2x-speed mover; AFK 45 s → out, need shrinks, no Minimum; K1/K2 payouts (winning side +25, cap 400);
`HudLayout.check(HudSlots)` empty; GDD §3 bands as regression alarms (pigeon win 45-60 % vs NPC, vault median 60-90 s,
malfunction ≤ 25 %, life 15-30 s, juke ≥ 60 % zero-hit bursts, straight poofed within 2 bursts ≥ 85 %, novice first
slot ≤ 30 s ≥ 80 %).

## 10. Project file and character
`default.project.json` (done): name `BirdBrainHeist`; `src/shared` → `ReplicatedStorage.Shared`, `../../lib` →
`ReplicatedStorage.Lib`, `src/server` → `ServerScriptService.Server`, `src/client` → `StarterPlayerScripts.Client`,
`src/character` → `StarterCharacterScripts`; Lighting Future; Workspace StreamingEnabled false; Players
`CharacterAutoLoads`, `RespawnTime 2`; StarterPlayer `LoadCharacterAppearance false`, `CharacterWalkSpeed 16`,
`CharacterUseJumpPower true`, `CharacterJumpPower 0` (FLAP replaces jump), `AutoJumpEnabled false`,
`EnableMouseLockOption false`. MaxPlayers 20 = slot setting (Producer).

## 11. Edge cases and robustness
Every wait is a Clock deadline checked in a step function; nothing in gameplay yields. `Game.tick` runs systems in
order Actors → Waves → Turret/Snowcone → Pellets → Poop → Pigeons (regen) → Cards → Vault → Scoring flush, each in a
pcall (an error counts in `stats.errors`; 3 in a round → `Rounds.endNow("error")`; kit returns to the lobby). Round
end/start clears pellets, poops, drops, carry attrs, loaf, splats, heat; every pigeon → `lobby` at the balcony spawn.
Solo: pigeon vs SNOWCONE, need 5. 2 players: human turret vs a lone pigeon (4 feathers). All pigeons leave → "empty".
Join after 120 s → balcony with the next-round countdown. Simultaneous pickups: the first in tick order wins.

## 12. M1 / M2 split (= Producer decision) and notes
**M1 (4A):** Game init/KitConfig/Ctx/Assets/Actors/Waves/Pigeons/Cards/Vault/Turret (+Seat, Snowcone)/Pellets/Poop/
Scoring/Bots/Blockout; Rules, Flight, Config; kit fixes K1, K2; Kit Rounds, Score, Currency, Podium, NextGoal, Net,
Announce; World (all §7.1 M1 anchors, base, cover, silo, vault, tower, kit lobby) with the 4 hero meshes + fallbacks;
client Pilot, Cam, PigeonView, TurretView, TurretControls (assist), PelletView, Pickups, Fx, Hud (§13), Onboarding
(§14), Snowfall; AudioIds stub. **Out of M1:** bump-steal, crown, streak/chains, demo/decoy pigeons, weapon roulette.
**M2 (4B):** weapon rotation (Flak, Net), Rocket Pigeon, bump-steal + MVP crown, poof chains, decoys + lobby demo
pigeons, Shop (K3) + Collection, Boards, Daily, Milestones, Social, Invites, Robux/Offers/Events + booths, audio, polish.
**Build order (tests at each step):** (1) Rules/Flight/Config + K1/K2 · (2) Actors + Waves + Pigeons on fakes · (3)
Cards + Vault + Loaf · (4) Pellets + Turret human path · (5) Snowcone · (6) Poop/jam · (7) Scoring + bots + sims ·
(8) StarterCharacter + Assets on a real server.
**Notes for others:**
- GDD §7 puts the vault slot at Y 40; style.md puts the door centre and slot ring at y 23. The `Vault.Slot` anchor wins
  (style y 23): lower is only easier for the < 2 s rule. (game-designer / world-builder: keep sheet and style in sync.)
- GDD §5 "Roblox Jump button 1.3x" is implemented as the style.md custom 128 px FLAP button (JumpPower 0 hides the
  default one; the pigeon takes off from the ground with FLAP).
- Pigeon AFK needs real input, so a tiny `Active` remote exists (the server can't tell drifting from steering).
