# Tech contract: Escape the Vacuum Champ (game 003)

Owner: gameplay-engineer. Binding inputs: `gdd.md` (rev 1), `sheet.md`, `style.md` (models, coordinates), `owner-notes.md`.
Every number lives in `src/shared/Config.luau` (mirrors GDD §15 1:1); every string in `Content.luau`; every look in
`Theme.luau`. Section numbers "§n" are GDD sections. **M1** = core playtest (Phase 4A), **M2** = full build (Phase 4B).

## 1. Reuse first
### 1.1 Kit v2 modules (configured in `src/server/Game/KitConfig.luau`, values from Config; pattern: `scripts/kitdemo`)
| Kit | Use | M |
|---|---|---|
| `Rounds` | `lobby 20, countdown 5, roundTime 180, results 12, minPlayers 1, entry "auto", earlyEnd "allOut", lateJoin true, lateJoinUntil 120` | M1 |
| `Rounds.endNow("teamWin")` | **Supported as-is**: `endNow(reason)` stores any string, `onEnd` and `hooks.onRoundEnd(ranking, reason)` and the Results payload all carry `"teamWin"`. No kit change needed (kit-requests #1 closed). | M1 |
| `Lives` | `perRound 2`, `loseOnDeath false`. Lost only via `Lives.lose(h, "bin:"..binId)` (dedup id). Extra Life pass: `Lives.add(h, 1)` in `onEnter` only if the UserId isn't in the per-round `extraLifeGiven` set (a rejoin must not stack; adv. 16) (M2). | M1 |
| `Score` | `leaderstats { "Coins", "Score", "Lives" }`, top = best round score (`VC_Top_v1`, 10). See kit request K2 for "Popcorn"/"Wins". | M1 |
| `Currency` | `name "Popcorn", perPoint 0.5, minimum 0, winBonus 0, maxPerRound 400` (minimum + multipliers are game-side, §1.4) | M1 |
| `Podium` | anchor `PodiumAnchor` of the Locker Room (`Kit.World.Lobby.PodiumSpots`) | M1 |
| `Kit.World.Lobby` | the Locker Room shell + anchors, themed by `Theme` | M1 |
| `Net` | all game remotes (§4) via `cfg.remotes` | M1 |
| `Announce` | "GLOVE ARMED!", "KNOCKDOWN!", "%s bought a POPCORN PARTY!" | M1 / M2 |
| `Shop` | `Config.Shop.items` (8 skins, 5 trails, 4 abilities), `abilityNeedsRound true`, `onAbility = Abilities.use`, `onEquip = Cosmetics.apply` | M2 |
| `Collection` | Champ Cards tiers 55/30/12/3 (`dupeCoins 40`) + Titles as items in tier `Title` with `odds 0` (never rolled; `Collection.grant` only), `slots 1` | M2 |
| `Daily` | 7-day streak (day 7 grant = 1 card via game hook) + 3 challenges from §12.5 fed by `Kit.count` | M2 |
| `Social` | `percentPerFriend 10, cap 30` | M2 |
| `NextGoal` | sources: next title, next card tier, cheapest affordable shop item | M2 |
| `Robux` | passes `Vip, ExtraLife, DoublePopcorn, ChampPack`; products `PopcornHandful/Bucket/Tub/Vault` (`amount`), `StarterBundle` (`amount 3000, mult false`, **no grant**: a grant overrides amount; Day One title in `Hooks.on("Purchase")`), `SelfEject`, `PopcornParty` (`grant` fns that **always return true**, §1.6); ids 0 until `create_products.py` (owner go-ahead). Passes set **no** kit `mult` (GDD multipliers are additive, §1.4). | M2 |
| `Offers` | `starter = { product "StarterBundle", window 86400, boostSecs 1800, boostMult 2, items { "skin_rookie_robe" } }` (boost + Rookie Robe; the boost counts down while in game, not only in a round: REQUEST for game-designer to match GDD §14.3 / Content), `deal = { order { "PopcornBucket","PopcornTub","PopcornVault" }, bonus 0.5 }`, `afford = { packs = 4 packs, delay 0.5, every 60, declineCooldown 300, firstSession 120, busy = in a round }` | M2 |
| `Milestones` | GOALS board: tracks game stats `fightW` (1,5,10,25..), `slips`, `rescues`, `knockdowns`, `teamWins` (lifetime `Kit.count`); never the kit's `wins` (= round top scorer); Popcorn rewards ([USER] Goals board) | M2 |
| `Boards` | extra all-time boards: `FightWins` (`fightW`, max), `TeamWins` (`teamWins`, max); Daily challenges also count game stats only on the BoardWall | M2 |
| `Invites` | kitdemo values, `actStat "rounds"` | M2 |
| not used | `Prestige` (no rebirth in a round game), `Stations` (AFK training doesn't fit a chase; GDD has none), `Events` (Fight Night modifiers fill that role) | - |
| UI | `HudLayout` (every always-on element is a slot, §1.3), `RoundHud`, `Results`, `Shop`, `Collection`, `Leaderboard`, `BoardWall`, `Feedback`, `Feed`, `Tags` (title + record chip), `Tooltip`, `Robux`, `Goals`, `Invite`, `Daily`, `Client` | M1 core / M2 rest |
| `Kit.World.Booth` | Pass Stand + Popcorn Stand (`Booth.stand`), starter kiosk (`Booth.sign`) | M2 |
| `lib/Sfx` | all sound by `AudioIds` name (0 = silent) | M1 |
### 1.2 Catalog elements reused / adapted
002 `src/server/World/Sky.luau` → `World/Sky.luau` (presets Base, Bell2, Bell3, LightsOut) · 001 `src/shared/Models/Ghosts.luau`
(scale-aware pose setters, Role attrs) → `Models/Nozzle.luau` · 001 `src/shared/Models/Pickups.luau` → `Models/Popcorn.luau` ·
001 `src/server/Game/Potions.luau` → pattern for `Sizes`, `Shove` · 001 `src/shared/Sim/Bot.luau` → `Game/Bots.luau` ·
002 `src/server/Game/Ctx.luau` + `KitConfig.luau` → same split · 001 `src/client/Table/TouchControls.luau` → mobile buttons.
### 1.3 HUD slots (`src/client/HudSlots.luau`, checked by `HudLayout.check` in QA)
TC `RoundCard` (bell + timer) · TR `Knockdowns` · TL `Lives` + `SizeBadge` (row) · L `TeamStrip` · R `NoseMeter` ·
BC `BinTimer` (group `binned`) · BR `ActionBtn`, `ShoveBtn` (row), `AbilityBtn` (row, M2) (group `free`) ·
BR `SteerLeft`, `SteerRight`, `EjectBtn` (group `binned`, exclusive with `free`) · BL `StoreBtn`, `Coins` (lobby group) ·
TC `ModifierCard` (lobby group, M2) · TL `StarterCard` (lobby, M2). Stamps/toasts are transient (Feed), not slots.
### 1.4 Game-side payout (no kit change for M1)
`onRoundEnd`: per entered handle, `extra = Scoring.payoutExtra(h, kitTotal, score)` → lines
`Minimum` (top up to 15 only if score >= 10), `Boost` (`kitTotal + minimum` x (`Scoring.mult(h)` - 1), where
`mult = (1 + 0.5 VIP + 1.0 Double) x (2 if Offers.boostMult(h) > 1)`); `Currency.credit(h, sum, "RoundBonus")`
and `GameEvent("payoutExtra", lines)` so the Results card appends them. Friends % stays in the kit payout.
### 1.5 Robux grants (adv. 14-17)
- Every `grant` returns **true** (false = NotProcessedYet = endless retries on a paid receipt). The grant is the only
  real gate: the kit `RobuxBuy` action can prompt any product from anywhere.
- `SelfEject` grant: valid (binned, not used this round, no knockdown in progress, > 3 s left) → eject now; else
  (incl. a 2nd receipt in one round) → `data.game.ejectCredit += 1` (saved). The bin EJECT button spends a credit
  first ("EJECT (1 owned)") via `EjectUse`, the prompt only when credit = 0.
- `PopcornParty` grant: if a party is already set for next round, queue it for the round after (`partyQueue` count).
- Results headline from `reason` (`teamWin` / `allOut` / `timeout`), never from the kit's `winner`.
### 1.6 Kit requests (detail in `design/kit-requests.md`)
K1 `teamWin`: supported (Results UI needs `Content.Kit.Reasons.teamWin`). K2 `REQUEST for kit:` leaderstat display
name "Popcorn" + custom stats ("Wins"). K3 `REQUEST for kit:` Currency `minScore` + `mult(h)` lines (would replace §1.4).

## 2. File tree and owners
| Path | Owner | Purpose |
|---|---|---|
| `default.project.json` | gameplay-engineer | Rojo map; Lighting.Technology Future; WalkSpeed 16 |
| `src/server/Main.server.luau` | gameplay-engineer | `require(Game).Start()` only |
| `src/server/Game/init.luau` | gameplay-engineer | wiring, Kit start, round hooks, tick order, `Game.Test` |
| `src/server/Game/KitConfig.luau` | gameplay-engineer | the `Kit.Start` cfg |
| `src/server/Game/Ctx.luau` | gameplay-engineer | shared state: bell, rng, clock, nozzle ref, world refs |
| `src/server/Game/Actors.luau` | gameplay-engineer | per-player round state + position abstraction (real HRP or virtual for fakes/bots) |
| `src/server/Game/Bells.luau` | gameplay-engineer | bell schedule, shrink, player-count scaling, lighting preset calls |
| `src/server/Game/Sizes.luau` | gameplay-engineer | `BaseHeight` measure + `ScaleTo` to target heights |
| `src/server/Game/Ragdoll.luau` | gameplay-engineer | socket pre-build, ragdoll/knock/shove/pull attributes + timers; virtual moves for fakes |
| `src/server/Game/Nozzle/init.luau` | gameplay-engineer | brain: state machine, targeting, attack choice, combos |
| `src/server/Game/Nozzle/Nav.luau` | gameplay-engineer | node graph, reachability, steering casts, unstick |
| `src/server/Game/Nozzle/Attacks.luau` | gameplay-engineer | tells, hit resolution, Slip tracking, suction |
| `src/server/Game/Bin.luau` | gameplay-engineer | capture, bin slots, steer, latch rescue, clutch, emptying |
| `src/server/Game/Gloves.luau` | gameplay-engineer | cranks, armed zones, knockdowns, lure credit, team win |
| `src/server/Game/Popcorn.luau` | gameplay-engineer | piles, kernels, belly, EAT (M2), golden kernel (M2) |
| `src/server/Game/Sniff.luau` | gameplay-engineer | anti-camp meter + SNIFF requests |
| `src/server/Game/Shove.luau` | gameplay-engineer | shove rule |
| `src/server/Game/Doors.luau` | gameplay-engineer | gap volumes: Door Unlocked, "in gap" queries |
| `src/server/Game/Scoring.luau` | gameplay-engineer | every score event, caps, payout extras, stats, `Kit.count`, tips |
| `src/server/Game/Bots.luau` | gameplay-engineer | headless bot policies for fakes |
| `src/server/Game/Progress.luau` (M2) | gameplay-engineer | Fight Record, titles, tutorial flags, cards, saved stats |
| `src/server/Game/Bunnies.luau` (M2) | gameplay-engineer | Dust Bunny mode + pings |
| `src/server/Game/Modifiers.luau` (M2) | gameplay-engineer | Fight Night modifier pick + parameter swaps |
| `src/server/Game/Abilities.luau` (M2) | gameplay-engineer | Sprint Burst / Quick Crank / Big Shove / Light Snack |
| `src/server/Game/Cosmetics.luau` (M2) | gameplay-engineer | equip skins (Models.Skin) and trails on characters |
| `src/server/Game/Monetization.luau` (M2) | gameplay-engineer | Self-Eject, Popcorn Party, Extra Life, starter grant hooks |
| `src/server/Game/TitleShot.luau` (stretch) | gameplay-engineer | player-driven Nozzle |
| `src/shared/Config.luau` | gameplay-engineer | every number (§15), shop/collection/robux tables |
| `src/shared/Rules.luau` | gameplay-engineer | PURE rules shared by server, client and tests (§3.1) |
| `src/shared/Content.luau` | game-designer | all text (exists) |
| `src/shared/Theme.luau`, `ImageIds.luau` | art-director | look tokens (exist) |
| `src/shared/AudioIds.luau` | audio-composer | sound ids (0 = silent); M1 ships a stub with every name = 0 |
| `src/shared/Models/init.luau`, `Models/*.luau` | world-builder | pure model builders (§6.2) |
| `src/server/World/init.luau` | world-builder | `World.Build(): Model` idempotent (returns `workspace.World`) |
| `src/server/World/Den.luau`, `LockerRoom.luau`, `TrophyRoom.luau`, `Nav.luau`, `Sky.luau` | world-builder | den, lobby, hall, nav nodes, lighting presets |
| `src/client/Main.client.luau` + `src/client/*` | ui-engineer | HUD, controls, NozzleView, Fx, tips, panels, `Body.luau` (applies Ragdoll/Knock/Shove/Pull to the own character, adv. 1), bin-slot pivots |
| `src/shared/Motion.luau` | gameplay-engineer | PURE client math (pose timing from TellEndsAt, smoothing, pull/shove velocity add, bin slots); headless-tested |
| `tests/*.luau` | qa-playtester | headless real-server tests |
| `store/products.json`, `store/products/*.png` | gameplay-engineer / art-director (icons) | create_products spec |

## 3. Module APIs (server; `Handle` = Kit handle)
### 3.1 `Shared/Rules` (pure)
```lua
export type Size = "Normal" | "Small" | "Tiny"
Rules.sizeScale(s: Size): number                       -- 1.0 / 0.6 / 0.35
Rules.shrink(s: Size): Size   Rules.grow(s: Size): Size
Rules.scaling(nPlayers: number): { hunt: number, suction: number, gassedAdd: number, crank: number, binTime: number }
Rules.inCone(origin: CFrame, p: Vector3, reach: number, deg: number): boolean   -- flat XZ
Rules.inLane(origin: CFrame, p: Vector3, len: number, width: number): boolean
Rules.suctionRange(s: Size, scale): number   Rules.pullSpeed(s: Size): number
Rules.pickAttack(ctx: { bell: number, dist: number, ragdolledInRange: boolean, inSweep: number,
                        laneClear: boolean, near30: number, opener: boolean, stormReady: boolean, rng: Random }): string
Rules.actionContext(ctx: { nearLatch: boolean, binCount: number, nearCrank: boolean, crankable: boolean,
                           bellyFull: boolean, size: Size, inGap: boolean }): "rescue" | "crank" | "eat" | nil
Rules.payoutExtra(score: number, kitTotal: number, mult: number): { { key: string, amount: number } }
Rules.canGrowAt(inGap: boolean, size: Size): boolean
```
### 3.2 `Game` (init)
```lua
Game.Start(opts: { manual: boolean?, seed: number? }?)  -- idempotent; World.Build(), Kit.Start / Kit.Test.start(manual),
    -- Net handlers. Gameplay code never calls task.wait / task.delay (getup, stepped ScaleTo, HOP, tips = Clock checks in
    -- step functions); collision groups guarded with IsCollisionGroupRegistered (adv. 10).
Game.tick(dt: number, elapsed: number)   -- onRoundTick; fixed order: Bells -> Actors -> Nozzle -> Attacks -> Bin
    -- -> Gloves -> Popcorn -> Sniff -> Doors -> Scoring.flush. Each system call is pcall-wrapped; 3 errors in a
    -- round -> Rounds.endNow("error") (kit returns to lobby).
Game.Test: see §8
```
### 3.3 Systems
```lua
-- Actors
export type Actor = { h: Handle, size: Size, binned: boolean, binId: string?, binEndsAt: number?,
  ragdollUntil: number, protectedUntil: number, belly: number, bunny: boolean, virtual: Vector3?,
  vel: Vector3, lastMoveAt: number }
Actors.get(h): Actor?   Actors.all(): { Actor }   Actors.free(): { Actor }  -- in round, not binned/bunny
Actors.pos(a: Actor): Vector3?          -- HRP position, or `virtual` for fakes/bots
Actors.setPos(a, p: Vector3)            -- PivotTo for real chars, virtual for fakes
Actors.isFree(a): boolean  Actors.isProtected(a): boolean  Actors.protect(a, secs)
Actors.spawnInDen(a, late: boolean)     -- DenSpawn + jitter, current bell size, 3 s protection
Actors.toLobby(a)                       -- after the round / bunny-out of Results
-- Sizes
Sizes.measure(char: Model): number      -- at scale 1: Head top to lowest leg/foot bottom, skip Accessories -> attr BaseHeight
Sizes.apply(a: Actor, target: Size | "Bin", secs: number?)  -- ScaleTo(height/BaseHeight), heights Config.Heights
                                        -- { Normal 5, Small 3, Tiny 1.75, Bin 1.5 }; secs > 0 = stepped in Sizes.step (Clock)
-- Bells
Bells.current(): number   Bells.scaling(): Rules.Scaling   Bells.onBell(fn(n: number))
Bells.force(n: number)    -- tests: jump to bell n (runs shrink + BELL state)
-- Ragdoll
Ragdoll.prepare(char: Model)            -- CharacterAdded: one disabled BallSocket per Motor6D (R6 + R15),
                                        -- Humanoid.RequiresNeck=false, BreakJointsOnDeath=false. Never takes ownership.
Ragdoll.bonk(a: Actor, secs: number, knock: Vector3)   -- motors off, sockets on, attrs Ragdoll (until) + Knock;
                                        -- the owning client does ChangeState(Physics)+ApplyImpulse, GettingUp at the end
Ragdoll.shove(a: Actor, v: Vector3, secs: number)       -- attr Shove (velocity) + ShoveEnds; client adds per frame
Ragdoll.pull(a: Actor, toward: Vector3, speed: number, secs: number)  -- attrs Pull/PullSpeed/PullEnds; client adds
Ragdoll.step(dt)   Ragdoll.cancelPull(a)   Ragdoll.isDown(a): boolean  -- server timers are the rule (Clock only)
-- fakes/bots: the server moves `virtual` with the same knock/shove/pull math (Shared/Motion)
-- Nozzle (brain)
export type NState = "PATROL" | "HUNT" | "WINDUP" | "ATTACK" | "GASSED" | "SNIFF" | "BELL" | "KNOCKED_DOWN" | "FLEX" | "HOP"
Nozzle.spawn()   Nozzle.reset()   Nozzle.state(): NState   Nozzle.cf(): CFrame   Nozzle.target(): Handle?
Nozzle.step(dt: number)   Nozzle.setState(s: NState, secs: number?)
Nozzle.knockDown()   Nozzle.flex()   Nozzle.bell()   Nozzle.requestSniff(at: Vector3, h: Handle)
Nozzle.speedMult(): number   -- bell speed x scaling x bin weight x rage x modifier
-- Nav
Nav.load(folder: Folder)   -- nodes + links from World anchors, precomputes all-pairs next-hop (<= 60 nodes)
Nav.route(from: Vector3, to: Vector3, mode: "patrol" | "hunt"): { Vector3 }
Nav.reachable(p: Vector3): boolean   -- not in a gap volume AND a node within 14 studs has a clear cast to p
Nav.steer(cf: CFrame, goal: Vector3, speed: number, dt: number): (CFrame, boolean)   -- returns blocked flag
Nav.nearestNode(p: Vector3, toward: Vector3?, minLinks: number?): Vector3   Nav.inBounds(p: Vector3): boolean
Nav.stuckCount(): number
-- Attacks
Attacks.begin(name: string, target: Handle?)   -- WINDUP with the tell; resolves at tell end
Attacks.resolve(name: string): { hit: { Handle }, slipped: { Handle } }
Attacks.suctionStep(dt)    Attacks.cancelAll()
-- Bin
Bin.capture(a: Actor): boolean   Bin.count(): number   Bin.occupants(): { Actor }
Bin.steer(h, dir: number)        -- -1 / 0 / 1, summed, cap 40 deg/s
Bin.tryRescue(h): (boolean, string?)  -- reasons "far" | "notFree" | "empty" | "down" | "cooldown"
Bin.openAll(cause: "rescue" | "knockdown", by: Handle?)   Bin.eject(a)   -- bells never open the bin (§16)
Bin.step(dt)   -- timers, empty -> Lives.lose(h, "bin:"..binId) -> respawn or OUT
Bin.slotCFrame(i: number): CFrame   -- from Nozzle cf + Theme.Nozzle bin geometry (display scale 0.3)
-- Gloves
Gloves.setActive(ids: { number })   -- M1 { 1 }, M2 { 1, 2, 3 }
Gloves.crank(h, on: boolean)        Gloves.progress(id): number   Gloves.state(id): "idle" | "armed" | "dented"
Gloves.step(dt)                     -- crank progress/decay, zone checks against Nozzle root
Gloves.knockdowns(): number         -- attribute; reaching Config.KnockdownsToWin -> Scoring team win -> Rounds.endNow("teamWin")
-- Popcorn / Sniff / Shove / Doors / Scoring
Popcorn.step(dt)  Popcorn.take(h, spotId: string): boolean  Popcorn.eat(h): (boolean, string?)  Popcorn.live(): { string }
Sniff.step(dt)    Sniff.meter(h): number   -- 0..1; >= 1 -> Nozzle.requestSniff
Shove.try(h): (boolean, string?)           -- "cooldown" | "early" | "none" | "notFree"
Doors.step()      Doors.inGap(p: Vector3): string?   -- gap id
Scoring.add(h, key: string, pts: number?)  -- named events (§12.1), caps (Slip 20), sends GameEvent "pop"
Scoring.teamWin()  Scoring.roundEnd(ranking, reason)  Scoring.stats(h): { [string]: number }
Scoring.mult(h): number   Scoring.tip(h, id: string)  -- once per account (M1: per session; M2: saved)
```

## 4. Remotes (Kit `Net`, in `ReplicatedStorage.Remotes`; all inbound need a loaded player)
| Name | Dir | Args | Rate | Server validation |
|---|---|---|---|---|
| `Action` | C→S | `down: bool` | 10/s, burst 15 | in round, free, not OUT, not ragdolled; context chosen SERVER-side by `Rules.actionContext` from server positions: rescue (latch ≤ 7 studs, hold 0.3 s), crank (≤ 6 studs of a crank point, glove idle, size gate ok), eat (M2). `down=false` stops cranking |
| `Shove` | C→S | none | 2/s, burst 3 | `Shove.try`: free, not OUT, cooldown 12 s, not first 10 s, target in 6-stud front cone, unprotected → `Ragdoll.shove` |
| `Steer` | C→S | `{ t="int", min=-1, max=1 }` | 10/s, burst 20 | binned only; latest value kept, reset on release |
| `Ping` (M2) | C→S | `id` (crank/pile id) | 1/s, burst 2 | Dust Bunny, 10 s cd, id exists |
| `EjectUse` (M2) | C→S | none | 1/s | binned, not used this round, no knockdown, > 3 s left: credit > 0 → spend + eject; else `Robux.prompt(h,"SelfEject")` (the grant re-checks, §1.5) |
| `Drive` (stretch) | C→S | `move: vec3`, `attack: {t="enum", values={...,""}}` | 20/s | the Title Shot driver only; attacks obey the same cooldowns |
| `GameEvent` | S→C | `kind: string, data: table?` | - | kinds: `pop` {key, pts}, `stamp` {id}, `tip` {id}, `slip`, `binned`, `freed` {by, clutch}, `emptied`, `shrink` {size}, `bell` {n}, `knockdown` {n, lurer}, `armed` {glove}, `teamWin`, `payoutExtra` {lines}, `sniff` {at} |
Ability (M2) uses the kit's `UseAbility` action; purchases use the kit's `RobuxBuy` action and booth prompts.
Real-player shove/knock targets are resolved on the server only; no client-supplied positions or ids for hits.

## 5. Replicated state
**workspace attributes:** `Bell` (0 lobby, 1-3), `BellEndsAt` (server time), `Knockdowns`, `KnockdownsToWin`,
`Modifier` (M2), `NextModifier` (M2) + kit `KitPhase`, `KitTimeLeft`, `KitPhaseEndsAt`, `KitRound`.
**`workspace.World.Den.NozzleRoot`** (invisible anchored Part 12 x 14 x 30 at build scale 0.5, CanCollide/CanQuery/
CanTouch false; moved by the server CFrame every Heartbeat): `State` (NState), `Attack` (string), `TellEndsAt`,
`Gauge`, `GaugeMax`, (the server sets `Attack` and `TellEndsAt` BEFORE `State`, and writes an attribute only when its value changes; clients time tells from `TellEndsAt - GetServerTimeNow()`, adv. 7) `TargetId` (UserId), `Rage` (bool), `BinCount`, `BinFull`, `Scale` (0.5; Heavyweight 0.7),
`Bell3` (bool). Clients render the visual Nozzle (`Models.Nozzle`) following this root with smoothing + poses.
**Gloves** `World.Den.Gloves.Glove<i>`: `State` ("idle" | "armed" | "dented"), `Progress` (0-1), `Gate` ("" | "Small" | "Tiny").
**Popcorn** `World.Den.PopcornSpots.Spot<i>`: `Live` (bool), `Gate`. Piles are server-built from `Models.PopcornPile`.
**Player attributes (public: other players' HUD strip needs them):** `Size`, `BaseHeight`, `Binned`, `BinSlot` (int), `BinEndsAt`, `Out`, `Ragdoll`
(until, server time), `ProtectedUntil`, `Bunny` (M2), `Record` ("12-3", M2), `Title` (M2).
**Player attributes (own client reads; harmless if seen):** `Pull` (Vector3 target) / `PullSpeed` / `PullEnds`, `Knock` (Vector3 impulse), `Shove` / `ShoveEnds`,
`Nose` (0-1), `Belly` (M2), `ShoveReadyAt`, `EjectUsed` (M2). Per-player saved data (stats, owned) goes through the kit State only.

## 6. World anchors and models
### 6.1 Anchors (`World.Build()` returns `workspace.World`; exact names; coordinates from style.md, den origin = den floor centre)
| Path | Kind | Where / notes | M |
|---|---|---|---|
| `World.Lobby` | Kit Lobby model | anchors `Spawn`, `ShopStand`, `CollectionStand`, `EntryPad`, `BoardWall.BoardFace`, `PodiumAnchor` | M1 |
| `World.Lobby.ModifierScreen` | Part + SurfaceGui | modifier card screen | M2 |
| `World.Lobby.PassStand`, `PopcornStand`, `StarterKiosk` | Booth models | `KitPass`/`KitProduct` prompts | M2 |
| `World.Lobby.ChampStatue` | Model | `Models.Nozzle({ scale = 1 })` posed FLEX + plinth + NeonSign | M1 |
| `World.Den` | Model | den far from the lobby: den origin at `Config.DenOrigin` (0, 0, 400) | M1 |
| `World.Den.DenSpawn` | Part (invisible) | den (60, 0, -10), LookVector west | M1 |
| `World.Den.NozzleStart` | Part (invisible) | (-60, 0, 5), facing east | M1 |
| `World.Den.NozzleRoot` | Part | created by the world, owned by Game after build | M1 |
| `World.Den.Bounds` | Part (invisible, CanCollide false) | the den interior box incl. hall + Trophy Room; OOB reset | M1 |
| `World.Den.Nav` | Folder of Parts `N01..Nnn` | open floor only, ≥ 7 studs from walls/furniture; attr `Links` ("N02,N07"); attr `Patrol` (int order for the patrol loop); 30-50 nodes; covers rug, loops round sofa/armchairs/ottoman, fireplace, memorabilia wall, hall | M1 |
| `World.Den.Gloves.Glove<i>` | Model | `Spring` (Models.SpringGlove), `Zone` (Part 12 x 0.2 x 12, the strike zone top), `Crank` (Models.Crank) with Part `CrankPoint`; attr `Gate`. Glove1: zone (-10, 0, 27), glove (-10, 0, 37), crank (14, 0, 46) | M1 (1), M2 (2, 3) |
| `World.Den.Gaps.<id>` | Parts (invisible, CanCollide false) | volumes for `ArmchairA`, `ArmchairB`, `Sofa` (M1), `PetFlap`, `MouseHole`, `TrophyRoom` (M2); attr `MaxSize` | M1/M2 |
| `World.Den.PopcornSpots.Spot01..10` | Parts (invisible) | style.md list; attr `Gate` ("" / "Small" / "Tiny") | M1 |
| `World.Den.Solid` | Folder | all furniture + walls the Nozzle must collide with (collision group `DenSolid`); his steering spherecasts this folder only | M1 |
Collision groups (server sets in `Game.Start`): `DenSolid`, `Players`, `Binned` (collides with nothing).
Gap geometry rule (style.md): every gap ≤ 8 wide or ≤ 3.6 clearance; every Nozzle lane ≥ 14 wide.
### 6.2 Models (`src/shared/Models`, world-builder; names exactly)
`Models.Nozzle(opts: { scale: number? }?): Model` (PrimaryPart `Root`; groups Body, Head, FaceCues, ArmUpper/Lower,
Wand, WheelL/R, Hatch; part `FloorHead`, `DustBin`, `BinHatch`, `LedStrip`, `HandleBar`) with pure setters
`Models.NozzleRig.SetPose(m, pose: string, t: number)` (poses: Crawl, Gallop, RearUp, Jab, Haymaker, Uppercut,
Suction, Sweep, Sniff, Gassed, KnockedDown, Flex, Victory), `SetTell(m, kind: "white"|"red"|"orange"|"blue"|nil)`,
`SetGauge(m, n, max)`, `SetHatch(m, open: boolean)`, `SetBell3(m, on)`, and the pure geometry
`Models.NozzleRig.Geometry(scale)` → `{ floorHead: CFrame, latch: CFrame, bin: { center: CFrame, radius, length } }`
(root-relative; the server uses it for suction origin, latch distance and bin slots, so client and server agree).
Also: `BinLatch`, `SpringGlove` (+ `SetArmed`, `Fire`, `SetDented`), `StrikeZone` (+ `SetState`), `Crank(height)` (+ `SetProgress`),
`PopcornPile`, `PopcornBucket`, `Window`, `Rug`, `Armchair`, `Sofa`, `Fireplace`, `TvCabinet`, `Ottoman`, `FloorLamp`,
`GapSign(size)`, `RingRopes(w)`, `LockerBank(n)` (M1); `PosterFrame`, `Trophy`, `MountedGloves`, `HatchDoor`, `MouseHole`,
`TrophyCase`, `DustBunny`, `GoldenKernel`, `SideTable`, `Bookshelf`, `Plant`, `Skin(id)` (M2). Den shell and Trophy Room are `World` assemblies.

## 7. K.O. Nozzle AI (cheap, can't get stuck)
**Body model:** the server Nozzle is ONE invisible anchored part (`NozzleRoot`), moved kinematically on the floor
plane (y = den floor). No Humanoid, no physics, no network ownership. Visual = client model (smooth, free for the server).
**Tick budget:** one CFrame write per Heartbeat; brain at 10 Hz; targeting LOS rays at 4 Hz (≤ 8, filter `DenSolid`);
hit tests only at impact; ~60 casts/s total (< 0.5 ms/frame). **No PathfindingService** (adv. 4a): live play runs the
same graph code the tests run.
**Movement:** (1) **direct steer** when the goal is reachable by a clear cast; (2) else the hand-placed node graph
(`Nav`, all-pairs next-hop precomputed at load, ≤ 60 nodes): nearest visible node → next-hop toward the node nearest
the goal. PATROL walks the `Patrol` loop, skipping nodes inside armed zones; HUNT ignores zones (the lure).
**Steering casts (adv. 5):** body ~9.2 W x 16.3 L, floor head 9.4 ahead of the pivot. Spherecast from
`pivot + LookVector*1.25` at y = floor + 4.6, radius 4.5, look-ahead `4 + speed*dt` (covers the head, no tunnelling at
dt 0.25), against `DenSolid` only (it excludes floor, rug, baseboards, zone pads, popcorn). On a hit, slide along the
surface tangent; blocked twice in a row → `blocked`. After any HOP or snap, `GetPartBoundsInRadius(r 4.5)` vs
`DenSolid` (spherecasts ignore parts they start inside) → re-snap to a node if overlapping. Turn 240°/s (WINDUP 90°/s).
**Reachability (adv. 4b):** `Nav.reachable(p)`. HUNT re-picks the nearest *reachable* free target; none → **PROWL**:
go to the node nearest the target and face it (SNIFF covers campers). Bell 3 skips LOS for picking, not reachability.
**Stuck recovery (layered):** (a) `stuck` counts only when the goal is reachable and > 4 studs away and he moved
< 2 studs in 3 s (adv. 4c) → **HOP**: 1 s comedic arc to `Nav.nearestNode(pos, toward, minLinks = 1)`, a node at least
1 link from the current nearest node (adv. 4d); (b) 3 hops in 15 s → re-pick target + PATROL; (c) out of `Bounds`,
NaN, or inside a gap volume → snap to the nearest node at once; (d) any brain error → pcall, HUNT, count.
`Nav.stuckCount()` feeds the QA band (§2 "< 1 per round").
**Never in gaps:** gaps are ≤ 8 wide or ≤ 3.6 high (his cast is r 4.5 at y 4.6), the graph has no gap nodes, and (c)
guarantees it. SNIFF stops at the gap mouth (nearest face of the gap volume − 5 studs).
**State machine:** GDD §5.1 + HOP + PROWL. Clock timers only; every state has a failsafe max (→ HUNT): WINDUP 1.2 s,
ATTACK 2.5 s, SNIFF 4 s, HOP 1.2 s, PROWL 6 s, BELL 3 s, KNOCKED_DOWN 5 s.
**Hits (adv. 6):** each actor keeps a 0.6 s position ring buffer (sampled every tick). **Hit** = inside the area at
impact AND at impact − 0.1 (the grace favours the dodger). **Slip** = inside at impact − 0.3 and not hit. Punches and
suction also need a clear ray from the glove / floor head to the target's root through `DenSolid` (no hits or pulls
through the sofa); only SNIFF ignores walls. Hits call `Ragdoll.bonk` with knockback x size multiplier.
**Suction/bin:** cone from `Geometry.floorHead` (range `Rules.suctionRange` x scaling, 50°); for 2.0 s each victim
gets `Ragdoll.pull` toward the floor head (ragdolled x1.5); the server checks distance every tick: ≤ 3 studs →
`Bin.capture`.
**Binned avatars (adv. 3):** at capture the server sets collision group `Binned`, `Sizes.apply(a, "Bin")`, anchors
the HRP, PivotTo's it **once** to the slot, and sets `BinSlot`. Every client PivotTo's binned characters each
RenderStepped into `Geometry.bin` slot `BinSlot` of **its own smoothed** Nozzle (tumble = slow local rotation). The
server writes the character again only at release: unanchor, `Sizes.apply(current size)`, PivotTo behind him
(root − LookVector x 10, clamped to a reachable node), 3 s protection. Fakes: no character, server tracks the slot.
**Bin weight / steer:** speed x (1 − 0.05 n), BIN FULL at 4+ = x0.75; steer adds yaw drift Σ dir x 20°/s, cap 40°/s.
**Latch:** server distance from the rescuer to `Geometry.latch` (world) ≤ 7; he turns to anyone within 10 studs
behind him unless GASSED/WINDUP/ATTACK.

## 8. Test hooks (`Game.Test`; headless: tests call these themselves, no server script runs)
```lua
Game.Test.boot(seed: number?)                 -- World.Build() + Game.Start({ manual = true, seed }) + Kit.Test.reset(); never double-connects signals
Game.Test.add(name: string, opts: { pos: Vector3?, size: Size? }?): Handle   -- Kit fake + virtual actor
Game.Test.remove(h)                           -- leave path (mid-round)
Game.Test.toRound(): boolean                  -- Kit.Test.toPhase("Playing"); actors placed at DenSpawn
Game.Test.run(seconds: number, dt: number?)   -- Kit.Test.run (fake clock, bots move)
Game.Test.place(h, pos: Vector3)              Game.Test.pos(h): Vector3
Game.Test.bell(n: number)                     -- Bells.force
Game.Test.nozzle(): { state: string, pos: Vector3, target: number?, gauge: number, hops: number, stuck: number }
Game.Test.setNozzle(pos: Vector3, state: string?)
Game.Test.attack(name: string, h: Handle?): { hit: { number }, slipped: { number } }  -- forces windup+resolve now
Game.Test.suck(h): boolean                    -- Bin.capture
Game.Test.action(h, down: boolean)            -- the exact `Action` remote path (Kit.Test.remote)
Game.Test.shove(h)  Game.Test.steer(h, dir: number)      -- exact remote paths
Game.Test.crank(h, gloveId: number, seconds: number)    -- places h at the crank, holds Action, runs, releases
Game.Test.lure(gloveId: number)               -- moves NozzleRoot into the zone (HUNT) and steps once
Game.Test.knockdowns(): number   Game.Test.glove(id): { state: string, progress: number }
Game.Test.actor(h): Actor        Game.Test.events(h?): { { kind: string, data: any } }   -- GameEvent outbox
Game.Test.bot(h, policy: "idle" | "flee" | "crank" | "lure" | "rescue" | "popcorn" | "mixed" | "novice")
Game.Test.simulateRound(names: { string }, seed: number, opts: { policy: string?, maxSeconds: number?, m1: boolean? }?)
  : { reason: string, seconds: number, knockdowns: number, stuck: number, hops: number,
      players: { [string]: { score: number, lives: number, out: boolean, captures: number, slips: number,
                             rescues: number, payout: number } } }
```
**Bots (`Game/Bots`, adv. 12):** virtual movers at WalkSpeed on the nav graph (+ gap shortcuts when small), blocked
by the same casts (no side-steps through furniture); reaction delay seeded 0.35-0.7 s (human + ping + smoothing).
`flee` dodges tells, `crank` holds Action at crank 1, `lure` kites him through the armed zone, `rescue` hits the latch
when he's GASSED, `mixed` = coordinated roles by seed, `novice` = no coordination + 25% wrong-way dodges.
Bands are a **regression alarm, not the truth**: `mixed` 40-55% team wins at 4 players, `novice` ≥ 15%. Sims run at
dt 0.25, ≤ 10 seeds per test file, `luau_test.py --per-file --jobs 3` (adv. 10). Live tuning: AnalyticsService
round-end custom events (reason, knockdowns, captures) from `Scoring.roundEnd`.
**Nav/world tests (qa-playtester + world-builder, adv. 11):** every link clear by spherecast (r 4.5 at y 4.6); graph
connected; no node in a gap; patrol loop closed; **pocket audit**: every floor cell a Normal player can stand on is
within 14 studs (with LOS) of a node or inside a gap volume (check the strip behind the armchairs, backs ~z -49.5 vs
wall z -55: ~5.5 wide = an unreachable Normal camp; world-builder closes it or makes it a gap volume).
**Sizes test (adv. 2):** two Mannequin rigs of different heights measure to different `BaseHeight` and both stand
5 / 3 / 1.75 tall after `Sizes.apply`.
**M1 must-pass hooks:** lives 2 → bin-out → 1 → 0 = OUT; Slip scores +5 (cap 20); latch frees all + clutch; glove 1
crank (solo 2.0 s) → armed → lure → knockdown → `teamWin` end reason; Bell 2 shrink → `Size == "Small"`; SNIFF after
10 s in a gap; shove cooldown; solo bot `crank` + `lure` wins (rater gap 1); Nozzle stuck < 1 per simulated round;
`HudLayout.check(HudSlots)` empty.

## 9. Sizes and the bin scale (adv. 2)
- **Model:ScaleTo on the character** (R6 and R15; scales Motor6Ds, HipHeight, accessories), never Humanoid scale
  values or `ApplyDescription` (yields, can't be cancelled, Rthro bodies ~7 studs tall at scale 1 miss 3.6 gaps).
- On CharacterAdded, at scale 1: `Sizes.measure` = Head top to the lowest leg/foot bottom (skip Accessory
  descendants) → attribute `BaseHeight`. Then `ScaleTo(target / BaseHeight)`, targets `Config.Heights` = Normal 5,
  Small 3, Tiny 1.75, **Bin 1.5** (= GDD display scale 0.3 of a 5-stud avatar). No yields; works for R6, bundles, Rthro.
- WalkSpeed stays 16; JumpPower set per size from `Config.JumpBySize` (needs `CharacterUseJumpPower`, project file).
- Shrink at a bell: 10 `ScaleTo` steps over 1.0 s driven by `Sizes.step` (Clock), re-pivot feet to the ground each
  step. In a gap at a shrink: fine (only smaller). Growth only by EAT, blocked in gaps.
- Bin slots: 6 on a ring of radius 0.25 x bin Ø; > 6 stack two deep (cap 8 = server size). Late joiners are scaled
  to the current bell size before PivotTo to DenSpawn.

## 10. Character and round edge cases (server)
CharacterAdded → `Ragdoll.prepare`, measure, size, collision group, protection; a death (fall) = respawn, no life
lost, binned state kept (re-captured into the slot). **Reset escape (adv. 8):** the client sets
`SetCore("ResetButtonCallback", false)` while `KitInRound` (pcall + retry); a death while `Pull` or `Ragdoll` is active
→ `Bin.capture` on respawn. **OUT in M1 (adv. 9):** an OUT actor (0 lives) is ignored by every system and refused for
Action/Shove; its character goes to the Locker Room with a "You're out, watch the fight" card (Content) until Results. Leave mid-round: actor removed, bin slot freed, crank progress stays
(decaying); leaving while binned/bunny records L (M2). Everyone binned: timers run; all OUT → kit `allOut`.
Knockdown and all-out in one tick: `Gloves.step` runs before `Bin.step`, and `Rounds.endNow("teamWin")` overrides a
pending `allOut`. Round start/end: Nozzle reset to NozzleStart, gloves idle, piles reset, bin emptied, everyone
`toLobby` at `onRoundEnd`. Solo: scaling row 1. AFK: kit SitOut after 60 s no input (client reports via kit action).

## 11. M1 / M2 split
**M1 (core playtest; Phase 4A):** Game init/KitConfig/Ctx/Actors/Bells (Bell 2 shrink only)/Sizes/Ragdoll/Nozzle
(PATROL, HUNT, WINDUP, ATTACK, GASSED, SNIFF, BELL, KNOCKED_DOWN, FLEX, HOP; Jab, Haymaker, Suction in every bell)/
Nav (graph + reachability + unstick)/Attacks (Slip)/Bin (steer, latch, clutch, emptying)/Gloves (glove 1,
`KnockdownsToWin = 1`)/Popcorn (piles)/Sniff/Shove/Doors (Armchair A/B, Sofa)/Scoring/Bots; Rules; Kit Rounds, Lives,
Score, Currency, Podium, Lobby, Announce; World: den M1 pieces, Locker Room, nav, Sky (Base, Bell2); client: HUD slots,
ACTION/SHOVE/steer, NozzleView, pull, tips, results; AudioIds stub. **Gate C build.**
**M2 (Phase 4B):** Sweep, Charge, Uppercut, Dust Storm; Bell 3 Tiny + Trophy Room + pet flap + mouse hole; gloves 2-3
(`KnockdownsToWin = 3`); EAT/Belly; golden kernel; Dust Bunnies + pings; Inside Job; modifiers; Progress (record,
titles, tutorial saved); Shop/Collection/Daily/Social/NextGoal/Milestones/Boards/Invites; Robux/Offers/Monetization;
Cosmetics; audio; polish. **Stretch (cut first): Title Shot** (§12).

## 12. Title Shot (M2 stretch; cut first)
With 4+ players, a lobby pad `World.Lobby.TitleShotPad` picks one volunteer (FIFO, once per 3 rounds) to drive Nozzle
via `Drive` (move + attack name) through the SAME `Attacks.begin` pipeline (tells, combos, GASSED, cooldowns); the NPC
brain resumes if the driver leaves or idles 8 s. Size: ~250 lines server + ~200 client + 4 tests (~1 session), after M2 is green.

## 13. Advisor #1 applied (design/advice.md "#1 Contract review")
1 client-applied ragdoll/knock/shove/pull, pre-built sockets, no ownership change (§3.3, §5, owners) · 2 `BaseHeight`
+ target heights, no ApplyDescription (§9) · 3 binned avatars pivoted by clients (§7) · 4 graph only, reachability,
PROWL, stuck rule, HOP ≥ 1 link (§3.3, §7) · 5 steering cast geometry + re-snap (§7) · 6 hit/slip grace, ring
buffer, LOS for hits/suction (§7) · 7 tell timing from `TellEndsAt` (§5) · 8 reset escape (§10) · 9 M1 OUT (§10, §4)
· 10 no task.wait, guarded groups, sim limits (§3.2, §8) · 11 nav/pocket tests (§8) · 12 bot realism + analytics (§8)
· 13 project file (CharacterUseJumpPower, RespawnTime 2) · 14 grants always true, SelfEject credit, Party queue
(§1.5, §4) · 15 StarterBundle amount, title via Purchase hook (§1.1) · 16 Extra Life once per round (§1.1) · 17 game
stat names, headline from reason (§1.1, §1.5) · 18 (minor) bell never opens the bin (§3.3); starter-boost text →
REQUEST for game-designer.
**DESIGN ISSUE for game-designer:** GDD §16 says a Roblox reset is a normal respawn (binned players stay binned). Per
adv. 8 the reset button is disabled during a round, and a death while pulled or ragdolled counts as a capture.
Please update §16 to match. Also GDD §14.3: the starter x2 boost counts down while in the game, not only in a round (the kit timer).
