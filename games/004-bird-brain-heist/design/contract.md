# Tech contract v3: Don't Shoot the Pigeons! (game 004)

Owner: gameplay-engineer. Binding: `owner-notes.md` (current block), `redesign-v3.md`, `gdd.md` v3, `sheet.md`,
`style.md` (models, layout), `decisions.md`, `advice.md` #1 (its must-fixes are folded in below, marked **A1.n**).
Every number lives in `src/shared/Config.luau` (GDD §5-§9, §17 1:1), every string in `Content.luau`, every look in
`Theme.luau`. "§n" = GDD section. **M1** = core build (4A), **M2** = full build (4B). v1 (heist) is retired.

## 1. Reuse first
### 1.1 Kit v2 (configured only in `src/server/Game/KitConfig.luau`, from Config; pattern `scripts/kitdemo`)
| Kit | Use | M |
|---|---|---|
| `Rounds` | **1 kit round = 1 match.** `lobby 30 (incl. countdown 5; ready-up skips to it, §3.1), countdown 5, roundTime 900` (safety cap), `results 10, minPlayers 2, entry "auto", earlyEnd "none", lateJoin true, lateJoinUntil 150`. Every end goes through `Match.finish(reason)` → `Rounds.endNow(reason)`; reasons `survived`, `wipe`, `turretLeft`, `flockLeft`, `short`, `error` | M1 |
| `Lives` | **off** (1 hit = out; shields are game state) | - |
| `Score` | score = Crumbs earned this match, only via `Scoring.award`; `leaderstats { "Coins", "Wins" }`, label Coins → "Crumbs" (K2); live board; top `DSP_TopScore_v1` | M1 |
| `Currency` | `name "Crumbs", perPoint 1, minimum 0, winBonus 0, maxPerRound 1000`; `won` (K1) | M1 |
| `Podium` | `World.Lobby.PodiumAnchor` (barn balcony), top 3 match scores | M1 |
| `NextGoal` | kit defaults ("Beat your best", "Play again"); M2 adds shop/daily | M1 |
| `Net`, `RateLimit`, `Clock`, `Hooks`, `Announce` | every remote (§5); Announce "FINAL ROUND!", "FLOCK WIPED!", "THE TURRET FLED!" | M1 |
| `Rarity` | `Rarity.roll` for card rarity slots (§8); odds come from `Cards.odds` | M1 |
| `Shop` | §7.5: kinds bird/hat/trail/poof/turret/shell, `onEquip` = `Lobby.onEquip`, K6 pass items | B2 |
| `Robux`, `Offers`, `Events` | §7.6; ids 0 until `create_products.py`; `events` = FEVER only (no rotation) | B2 |
| `Boards`, `Daily`, `Milestones`, `Social`, `Invites` | GDD §14 tables; fed by `Kit.count` from `Scoring` | M2 |
| `Collection`, `Prestige`, `Stations` | off | - |
| UI | `HudLayout` (every always-on element is a slot), `RoundHud`, `Results`, `Leaderboard`, `Feedback`, `Feed` (M1); `Shop`, `Goals`, `Invite`, `Daily`, `BoardWall`, `Robux`, `Tags` (M2) | M1/M2 |
| `Kit.World.Lobby` | the barn-balcony lobby at (0, 30, 350) facing -Z; `include.EntryPad = false` | M1 |
| `lib/Sfx` | every sound by `AudioIds` name (0 = silent) | M1 |

### 1.2 Kit fixes = `REQUEST for kit` (done by gameplay-engineer in build step 1, each with a kitdemo test)
| # | Fix | Test |
|---|---|---|
| K1 | `cfg.currency.won(h, reason, entry) -> boolean?` decides the Winner line, `d.wins` and `Kit.count wins`. **The default `nil` path must equal today's `rank == 1 and score > 0` exactly** (A1.8). `qualifies` optional in the payout ctx; `you.won` is additive in the Results payload. `won` runs in the payout loop BEFORE `onRoundEnd` (Server/init.luau ~283 vs ~329), so 004 clears match state only in `onRoundEnd` | `150_kit_fixes` |
| K2 | `score.labels = { Coins = "Crumbs" }`: a key → label map; the IntValue is created with `Name = label` and `Handles.setStat` looks up the label (renaming alone would freeze the stat, Handles.luau:171). Plus leaderstat key `"Wins"` (from `d.wins`, refreshed at payout). 003's `{ "Coins", "Score" }` with no labels stays byte-identical | `150_kit_fixes` |
| K4 | `Rounds.shorten(s)`: cut the Lobby to `s` left (never longer; false outside the Lobby) | `150_kit_fixes` |
| K5 | `currency.boost(h) -> number`: a `Boost` payout line AFTER `Cap` (nil = byte-identical) | `150_kit_fixes` |
| K6 | Shop item `pass = key`: Robux-only (`buy` -> `"pass"`), owned via the Robux pass `items` | `150_kit_fixes` |
Verify: the **full** kitdemo suite, plus `check.sh` for 002, 003 and kitdemo.

### 1.3 Earlier games (adapted by path): 003 `Game/Assets`, `Ctx` + `KitConfig` split, `Actors`, `Bots`; 002 `client/App` pcall Start, `World/Sky`, `Scenery`,
HudLayout slots; 001 primitive style; 004 v1 `src/character` overrides, Guard ideas (A1 fixes).

