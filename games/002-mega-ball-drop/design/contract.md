# Tech contract rev 5 (rev 8 build; step 1 done): Mega Ball Drop (owner: gameplay-engineer; at most 400 lines)

Inputs: `owner-notes.md` (binding), `gdd.md` rev 5, `sheet.md`, `style.md`, `advice.md`. Numbers: `Shared/Config`; geometry: `Shared/Layout`.
**Rev 7 (gdd §16-18):** Robux store, tools, rotating events (replace Golden-only §1.10) and invites: `contract-monetization.md`.
Kept from M1 (proven at Gate C): server sim + client replay, the carry pose, the server-time rail, Best via commitBest.

## 1. Key decisions
### 1.1 Ten floors in one sim (kept: server pre-computes 2D paths, every client replays them)
- **Board:** x −55..55, y 0..272, plane z −60 (channel −63..−57). A dense **bottom board** (8 rows) plus 8 **ring shafts**
  (floors 3-10, 24 studs each, 2 sparse rows). Every floor spawns its balls at `Y + 2.5`, in the channel.
- **Terminal speed:** free flight now caps at `Sim.MaxFall = 60` (advisor MaxSpeed 60). When vy reaches −60 the sim emits
  a **Cruise** event (kind 12, replaces Kicked) and the ball moves linearly (no gravity) until its next contact.
  `Motion.sample` treats kind 12 as `x + vx·dt, y + vy·dt`. Contacts still clamp speed at `MaxSpeed = 60`. **Shaft pegs**
  (above y 74) kick 4-8 studs/s sideways and keep 70% of the fall speed, then ignore that ball until it separates
  (no chatter). Measured: floor 10 avg 7.7 s, p95 8.75 s, 0 settles, 1.85 ms/ball, 658 B/ball.
- **Budgets:** `MaxEvents 120` (then Settle), `NudgeAt 4` s stuck, `SettleAt 14` s alive. Target: fall from At the Top
  p95 ≤ 10 s, top-floor sim ≤ 3 ms/ball on the server, `FrameBudgetMs 4` unchanged.
- **Wire fix (real bug):** i16 positions at 1/200 stud overflow above y 163.8. New scales: **position 1/100 stud**
  (±327), **time u16 at 1/2000 s** (32.7 s ≥ SettleAt, ±0.25 ms), velocity 1/200, accel 1/100. Header layout in §4.3.

### 1.2 Machine time: one pure clock for every mover (rings, cup), with the server-wide time warp
`Motion.tau(a, t) = (t − MachineT0) − WarpLost − (1 − SlowFactor) · clamp(t − SlowFrom, 0, SlowUntil − SlowFrom)`.
- Rings and the cup move in machine time τ, so **Ring Slow** (SlowFactor 0.4, 20 s) slows all of them for everyone.
  Starting a new slow first folds the finished one into `WarpLost`. Two at once: refused (no cooldown spent).
- A slow starts `Config.Warp.Lead = 1.5` s after activation ("SLOW-MO!" countdown). **On activation the server re-scores
  RingPass on every live path whose ring crossings fall after SlowFrom** (`Sim.rescore(path, attrs, reach)`: the path is
  unchanged, only RingPass events, rings, gold and pay change) and re-sends those balls by `ballId` (the client replaces
  the message). The jackpot ball keeps its result. The slam credits the re-scored pay.
- **Golden Hour** widens rings ×1.5 between `GoldenFrom` and `GoldenUntil`. They're set when the kit Lobby phase begins
  (= `KitPhaseEndsAt`, 240 s ahead), so every sim knows the window in advance.

### 1.3 Gem rings (pure, no replication per frame)
- Ring k (1..10): centre y = `Layout.Rings[k].Y`, ping-pong over x −45..45 at `4 + 0.6(k−1)` studs/s in τ, start phase
  `Config.Rings[k].X0/Dir` (spread so they drift in and out of line). `Motion.ringX(k, τ)`. Ø 9 (radius 4.5).
- **Pass test (sim):** the first time a ball's centre crosses ring k's y going down, it threads if
  `|x − ringX| ≤ 4.5 · golden(1.5) + reach`, where reach = the owner's Ring Reach `0.4 · (L − 1)`. Recorded as a
  `RingPass` **marker** (kind 5; id k = threaded, 100 + k = missed). Markers never start a replay segment, so
  `Sim.rescore` can re-test them without changing the path. A floor-k ball can thread rings k..1. `rings = n` → pay ×(1 + n); n ≥ 1 = **gold**.

### 1.4 Unlimited balls: weighted representatives
- `Carry` = N = `balls(Strength)` (× 2 with Ball Burst). Pouring releases **M = min(N, 24)** balls at **16/s** (≤ 1.5 s),
  and **the rail pauses while DROP is held** (`Config.Pour.PauseRail`), so the whole pour falls from the lit line (§13.6).
  `Formula.weights(N, M)`: each ball gets `floor(N/M)`, the first `N mod M` get +1 (Σw = N exactly).
- Every payout of a ball is × w. **Mega Split:** that drop's balls double w per scoring hit, at most 6 times (×64).
- Caps: 24 live per player, 120 per server, shared round robin (unchanged). `Carry` decrements by each ball's w.

### 1.5 The jackpot: one roll per drop, delivered by the cup "dash"
- When a drop opens (its first ball), the server draws ONE uniform `u` for that drop and fixes
  `pMult` = Golden Hour ×2 · Lucky Cup ×2. As each ball is simulated (unsteered), it is the **jackpot ball** if
  `u < Formula.jackpotP(n_ball, pMult)` and the drop has no jackpot yet. `jackpotP(n) = min(cap, 0.02 · n · pMult)`, cap 0.08 (rev 5, QA-17)
  (0.16 with a multiplier). Since p rises with n, the drop wins exactly when `u < p(most rings)`: the GDD's one roll.
