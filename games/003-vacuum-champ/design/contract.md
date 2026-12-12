# Tech contract v2: Knock Out the Vacuum (game 003)

Owner: gameplay-engineer. Binding: `gdd.md` v2 rev 3, `sheet.md`, `style.md` v2 (nodes, joints, poses, guns, FX, layout),
`mesh-pipeline.md`, `owner-notes.md`. Every number lives in `src/shared/Config.luau` (GDD §5-§11 1:1), every string in
`Content.luau`, every look in `Theme.luau`. "§n" = GDD section. **M1** = core playtest (4A), **M2** = full build (4B).
v1 contract: `design/rejected/v1-survival/contract.md`. Advisor #1 rules that still apply are marked (adv. n).

## 1. Reuse first
### 1.1 Kit v2 (configured in `src/server/Game/KitConfig.luau` from Config; pattern `scripts/kitdemo`)
| Kit | Use | M |
|---|---|---|
| `Rounds` | one round = one Fight: `lobby 12, countdown 5, roundTime 240, results 8, minPlayers 1, entry "auto", earlyEnd "none", lateJoin true, lateJoinUntil 240`. KO → `Rounds.endNow("ko")`; bell → kit `timeout`. Results headline from `reason`, never the kit `winner` (adv. 17) | M1 |
| `Lives` | **off** (KO'd costs time only) | - |
| `Score` | round score = damage this fight (`Score.add` in the 4 Hz cash flush), Best = best fight damage; `leaderstats { "Coins", "Score" }`, top `KOV_TopDmg_v1` (10) | M1 |
| `Currency` | `name "Cash", perPoint 0, minimum 0, winBonus 0, maxPerRound 0` (live pay only; `Currency.credit` from `Cash.flush`/KO) | M1 |
| `Podium` | anchor `World.Den.Corner.PodiumAnchor`, top 3 fight damage | M1 |
| `NextGoal` | one source: the next gun (`name`, `price`, `have`); M2 adds the next skin | M1 |
| `Net`, `Announce`, `Clock`, `Hooks` | all game remotes (§4); "K.O.!", "{name} landed the FINAL BLOW!", "{name} rang the bell!" | M1 |
| `Shop` | kinds `skin` (gun skins: `onEquip` = `Guns.applySkin`, not body colours) + `trail` (kit default). Guns are NOT kit items (§7) | M2 |
| `Robux` | §8. ids 0 until `create_products.py` (owner go-ahead only) | M2 |
| `Offers` | `starter { product "RookieBundle", window 86400, boostSecs 1800, boostMult 2, items { "skin_rookie_gold" } }`, `deal { order { "BagCash","BinCash","CashVault" }, bonus 0.5 }`, `afford { packs { "PocketCash","BagCash","BinCash","CashVault" }, delay 0.5, every 60, declineCooldown 300, firstSession 120, costOf = Guns.costOf ("gun:<tier>"), busy = Fight.busy }` | M2 |
| `Events` | `order {}` (no schedule, no hype), `feverMult 2`; paid FEVER only via `Events.queueFever(name, 600)` (Ring the Bell) | M2 |
| `Stations` | kind `Bag` (4 Heavy Bags), `every 2`, reward `2 x 0.10 x bestDPS x Kit.boost`, `canStart` refuses during own KO | M2 |
| `Daily` | 7-day streak, `scale` = minutes of E (5,8,10,12,15,20,30); pool from §10.3 via `Kit.count` | M2 |
| `Milestones` | tracks `kos`, `crits`, `finalBlows`, `hotGuns` (game stats, never the kit `wins`; adv. 17); reward = minutes of E | M2 |
| `Boards` | `TotalDamage` (`dmgTotal`), `KOs` (`kos`), `MVPs` (`mvps`), all `max` mode | M2 |
| `Social` / `Invites` | `percentPerFriend 10, cap 30` / kitdemo values with `perFriend 5, cap 25, actStat "fights"` | M2 |
| not used | `Lives`, `Collection`, `Prestige` (GDD: no levels, no rebirth) | - |
| UI | `HudLayout` (every always-on element is a slot), `RoundHud`, `Results`, `Leaderboard`, `Feedback`, `Feed`, `Tags`, `Tooltip` (M1); `Shop`, `Robux`, `Goals`, `Invite`, `Daily`, `BoardWall` (M2) | M1/M2 |
| `Kit.World.Booth` | Store booth + starter kiosk in the Corner; Heavy Bag pads (`Booth.station`) | M2 |
| `lib/Sfx` | every sound by `AudioIds` name (0 = silent) | M1 |

### 1.2 v1 code: keep / adapt / delete (owners do it at the start of 4A; tests follow the code)
| v1 file | Fate |
|---|---|
| `server/Game/Ragdoll.luau` | **keep** (pre-built BallSockets, client-applied knock/pull; adv. 1). Add `Ragdoll.restore(a)` |
| `server/Game/Actors.luau` | **adapt**: drop size/bin-out/OUT; keep pos abstraction, 0.6 s ring buffer (now also `grounded`), protect |
| `server/Game/Ctx.luau`, `KitConfig.luau`, `init.luau`, `Monetization.luau`, `Bots.luau`, `Blockout.luau` | **adapt/rewrite** to §2 (same roles) |
| `server/Game/Nozzle/init.luau`, `Nozzle/Attacks.luau` | **rewrite** as `Boss/init`, `Boss/Attacks` (keep: Attack + TellEndsAt written before State, set-on-change, failsafes) |
| `server/Game/Nozzle/Nav.luau`, `World/Nav.luau` | **delete**: the ring is open floor (style: no furniture inside x ±56, z ±42); movement = steer + clamp (§6.2) |
| `server/Game/Bin, Gloves, Popcorn, Sniff, Shove, Doors, Bells, Sizes, Scoring` | **delete** (`Bin`'s client-pivoted slot pattern moves into `Boss/Attacks` BAGGED, adv. 3) |
| `server/World/LockerRoom.luau` | **delete** (the Corner replaces the lobby); `World/Den.luau` adapt; `World/Sky.luau`, `World/init.luau` keep |
| `shared/Rules.luau`, `Config.luau` | **rewrite**; `shared/Motion.luau` **keep** (pullVelocity, tellAlpha, smooth, knockDecay) |
| `shared/Models/Traps.luau`, `Pickups.luau` | delete / rewrite as `Models/Fx.luau` (Coin, HotGunCase, Telegraph) |
| `shared/Models/Locker.luau` | keep `RingRopes` only; `Furniture`, `Util` keep; `Nozzle.luau` → basis of the Part fallback (§5.3) |
| `client/Body.luau`, `Ctx.luau`, `Style.luau`, `App.luau` | keep / adapt. `NozzleView, Controls, Hud, HudMath, HudSlots, Onboarding` rewrite; `Fx` adapt |
| `tests/*.luau` (7 files) | **delete** (every API they call is gone); qa-playtester writes the v2 suite from §10 |

### 1.3 Catalog
002 `Game/Robux` patterns via Kit (no fork) · 002 `World/Sky.luau` (already in v1 Sky) · 001 `Models/Ghosts.luau`
pose-setter pattern → `Models/NozzleMesh` · 002 `Ctx`/`KitConfig` split · `scripts/mesh_glb.py`, `upload_asset.py`,
`mesh_probe.luau` (pipeline). New: `BossRig` (shared FK + hitboxes), hitscan validation with rewind, gun Tools from meshes.

## 2. File tree and owners
| Path | Owner | Purpose |
|---|---|---|
| `default.project.json` | gameplay-engineer | Rojo map (§11) |
| `src/server/Main.server.luau` | gameplay-engineer | `require(script.Parent.Game).Start()` only |
| `src/server/Game/init.luau` | gameplay-engineer | wiring, Kit start, hooks, tick order, `Game.Test` |
| `src/server/Game/KitConfig.luau`, `Ctx.luau` | gameplay-engineer | Kit cfg; shared state, `Ctx.attr`, `Ctx.emit`, `solidParams` |
| `src/server/Game/Assets.luau` | gameplay-engineer | LoadAsset boss + guns → `ReplicatedStorage.Assets` (§5.3) |
| `src/server/Game/Actors.luau`, `Ragdoll.luau` | gameplay-engineer | per-player fight state; ragdoll/pull (kept) |
| `src/server/Game/Fight.luau` | gameplay-engineer | HP, scaling, fighting set, KO/timeout, payout, MVP, Final Blow, AFK |
| `src/server/Game/Boss/init.luau` | gameplay-engineer | brain, aggro, movement, pose clock, rewind buffer |
| `src/server/Game/Boss/Attacks.luau` | gameplay-engineer | tells, areas, impact checks, shockwave, suction/BAGGED |
| `src/server/Game/Shots.luau` | gameplay-engineer | `Shot` validation, damage, multipliers, rate buckets, special guns |
| `src/server/Game/Guns.luau` | gameplay-engineer | weapon kind: own/buy/equip, Tools, holster, skins (M2), Hot Gun boost |
| `src/server/Game/Cash.luau` | gameplay-engineer | live cash accumulator, 4 Hz flush, stats, `Kit.count`, tips |
| `src/server/Game/KOs.luau` | gameplay-engineer | player KO'd / respawn / protection / reset rule / Back in the Ring |
| `src/server/Game/HotGun.luau` (M2) | gameplay-engineer | drop timer, case, claim, boost |
| `src/server/Game/Monetization.luau` (M2) | gameplay-engineer | product grants, credits, quotes (§8) |
| `src/server/Game/Bots.luau`, `Blockout.luau` | gameplay-engineer | headless bots (§10); grey-box den with the §6.1 anchors |
| `src/shared/Config.luau`, `Rules.luau`, `BossRig.luau`, `Motion.luau` | gameplay-engineer | numbers; PURE rules; PURE rig FK + hitboxes + poses; PURE client math |
| `src/shared/Content.luau` | game-designer | all text (gun names from GDD §8) |
| `src/shared/Theme.luau`, `ImageIds.luau` | art-director | looks |
| `src/shared/MeshIds.luau` | world-builder | `{ Boss = id, Guns = { [tier] = id } }`, 0 = not uploaded (fallback) |
| `src/shared/AudioIds.luau` | audio-composer | names → ids, M1 stub all 0 |
| `src/shared/Models/*` | world-builder | `NozzleMesh`, `NozzleFallback`, `Guns`, `Fx`, `Furniture`, `Locker`, `Util`, `init` (§6.3) |
| `meshes/*.py` | world-builder | GLB generators (boss, 10 guns), upload via `upload_asset.py` |
| `src/server/World/*` | world-builder | `World.Build()` idempotent; `Den`, `Corner`, `Sky` |
| `src/client/*` | ui-engineer | App, Ctx, Body, BossView, Gun (fire/aim/assist/tracers), Controls, Hud, HudSlots, HudMath, Fx, Onboarding, Panels |
| `tests/*.luau` | qa-playtester | headless suite (§10) |
| `store/products.json` (+ icons `store/products/*.png`) | gameplay-engineer (+ art-director) | §8 |

## 3. Shared pure modules
### 3.1 `Shared/Rules`
```lua
export type Gun = { tier: number, damage: number, rate: number, dps: number, spread: number, price: number,
  pellets: number?, falloff: { full: number, half: number }?, crit: number?, projectile: number?, splash: number?,
  spinUp: number?, walkMult: number?, arcEvery: number? }
Rules.gun(tier: number): Gun                         -- Config.Guns[tier]
Rules.effectiveTier(equipped: number, hotUntil: number, now: number): (tier: number, golden: boolean)
Rules.crowd(n: number): number                       -- 0.7 / 0.8 / 0.9 / 0.95 / 1.0
Rules.maxHP(bestDps: { number }): number             -- max(2000, 290 * n * crowd(n) * avg^0.75)
Rules.rescale(hp: number, oldMax: number, newMax: number): number   -- keeps %, no rescale below 10 %
Rules.mult(box: string, ctx: { gassed: boolean, suction: boolean, guard: boolean, front: boolean, crit: number? }): (number, string)
    -- highest only: Tooth/Vent 2 (gun crit 2.5) / 3 gassed; FloorHead 2 in Suction; Body 1 / 1.5 gassed;
    -- Glove 0.5 / 0.25 guard; Guard front Head/Glove 0.25. Kind = "hit" | "crit" | "x3" | "blocked"
Rules.pelletDamage(g: Gun, hits: number, dist: number): number     -- full <= 30, linear to 50 % at 60+
Rules.respawnDelay(nFighting: number): number          -- 4 / 5 / 6
Rules.earnPerMinute(bestDps: number): number           -- E = 40 x bestDps
Rules.packAmount(key: string, bestDps: number): number -- minutes x E, floored at Config min
-- Areas (THE decal = THE hitbox; client decal builders call the same shape functions)
export type Area = { kind: "wedge" | "disc" | "trapezoid" | "lane" | "cone" | "circle", cf: CFrame, r: number?,
  deg: number?, len: number?, w0: number?, w1: number? }
Rules.area(attack: string, pivot: CFrame, extra: any?): Area       -- pivot-local constants from Config.Areas
Rules.inArea(a: Area, p: Vector3): boolean                          -- flat XZ
Rules.ringHit(center: Vector3, r0: number, r1: number, p: Vector3, thick: number): boolean   -- swept shockwave
Rules.pickAttack(ctx: { dist: number, front: boolean, behindDeg: number, near20: number, far35: number,
  laneClear: boolean, opener: boolean, last2: { string }, m2: boolean, rng: Random }): string
Rules.aggro(cands: { { id: number, loud: number, dist: number } }, current: number?, lastSwitch: number, now: number): number?
```
Config.Areas (pivot-local; the pivot is the floor point under the body centre, facing -Z; front point F = (0,0,-15.5)):
Haymaker wedge apex F, 90°, r 16 · Slam disc centre F + (0,0,-5), r 12; shockwave from that centre r 12 → 60 at 30/s,
2 studs high, thickness 3 · Suction trapezoid from F, len 40, width 13 → 30 · BAGGED = flat distance ≤ 5 to
floor-head point (0,1,-15.5) · (M2) Jab lane 3 x 18 from the attacking glove · Charge lane 15 x 70 · Uppercut cone
70°, r 12 from F · Barrage circles r 5. **DESIGN NOTE for game-designer:** GDD gives the suction "cone" as 40 long x
30 wide at the end; the contract makes it a trapezoid starting at the floor-head width 13 (a 0-wide tip can't pull
you from beside the nozzle). Confirm or change the numbers in Config.

### 3.2 `Shared/BossRig` (one source of truth for poses AND hitboxes: the server solves the same FK the client draws)
```lua
BossRig.Joints: { [name]: { part0: string, part1: string, pivot: Vector3, axis: "pitch"|"yaw"|"roll"|"x" } }
    -- Axle Root→Legs (0,2.4,7.5) · Hip Legs→Torso (0,9.8,4.4) · Neck Torso→Head (0,12.4,-10.4) · ShoulderL/R
    -- (±5,11.9,-9.7) · ElbowL/R (±4.95,7.2,-10.6) · Inlet Torso→Wand (0,11.9,-12.4) · Spin Root→Wheels (0,2.4,7.5);
    -- welds: GloveL/R→Forearm, VacBody/Bin/Dust→Torso (style.md "Nodes")
BossRig.pose(state: string, attack: string?, tIn: number, tellLen: number?): { [joint]: CFrame }   -- style.md pose
    -- table, keyframed by tIn (s since StateAt). NO cosmetic noise (breathe, bob, flinch): clients add that on top
BossRig.solve(pose): { [node]: CFrame }               -- FK; node CFrames relative to the pivot (crawl = identity)
BossRig.Boxes: { { name: string, node: string, cf: CFrame, size: Vector3, shape: "box"|"ball", when: string? } }
    -- Body: Head (ball 4.4x5.2x5.0 at (0,15,-12.5)), Torso, Legs, UpperArmL/R, ForearmL/R, VacBody, Bin, Wand
    -- · Tooth ball Ø1.4 at (-0.27,13.42,-15.05) on Head · Vent disc Ø5.4 at (0,12.4,7.35) on VacBody · FloorHead
    -- 13 x 2.5 x 3.6 at (0,1.35,-13.4) on Wand · GloveL/R 3 x 2.5 x 3.5 (when = "gloves": punch poses only)
BossRig.hitboxes(pivot: CFrame, solved, glovesOn: boolean): { { name: string, cf: CFrame, size: Vector3, shape: string } }
BossRig.hitTest(boxes, p: Vector3, inflate: number): string?   -- the highest-multiplier box containing p (Tooth,
    -- Vent, FloorHead, Glove, then body), with `inflate` studs of tolerance (Config.Shots.Inflate 1.0; Tooth 0.5)
BossRig.glovesOn(state: string, attack: string?): boolean
```
Exact node extents come from style.md; the art-director/world-builder may refine them in `Config.BossBoxes` (one table)
after the first render. QA checks every box encloses its node's mesh bounds within 1 stud in the crawl pose.

## 4. Remotes (Kit `Net`, created by the server in `ReplicatedStorage.Remotes`; all inbound need a loaded player)
| Name | Dir | Args | Rate | Server validation |
|---|---|---|---|---|
| `Shot` | C→S event | `tier {int 1..10}`, `t num`, `origin vec3`, `dir vec3`, `box {enum Config.BoxNames}`, `pos vec3`, `pellets {int 0..20}` | 24/s, burst 30 | §5.4 |
| `FireState` | C→S event | `on bool` | 6/s, burst 10 | sets `Firing` (cosmetic tracers for others), starts Flurry spin-up clock, ends spawn protection |
| `GunBuy` | C→S event | `tier {int 1..10}` | 2/s, burst 4 | `Guns.buy`: tier = owned + 1 ("locked" else), price via `Currency.spend`, "funds" → `Offers.cantAfford(h, "gun:"..tier)` (M2); auto-equips |
| `GunEquip` | C→S event | `tier {int 1..10}` | 2/s, burst 4 | owned; not KO'd; swaps the Tool (holstered if in the Corner) |
| `RingUse` (M2) | C→S event | none | 1/s, burst 2 | KO'd, not used this fight, HP > 10 %, > 20 s left: credit > 0 → spend + respawn now; else `Robux.prompt(h, "BackInRing")` |
| `GameEvent` | S→C out | `kind str, data table?` | - | kinds: `ko` {fb, mvp, shares}, `retain`, `koPlayer` {by}, `bagged`, `respawn`, `gassed`, `target` {id}, `tip` {id}, `gun` {tier, owned}, `hotDrop` {pos, at}, `hotGrab` {name}, `everyoneDown`, `stagger`, `secondWind`, `fightResult` {earned, share, mvp, fb, dmg}, `afk` |
Purchases use the kit's `RobuxBuy` action and booth prompts; skins/trails the kit `Buy`/`Equip` actions. No remote
carries a client-chosen victim, damage number, multiplier or cash amount: the server derives all of them.
Fakes call the exact paths through `Kit.Test.remote`.

## 5. Boss
### 5.1 Option chosen: **server-authoritative invisible root + client visuals + pure-math hitboxes**
- Server: ONE anchored invisible Part `World.Den.BossRoot` (CanCollide/CanQuery/CanTouch false), CFrame written once
  per Heartbeat (kinematic, floor plane). No Humanoid, no physics, no network ownership, no mesh on the server path.
- Clients: clone `ReplicatedStorage.Assets.Boss` (mesh or fallback), rig Motor6Ds (`Models.NozzleMesh`), follow the
  root smoothed (`Motion.smooth`), pose with `Motor6D.Transform = BossRig.pose(...)` + cosmetic noise; telegraph
  decals from `Rules.area`; a local-only collider so nobody walks through him (adv. nice-to-have).
- Hits: the server rewinds (0.6 s ring buffer of `{ t, pivot, state, attack, stateAt, gloves }`, one sample per tick),
  solves `BossRig` at shot time `t` and point-tests. No hit Parts exist on the server; clients raycast local
  invisible hitbox Parts (CanQuery true, group `BossHit`) welded to their posed rig, built from `BossRig.Boxes`.
**Why:** (a) server Motor6D/C0 posing replicates 14 joints per frame unsmoothed (jitter + bandwidth) and server mesh
LoadAsset must finish before the first fight; (b) pure FK is cheap (14 CFrame mults, cached per sample) and runs
headless without meshes, so QA tests the exact hit rules; (c) client and server share `BossRig`, so the box a
player shoots is the box the server checks (within the 1-stud inflate + 0.25 s rewind). Cost: 1 replicated CFrame/frame.

### 5.2 Brain (`Boss/init`, 10 Hz decisions, Heartbeat movement; Clock only, no task.wait; adv. 10)
States `IDLE` (nobody fighting: walk to centre, shadow-box) · `ROAM` · `TELL` · `RECOVER` · `GASSED` · `GUARD` (M2) ·
`SKID` (M2) · `KO` · `FLEX` (break/get up). Failsafes: ROAM 3 s → pick an attack anyway, TELL ≤ tell + 0.6 (stagger),
RECOVER 0.6, GASSED 3.5 (2.5 Second Wind), KO until fight end. Brain error → pcall, ROAM, `Ctx.stats.errors += 1`.
- **Move:** steer toward the target at 12 (15 Second Wind) studs/s, yaw ≤ 90°/s (TELL tracking 60°/s, locked after);
  pivot clamped to `RingBounds` (`World.Den.Ring` box minus half his length), so his body never enters the Corner.
  Out of bounds / NaN → snap to `BossStart`. No graph: the ring is open floor.
- **Combo:** 3 attacks (4 Second Wind) then GASSED. Pick per step with `Rules.pickAttack` (GDD §5.2; never the same
  move 3x). **One killer at a time:** a one-shot is only picked if ≥ 2.0 s since the last one-shot impact (else a
  ragdoll move in M2; M1: wait in ROAM).
- **Aggro (twist):** every 0.5 s `Rules.aggro` over eligible actors (in den, not ragdolled/KO'd/protected/AFK/new-
  fighter grace 60 s of a first session): most damage in the last 8 s, else nearest; switch ≤ 1 per 3 s. Solo: always
  the player once grace ends. Sets `Target`.
- **Stagger (M2):** ≥ 5 % MaxHP in 1 s during TELL → `TellEndsAt += 0.5`, once per 4 s (only ever adds time).
- **Second Wind (M2):** HP ≤ 30 %, once per fight. **Guard (M2):** ≥ 8 % MaxHP in 2 s from the front, once per 25 s.
- Root attributes (written only on change; `Attack`, `TellEndsAt`, `ImpactAt`, `TellCF` BEFORE `BossState`; adv. 7):
  `BossState`, `StateAt` (server time), `Attack`, `TellEndsAt`, `ImpactAt`, `TellCF` (CFrame, the locked area origin),
  `Target` (UserId, 0 none), `Combo`, `ShockAt` + `ShockCF` (slam ring), `SecondWind`, `Guard` (M2).

### 5.3 Model loading (`Game/Assets`)
`Assets.Start()` (task.spawn, never blocks Start): `InsertService:LoadAsset(MeshIds.Boss)` (pcall, 3 tries, 2 s apart),
take `Model > Model > *_Node > MeshPart` → flat Model `Boss` of 14 MeshParts named by node (anchored false, CanCollide/
CanQuery/CanTouch false, CollisionFidelity Box, RenderFidelity Precise). Z is flipped at export (style.md), so no runtime
mirror; `Assets.verify` checks `Head` centre z < `Legs` centre z, else falls back. Guns: one LoadAsset per tier →
`Assets.Guns.Gun<tier>`. Failure or id 0 → `Models.NozzleFallback()` / `Models.GunParts(tier)`. Folder attribute
`Status_<name>` = "mesh" | "fallback" | "loading"; clients wait ≤ 10 s then use the fallback. **The fallback uses the
same 14 node names** so `Models.NozzleMesh` rigs and poses both (REQUEST for world-builder).

### 5.4 Shots (`Game/Shots`; hit registration, server-authoritative and cheap)
The client raycasts from the camera through the crosshair (spread applied client-side, cosmetic), against its local
`BossHit` parts and the den; aim assist on touch/gamepad (5°, weak spots 1.5° first, nearest point on the box). Only
hits are sent (misses cost nothing; others see tracers via `Firing`). Server checks, in order, refusing silently
(counted in `Ctx.stats.refused[reason]`):
1. Fight is Playing, boss not KO; actor present, not KO'd/BAGGED/ragdolled, **not in the Corner**, has fought flag.
2. `tier == GunTier` attribute (equipped, or the Hot Gun effective tier).
3. **Rate:** per-player token bucket at `rate x 1.15`, capacity `max(2, rate x 0.5)`; Flurry: refused until 0.65 s after
   `FireState(true)` (0.8 s spin-up minus latency). Pump: 1 Shot per trigger pull, `pellets` ≤ 20.
4. `t` within `[now - 0.25, now + 0.05]` (clamped; else refuse); origin ≤ 8 studs from the root (fakes: virtual pos);
   `|pos - origin|` ≤ 160 (Launcher: same) ; angle(dir, pos - origin) ≤ 6°.
5. Rewind to `t`, `BossRig.hitboxes`, `pos` inside box `box` (inflate 1.0; Tooth 0.5). Wrong box but inside another →
   use the server's box (no refusal: lag-friendly). Inside none → refuse.
6. LOS: one `workspace:Raycast(origin, pos - origin)` with Include = `DenSolid` → any hit refuses.
7. Damage = `gun.damage x Rules.mult(...)` (Pump: `Rules.pelletDamage`); Bell Ringer: every 5th accepted zap is scored
   on the nearest weak spot's multiplier ("DING"); Launcher: damage applied at `t + dist/120` (Clock queue), splash r 6
   counts a weak spot whose box is within 6 of `pos`; Golden Hot Gun x1.5. **DPS cap:** rolling 1 s damage ≤
   `gun.dps x 3 x 1.25` (excess dropped).
8. `Fight.damage(h, dmg, kind, box)`: HP, Final Blow (first processed hit taking HP ≤ 0; later hits ignored), aggro
   window, `Cash.add(h, dmg)`, flinch counter, stagger window, protection ends.
Budget: worst case 8 players x 20 shots/s = 160 validations/s, each ≤ 1 raycast + a cached FK sample: < 0.3 ms/frame.

### 5.5 Attacks (`Boss/Attacks`)
`Attacks.begin(name, target)`: sets `Attack`, `TellEndsAt = now + tell`, `ImpactAt`, `TellCF`, then `BossState = TELL`.
Haymaker tracks 0.6 s then locks `TellCF`. At impact, for each actor: **hit** iff inside `Rules.area` at impact AND at
impact - 0.1 (ring buffer; dodger-favoured), not in the Corner, not ragdolled/immune (ragdoll + 1.0 s after getup) /
protected / KO'd, and (punches) a clear ray from the glove to the root through `DenSolid`.
| Move | Result |
|---|---|
| Haymaker / Slam disc / (M2) Charge | `KOs.ko(a, "punch")` |
| Slam shockwave | from `ShockAt`, each tick: `Rules.ringHit(r_prev, r_now)` AND grounded now AND at -0.1 → `Ragdoll.bonk(a, 2.0, away x 25)` (grounded = Humanoid.FloorMaterial ≠ Air and root ≤ 3.5 above floor; fakes: `jumpUntil`) |
| Suction | every tick for 2.5 s, actors inside the trapezoid (LOS from the floor head) get `Ragdoll.pull(a, floorHead, 11, rest)`; flat distance ≤ 5 to the floor head → BAGGED |
| (M2) Jab 1.2 s, Uppercut 2.5 s (up impulse), Barrage 1.5 s | `Ragdoll.bonk` |
**BAGGED** = `KOs.ko(a, "bagged")` + anchor the root, PivotTo once into the bin, `BinSlot` attribute; clients pivot
bagged avatars into their own smoothed bin every RenderStepped (adv. 3). Released at respawn or boss KO.
Boss KO or fight end → `Attacks.cancelAll()` (tells cleared, pulls cancelled, bagged released). Tell lengths are never
shortened anywhere (QA asserts `TellEndsAt - StateAt ≥ Config.Tells[name]`).

## 6. World, models, state
### 6.1 Anchors (`World.Build()` → `workspace.World`, idempotent; den origin (0,0,0) = floor centre; north = -Z)
| Path | Kind | Notes | M |
|---|---|---|---|
| `World.Den` | Model | 150 x 110 shell, walls 60 (style layout) | M1 |
| `World.Den.Ring` | Part (invisible, no collide/query/touch) | 112 x 1 x 84 box at (0,0.5,0): the boss pivot area source | M1 |
| `World.Den.BossStart` | Part (invisible) | (-40,0,0) facing +X | M1 |
| `World.Den.BossRoot` | Part | created by the world; Game owns its CFrame | M1 |
| `World.Den.Corner` | Model | raised platform x 58..75 behind ropes, ramps ≥ 12 wide; child `Zone` (invisible box: "in the Corner"), `Spawn` (66,top,0) facing -X, `RespawnSpots` (folder of 8 Parts), `PodiumAnchor`, `GunRack` (`Models.GunRack`, ProximityPrompt attr `OpenPanel = "Guns"`) | M1 |
| `World.Den.Corner.BoardWall.BoardFace`, `StoreBooth`, `StarterKiosk`, `HeavyBags` (4 `Booth.station` pads) | | Kit Boards/Booth | M2 |
| `World.Den.Solid` | Folder | walls + furniture + Corner platform (group `DenSolid`; LOS for shots and punches) | M1 |
| `World.Den.HotGunZone` | Part (invisible) | = Ring; drops land inside it ≥ 20 from the boss | M2 |
| `World.Den.Ref` | Model | the striped-remote Ref on the apron (cosmetic count) | M2 |
Collision groups (Game.Start, guarded by `IsCollisionGroupRegistered`; adv. 10): `DenSolid`, `Players`, `BossHit`
(client-local; collides with nothing), `Bagged` (nothing).
### 6.2 Movement area
`RingBounds` = `Ring` box shrunk by 13 studs on every side (his half-length): the pivot stays in x -43..43, z -29..29.
The Corner starts at x 58, so his front (15.5 ahead) never crosses x 58.5. Attack areas may extend past the ring; the
server ignores actors in `Corner.Zone` and clients clip decals at the Corner edge.
### 6.3 Models (`src/shared/Models`, world-builder; names exact)
`Models.NozzleMesh(src: Model): Model` (PrimaryPart `Root`, Motor6Ds named as `BossRig.Joints`, welds, code-made
`Leds`, `ToothGlow`, `VentGlow`; works on mesh or fallback) · `Models.NozzleMesh.SetPose(m, pose: {[joint]: CFrame})`,
`SetFx(m, { gloves, leds: "idle"|"suction"|"dim", gassed, tell: "red"|"blue"|"orange"|nil, secondWind })` ·
`Models.NozzleFallback(): Model` (14 Part-built nodes, same names) · `Models.Gun(tier, src: Model?): Model` (nodes Body,
Barrel, Mag, Detail, Glow, Muzzle, Spin?; grip at origin, muzzle -Z) · `Models.GunParts(tier)` · `Models.GunRack()` ·
`Models.Telegraph(area: Rules.Area): Model` (Neon fill + cream outline; built from the Area, so decal = hitbox) ·
`Models.Shockwave()` · `Models.Coin()` · `Models.HotGunCase()` (M2) · `Models.Ref()` (M2) · v1 furniture.
### 6.4 Replicated state
**workspace:** kit `KitPhase`, `KitTimeLeft`, `KitPhaseEndsAt`, `KitRound`, `KitFeverEndsAt`; game `BossHP`, `BossMaxHP`
(HP written ≤ 10 Hz, on change), `Fighting` (count), `FinalBlow` (name, after KO), `MvpId`, `HotGunAt` (M2).
**BossRoot:** §5.2. **Player (public):** `GunTier` (effective), `GunsOwned` (int, guns are bought in order), `Firing`,
`KOUntil` (server time, 0 = up), `Bagged`, `BinSlot`, `Ragdoll`, `ProtectedUntil`, `ImmuneUntil`, `InCorner`, `Mvp`,
`HotGunUntil` (M2). **Own client:** `Knock`, `Pull`/`PullSpeed`/`PullEnds` (v1 Body), `RingCredit` (M2), `Grace`.
Owned skins/trails, tips, stats: kit State push only (adv. lesson: private data never in shared attributes).
**Saved (`data.game`):** `gunsOwned` (1), `gun` (1), `dmgTotal`, `kos`, `mvps`, `finalBlows`, `crits`, `hotGuns`,
`tipsSeen` {set}, `ringCredit`, `firstFight` (grace done). Starter window/boost: kit Offers.

## 7. Guns (weapon kind, game layer until the kit adds one; kit-requests v2)
- **Ladder:** `Config.Guns[1..10]` = GDD §8 exactly (damage, rate, spread, price, specials). Bought **in order**
  (`GunBuy(owned+1)`); "Cash buys the next gun" (GDD §1). Equip any owned tier. Buy auto-equips. HUD + Rack both work.
- **Tool:** `Guns.giveTool(h)` builds `Tool "Gun"` (RequiresHandle, CanBeDropped false, ManualActivationOnly true) with an
  invisible 0.2 `Handle` at the grip origin and the gun model's nodes welded to it (Glow node Neon in
  `Theme.Guns[tier].Muzzle`, `Muzzle` marker for tracers); `Tool.Grip = Config.GunGrip`. One gun Tool per player,
  parented to the character (Humanoid:EquipTool) when out of the Corner, to the Backpack inside it (holstered); the
  client hides the Backpack CoreGui. Rebuilt on CharacterAdded, equip and Hot Gun start/end.
- **Firing:** hold to fire (LMB / FIRE button / RT); the client owns cadence, tracers, recoil, sounds; the server only
  validates (§5.4). Flurry walk x0.8 is set server-side on `Humanoid.WalkSpeed` while `Firing`.
- **Skins (M2):** kit Shop `skin` items; `Guns.applySkin` swaps the textured nodes to `Theme.GunSkins[id]` (Color +
  Material, TextureID cleared: with a texture MeshPart.Color is ignored). Trails: kit default.
- **Hot Gun (M2, `Game/HotGun`):** fight time accumulates; at a random 45-60 s, `HotGunAt` + `hotDrop {pos, at}` (2 s
  shadow), case lands at `at`, claim = first actor within 4 studs (10 Hz check, not KO'd), unclaimed 15 s → gone, max 1.
  Claim: `HotGunUntil = now + 20`, effective tier `min(10, gun + 2)`, tiers 9-10 GOLDEN x1.5 instead; MaxHP ignores it;
  survives KO and gun swaps; `hotGuns += 1`, Announce.

## 8. Fight loop, players, money
- **Fight start** (`onRoundStart`): boss at `BossStart` (FLEX → ROAM), `fought` flags cleared, HP = MaxHP of the
  current fighting set (min 1 player assumed: `Rules.maxHP({bestDps of everyone entered})`).
- **Fighting set (§6.4):** left `Corner.Zone` at least once this fight AND not AFK (no hit and no move 45 s; 120 s →
  pivot to the Corner + `afk` event). Join/leave/AFK change → `Rules.maxHP`, `Rules.rescale` (keeps %, frozen < 10 %).
- **Live cash:** `Cash.add(h, dmg)` accumulates `dmg x Kit.boost(h)` (fractions kept); `Cash.flush()` at 4 Hz →
  `Currency.credit(h, floor, "Hit")`, `Score.add(h, dmgInt)`, stats. Clients show predicted "$" numbers instantly
  (`Rules.mult` on their own hits, merged every 0.15 s); the counter shows the authoritative `KitCoins`.
- **KO:** HP ≤ 0 → state KO, `Attacks.cancelAll`, pool = 0.25 x MaxHP split by damage share of PRESENT players; MVP
  (top damage, ties → earlier) +25 % of their share, Final Blow +50 % of theirs; each x `Kit.boost(h)` →
  `Currency.credit(h, n, "KO")`; stats `kos` (≥ 1 % damage), `mvps`, `finalBlows`; `MvpId`/`Mvp` (crown until the next
  KO); GameEvent `ko`; then `Rounds.endNow("ko")`. Results 8 s show `fightResult`; podium = Score ranking.
- **Timeout:** kit `timeout` → `retain` event ("THE CHAMP RETAINS!"), no pool, live cash kept.
- **Player KO'd (`KOs.ko(a, cause)`):** never kills the Humanoid: `Ragdoll.bonk(a, delay)`, `KOUntil = now +
  Rules.respawnDelay(n)`; immune; can't fire. At `KOUntil`: `Ragdoll.restore`, PivotTo a free `RespawnSpots` Part,
  `ProtectedUntil = now + 3` (ends on first accepted Shot), `respawn` event. All fighters KO'd → `everyoneDown`
  (boss FLEX 2 s), clock runs.
- **Reset / death:** a Humanoid death in a fight = KO'd with the same delay (no escape from suction or a tell: if it
  happens while pulled/in a tell area it is the same KO). CharacterAdded during `KOUntil` → hold anchored in the Corner
  until `KOUntil`. CharacterAdded always: `Ragdoll.prepare`, `Guns.giveTool`, collision group, kit `Shop.apply`.
- **Leave mid-fight:** actor removed, damage share dropped, rescale. **Join mid-fight:** spawn in the Corner, grace if a
  first session. **Solo:** crowd 0.7, delay 4 s. **Nobody fighting:** IDLE.
- **Monetization (M2, `Game/Monetization`; every grant returns `true`, adv. 14):**
  | Key | Kind | Config |
  |---|---|---|
  | `Vip` | pass 199 | `mult 1.5`, `items { "skin_gold_plated" }` (kit Tags shows VIP) |
  | `DoubleCash` | pass 349 | `mult 2` |
  | `PocketCash` / `BagCash` / `BinCash` / `CashVault` | product 29/99/249/599 | `amount = fn(h)`: `Rules.packAmount` = 8/30/90/200 min of E, min 1.5K/6K/18K/50K (kit quote snapshot 5 min; Daily Deal +50 %) |
  | `RingBell` | product 99 | `grant`: `Events.queueFever(h.name, 600)` (stacks) + Announce; true |
  | `BackInRing` | product 19 | `grant`: if KO'd, not used this fight, HP > 10 %, > 20 s left → respawn now in the Corner (normal 3 s protection, nothing else changes); else `ringCredit += 1` (saved; the KO card shows "BACK IN THE RING (1 owned)"); true |
  | `RookieBundle` | product 79 | `amount 15000, mult false`, no grant (adv. 15); Offers starter gives the boost + Rookie Gold skin |
  Pass `mult`s stack multiplicatively through `Kit.boost` (VIP + 2x = x3). Prompts only from a click (KO card, Store,
  booths, can't-afford after the player's own Buy). `Fight.busy(h)` = Playing AND not in the Corner AND not KO'd.

## 9. Character and edge cases
`Players.CharacterAutoLoads` on; the kit owns join/leave/loaded gating (reject actions until loaded). AFK → never the
target, area attacks still hit. Final Blow tie = first processed. Damage after HP 0 ignored. Boss KO releases BAGGED and
cancels pulls. A round error (pcall in `Game.tick`, 3 errors) → kit "error" → break; boss reset at the next start.
Every wait is a Clock deadline in a step function; nothing yields in gameplay code (adv. 10). `Game.Start` never
double-connects. AnalyticsService custom events at fight end: reason, seconds, n, kos per player (live tuning, adv. 12).

## 10. Test hooks (`Game.Test`; headless: tests require modules and call these; no server script runs)
```lua
Game.Test.boot(seed: number?)            -- World.Build() (or Blockout) + Game.Start({ manual = true, seed }) + Kit.Test.reset()
Game.Test.add(name: string, opts: { pos: Vector3?, owned: number?, gun: number?, cash: number? }?): Handle  -- fake + virtual actor
Game.Test.remove(h)   Game.Test.toFight(): boolean   Game.Test.run(seconds: number, dt: number?)
Game.Test.place(h, p: Vector3)   Game.Test.pos(h): Vector3   Game.Test.jump(h, secs: number)   Game.Test.afk(h, secs: number)
Game.Test.boss(): { state: string, attack: string?, hp: number, maxHP: number, pivot: CFrame, target: number?, combo: number }
Game.Test.setBoss(pivot: CFrame, state: string?)   Game.Test.setHP(frac: number)
Game.Test.attack(name: string, h: Handle?): { ko: { number }, ragdoll: { number }, bagged: { number } }  -- tell + impact now
Game.Test.hitboxes(t: number?): { { name: string, cf: CFrame, size: Vector3 } }   Game.Test.area(name: string): Rules.Area
Game.Test.shoot(h, box: string, opts: { t: number?, origin: Vector3?, pos: Vector3?, pellets: number?, tier: number? }?)
  : (ok: boolean, reason: string?, dmg: number?)   -- builds a valid Shot (or the given bad one) and runs the exact `Shot` path
Game.Test.fire(h, seconds: number, box: string?)   -- sustained valid fire at the gun's rate (bots use it)
Game.Test.buy(h, tier) / equip(h, tier)            -- exact remote paths     Game.Test.ko(h, cause: string?)
Game.Test.grant(h, key: string): string            -- Robux.processCore with a fresh PurchaseId
Game.Test.actor(h): Actor   Game.Test.events(h?): { { kind: string, data: any } }   Game.Test.stats(): Ctx.stats
Game.Test.bot(h, policy: "still" | "fair" | "shooter" | "novice")
Game.Test.simulateFight(names: { string }, seed: number, opts: { policy: string?, guns: { number }?, maxSeconds: number? }?)
  : { reason: "ko" | "timeout", seconds: number, maxHP: number,
      players: { [string]: { damage: number, cash: number, kod: number, ragdolls: number, uptime: number,
                             oneShotsSeen: number, oneShotsEscaped: number, mvp: boolean, fb: boolean } } }
```
**Bots (`Game/Bots`, virtual movers at 16 studs/s on the open ring, adv. 12):** `still` stands; `fair` reacts 0.35 s
after `StateAt` of a TELL, moves the shortest way out of `Rules.area`, jumps rings; `shooter` reaction 0.35-0.7 s
(seeded), keeps ~60 % uptime, hits weak spots 20 %, GASSED canister focus; `novice` + 25 % wrong-way dodges, no jumps.
Bots fire through `Game.Test.fire` (the real `Shot` validation). Sims at dt 0.25, ≤ 10 seeds per file, `--per-file --jobs 3`.
**M1 must-pass:** HP formula and rescale keep %; each `Shot` refusal reason (rate, tier, range, angle, LOS, Corner,
KO'd, stale t, no box, DPS cap) and acceptance per box and multiplier; Final Blow = first; KO pool sums to 25 % MaxHP
± rounding, MVP/FB bonuses; timeout pays no pool; Haymaker/Slam/Suction areas match `Models.Telegraph` geometry;
dodger grace (inside at impact only → no hit); Corner never hit; ragdoll immunity (no chains); one one-shot live and
≥ 2 s apart; tell ≥ Config; BAGGED at ≤ 5; KO'd → respawn after 4/5/6 s in the Corner with protection; reset = KO'd;
gun buy order/funds/equip, Tool holstered in the Corner; aggro picks the loudest, ≤ 1 switch / 3 s, skips grace/AFK;
`fair` escapes ≥ 95 % of one-shots, `still` is hit by 100 %; KO-rate bands (GDD §3) as a regression alarm;
`HudLayout.check(HudSlots)` empty; `BossRig` boxes enclose node bounds (QA + world-builder render).

## 11. Project file
`name "KnockOutTheVacuum"`; Workspace `StreamingEnabled false`; Lighting `Technology Future`; Players
`CharacterAutoLoads true, RespawnTime 2`; StarterPlayer `CharacterWalkSpeed 16, CharacterUseJumpPower true,
CharacterJumpPower 50` (2-stud ring, ~0.5 s airtime), `AutoJumpEnabled false`, `EnableMouseLockOption false`
(the client runs its own shoulder camera). Max 8 players is a place setting (`publish.py` / slot config: Producer).

## 12. M1 / M2 split (= GDD §17)
**M1 (Gate C):** Game init/KitConfig/Ctx/Assets/Actors/Ragdoll/Fight/KOs/Cash/Shots/Guns (tiers 1-3, buy/equip, Tool,
holster)/Boss (IDLE, ROAM, TELL, RECOVER, GASSED, KO, FLEX; aggro; Haymaker, Suction + BAGGED, Canvas Slam +
shockwave)/Bots; Rules, BossRig, Config, Motion; Kit Rounds, Score, Currency, Podium, NextGoal, Net, Announce; World
den + Ring + Corner + Rack + Telegraph; boss mesh + fallback; guns 1-3 mesh + fallback; client BossView, Gun (fire,
assist, tracers, predicted numbers), Body, HUD §12.4, GUNS panel, FIRE button, onboarding §13; AudioIds stub.
**M2 (4B):** guns 4-10 (Pump pellets, Straight Right crit 2.5, Bell Ringer arcs, Launcher projectile/splash, Flurry
spin-up/slow, Cannon), Hot Gun, Jab/Charge+SKID/Uppercut/Barrage/Guard, Second Wind, Stagger, skins/trails (kit Shop),
Boards, Daily, Milestones, Social, Invites, Heavy Bags (Stations), Robux/Offers/Monetization + booths, Ref, audio, polish.
**Build order with tests at each step:** (1) Rules + BossRig + Config pure tests; (2) Fight/HP + Shots validation via
`Game.Test.shoot`; (3) Boss ROAM/TELL/impact + KOs/respawn; (4) Suction/BAGGED + Slam shockwave; (5) Guns Tools +
Assets; (6) Cash/KO payout; (7) Bots + sims.

## 13. Open items
- **REQUEST for kit:** (K2, still open) leaderstat display names: "Coins" → "Cash", "Score" → "Damage". Until then the
  kit names show. **REQUEST for kit:** a `weapon` Shop kind (Tool items, in-order ladder); game layer §7 until then.
  `Results.addLines` (still open): `fightResult` is shown by the game's Results add-on meanwhile.
- **REQUEST for art-director:** `Theme.Guns` / style.md gun names and prices (Static Jab $500, Fizz Rattler, "Haymaker"
  shotgun, Ice Jab ...) don't match GDD §8 (Jab Revolver $2,000, Combo SMG, Knockdown Pump ...). Config/Content use the
  GDD; rename the Theme entries (and avoid "Haymaker" as a gun name: it's the boss's one-shot). Index by tier.
- **REQUEST for world-builder:** `Models.NozzleFallback` with the 14 node names; `BossRig.Boxes` extents checked
  against the generated mesh (render + QA test); `MeshIds.luau`.
- **DESIGN NOTE for game-designer:** suction trapezoid (§3.1); guns bought in order (§7).