## 2. File tree and owners (every file has exactly one owner)
| Path | Owner | Purpose |
|---|---|---|
| `default.project.json` | gameplay-engineer | Rojo map (§11) |
| `src/server/Main.server.luau` | gameplay-engineer | `require(script.Parent.Game).Start()` only |
| `src/server/Game/init.luau` | gameplay-engineer | wiring, Kit start, `tick` order, `Game.Test` (§10) |
| `src/server/Game/KitConfig.luau`, `Ctx.luau` | gameplay-engineer | Kit cfg; shared state, `Ctx.now/emit/emitAll/attr` |
| `src/server/Game/Assets.luau` | gameplay-engineer | mesh load + fallback (003) |
| `src/server/Game/Character.luau` | gameplay-engineer | StarterCharacter, dress Look, collision groups, CharacterAdded/Removing |
| `src/server/Game/Actors.luau`, `Guard.luau` | gameplay-engineer | pos/vel source (real root / fake body), 2 s buffer, `ownerLag`; distance-budget Guard (§4.3) |
| `src/server/Game/Match.luau` | gameplay-engineer | the phase machine inside the kit round (§3), roster, end rules, `finish` |
| `src/server/Game/Seat.luau` | gameplay-engineer | turret rotation pick (§6.1) |
| `src/server/Game/Pigeons.luau` | gameplay-engineer | states, nests, crossing, sweep, hit/shield/poof, Dash checks, abilities |
| `src/server/Game/Turret.luau` | gameplay-engineer | aim, fire, cooldown, volleys, Barrage, Radar, splat, AFK |
| `src/server/Game/Shells.luau` (remote `Snowballs`) | gameplay-engineer | projectile sim, hit tests, close calls, splash, batch replication (§6.3) |
| `src/server/Game/Draft.luau` | gameplay-engineer | offers, picks, auto-pick, apply derived stats, Reveal (§7) |
| `src/server/Game/Scoring.luau` | gameplay-engineer | every Crumb (§9), stats, `Kit.count`, match result |
| `src/server/Game/Bots.luau` | gameplay-engineer | headless bots + sims (the World is always built; no grey box) |
| `src/server/Game/Lobby.luau` | gameplay-engineer | ready-up, locked looks (§3.1, §7.5) |
| `src/server/Game/Ghosts.luau`, `Hazards.luau`, `Practice.luau` | gameplay-engineer | M2 |
| `src/character/Animate.client.luau`, `Health.server.luau` | gameplay-engineer | empty overrides (exist) |
| `src/shared/Config.luau`, `Rules.luau`, `Flight.luau`, `Cards.luau` | gameplay-engineer | numbers; PURE rules; PURE flight + Dash; PURE card data (§4, §7) |
| `src/client/Main.client.luau` | gameplay-engineer | thin: pcall `Control.Start()`, then `View.Start()`, then `UI.Start()` |
| `src/client/Control/*` (`init`, `Pilot`, `Aim`, `Cam`, `Input`, `Buttons`) | gameplay-engineer | flight controller, all cameras (pigeon, turret, spectate), input incl. **DASH** and turret aim/fire, FLAP/DASH/FIRE/ZOOM touch buttons (A1.7, Producer split) |
| `store/products.json` (M2) | gameplay-engineer | passes/products |
| `src/client/UI/*` | ui-engineer | HUD slots, Draft screen, Reveal/Recap banners, crosshair + cooldown ring, ability buttons 1-3 + STORM, chips, spectate bar, onboarding, Results |
| `src/client/View/*` | ui-engineer | PigeonView (poses, scale, invis, shields), TurretView (dome/eyes from attrs), SnowballView, PoopView, Fx (poof, dash streak for others, splat overlay), Snowfall |
| `src/shared/Content.luau` | game-designer | all text (card ids = §7 ids) |
| `src/shared/Theme.luau`, `ImageIds.luau` | art-director | looks / uploaded images (M2) |
| `src/shared/MeshIds.luau`, `src/shared/Models/*`, `assets/*` | world-builder | mesh ids; models (style list); generators |
| `src/server/World/*` | world-builder | `World.Build()` idempotent (§8), Sky, Lobby (kit) |
| `src/shared/AudioIds.luau`, `audio/*` | audio-composer | names → ids (M1 stub all 0) |
| `tests/*.luau` | qa-playtester | headless suite (§10) |

## 3. The match state machine (`Match`; inside the kit's Playing phase)
Kit Lobby (20 s, free-fly, Seat pick) → kit Playing = **10 x [Draft 10 → Reveal 3 → Countdown 3 → Crossing ≤ 30 →
Recap 4]** → kit Results 10. All deadlines are `Clock` times checked in `Match.step`; nothing yields.
| Phase | Enter | Leave when | On leave |
|---|---|---|---|
| `Draft` | `Draft.open(round)`: offers to every living pigeon + the turret (own `draft` event); pigeons in `nest` | `PhaseEndsAt` (10 s), or 1 s after everyone picked | auto-pick a random offered card for non-pickers (`autoPicked = true`) |
| `Reveal` | `reveal` to all: `{ turret = id, flock = { [id]: count } }` | 3 s | - |
| `Countdown` | refill per-round uses + shields (§7.3); siren | 3 s | `GateOpen = true`, `NestSafeUntil = now + 1` |
| `Crossing` | `CrossEndsAt = now + 30`, `SweepAt = CrossEndsAt - 10`; turret fire unlocked | no living pigeon outside the Goal, or `CrossEndsAt` (Sweep: everyone not `crossed` → poof, cause `sweep`) | `GateOpen = false`, turret fire locked, snowballs/poops cleared |
| `Recap` | `recap { crossed, poofed, round }`; survivors stay `crossed` | 4 s | wipe → `finish("wipe")`; round 10 → `finish("survived")`; else survivors → `Pigeons.toNest` (teleport), round + 1, `Draft` |
- **Kit hooks:** `onStart(handles)` → `Match.begin` (fewer than 2 present → `finish("short")`); `onEnter(h, late)` →
  `Match.join` (late: flies from the next Draft if that round ≤ 4, else `spectate`); `onEnd` → nothing;
  `isOut(h)` → state is `out`/`spectate`; `onRoundEnd` (kit hook) → `Match.clear()` (the ONLY place state is reset, K1).
- **Immediate ends (any phase):** turret leaves, or turret AFK (no aim *value* change for 15 s while ≥ 1 pigeon is
  outside a nest) → `finish("turretLeft")` (living pigeons +25 and a Win; AFK turret no finish +10). Last pigeon leaves
  → `finish("flockLeft")` (turret keeps pay, no wipe bonus, nobody wins). Last pigeon poofs mid-Crossing → Crossing
  ends → Recap → `finish("wipe")`. `Rounds.timeLeft() <= 1` → `finish("survived")` if any pigeon alive, else `wipe`.