- **Delivery (accepted, advice #4):** the cup collides ONLY with the jackpot ball (the GDD has no kick-out). The server
  schedules a **dash in wall time** (not τ): `CupDashT0 ≥ now + 0.3`, the cup moves at `DashSpeed 60` to the ball's
  natural landing x, arriving `clamp(0.5·(rim − T0), 0.6, 1.2)` s before the rim (y 11; Low falls are ~2 s); if it can't, the jackpot
  carries over. It holds until 0.5 s after the landing, then a **timed blend** (`DashBack` s) returns it to base(τ).
  Every client sees "THE CUP IS COMING!". The ball is re-simulated with the open cup (same seed: identical above the
  bin row) plus a small steer search (gains 14-60, bottom 3 rows only, ≤ 8 sims spread over frames), accepted when it
  lands in the cup with `rings ≥ n`. One dash at a time per server. Busy cup, late arrival or a failed search: the
  jackpot is **held per player** (`P.pendingJackpot`, not saved) for the next eligible gold ball (this drop or a later one).
- **Pay:** `(BallValue + hits·PegValue) × BinPower × floor× × (1+n) × 1000 × w × Supersize × FEVER × friends`
  (no bin). **Near miss:** a gold ball (not the jackpot ball) landing within 6 studs of `cupX` → "SO CLOSE!".

### 1.6 Trips: pick-up, both staircases, decks, rail, teleport home (the slide is deleted)
- **Pick-up:** HRP within `Pile.Reach` of `Layout.Pile.Center`, below `Pile.MaxY`, Carry 0, not on a deck, not jumping,
  not on a station → `Carry = N`. (rev 8: no Jump.) This starts a new trip and resets the climb counter `tripMaxY`.
- **Climb counter:** a 10 Hz HRP sample. Only new max height this trip counts, and each 0.1 s gain is capped at
  `0.1 · Players.walkSpeed + 1` (the effective speed).
- **Deck entry:** HRP inside `Layout.Decks[k].zone` (x −57..57, so both ends) with Carry > 0. A floor you don't OWN (§1.7) →
  toast + PivotTo that side's landing `Bounce[side]`. Owned and `tripMaxY ≥ Y − DeckSlack` → on the rail:
  `Deck = k`, `RailX0 = ±50` (the entry end), `RailDir` toward the centre, `RailT0 = now`.
- **Pour / rail stop:** the server pours at its own rail x. The rail is **stopped** while `Pouring` is true or `Carry` is 0
  (watching the fall); each stop and restart rebases `RailX0`/`RailT0` (`RailDir` kept). Clients: stopped → x = `RailX0`,
  else `Motion.railX(RailX0, RailDir, now − RailT0)`. Leaving the rail mid-pour isn't allowed.
- **Down = the SLIDE** (owner, decisions.md): at the slam (or `HomeMax 14` s) the server PivotTos you to your deck's mouth, sets
  `SlideDeck`/`SlideT0` (GameEvent `Slide { deck, t0, time }`); the owner client drives its HRP by `Motion.slidePos(deck, dt)`
  (`Layout.slide(deck)` = `Models/SlidePath.build`, `Config.Slide.Speed 48`); at `T0 + Motion.slideTime(deck)` the server PivotTos
  to the exit + `HomeAt` + `Home { at, slide = true }`. **SKIP** = remote `SkipSlide` → the Home teleport to `Layout.Pile.Home`.

### 1.7 Floors are bought (rev 8; Game/Floors) — Jump is REMOVED (stat, Super Jump, pads, Jacks)
- `data.game.floorsOwned` (1..10). Remote `BuyFloor(k)`: only `k = owned + 1`; the cost `Config.Floors[k].Cost` is spent in
  one Kit `Currency.spend` (atomic). Reasons: loading, max, order, funds. Success: attributes `TopFloor`/`OwnedFloor`,
  GameEvent `FloorUnlocked { floor }`, Fx `FloorReached`, Floor board + leaderstat. Supersize keeps it. First drop from a
  floor pays `0.25 × Cost` once (`game.visited` bitset). `GameState.topFloor = floorsOwned` (+ `floorsOwned`, `nextFloorCost`).
- Speed is only WalkSpeed: `16 + (L−1)` to L 11, then `+0.5`/level, cap 56 (`Formula.walkSpeed`).
- Deprecated shims until the client/world drop them: `Config.Jump`, `Config.Floors[k].Speed` (= `LegacyFloorSpeed`),
  `Motion.jumpPos`, `Layout.Pads/padAt` (the Carpet's landing check). Nothing on the server reads them.

### 1.8 AFK stations (Treadmill = Speed, Weight Bench = Strength)
- Stations `Layout.Stations[id]`, kind "Run" | "Lift" (a leftover "Jacks" is refused "bad"). Start: the station's `TrainPrompt`
  (server `Triggered`, HoldDuration 0.5) or `Train(id)`. Refused if occupied, carrying, on a deck. The server PivotTos the HRP to the station's `Stand` and sets `Station`/`StationId`. Clients pose it
  (`Shared/StationPose`). Stop: `Train(0)`, moving more than 3 studs from `Stand` (1 Hz check), a pick-up, or death.
- XP: `max(2, topFloorY / 40) × (1 + 0.5·S)` per second, credited each second. No Tickets. Daily `afk` counts the seconds.

### 1.9 Abilities = Kit Shop items (kind "ability"), effect in `Game/Abilities`
`abilityNeedsRound = false`; use = KitAction `UseAbility` (kit cooldown); `onAbility` returns false to refuse.
| id | Price | cd | Effect (server) | Refused when |
|---|---|---|---|---|
| `ability_ringslow` | 5K | 120 | warp 0.4 for 20 s (§1.2), Fx `RingSlow` | a slow is active or pending |
| `ability_hypespark` | 75K | 180 | Hype += 25% of the target, Fx `HypeSpark` | FEVER is active |
| `ability_luckycup` | 750K | 150 | `charges.lucky = 3` drops with jackpot ×2; attribute `Lucky` = true | already has charges |
| `ability_ballburst` | 5M | 90 | the next pick-up carries ×2 | already pending |
| `ability_megasplit` | 50M | 600 | the next drop splits (§1.4) | already pending |
Charges aren't saved; the kit keeps ONE cooldown per player (the used ability's), reset on rejoin. Survive Supersize.

### 1.10 Co-op events
- **Hype → FEVER:** each slam adds `min(5, 1 + floor(M/6))` to `Hype`; `HypeTarget = 12 × players` (12..120). At the
  target: `FeverEndsAt = now + 30`, Hype = 0, nothing accrues during FEVER. Balls **released** during FEVER pay ×2
  (fixed in the BallMsg at release). Fx `Fever`.
- **Golden Hour = Kit Rounds** (lobby 240 incl. countdown 5, round 60, results 5, minPlayers 1, entry auto, earlyEnd none).
  `onRoundStart`: `GoldenHour = true`, ServerJackpots = 0. `onRoundEnd`: Fx `GoldenEnd { jackpots }`. Kit Score round
  totals and Currency payout are 0 by config (perPoint 0, minimum 0, winBonus 0). The client **doesn't mount** Kit
  Results or Podium (no winner screen).

### 1.11 Supersize (prestige)
`Supersize(true)`: loaded, not carrying, on no deck or station, balance ≥ `50M × 5^S`. Spend the whole balance, reset
upgrades to 1 and Strength to {1, 0}, S += 1. Speed, Jump, floors, visited flags, shop, Best and streak are kept.
Bonus `1 + 0.5·S` on Tickets and on all training XP. Public `Supersize` (name-tag badge) and `BallTier = min(S, 5)`. Fx `Supersize`.

### 1.12 Leaderstats and boards
`Game/Stats` owns the IntValues **Tickets**, **Best Drop** and **Floor** (the highest unlocked floor number); kit
leaderstats stay `{}`. Best Drop via `Score.commitBest` (M1 rule kept). The Top-10 **Biggest Drops** wall reads KitState `Top`;
`Game/Boards` adds **Highest Floor** and **Supersize** (ODS, memory for fakes): JSON in `RS.GameBoards.Floor` / `.Supersize`.
Every game credit goes through `Ctx.credit` (QA-21): refuses non-finite amounts, keeps the balance ≤ `Pay.BalanceCap 1e300`.
The **int64 sinks** (leaderstat IntValues, the ODS write) clamp to `2^53`.

## 2. Reuse
**Kit** (`Game/KitConfig`): Server/Handles/Store/Clock/Hooks/RateLimit/Net; `Currency` (Tickets, perPoint 0,
minimum 0, winBonus 0, no maxPerRound); `Score` (`leaderstats = {}`, `live = false`, top `MBD_BestDrop_v1`);
`Rounds` (§1.10); `Shop` (GDD §10 skins/trails, starter `skin_classic`, the 5 abilities, `onEquip` sets
`BallSkin`/`BallTrail`); `Daily` (GDD §10 streak + pool: drops, pegs, rings, deep, fever, afk, topfloor; counted with
`Daily.count`); `Social` (10%/friend, cap 30); `NextGoal` (game sources first, §4.2 `goal`); `Lives`, `Collection`,
`Podium` off. UI: `Format`, `Feedback`, `Client`, `Shop` (abilities tab), `Daily`; `lib/HudKit`, `lib/Sfx`.
World: `Lobby` (Spawn, ShopStand, BoardWall), `NeonSign`, `Util`.
**Catalog** (`studio/catalog/001-be-the-pinball.md`): Sim + Collide (already adapted), `World/Sky` + `UI/LightingFx`
(adapted into the height-band tweener), `Models/Scenery`.
**New in 4B:** machine time + warp, 10 rings, weights, the cup dash, Super Jump, stations, abilities, events, Supersize.

## 3. Remotes (`ReplicatedStorage.Remotes`, created by Kit `Net.Start`; specs in `Game/KitConfig`)
| Name | Kind / dir | Args | Validation / limits |
|---|---|---|---|
| `Pour` | event in | `bool` | Loaded, Deck > 0 and on the rail, Carry > 0. 10/s, burst 12 |
| `Upgrade` | function in | `{enum ballValue/pegBonus/binPower/ringReach}`, `{int 1..1000}` | Buys up to `count` levels it can afford (1000 = BUY MAX); at least one must fit. 6/s, burst 10. → `{ ok, reason?, level, bought, balance }` |
| `BuyFloor` | function in | `{int 1..10}` | §1.7. 2/s, burst 3. → `{ ok, reason?, floor, balance }` |
| `Train` | event in | `{int 0..12}` | 0 = stop; else §1.8. 2/s, burst 4 |
| `SkipSlide` | event in | none | only while riding (SlideDeck > 0) → Home teleport. 2/s, burst 2 |
| `Supersize` | function in | `bool` | `false` = preview (cost, keeps). 1/s, burst 2 |
| `GameSync` | function in | none | 2/s. → `GameState` |
| `GameEvent` | event out (one) | `(name, payload)` | §4.4 |
| `Balls` | event out (all; one on join) | `buffer` | `Wire` batches every 0.1 s; the first ball of a pour is sent at once |
| `Fx` | event out (all) | `(name, payload)` | §4.4 |
Kit `KitAction`: Sync, Buy, Equip, UseAbility, ClaimDaily. Prompts: `KitAction = "Shop"` (stands; attribute
`Tab = "abilities"` on the ability stand), `"Upgrades"` (booth), `"Supersize"` (pad); these open UI panels.

## 4. Replicated state
### 4.1 Attributes
**workspace:** `MachineT0`, `WarpLost`, `SlowFrom`, `SlowUntil`, `SlowFactor`, `GoldenFrom`, `GoldenUntil`,
`GoldenHour` (bool), `ServerJackpots`; cup `CupX0`, `CupDir`, `CupSpeed` (2.4, base path in τ) and the dash `CupDashT0`,
`CupDashT1` (arrives), `CupDashX`, `CupDashHold` (stays until), `CupDashBack` (back on the base path at);
`LiveBalls`, `Hype`, `HypeTarget`, `FeverEndsAt`, plus the kit's `KitPhase*`.
**Player, public:** `Carry`, `Deck` (0..10; deck = floor), `RailT0`, `RailX0`, `RailDir`, `Pouring`, `Busy`, `HomeAt`,
`JumpT0`, `JumpFrom`, `JumpTo`, `JumpSide` (−1 W / 1 E), `Station` ("" / Run / Lift / Jacks), `StationId`, `BallSkin`,
`BallTrail`, `BallTier`, `Supersize`, `TopFloor`, `Lucky`. `SlideDeck` (0 = not riding), `SlideT0`.

### 4.2 `GameState` (GameSync + GameEvent `State`; private to its owner)
```lua
{ upgrades = { ballValue, pegBonus, binPower, ringReach }, costs = { [id]: number? }, -- nil = max
  maxBuy = { [id]: { levels: number, cost: number } },                                -- the BUY MAX preview
  strength = { level, xp, need }, speed = { level, xp, need }, jump = { level, xp, need },
  balls: number, walkSpeed: number, jumpUnlocked: boolean, jumpFloors: number, ringReach: number,
  binMult = { number } --[[11 = bin × BinPower, the bin labels]], topFloor: number, visited: number, -- bitset
  tutorial: number, supersize: number, supersizeCost: number, bonus = { tickets: number, xp: number },
  charges = { lucky: number, burst: boolean, split: boolean }, stats = { drops, balls, jackpots, rings },
  best: number, afk: number, pendingJackpot: number,
  goal = { kind: "Upgrade"|"Floor"|"Ability"|"Supersize"|"Best", id: string?, progress: number, target: number } }
```

### 4.3 `Balls` wire (`Shared/Wire`, little-endian; times are offsets from the ball's f64 t0)
Header 56 B: f64 t0, u32 ballId, f64 owner, u32 dropId, u8 floor, u8 flags (1 gold, 2 jackpot, 4 nearMiss,
8 split), u8 bin, f32 landT, f64 pay, f32 pegPts, u8 nEvents, u8 rings, u16 ringMask, f64 weight.
Event 15 B: u16 t (1/2000 s), i16 x, y (1/100), i16 vx, vy (1/200), i16 ax (1/100), u8 kind, u16 id.
Kinds: 1 Spawn, 2 Peg, 3 Wall, 4 Kicker, 5 RingPass (marker; id k or 100 + k missed), 6 CupRim, 7 Jackpot, 8 Land(bin), 9 Nudge,
10 Settle, 11 Key, **12 Cruise**. `pay` is the final pay (weight, split and all multipliers included), and Σ pay = the credit.
`pegPts` = one hit's points at weight 1; the tally adds `pegPts × wNow` per hit (wNow doubles per hit when split, ≤ ×64),
`× (1 + rings so far)`, and on Land replaces the ball's share with `pay`. Bytes: about 56 + 15 × events.

### 4.4 Events
**GameEvent:** `State`; `LevelUp { stat, level, effect, milestone? }` (every 5th level: Tickets credited, rev 5); `SlideXp { strength, speed }`
(each 10% of a ridden slide; SKIP stops it); `SupersizePreview` (the pad prompt; = Supersize(false)); `FloorUnlocked { floor }`;
`JumpUnlocked`; `Slam { dropId, total, balls (N), reps (M), hits, rings, gold, jackpot, newBest, mega, balance,
lines = { { key, amount } } }` (keys: Drop, FirstVisit, Tutorial); `Upgraded { id, level, bought }`; `Toast { key, params? }`;
`Tutorial { step, gate?, wait?, left? }` (trips 1-2 gate: wait = WAIT…, left = s to the cap); `Busy { on }`; `Home { at }`; `Jumped { from, to }`; `Station { id, on }`;
`Ability { id, state: "used"|"refused", reason: "active"|"fever"|"charged"|"pending" }` ("cooldown"/"none" = the UseAbility result).
**Fx (all):** `Jackpot { userId, name, amount, floor }`, `FloorReached { userId, name, floor }`, `RingSlow { userId,
name, from, until }`, `HypeSpark { userId, name }`, `Fever { endsAt }`, `GoldenEnd { jackpots }`, `Supersize { userId, name, level }`.

## 5. World anchors (world-builder; `World.Build()` idempotent, ≤ 6,000 parts; coordinates from `Layout`)
The plaza is at y 0; the machine faces +Z (south); spawn ≈ (0, 3, 70). Board x = world X.
| Anchor (under `workspace.World`) | Contract |
|---|---|
| `Machine` | Cabinet 134 W (110 playfield + 12-wide towers), to y ≈ 275 with the crown, 16 D |
| `Machine.Pegs.Peg_<id>` | One per `Layout.Pegs` (148), Cylinder Ø1.6 × 6 (axis Z), attribute `PegId` |
| `Machine.Kickers.Kicker_<id>` | One per `Layout.Kickers` (24 capsules), attribute `PegId` |
| `Machine.Bins.Bin_<1..11>` | Floor slab, attribute `Bin`, SurfaceGui with TextLabel `Value` (the client writes "×7.5"); plinth strip `BinLabels` with TextLabels `Value_<i>` |
| `Machine.JackpotBin` | Model, PrimaryPart `Cup`, built at x 0; the client pivots it to `Motion.cupX` |
| `Machine.Rings.Ring_<k>` | Model ×10, PrimaryPart `Ring`, camera-facing, built at x 0, y `Layout.Rings[k].Y`; CanCollide off; a `Nameplate` BillboardGui |
| `Machine.Glass` | Full-height front pane (y 0..272), CanCollide on |
| `Machine.Decks.Deck_<1..10>` | x −55..55, z −57..−49, top at `Floors[k].Y` |
| `Machine.Decks.Lock_<k>_<W\|E>` | k ≥ 2: a lock bar + NeonSign "SPEED n" at both ends; visual; the client hides it once unlocked |
| `Machine.Signs` | `TitleSign`, `JackpotSign`, `FloorSign_<k>_<W\|E>` (name signs at each landing) |
| `Machine.Fountain` | Ticket fountain anchor on the crown |
| `Stairs.W`, `Stairs.E` | Mirrored straight switchbacks (style "Stair form"), one continuous ribbon to floor 10; landings at every floor, level with the deck |
| `Pads.Pad_<W\|E>_<0..10>` | Jump Pads (Part, attributes `Floor`, `Side`) at `Layout.Pads` |
| `BallPile` | At `Layout.Pile.Center`, radius 8, "CLIMB!" sign |
| `UpgradeBooth` | Kit CollectionStand renamed; `KitPrompt` attribute `KitAction = "Upgrades"` |
| `AbilityStand` | Kit ShopStand shape; prompt `KitAction = "Shop"`, `Tab = "abilities"` |
| `Gym.Station_<id>` | Models ×12 with a `Stand` Part and a ProximityPrompt `TrainPrompt` (attribute `StationId`) |
| `SupersizePad` | Part + prompt `KitAction = "Supersize"` |
| `HypeMeter` | Model with a `Fill` Part (the client scales it) |
| `KitLobby` | Kit plaza: `Spawn`, `ShopStand`, `BoardWall.BoardFace` |
| `Backdrop` | Clouds, Moon, Planets, Stars, Halo: anchored, CanCollide/CanQuery off, outside the fall camera strip |
**Model names** (`src/shared/Models`): `buildCabinet, buildPegs, buildBins, buildJackpotBin, buildGemRing(k),
buildDropRail(k), buildStairs(side), buildJumpPad, buildBallPile, buildMegaBall(tier), buildCarryStack(n, tier),
buildFloorBand(k), buildFloorBanner(k), buildTreadmill, buildGymStation, buildJacksMat, buildAbilityStand,
buildHypeMeter, buildCloudDeck, buildMoon, buildPlanet(seed), buildStars, buildHalo, buildTicketFountain`, plus scenery.
`Models/SlidePath` (one helix, an entry per deck, exit by the Pile) and `buildSlide` are BACK (owner). The cup gets no lid: other balls pass behind it.

## 6. Locked geometry and numbers (`Layout` / `Config`)
- **Floors** `Config.Floors[k] = { Name, Y, Mult, Speed, Gem }`, `SpawnY = Y + 2.5`, first-visit reward `500 × 4^(k−2)`:
  Low 40 ×1 −, Mid 71.5 ×2 6, High 95 ×3 9, Extra High 119 ×5 14, Really High 143 ×8 20, Crazy High 167 ×12 27,
  Sky High 191 ×18 35, Over the Moon 215 ×27 44, In Space 239 ×40 54, At the Top 263 ×60 65.
- **Pegs** (`PegId = row·100 + col`, rows numbered **from the bottom**): rows 1-8 at y = 14 + 8(r−1) (14..70); odd rows
  x −45..45 step 10 (10 pegs), even rows x −40..40 (9). Shaft rows for floor k = 3..10: lower at `Y−17`, x −40..40 step 20
  (5 pegs); upper at `Y−5`, x −30..30 step 20 (4 pegs). That's 148 pegs. Every spawn has ≥ 4 studs of vertical clearance
  (Mid 74 sits between 70 and 78, and the others 4.5 / 7.5 from their rows). Gaps: 8.4 in the bottom rows, 18.4 in the shafts.
- **Kickers:** bottom even rows (±55, y+3)→(±47, y−1), r 0.6; each shaft upper row (±55, y+3)→(±49, y−1). That's 24,
  ids 9001+, and they score like pegs.
- **Rings** `Layout.Rings[k].Y`: Golden 34, Emerald 58 (mid-gap in the bottom board), floors 3-10 at `Y − 11`
  (84, 108 … 252: mid-gap in each shaft). The GDD's "Y − 12" would sit on peg rows, so geometry wins here.
  x −45..45; Ø 9 (draw 9 W × ≤ 5 H, tube ≤ 0.6); Golden Hour ×1.5.
- **Bins:** 11, x −50..50, mult 0.5, 1, 2, 3, 6, 25, 6, 3, 2, 1, 0.5; land below y 6. **Cup:** opening 7, outer 9, walls y 7..11,
  x −48..48, 2.4 studs/s in τ, `DashSpeed 60`, hold until 0.5 s after the jackpot ball lands, back at 60.
- **Rail** x −50..50 at 14 studs/s, paused while pouring; Pour 16/s; AFK auto-pour after 20 s on the rail. **Sim:** Gravity 110, MaxSpeed 60,
  MaxFall 60, Step 1/240, KeyHz 12, MaxEvents 120, NudgeAt 4, SettleAt 14 (the other M1 values kept; QA tunes).
- **Training** (`Config.Training`): XP need `floor(20·L^1.15)`; `balls(L) = L + floor(L²/40)`; WalkSpeed
  `min(50, 20 + 0.5(L−1))`; Strength XP/stud `1 + 0.01(N−1)` (max ×3); Speed XP 1/stud walked; Jump XP 15/floor;
  no level caps. **Upgrades:** Ball Value 50·2.0^(L−1) max 100, Peg Bonus 200·2.1^(L−1) max 100, Bin Power +0.25/lvl
  500·2.2^(L−1) max 100, Ring Reach +0.4 studs 5K·3^(L−1) max 11.
- **Stairs, both sides** (world-builder `Models/Anchors`, mirrored into `Layout`): walking line to floor Y ≤ 2.1·Y studs
  (≤ 11 s at that floor's required Speed). `Layout.route(side, k)` and `Layout.walk(side, k)` are for QA.
  `Layout.Decks[k].Bounce = { W, E }`, `Layout.Pile.Home`, `Layout.Pads`, `Layout.Stations`.

## 7. Saved data (`data.game`; store `MegaBallDrop_v1` kept so playtest saves carry over)
`upgrades { ballValue, pegBonus, binPower, ringReach }`, `strength`, `speed` = `{ level, xp }`, `supersize`, `visited`
(bitset), `tutorial` (0/1/2), `stats`, `last10`; rev 5: `floorsOwned`, `milestones { strength, speed }` (last claimed
step). Kit: `coins`, `best`, `shop`, `daily`. `rev`, `floorsOwned`, `milestones` are NOT in saveDefaults (fill would stamp them).
**Migration (`Players.migrate`, onJoin before `ready`, idempotent):** rev < 4 → goldRing → ringReach, tutorial 0/1-3/4 →
0/1/2, deck data dropped. rev < 5 → `floorsOwned = legacyTopFloor(speed)` unless set; `visited |=` floors 1..owned (no
first-visit windfall); `milestones[stat] = max(claimed, floor(level/5)·5)`; `jump` dropped; `rev = 5`.
`Players.cleanShop` drops owned/equipped `ability_*` ids the shop no longer has. Saved on leave and every 60 s.

## 8. Tutorial rev 4 (`Game/Tutorial`, steering through `Sim` steer)
- **Trip 1 (tutorial 0):** "Climb to LOW!" → "Hold DROP!". The FIRST ball's release waits until the rail is within
  `GateLane 6` of `ringX(1)` at its arrival (the DROP button shows "NOW!" when the line glows gold). The cap is 10 s,
  then release anyway. Steering threads Golden and lands in a ×6 bin (search ≤ 32 sims, spread over frames). If it pays
  under 60, a `Tutorial` slam line tops it up to 60. Then "Buy Ball Value!".
- **Trip 2 (tutorial 1):** the same gate, which also waits until the cup is free and within `CupReach 36` of Golden (same 10 s cap). The
  first ball is steered through Golden, its roll is forced (`u = 0`), and the dash delivers it (§1.5): JACKPOT (≈ 12K) →
  "Spend your jackpot!" (BUY MAX highlighted). Not delivered (busy/far cup): held, and the trip-2 flow repeats (≤ 3 trips).
- **Trip 3+:** client hints only, keyed on `stats.drops` (3: "Pour when your line glows!"; 5: "Train here while you rest!").
  Speed 6 → `JumpUnlocked`. The first affordable ability → "Abilities in the SHOP!".
- **Deleted:** the WAIT/NOW gates on trips 2-4, the trip-4 guarantee, `Reach`, `WaitCap`, `Trip4Cap`, `FullGains`.

## 9. File tree and owners
| Path | Owner | Purpose |
|---|---|---|
| `default.project.json` | gameplay-engineer | Unchanged (shared, client, server, `../../lib` → `ReplicatedStorage.Lib`) |
| `src/server/Main.server.luau` | gameplay-engineer | `World.Build()` then `Game.Start()` |
| `src/server/Game/init.luau`, `Ctx`, `KitConfig` | gameplay-engineer | Start/Step/state/Simulate*, Test (§10); kit config (§2-§3) |
| `src/server/Game/Players.luau` | gameplay-engineer | Records, characters, WalkSpeed, migration, death |
| `src/server/Game/Trips.luau` | gameplay-engineer | Pick-up, climb counter, decks (both ends), rail, pour intent, AFK, home |
| `src/server/Game/Balls.luau` | gameplay-engineer | Pour scheduler, weights, caps, sim jobs, jackpot roll, Wire batching, slam, leave |
| `src/server/Game/Machine.luau` | gameplay-engineer | Epoch, warp, Golden window, cup base and dash |
| `src/server/Game/Training.luau` | gameplay-engineer | Strength/Speed/Jump XP, levels, floor unlocks, first visits |
| `src/server/Game/Jump.luau` **new** | gameplay-engineer | Pads, SuperJump, the jump timeline |
| `src/server/Game/Stations.luau` **new** | gameplay-engineer | 12 stations, prompts, Train, AFK XP |
| `src/server/Game/Abilities.luau` **new** | gameplay-engineer | `onAbility` effects, charges |
| `src/server/Game/Events.luau` **new** | gameplay-engineer | Hype/FEVER, Golden Hour round hooks |
| `src/server/Game/Supersize.luau` **new** | gameplay-engineer | Prestige |
| `src/server/Game/Goals.luau` **new** | gameplay-engineer | NextGoal sources, Daily counters |
| `src/server/Game/Upgrades.luau`, `Stats.luau`, `Tutorial.luau` | gameplay-engineer | BUY MAX / ringReach; Floor leaderstat; rev 4 tutorial |
| `src/server/Game/Session.luau` **new** | gameplay-engineer | The headless pacing bot (tests only, §10) |
| `src/shared/Config`, `Layout`, `Motion`, `Formula`, `Wire`, `Sim/*` (incl. `Sim/Batch`), `CarryPose` | gameplay-engineer | §1, §4.3, §6, §10; `Batch` = pure drops/trips/arrive stats |
| `src/shared/StationPose.luau` **new** | ui-engineer (client-only visual) | Pure Motor6D poses for Run / Lift / Jacks |
| `src/shared/Theme.luau` | art-director | Gems, height bands, tiers |
| `src/shared/Content.luau` | game-designer | Every string (floors, gems, abilities, toasts, goals) |
| `src/shared/AudioIds.luau`, `audio/*` | audio-composer | Gem chimes, split bloop, jump, stations, FEVER layer, music |
| `src/shared/Models/*`, `src/server/World/*` | world-builder | §5; **delete** `Models/SlidePath.luau` and the slide build |
| `src/client/*` | ui-engineer | §9.1 |
| `tests/1x-4x_ge_*.luau` | gameplay-engineer | 10 shared layer, 11 twist, 12 arrive table (step 1); server tests from step 3 |
| `tests/5x-9x_qa_*.luau` | qa-playtester | §11 |

### 9.1 Client (ui-engineer; module names are suggestions, the APIs they consume are fixed)
`Fall/*`: Cruise kind, ring bursts and gem chimes per RingPass, gold + "×w" badges, split doubling, a tower-tracking
fall cam from floors 3+, tally colours by magnitude. `Machine`: 10 rings + cup (with the dash) from `Motion`, bin labels
from `binMult` (pop on Upgraded), locks/signs, peg flash. `Rail`: both ends, drop line + `Motion.lineRings` ×N tags,
ring-lane ticks, Home fade; **delete** slide following. `Jump`: the SUPER JUMP button on pads (Space/A), drive the HRP
by `Motion.jumpPos`. `Stations`: pose from `StationPose`, `Train(0)` on move input. `Hud`: 3 stat bars, ability button
+ cooldown ring, Hype bar, FEVER/Golden Hour timers, NextGoal line, BUY MAX. `Bands`: lighting by height. `Shop`:
Kit UI Shop with the abilities tab. `Tutorial`: rev 4 (§8); **delete** WAIT/LINED UP. Don't mount Kit Results/Podium.

## 10. Module APIs (server; `Handle` = Kit handle)
```lua
Game.Start(): ()      Game.Step(dt: number): ()      Game.state(h): GameState
Game.SimulateDrop(p: DropParams): BallMsg                      -- pure; no players
Game.SimulateDrops(n: number, o: { floor: number, x: number?, policy: ("now" | "line")?, seed: number?,
	balls: number?, reach: number?, golden: boolean?, slow: boolean?, split: boolean?, upgrades: Upgr? }):
	{ n, avgPay, avgBin, binHist, avgHits, avgRings, ringRate: { number }, gold, jackpots, nearMiss, avgFall,
	  p95Fall, maxFall, maxEvents, nudges, settles, outs, msPerBall, bytesPerBall }
Game.MeasureArrive(floor: number, n: number): { number }      -- mean s from release to each ring's y (fills Config.Fall.Arrive)
type DropParams = { floor: number, x: number, t0: number, seed: number, reach: number?, machine: MachineAttrs?,
	jackpot: boolean?, split: boolean?, steer: Steer?, upgrades: Upgr?, weight: number? }
type Steer = { ring: number?, targetX: number?, targetCup: boolean?, below: number?, accel: number }

-- Game.Test (headless; Kit.Server.Test underneath; ONE fake clock; no task.wait)
Test.start()  Test.reset()  Test.step(dt?)  Test.run(seconds, dt?)  Test.addFake(name?, id?): Handle
Test.pickUp(h): number                   Test.climb(h, studs)          Test.enterDeck(h, floor, side?): (boolean, string?)
Test.pour(h, seconds): { BallMsg }       Test.runTrip(h, floor, o: { policy: "now"|"line"?, jump: boolean? }?): TripResult
type TripResult = { balls, reps, total, hits, rings, gold, jackpot, slamAt, homeAt, xp: { strength, speed, jump }, tickets }
Test.jump(h, fromFloor, side?): { ok, reason?, to? }          Test.train(h, stationId, seconds): { xp: number, stopped: boolean }
Test.useAbility(h, id): (boolean, string?)                    Test.supersize(h, confirm): { ok, reason?, level? }
Test.upgrade(h, id, count?)  Test.grant(h, n)  Test.setLevel(h, "strength"|"speed"|"jump", level)  Test.setTutorial(h, n)
Test.setRing(k, x, dir)  Test.setCup(x, dir)  Test.warp(lead, duration, factor)  Test.golden(on)  Test.setHype(n)
Test.leave(h)  Test.liveBalls()  Test.outbox(h, name?)  Test.ballBytes(h)  Test.P(h)  Test.busyCup(s)  Test.shiftMachine(dt)  Test.skip(h)
Test.session(o: { minutes, seed?, walk: "anchors"|number?, jump: boolean?, afkShare: number?, policy: "now"|"line"? }):
	{ unlockAt: { number }, upgradeAt: { number }, supersizeAt: number?, jumpAt: number?, trips: { [floor]: number },
	  tripSec: { [floor]: number }, jackpots: number, levelUps: { number }, newEvery: number (max gap in s) }

-- Shared pure modules
Sim.drop(layout, cfg, p: DropParams): BallPath  -- { events, bin, landT, landX, hits, rings, ringMask, jackpot, nearMiss, nudges, settled, out }
Sim.rescore(layout, cfg, path, machine: MachineAttrs, reach): BallPath   -- RingPass re-test on an unchanged path
Formula.ballPay(c: { ballValue, pegValue, hits, bin, binPower, floor, rings, weight, split, supersize, fever, friendPct }): number
Formula.jackpotPay(c): number      Formula.jackpotP(n: number, mult: number): number      Formula.weights(N, M): { number }
Formula.balls(strength): number    Formula.walkSpeed(speed): number    Formula.jumpFloors(jump): number
Formula.xpNeed(level): number      Formula.cost(id, level): number?    Formula.buyMax(id, level, balance, count): (levels, cost)
Formula.binMult(bin, binPowerLevel): number   Formula.afkXp(topY, S): number   Formula.hypeGain(M): number
Formula.supersizeCost(S): number   Formula.bonus(S): number   Formula.floorReward(k): number   Formula.strengthXp(studs, N): number
Motion.tau(a, t): number   Motion.ringX(k, tau): number   Motion.ringRadius(a, t, reach?): number   Motion.cupX(a, t): number
Motion.railX(x0, dir, dt)  Motion.railDir(x0, dir, dt)  Motion.jumpPos(side, from, to, dt): (Vector3, boolean)
Motion.lineRings(floor, x, t, a, reach): { number }    -- rings the drop line is over (uses Config.Fall.Arrive)
Motion.sample(msg, t): (x, y, landed)   Wire.encode({ BallMsg }): buffer   Wire.decode(buffer)   Wire.size(msgs)
CarryPose.transforms(rig, t, carry)   StationPose.transforms(rig, kind, t): { [string]: CFrame }
```
Rules: `Test.step` drives every queue (no Heartbeat); `Test.session` < 60 s wall; every system ticks from `Game.Step`
(Kit Clock); no untimed waits; per-drop `pcall` (errors return unpaid weight); leavers' landed balls credited; solo works.

## 11. QA test hooks (must pass before each package ships)
1. **Sim per floor 1-10** (`SimulateDrops(2000)`): avgBin 8-14 on Low, settles < 1/200, outs 0, p95 fall ≤ 10 s on
   floor 10, maxEvents ≤ 120, ms/ball reported (≤ 3 on floor 10). No spawn overlaps a collider (floors × x −50..50).
2. **Wire:** a round trip with t0 ≈ 1.8e9 and y up to 266 keeps times within 1 ms and positions within 0.01. `sample`
   reaches the landing at `landT` (Cruise and Key included).
3. **Pay:** every `pay` = `Formula.ballPay` from its events; Σ pay = the credit; Σ w = N; Mega Split ≤ ×64.
4. **Rings:** pass rate per ring and floor; `avgRings` rises with floor; `policy "line"` beats "now" by ≥ 1.4× pay
   on every floor ≥ 2 (the twist pays for timing). Ring Reach and Golden Hour raise the rates.
5. **Jackpot:** 1 in 15-40 drops from your top floor (balls ≥ 24, policy "line"); 0 with no ring; ≤ 1 per drop;
   dash + search success ≥ 98% (otherwise it carries over); cup busy → carries over; tutorial trip 2 hits across ring and cup phases,
   including a busy cup (held, then delivered).
6. **Warp:** Ring Slow moves rings and cup at 40% for 20 s; a second one is refused with no cooldown spent; after
   activation every live ball's RingPass events match the warped rings (re-scored, re-sent), and the jackpot ball is unchanged.
7. **Trips:** both stair sides enter both deck ends; locked floor → bounce + toast; the climb counter blocks teleports;
   Home after the slam (≤ 14 s after the last release); death on a deck returns the stack; Pour is rejected off-rail.
8. **Jump:** locked below Speed 6; pad-only; target capped at topUnlocked; 0.8 s cooldown; lands and validates deck entry;
   Jump XP only. **Stations:** start/stop, occupied, moving away stops, XP/s = Formula.afkXp, Jacks locked before Jump.
9. **Abilities:** each effect + refusal rule (§1.9); Lucky Cup ×2 over 3 drops; Ball Burst ×2 Carry; prices via KitAction Buy.
10. **Events:** Hype reaches FEVER (solo target 12); FEVER pays ×2 on released balls; Golden Hour every 305 s with
    no winner payout (Currency 0); Supersize resets/keeps exactly per §1.11 and the bonus applies.
11. **Saves:** a rev 3 blob migrates; everything persists over removeFake/re-add; leaderstats Tickets / Best Drop / Floor.
12. **Pacing** (`Test.session`): first-run unlocks, upgrades, trip times and the first Supersize within GDD §2 bands.
13. **Load:** 5 fakes pouring 24 each on floor 10: ≤ 120 live, every drop slams, `Balls` < 20 KB/s per client
    (5 s window), the sim stays within 4 ms/frame. **World:** idempotent, ≤ 6,000 parts, every §5 anchor exists, stairs renders.

## 12. Build order: three packages, each ending in a green `check.sh`, the engineer tests and a Saved publish
**4B-1 Core redesign**, in five steps (advice #4); v28 stays the fallback until step 3 ships:
1. The pure shared layer (Config, Layout, Sim + Cruise, Wire, Formula, Motion); tests require only `RS.Shared.*`.
   Checkpoint: §11 tests 1, 2 and 4 in band, then **Layout is frozen**.
2. In parallel, the world-builder: tower, 10 decks, shafts, rings, mirrored stairs, pads and stations (placed, inert).
3. The server loop with the jackpot at p = 0 (weights, unlimited Strength, Ring Reach + BUY MAX, both stairs, both deck
   ends, home, locks + unlock celebration + first visits + Floor leaderstat, save migration), with the ui-engineer in
   lockstep (rings, bin labels, drop line). This is the first playable Saved build.
4. The roll and the dash, with the client's "THE CUP IS COMING!" moment.
5. Tutorial rev 4.
**Deleted:** LINED UP, OpenChance/kick-out, Pay.Gold, StackBonus, trip 2-4 gates, the carry/stat caps, their M1 tests.
**4B-2 (server built, GE 16):** Super Jump + pads, 12 stations + `Train`, Kit Shop skins/trails + 5 abilities, Hype/FEVER, the slide.
**4B-3 (server built, GE 17):** Golden Hour (Rounds), Supersize, Daily, Social,
NextGoal, the Biggest Drops wall, height-band lighting and backdrop, the tally colours, music, store art.

## 13. Conflicts resolved (items 1, 3 and 4 accepted by the advisor, #4; the GDD is being updated)
1. **Ring heights:** mid-gap (34, 58, `Y − 11`), not the GDD's `Y − 12`. 2. **Shafts:** 2 sparse rows + 1 kicker pair.
3. **Jackpot:** the drop-open roll + cup **dash** (§1.5). 4. **Tutorial:** trips 1-2 hold the first ball ≤ 10 s (§8). 5. **Big numbers:** int64 sinks clamp at 2^53; the balance caps at 1e300.
6. **Rail pause while pouring** (DESIGN ISSUE for game-designer, measured): on a moving rail (8/s) the pour sprays 42 studs
   and timing never pays (line/now 0.9-1.3×). With the rail paused while DROP is held and 16/s: 1.38-1.82×, mean 1.56×.