- `Match.finish(reason)`: `Scoring.endLines(reason)` (finish +10, wipe +50, full flight +100, turretLeft +25), stats,
  then `Rounds.endNow(reason)`. Idempotent (a second call is ignored).
- **Joins (QA-01/02/09):** a join during a Draft with >= 3 s left flies this round (offer at once); later joins
  spectate (flying from the next Draft while round <= 4); never `free` over a live match (free box = `Field.LobbyMin`
  .. `FreeMax`). A leaver's offer is dropped (`Draft.drop`) so "all picked" still ends the Draft early.
- **Robustness:** `Game.tick` runs Actors → Guard → Match → Turret → Snowballs → Pigeons → Scoring flush, each in a
  pcall; an error counts `stats.errors`; 3 in one match → `finish("error")` (kit returns to lobby).

### 3.1 Between matches (`Game/Lobby`, gdd §14)
Results 10 → Lobby 30 (the last 5 = countdown). `Ready(on)` remote or touching `World.Lobby.ReadyPad` sets player
attr `Ready` (READY also re-queues a sitter); workspace `ReadyCount` / `QueuedCount`. All queued (>= 2) ready →
`Kit.Rounds.shorten(5)` + `allReady` event. Ready clears at match start; `Ready` mid-match → `"phase"`.

## 4. Pigeons, flight and DASH
### 4.1 Character (`Character`; client-owned physics, server-validated)
- `Game.Start` builds `StarterPlayer.StarterCharacter`: `HumanoidRootPart` (2.6³ invisible Block, the hitbox centre,
  CustomPhysicalProperties friction 0), `Humanoid` (JumpPower 0, `RequiresNeck = false`, `BreakJointsOnDeath =
  false`, NameDisplay Occluded), no limbs. `Look` = mesh clone (`ReplicatedStorage.Assets.Pigeon`) or
  `Models.Pigeon.fallback(skin)` (same node names; built-in primitive pigeon until it lands), Massless, no
  collide/query/touch; re-dressed when `Status_Pigeon` flips. Joints = Motor6Ds named by node and parented to it
  (`Body`: root → Body, feet at the root's bottom face; `Head/WingL/WingR/Tail`: Body → node at the pivots.json
  pivots): PigeonView poses them with `.Transform` (client-local).
- **One controller everywhere (A1.3):** pigeons always fly with `PlatformStand = true`, `LinearVelocity` +
  `AlignOrientation` on (lobby balcony, free-fly, match). "Grounded" = client raycast down (roofs too) → waddle.
  The Humanoid never walks. Client on CharacterAdded: `SetStateEnabled(false)` for FallingDown, Ragdoll, GettingUp,
  Climbing, Swimming, Seated. Server: `pcall(root.SetNetworkOwner, root, player)` after every un-anchor.
- Collision groups (guarded by `IsCollisionGroupRegistered`): `Pigeons` (no pigeon-pigeon), `Solid` (world, cover),
  `Look` (nothing). The turret's character: root anchored at `World.Tower.Cab`, Look hidden, role `turret`.
- **Reset / death** (Humanoid.Died, CharacterRemoving mid-match) = poof, no turret credit; CharacterAdded → re-dress
  and place by state (nest / spectate / lobby). Below Y -10 = poof (no credit).

### 4.2 `Shared/Flight` (pure; Pilot, bots and Guard use the same numbers; GDD §5 values)
```lua
export type Body = { pos: Vector3, vel: Vector3, heading: Vector3, grounded: boolean, dashT: number, dashDir: Vector3 }
export type Input = { move: Vector3, flap: boolean, flapPressed: boolean }    -- move: camera-relative world XZ, |move| <= 1
export type Mods = { maxH: number, climb: number, sink: number, accelH: number, dashMult: number, dashTime: number }
export type Zone = { kind: "free" | "sealed" | "pushOut" | "goal", center: Vector3, radius: number }
Flight.mods(d: { speedMult: number, climbMult: number, slowMult: number? }): Mods  -- 42 x speed, +30 x climb, -16, x2.5, 0.3 s
Flight.target(b: Body, i: Input, m: Mods, z: Zone, bounds: { min: Vector3, max: Vector3 }): Vector3
  -- steer (turn ≤ 360°/s), no-stick drift 10, flapPressed → vy = max(vy, 18), held → climb else sink; ceiling Y 110;
  -- soft field wall +30 inward; "sealed"/"goal" = soft sphere wall (stay inside); "pushOut" = +30 outward from center;
  -- while dashT > 0: flat (vy 0), |v| = maxH x dashMult along dashDir; then eases to maxH over 0.2 s
Flight.step(b: Body, i: Input, m: Mods, dt: number, z: Zone, bounds, groundY: number): Body   -- accel 80 h / 90 up / 45 down
Flight.dash(b: Body, i: Input, m: Mods): Body          -- dashT = m.dashTime, dashDir = move or heading (flat unit)
Flight.guardSpeed(m: Mods): number                     -- 3D cap used by Guard = sqrt(maxH² + climb²)
```
`Rules.dashUse(s: { charges: number, max: number, cooldown: number, nextAt: number }, now: number) -> (boolean, s)`:
charges refill one per `cooldown` (3.0 s, from dash start), sequentially. Client and server run the same function.

### 4.3 Client control (`Control/*`, gameplay-engineer)
- **Pilot:** each RenderStepped reads `b.pos = root.Position`, `b.vel = root.AssemblyLinearVelocity` (physics is the
  truth, never integrates its own pos), builds `Input`, calls `Flight.step`, feeds `vel` to `LinearVelocity`, faces
  `AlignOrientation` along heading (pitch ±25° from vy, bank ±30° from turn). Zone from `PigeonState` + `MatchPhase`
  (`nest` → sealed Start r 20; after `NestSafeUntil` → pushOut; `crossed` → goal). Rebinds on every CharacterAdded.
  Any error → plain hover (vy 0), never a frozen bird (A1 watch-out c). `GameEvent snap {pos}` → reset body (pos, vel 0).
  Exposes `Pilot.dashed: BindableEvent` (View plays the local streak/FOV kick instantly).
- **Input:** WASD/thumbstick (ControlModule `GetMoveVector`, camera-relative), FLAP = Space / ButtonA / FLAP button
  (hold tracked from the button's InputBegan to `UIS.InputEnded` of THAT InputObject, A1 step 2), DASH = Shift /
  double-tap a direction within 0.25 s / RB / DASH button; abilities 1/2/3 (E = 1) / X Y LB → `Input.ability(slot)`.
  Dash is predicted locally with `Rules.dashUse` from the replicated attrs, then fires `Dash(dir)`.
  Turret: mouse locked + LMB, drag on the right 3/4 + tap-to-shoot (< 0.2 s, < 12 px; dir = muzzle → camera-ray hit),
  RT/right stick (aim slowdown 40 % near pigeons), zoom RMB/LT/ZOOM (FOV 70 → 40). Sends `TurretAim` at a steady
  15 Hz while seated (A1.5); muzzle puff, recoil and FOOMP fire locally on click (A1.6) via `Input.fired` event.
- **Cam:** pigeon 14 behind, 5 up, 12° down, FOV 75, 0.25 s heading lag, right-drag orbit recentres 1.5 s, FOV +8
  dash kick; turret 6 up / 10 behind `World.Tower.Pivot`, client-predicted aim, pitch -60..+80; spectate (◀ ▶).
- **Buttons** (touch-only devices): FLAP/DASH (pigeon), FIRE/ZOOM (turret), bound with `HudLayout.bind(btn,
  "FlapBtn"|"DashBtn"|"FireBtn"|"ZoomBtn", UI.HudSlots.slots, UI.HudSlots.opts)`. `Input.ability(slot)` only fires
  `Input.abilityRequested`; UI/Abilities sends PigeonAbility / TurretAbility. **Aim** (turret): mouse lock / drag /
  tap-to-shoot / pad, 15 Hz `TurretAim`, `Aim.fired`. **Cam.spectate(±1)** cycles the watched pigeon.
  TurretYaw/TurretPitch = world degrees (`CFrame.fromOrientation(rad(pitch), rad(yaw), 0)`); event ids = UserIds.

### 4.4 States and checks (`Pigeons`, `Guard`)
Player attr `PigeonState`: `free` (lobby / waiting, no threat) · `nest` (sealed in Start) · `fly` · `crossed` ·
`out` (poofed: root anchored at `World.Spectate`, Look hidden, spectate cam) · `spectate` (late joiner) · `turret`.
- **Nest seal:** in `nest` the server snaps a root farther than r 22 + 6 from the Start centre (after the teleport
  grace). **Goal:** in Crossing, a `fly` root within r 22 + 2 of the Goal centre → `crossed` (§9 points, `CrossedRound`).
- **Start safety:** pigeons inside the Start dome can't be hit and the dome stops snowballs until `NestSafeUntil`;
  after it, the client pushes out at 30 studs/s and the Start dome no longer blocks.
- **Guard (A1.2), 10 Hz, real players only, ENFORCED** (`Config.Guard.Enforce = true`, QA-06; a flag in the last
  `SuspectSecs` 3 s voids a Goal entry; server shoves add budget via `Guard.allow`): token bucket per
  player: `budget += guardSpeed(mods) x 1.5 x dt`, capped at 2 s of travel; spend the buffered displacement; a valid
  `Dash` adds `105 x speedMult x 0.35`. Violation = budget < 0 on **2 consecutive checks** → `stats.guard += 1`
  (+ snap only when Enforce). Every snap (Guard, seal, bounds, Recap teleport) = `PivotTo` + own `GameEvent snap {pos}`.
  After any server teleport, Guard skips until the root is within 10 of the target or 1.5 s passed. Outside `Bounds`
  + 25 → snap inside (always).

## 5. Remotes (Kit `Net`, created by the server in `ReplicatedStorage.Remotes`; inbound need a loaded player)
| Name | Dir | Args | Rate | Server validation |
|---|---|---|---|---|
| `TurretAim` | C→S unreliable | `dir vec3`, `assist bool` | 20/s, burst 24 | sender is the turret; `|dir|` 0.98..1.02; writes `TurretYaw/TurretPitch` (≤ 15 Hz, quantized 0.5°); AFK compares values |
| `TurretFire` | C→S event | `dir vec3` | 6/s, burst 6 | turret; `MatchPhase == "Crossing"`; `now >= TurretReadyAt - 0.05`; unit dir; not during Storm (storm fires itself) |
| `TurretAbility` | C→S event | `id enum {Barrage, EmpPulse, MegaShell, Lockdown}` | 2/s, burst 2 | turret owns it, uses left, Crossing |
| `Dash` | C→S event | `dir vec3` (flat; zero = heading) | 4/s, burst 4 | pigeon in `free`/`fly`/`crossed` (never `nest`/Countdown); `Rules.dashUse` with 0.15 s tolerance; ok → charge spent, `DashAt` attr, Guard budget, `stats.dashes`; else logged |
| `PigeonAbility` | C→S event | `id enum {PoopBomb, Invisibility, ShowOff, Blink, MindSwap, DiscoPigeon, FlockShield}`, `dir vec3?` (Blink steer; default velocity) | 3/s, burst 3 | `fly`, Crossing, uses left; Poop: within 120 of `Tower.Pivot` + LOS vs `Solid` |
| `Ready` | C→S event | `on bool` | 3/s, burst 4 | kit Lobby/Countdown only (§3.1) |
| `DraftPick` | C→S event | `id` | 2/s, burst 3 | `MatchPhase == "Draft"`, id in this player's offer, not picked yet |
| `Snowballs` | S→C out (reliable) | `spawns { {id, o, d, speed, r, t0} }`, `ends { {id, p, kind} }` | ≤ 1/Heartbeat, non-empty only | kind `pigeon` / `shield` / `wall` / `dome` / `expire` |
| `GameEvent` | S→C out | `kind str, data table?` | - | §5.1 |
**No remote carries a position, hit, crossing or Crumb value**; the server detects all of them from its own state.

### 5.1 GameEvent kinds (own = to one player; all = everyone)
own: `snap {pos}`, `knock {dir}` (client adds +8-stud shove impulse; the root is client-owned), `draft {round, endsAt,
offer {ids}, stacks}`, `picked {id, auto}`, `points {n, key, pos?}`, `hint {id}`, `welcome {first}`, `youTurret`,
`closeCall`, `splatYou` · all: `phase {name, round, endsAt}`, `reveal {turret, flock}`, `recap {round, crossed, poofed}`,
`poof {id, pos, cause}`, `pop {id, pos}`, `crossed {id, first}`, `poopDrop {id, from, t0, eta}`, `splat {by}`,
`radar`, `sweep`, `finalRound`, `matchEnd {reason, side, mvp, turret {name, poofs, pops}}`.
B2 own: `welcome {first}`, `knock {dir, dist?, kind?}` (boing/wind), `slowed`, `netted`, `emped {untilT}`, `dashRefund`,
`nestEgg {n}`, `hotStreak`, `ricochet`, `equipNext` · all: `lucky`, `mirror`, `boing`, `bodyguard {id, saved}`,
`dance`, `showOff {id, n}`, `blink {from, to}`, `mindSwap`, `disco`, `flockShield`, `net`, `bounty`, `emp`, `mega`,
`lockdown {untilT}`, `allReady`, `breadRain {name, secs}`. Points keys beyond Config.Points: `showOff`, `bounty`.

## 6. Turret and paint shells (code identifiers keep `Snowballs`/`SnowballView`; players only ever see "shell")
### 6.1 Seat (`Seat`, pure core `Rules.pickTurret`)
At kit Lobby (and on every join/leave while in Lobby): candidates = queued, present, not flagged AFK last match.
Order: fewest turret turns (server memory by UserId, survives rejoin) → longest since last turn → random; never the
same player twice in a row if anyone else is eligible. `TurretNext` workspace attr (UserId; 0 = waiting) + own
`youTurret`. At `onStart`: re-pick if the pick left; set `TurretPlayer`, `Role`, turns += 1.

### 6.2 `Turret` (one server object; workspace attrs replicate it)
- Fire: on a valid `TurretFire(dir)` → volley of `Shots` snowballs `Rules.volley(dir, n, 6°)` (a flat V), origin
  `Pivot + dir x Config.Turret.Barrel` (7), `TurretReadyAt = now + Cooldown`. Barrage: `StormUntil = now + secs`,
  auto-fires along the last `TurretAim` dir every 0.25 s (no click spam). Radar Ping (if owned): `RadarPingAt` every
  `RadarEvery` s during Crossing + `radar` event. Splatted (`TurretSplatUntil`) = view smear only; fire still works.
- Fire is locked outside Crossing ("LOADING..."). Turret stats are the derived upgrade values (§7.3).

### 6.3 `Snowballs` (server-owned, client-drawn)
- `Snowballs.spawn(o, d, opts { speed, r, splash, volley: number }) -> id`; life = `Config.Shell.Range / speed`
  (range 300). Stepped every Heartbeat (and at the sim dt): segment `p(tPrev) → p(tNow)`, first contact of:
  (a) every hittable pigeon (`fly`; not invulnerable; not inside a safe Start dome) as a sphere at
  **`Rules.lagPos(pos, vel, ownerLag)` = pos + vel x clamp(ownerLag, 0, 0.15)** (A1.4; `ownerLag` from
  `player:GetNetworkPing()`, halved if `Config.Hit.PingIsRTT`; fakes 0), radius `Rules.hitRadius(scale, r, assist)`
  = 2.2 x scale + r + 0.5 (+0.75 when the last `TurretAim.assist` was true) via `Rules.segSphere`;
  (b) nest domes as math spheres (Goal always, Start until `NestSafeUntil`); (c) one `workspace:Raycast` vs
  `World.Solid`; (d) `Bounds` exit / expiry. Splash (r > 0): every hittable pigeon within `splash` of the end point.
- Hit → `Pigeons.hit(h, { by = turret, volley })`: shields > 0 → shield −1, `InvulnUntil = now + 0.5`, `knock`, pop
  points; else Second Chance → respawn in Start + 2 s bubble; else **poof** (`out`). Two hits in one step: first pops,
  second poofs (order = contact fraction). Close call: per snowball the min distance to each `fly` pigeon it did not
  hit; ≤ 6 at its end → +1 (max 5/round). Volley with 2+ pigeon hits (or Storm hits within 0.3 s) → MULTI-HIT +5.
- Clients (`View/SnowballView`, ui-engineer): draw from the muzzle and ease the time offset to the true
  `GetServerTimeNow() - t0` over 0.15 s (A1.6); `ends` places the puff. Poop Bomb: server-timed homing lob
  (`eta = dist / 80`, lands if LOS held at launch) → `TurretSplatUntil = max(cur, now + 1.5)`, +3, `splat`.

## 7. Cards and upgrades as data (`Shared/Cards`, pure; `Game/Draft` applies them server-side)
### 7.1 Definitions (ids = Content keys; M1 rows marked; values Config → `Cards.Defs`)
```lua
export type Def = { id: string, side: "pigeon" | "turret", rarity: 1 | 2 | 3 | 4, max: number, m: number,  -- m: 1 = M1, 2 = M2
                    kind: "passive" | "ability" | "perMatch" }
```
| Pigeon id | R | max | Effect per stack (derived field) |
|---|---|---|---|
| `SpeedFeathers` | C | 5 | `speedMult` +0.12 (Dash scales) |
| `FeatherShield` | C | 3 | `shieldsPerRound` +1 (small-flock free ones count) |
| `PoopBomb` | C | 3 | `poopUses` +1 (ability) |
| `DashPlus` | R | 5 | `dashMax` +1 up to 3, then `dashCooldown` −0.5 (to 1.5) |
| `SmallerBird` | R | 3 | `scale` x0.8 (floor 0.5): hitbox and Look |
| `Invisibility` | E | 3 | ability 1/round, `invisSecs` 5 + 2 per extra |
| `SecondChance` | L | 2 | `secondChances` +1 per match |
| Turret id | R | max | Effect per stack |
| `FasterReload` | C | 6 | `cooldown` −0.2 (floor 0.8) |
| `BiggerShells` | C | 4 | `radius` +0.375 (cap 3.0) |
| `FasterShot` | C | 4 | `speed` +30 (cap 270) |
| `SplashShot` | R | 4 | `splash` 5, +1.5 per extra (cap 9.5) |
| `RadarPing` | R | 3 | `radarEvery` 6, −1.5 per extra (floor 3) |
| `DoubleShot` | E | 3 | `shots` +1 (cap 4) |
| `Barrage` | L | 3 | `stormSecs` 3, +1 per extra (cap 5), 1 use/round |
M2 rows (BiggerFlap, DecoyPigeon, FlockUp, SmokeCloud, MindSwap; Piercing, Homing, NetShot, FreezeField) are added to
the same table with `m = 2` and their fields; `Cards.pool(side, milestone)` filters by `m`.

### 7.2 Roll and stacking (pure)
```lua
Cards.odds(side, s: number, flock: number): { number }    -- 60/28/10/2 + s x (-2, +1, +0.7, +0.3); M2 rows 5+: E/L x0.75 / x0.5
Cards.offer(rng: Random, side, stacks: { [string]: number }, s: number, flock: number, n: number, milestone: number): { string }
  -- n distinct ids: each slot `Rarity.roll`s a tier, picks a random eligible id (stack < max, not already offered);
  -- none in that tier → next lower tier, then higher; fewer than n eligible overall → shorter offer (0 = skip draft)
Cards.canPick(id, stacks): boolean    Cards.add(stacks, id): stacks    Cards.offerSize(side, alive): number  -- pigeon 4 if alive 1
Cards.derive(side, stacks, flock): Derived    -- all §7.1 fields from base + stacks; M2: turret effect x1.25/x1.5 at 5+/10+
Cards.catchUp(alive): number   -- survivor catch-up shields per round by the ALIVE count at each Draft (2/1/1/1, 5+ = 0)
```
`s` = rounds this pigeon has crossed (pigeons) or `round - 1` (turret). `flock` = pigeons at match start.

### 7.3 Applying (`Draft`, server-side only)
Stacks live in server memory per match (`Draft.stacks[h]`). After every pick: `Cards.derive` → player attrs
(`SpeedMult`, `ClimbMult`, `Scale`, `DashMax`, `DashCooldown`, `ShieldsMax`, `PoopMax`, `InvisSecs`,
`SecondChances`, `Cards` = JSON stacks) or workspace attrs for the turret (`TurretCooldown`, `BallRadius`,
`BallSpeed`, `Splash`, `Shots`, `RadarEvery`, `StormSecs`, `TurretCards` JSON). At each Countdown: `Shields =
ShieldsMax`, `PoopLeft = PoopMax`, `InvisLeft = 1 if owned`, `StormLeft = 1 if owned`. Every system reads only these
derived values; no system knows card ids (except Draft and the ability remote enums).

### 7.4 B2 cards (cards.md rev 4; numbers `Config.Cards.Pigeon/Turret`; `m = 2`; Later = `m = 3`, never offered)
At most `MaxAbilities` 3 distinct ability cards per side (`Cards.eligible`). Hit order in `Pigeons.hit`: Mirror
(splat 2 s, no damage) → Lucky (luck roll) → own shield → Bodyguard (nearest holder in reach pays a shield) →
Second Chance → poof (+Bounty, Hot Streak). After a pop: Shield Breaker `SlowUntil`, Boing! `knock` toward the Goal.
Flight (client + bots + Guard) = `Flight.live(attrs)`: SpeedMult x HeadStart (GateAt..+n s) x `FlockBoost` (server,
5 Hz) x Jammer (flat r of the tower) x Slow; `Sink` (Glide Master), `Hover`, `NetUntil`; `EmpUntil` refuses Dash, a
Dash tears a net. Abilities: per round (Poop, Invis, ShowOff, Blink, EMP, Mega, Barrage) refill at the Countdown; per
match (MindSwap → `WobbleUntil` ±6° on every shot, Disco → `DiscoUntil` confetti shots, FlockShield +1 shield all,
Lockdown → `LockdownUntil`: Goal doesn't count, client pushes out). Shells: `pierce`, `bounces` (Ricochet),
`homing` (re-segment 0.15 s), `flak` (end kind `flak`), `wind`, `paint` (`PaintedUntil`), `net` (every 3rd volley),
`confetti`, `mega`; a continuation spawn carries `from = oldId` (View swaps it, no end puff). Opening Salvo at the
gate, Hot Streak on poofs, Nest Egg on first across. UI attrs: pigeon `Abilities` "Id,Id", `AbLeft_/AbMax_/AbUntil_<Id>`,
`HeadStart, Sink, Hover, QuietWings, FlockUp, Luck, Mirror, DanceUntil, SlowUntil, NetUntil, EmpUntil, PaintedUntil`;
turret player the same generic attrs; workspace `ZoomFov, WarnRadius, Tracers, JammerRadius, BountyId, BountyCrumbs,
GateAt, SalvoLeft, MegaArmed, WobbleUntil, DiscoUntil, LockdownUntil`.

### 7.5 Shops and looks (`Config.Shop`, Kit Shop; names `Content.Items`, tile colours `Models.Looks`)
54 items, 6 kinds, starters CityPigeon/FeatherStreak/FeatherPoof/Sentry/PaintShell; pass items (K6) Phoenix,
RoboPigeon, Peacock (ExoticFlock), VipBeret (VIP), ChromeSentry, GlitterBomb (GoldArsenal). Looks lock per match:
player attrs `Bird, Hat, Trail, Poof` (relocked every lobby tick, at match start and after the match); workspace
`TurretSkin, ShellSkin` at match start. `Character.dress` builds `Models.Pigeon.build({ skin = Bird, hat = Hat })`;
`Models.Turret.reskin(model, skin)` if present. Mid-match equips wait (`equipNext`).

### 7.6 Robux (`Config.Robux` keys = `store/products.json`, ids 0)
Passes VIP (x1.25, VipBeret), DoubleCrumbs (x2), ExoticFlock, GoldArsenal; products CrumbsS/M/L (750/3,500/12,000),
BreadRain (`Events.queueFever(name, 600)`, x2 server), RookieFlock (starter: 2,000 + Parrot + PilotCap + 30 min x2).
Offers: starter 24 h, Daily Deal CrumbsM/L +50 %, can't-afford packs S/M/L, `busy` = Draft or flying/turret.
Multipliers reach Crumbs through K5 (`currency.boost = Kit.boost`). Nothing touches cards, odds, shields or the seat.

## 8. World anchors (`World.Build()` → `workspace.World`, idempotent; world-builder; Blockout mirrors them)
Field X -130..130, Z -290..290, ground Y 0, ceiling Y 110. **Start nest (0, 0, +260), Goal nest (0, 0, -260)**
(style.md orientation; GDD §10 lists the signs the other way round: game-designer to sync §10).
| Path | Kind | Notes | M |
|---|---|---|---|
| `World.Solid` | Folder | EVERY collidable world part (ground, cover, fences, tower shaft/base; NOT the turret dome) | M1 |
| `World.Bounds` | Part (invisible, no collide/query/touch) | Size 260 x 110 x 580, centre (0, 55, 0) | M1 |
| `World.Nests.Start`, `World.Nests.Goal` | Part (invisible Ball, Size 44) | dome centre at ground level; radius = Size.X/2 | M1 |
| `World.Nests.Start.Spawns` | Folder of 20 Parts | spawn points inside the dome (≥ 5 apart, y 4-8) for nest teleports | M1 |
| `World.Nests.Start.Gate` | Model | the gate wall; client drops it on `GateOpen` | M1 |
| `World.Tower.Pivot` | Part (invisible) | dome centre (style: y 40); snowball origin = Pivot + dir x 7; poop target sphere r 7 | M1 |
| `World.Tower.Cab` | Part (invisible) | sealed spot for the turret player's root | M1 |
| `World.Tower.Turret` | Model | `MeshIds.Turret` nodes (assets/turret/out/pivots.json): `Base` static, `Ring` yaw, `Head` welded to Ring, `Radar` spins, `Mount` pitch, `Barrel` welded to Mount (recoil +Z); code parts `StatusLight` (Head), `SightLens` (Mount), `Muzzle` (Barrel tip); same names in the fallback; TurretView poses it | M1 |
| `World.Spectate` | Part (invisible) | hidden spot for `out`/`spectate` roots | M1 |
| `World.Lobby` (kit, (0, 30, 350)), `.Spawn`, `.PodiumAnchor`, `.Balcony`, `.ReadyPad` (any depth) | kit | lobby free-fly; NEXT TURRET board; touch = READY | M1 |
| `World.Hazards`, `World.Practice` | Folders | searchlight/wind/shuffle points; practice rings + dummy | M2 |
GDD's "muzzle Y 36" syncs to the Pivot anchor (the anchor wins; tests read it). Models: names exact per style.md.

## 9. Scoring and replicated state
`Scoring.award(h, key, n?)` → `Score.add` + own `points` event; keys = `Config.Points` (GDD §9 1:1): `poof 10, pop 2,
multi 5, wipe 50, cross 5 x R, first 5, closeCall 1 (≤ 5/round), splat 3, fullFlight 100, finish 10, turretFled 25`.
Saved `data.game.stats = { crossings, fullFlights, turretPoofs, turretWipes, matches, dashes, splats }` (+ `Kit.count`).
K1 `won`: `survived` → pigeons with `CrossedRound == 10`; `wipe` → the turret; `turretLeft` → living pigeons;
else nobody. Finish +10 skips AFK (M1 proxy: a pigeon poofed by the Sweep, or the AFK turret).
**workspace:** kit `KitPhase/KitTimeLeft/KitPhaseEndsAt/KitRound/KitWaiting`; game `MatchPhase` ("" | Draft | Reveal
| Countdown | Crossing | Recap), `MatchRound`, `PhaseEndsAt`, `CrossEndsAt`, `SweepAt`, `GateOpen`, `NestSafeUntil`,
`FlockStart`, `FlockAlive`, `FlockCrossed`, `TurretNext`, `TurretPlayer`, `TurretYaw`, `TurretPitch`, `TurretReadyAt`,
`TurretSplatUntil`, `StormUntil`, `RadarPingAt`, §7.3 turret stats. **Player (public):** `Role`, `PigeonState`,
`Shields`, `InvulnUntil`, `SecondChances`, `CrossedRound`, `DashCharges`, `DashNextAt`, `DashAt`, `InvisUntil`,
`PoopLeft`, `InvisLeft`, §7.3 pigeon stats. Private data (owned items, stats, hints) via kit State only.
Accepted risk: `InvisUntil` is public (the turret's client could ignore it); M1 accepts, the server still hit-tests.

## 10. Test hooks (`Game.Test`; headless: tests require modules and call these; no server script runs)
```lua
Game.Test.boot(seed: number?)            -- World.Build() (Blockout if World missing) + Game.Start({ manual = true, seed })
                                         -- + Kit.Test.reset(); fallbacks only; fake Clock
Game.Test.add(name, opts: { pos: Vector3? }?): Handle    remove(h)    run(seconds, dt: number?)    events(h?): { any }
Game.Test.startMatch(turret: Handle?): boolean           -- skip the kit lobby; forced or Seat pick
Game.Test.skip(): string                 -- jump to the next MatchPhase, returns it
Game.Test.match(): { phase: string, round: number, endsAt: number, alive: number, crossed: number, ended: string? }
Game.Test.place(h, pos, vel: Vector3?)   pos(h): Vector3    fly(h, input: Flight.Input, seconds)
Game.Test.state(h): { state: string, shields: number, invulnUntil: number, secondChances: number, crossedRound: number,
    stacks: { [string]: number }, derived: Cards.Derived, dash: { charges: number, nextAt: number }, score: number }
Game.Test.offer(h): { string }    pick(h, id): (boolean, string?)       -- exact `DraftPick` path
Game.Test.give(h, id, n: number?)                                       -- add stacks + re-derive
Game.Test.dash(h, dir): (boolean, string?)    ability(h, id): (boolean, string?)        -- exact remote paths
Game.Test.aim(h, dir, assist: boolean?): boolean    fire(h, dir): (boolean, string?)     -- exact remote paths
Game.Test.shoot(origin, dir, opts?): number    hit(h)    poof(h, cause: string?)
Game.Test.turret(): { player: number?, readyAt: number, derived: Cards.Derived, splatUntil: number, stormUntil: number }
Game.Test.seat(): number?                                               -- Seat pick now (UserId or nil)
Game.Test.guard(h, displacement: Vector3, dt: number): number           -- feed Guard; returns budget
Game.Test.bot(h, policy: "still" | "straight" | "route" | "even")    aimer(on: boolean, opts?)
Game.Test.simulateMatch(names: { string }, seed: number, opts: { policy: string?, turret: ("aimer" | "none")?,
    maxSeconds: number?, dt: number? }?): { reason: string, rounds: number, seconds: number, side: string,
    pigeons: { [string]: { score: number, crossed: number, outRound: number?, cards: { string } } },
    turret: { shots: number, hits: number, poofs: number, pops: number, cards: { string } } }
Game.Test.stats(): { guard: number, snaps: number, errors: number, dashes: number }
```
**Bots** (`Game/Bots`, virtual bodies via `Flight.step`, seeded): `straight` (centre line, y 20), `route` (lane +
cover hops, no dash), `even` (route + 50 % turn/dash 0.25 s after a shot within 120); turret `aimer` (150 ms
reaction, 80 % lead, ±1.5° noise, nearest exposed pigeon, real `TurretFire` path). Sims dt 0.25, ≤ 10 seeds per file.
**M1 must-pass:** Flight numbers (ground → y 40 < 2 s; glide −16; cap 42 x mult; drift 10; ceiling; edge; sealed and
goal spheres; push-out); Dash (31.5 ± 2 studs, flat, cooldown 3.0, charges, refused in nest/Countdown); dashUse;
phase timings 10/3/3/30/4 and early ends (all picked +1 s, all crossed); Sweep poofs at 0; wipe/survived/turretLeft/
flockLeft/short reasons + payouts + K1 wins; late join ≤ R4 only; Seat order + never twice; TurretFire refusals
(not turret, not Crossing, early, non-unit, NaN); lag-forwarded hit vs a juke (behind-pass misses); shields, invuln,
Second Chance, poof; domes stop snowballs; close call cap; multi-hit; Cards (odds sum 100 every s, offers distinct,
caps never exceeded, derive values, small-flock stacks, 4-card lone offer); Guard: a 2x-speed mover flags, a 300 ms
burst-replicated normal flight doesn't; `HudLayout.check` empty; one no-softlock `simulateMatch` per flock 1 / 3.
Band sims (wipe 40-50 %, duel 25-33 %) run after the first playable upload (A1 cut list).

## 11. Project file (`default.project.json`)
Name `DontShootThePigeons`; `src/shared` → `ReplicatedStorage.Shared`, `../../lib` → `ReplicatedStorage.Lib`,
`src/server` → `ServerScriptService.Server`, `src/client` → `StarterPlayerScripts.Client`, `src/character` →
`StarterCharacterScripts`; Lighting Future; StreamingEnabled false; `CharacterAutoLoads`, `RespawnTime 2`;
StarterPlayer `LoadCharacterAppearance false`, `CharacterJumpPower 0` (FLAP replaces jump; the phone check confirms
the default Jump button is gone), `AutoJumpEnabled false`, `EnableMouseLockOption false`. MaxPlayers 20 (slot).

## 12. Build B2 (rev 4; done 2026-12-15, Saved v21)
Kit K4-K6 (kitdemo 98/98) → lobby (§3.1) → shop + looks (§7.5) → Robux (§7.6) → 35 B2 cards (§7.4) → QA round 1
fixes (QA-01/02/04/05/06/09/10). Tests: `07_engineer_cards`, `13_engineer_lobby_shop`; sims at dt 0.1 with the
intercept aimer. **M1 gate fixes (v31):** bots step pigeons first then the turret and dodge shells aimed within 25 studs;
bots pick usable cards; shells hit-test swept (relative motion vs the pigeon's tick move) and spawn advanced by the
turret's lag (<= 0.1 s); missed-pass distances in `stats.near` (MaxLag decision at the playtest); `Rules.intercept
(pivot, p, v, speed)` shared with the phone auto-lead; bands = 16 paired seeds per cell (tests 17-20) + `roundLog`.

## 13. Notes and design issues
- GDD §10 nest Z signs and "muzzle Y 36" vs style.md: the §8 anchors win (game-designer: sync §10 and sheet).
- Barrage auto-fires along the aim every 0.25 s instead of needing clicks (same rate as written; phone-friendly).
- Pigeon AFK has no input remote in M1 (A1 cut): "AFK" = poofed by the Sweep. Good enough for finish +10 and the seat skip.
- The lobby uses the same flight controller (no Humanoid walking anywhere): it removes the walk/fly switch A1.3
  warns about and gives the lone waiting player free-fly for free.
