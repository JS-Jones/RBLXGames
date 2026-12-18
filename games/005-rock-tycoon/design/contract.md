# Tech contract rev 2 (4B / M2): Rock Tycoon (owner: gameplay-engineer; at most 400 lines)

Inputs: `owner-notes.md` (binding block), `gdd.md` rev 1, `sheet.md`, `style.md`, `Content.luau`, `Theme.luau`.
Numbers live in `Shared/Config`, geometry in `Shared/Layout` (gameplay-engineer), spots in `Shared/Anchors` (world-builder).
**One player per server.** The world is one plot. The server keeps exactly one owner handle; tests use one fake at a time.

## 1. Reuse list
### 1.1 Kit (configured in `Game/KitConfig`; never rewritten)
| Kit part | Use and config |
|---|---|
| Handles, Store, Clock, Hooks, Net, RateLimit | `storeName = "RockTycoon_v1"`, `saveDefaults` = §6 (no `rev` key, see learnings). Every remote in §3 is a Net spec. |
| `Currency` | name "Cash", perPoint 0, minimum 0, winBonus 0, no round payout. Every game credit goes through `Ctx.credit` (finite, ≥ 0, balance ≤ 1e300). |
| `Score` | `leaderstats = {}`: `Game/Stats` owns StringValues **Cash** ("$1.2T"), **Best Drop** and IntValue **Rebirths**, so a balance over 2^63 never touches an IntValue. Top-10 = Best Drop via `commitBest` (clamped to 2^53), store `RT_BestDrop_v1`. |
| `Shop` (M2) | GDD §9 trails (kind `trail`), pickaxe skins (kind `skin`, Content.Kit.Kinds says "Pickaxes"), abilities `ability_magnet`, `ability_sprint`; `abilityNeedsRound = false`; `onEquip` sets `BallTrail`/`PickSkin`; `onAbility` = `Game/Abilities`. |
| `Prestige` (M2) | Rebirth: `base = 1e12, growth = 3, spendAll = true, cap = 1e300, curve = "pow", factor = 2` (**kit change, §10**), `reset` = `Game/Rebirth.reset`, `busy` refuses while pouring or mid-fall. |
| `Milestones` (M2) | GDD §10 tracks: pads, rocks, drops, areas, best, jackpots, rebirths (info). Rewards `k × Stats.avg(h)` (min $50). |
| `Daily` (M2) | 7-day streak + 3 quests; quests, streak and Goals pay max(min, min(k × last-10 average, 2% of the cheapest visible pad)) (rev 3.3, `fns.cheapest`); pool counted with `Kit.count`: rocks, drops, pads, centre, smelted, treks. |
| `Events` (M2) | `order = { "RichRocks", "DoubleSmelt", "GoldHour" }, length = 120, gap = 300, hype = { perPlayer = 15, min = 15, max = 15, fever = 30 }`, `feverMult = 2`. Effects in `Game/Events`. |
| `Boards` (M2) | `richest` (data.game.lifetime, mode max), `rebirths` (Prestige level). Kit Top = Best Drop. |
| `Robux` + `Offers` (M2) | GDD §13; every id 0 ("SOON") until the owner approves. Passes `mult` (x2 Cash 2, VIP 1.1); Big Backpack, Fast Furnace, Golden Pickaxe, Auto Carry read `KitPass_<Key>` in `Formula.derive`. Packs `amount = k × Stats.avg(h)`; `Config.Monetization.Enabled` = any id > 0; while false the server never runs can't-afford (`afford.busy` true, Pads skips the call) and the world/HUD hide booths, STORE, offers. Offers `afford.busy` = disabled or pouring/mid-fall; starter + Daily Deal per GDD. |
| `NextGoal` | sources from `Game/Goals` (GDD §11 priority). |
| Off | `Rounds`, `Lives`, `Podium`, `Collection`, `Social`, `Invites`, `Stations` (tycoon, solo: GDD §1). |
| `Kit.count`, `Kit.boost` | every counter; `Kit.boost(h)` = rebirth × passes × starter × FEVER (fixed per ball at release). |
| UI (ui-engineer) | `HudLayout` (every always-on HUD element is a slot; `HudLayout.check` in QA), `Format`, `Feedback`, `Tooltip`, `Feed`, `Tags` (rebirth chip), `ProgressMap` (6 areas), `Goals`, `Robux` (the store panel, generalised from 002's `Store.luau`: use it, fix the kit if needed, don't fork 002's), `BoardWall`, `Shop`, `Daily`. |
| World | `Booth.stand` (Pass Stand), `Booth.sign` (Cash booth), `NeonSign`, `Util`; `lib/Build`, `lib/Sfx`, `lib/HudKit`. |

### 1.2 Forked from game 002 (copied into this game, then adapted; `games/002` is never edited)
| 005 path ← 002 path | Changes |
|---|---|
| `shared/Sim/init.luau` ← `shared/Sim/init.luau` | Keep the deterministic 2D sim, exact integration, every-peg-collides, Keys/Cruise, the 8 elements (Bumper, Spinner, BouncePad, GoldPeg, Splitter + child, Portal, CometPeg, Vortex), Nudge/Settle. **Delete** rings, RingPass, cup, CupRim/Jackpot, steer-to-ring/cup, home ring. Spawn = `Layout.spawn(x)`. Layout is a parameter built per board state (§2.3). Keep `steer.targetX` (bottom rows only) for the first-drop search. |
| `shared/Sim/Collide.luau` | Copied unchanged. |
| `shared/Sim/Batch.luau` | `Batch.drops(n, o)` (stats per board), new `Batch.lanes(board, n)` (best lane), `Batch.pour(board, x, N, policy)` (aimed vs unaimed). Delete ring/arrive/trip code. |
| `shared/Wire.luau` | Rev 005-1 (§4.3): no owner, rings or ringMask; adds `vSum`, `kind`, `pegPop`. Events (13/15 B) unchanged. |
| `shared/Motion.luau` | Keep `sample` (replay) and `pingPong`. Delete rings/cup/rail/slide/carpet. Add belt time and position (§2.4) and the Cliff Belt chute x. |
| `shared/Formula.luau` | Same shape (pure, Config numbers), new maths (§5). Keep `weights(N, M)`, `releaseT`/`gapAfter` (0.2 s per ball). |
| `shared/CarryPose.luau` | Copied unchanged. |
| `server/Game/Balls.luau` | Keep the pour scheduler, reps ≤ 16, sim jobs within the frame budget, Splitter children, Wire batching every 0.1 s, the slam, credit on leave, per-drop `pcall`. **Delete** the jackpot roll, cup dash, Ring Slow rescore, rail. Release x = the server HRP x on the ledge. Reps carry heterogeneous values (§2.6). |
| `server/Game/Ctx.luau`, `Players.luau` | Same pattern (Ctx.credit, event, toast, dirty); Players: records, characters, WalkSpeed from `derive`, fall-off respawn, save/migrate, the solo gate (§8). |
| `server/Game/Guide.luau` | Pattern kept: the step is DERIVED from state (§2.9), never stored step-by-step. |
| `server/Game/Session.luau` | The pacing bot pattern (one fake, fake Clock, wall cap) with this game's loop (§9). |
| `client/Fall/*` (Audio, Balls, Camera, Drop, Fx, Tally), `client/FallMath.luau` | ui-engineer. **Same sounds, timings, camera, combo rungs, tally, slam.** Delete ring/gem/cup-dash code paths; bins come from `Bins` attributes; the camera frames the cliff board (`Layout.Board`); jackpot siren reused for the ×100 centre bin (M2). |
| `client/Elements.luau` | ui-engineer: adopt `Board.Pegs.Peg_<id>` with attribute `Element`; same hit effects, retinted by Theme. |
| `client/Carry.luau` | ui-engineer: overhead stack from `Carry`/`CarryKind`, ×N badge (unchanged pose). |
| `client/Pointer.luau`, `client/Guide.luau` | ui-engineer: the on-screen pointer + ground chevrons, targets from `GameState.guide` (§2.9). |
| `client/App.luau`, `Ctx.luau`, `Hud.luau` (DROP button), `Tutorial.luau` (intro card) | ui-engineer: patterns kept; HUD content new (§4.2). |
| `shared/Models/Mk.luau`, `Elements.luau`, `Ball.luau`, `Scenery.luau`; `server/World/Sky.luau` | world-builder: Mk unchanged; Elements and Ball retinted from Theme; Scenery trees reused for pines. |
| `shared/AudioIds.luau` | audio-composer: 002's group-owned IDs copied verbatim for M1 (Plink, Glug, Chime, Whoosh, Shimmer, Riser, Bin*, Sparkle, Slam, CoinRoll, Fanfare, Bell, Arpeggio, TicketRain, Whump, Unlock, Buy, Deny, Click, Siren), plus new names (Mine, RockBreak, Smelt, Gate, BeltHum, PadBuy) silent until uploaded. |

### 1.3 New in this game
Pads (tycoon buttons), mining and veins, backpack, tank → furnace → belt → gates → platform, the per-board layout and
bin splits, the best lane, the safety net, areas, elemental producers, Cliff Belt, rebirth reset.

## 2. Key decisions
### 2.1 Pads are data; everything is derived from owned pads
`Config.Pads[i] = { id, stage, chain, price, needs = { id }, needsDrop = bool?, area = bool?, effect = Effect }` in
GDD §7 order (ids = `Content.Pads` keys, **append-only**: never renamed or reused). Visible = not owned ∧ every `needs`
owned ∧ (`needsDrop`: stats.drops ≥ 1; pad 1 only) ∧ (area pads: every other pad of its stage owned).
`Formula.derive(pads, passes): Derived` folds every owned pad's effect into one table (pickaxe, swing, pack, walk,
tank, smelt, mold, platform, gates, pegRate, rows, types, bins, binBoost, areas, producers, autobelt). Nothing else is
stored, so saves, rejoin, rebirth and tests all rebuild the same state. Pure and QA-testable offline.

### 2.2 Buying (idempotent)
`Pads.buy(h, id, via: "step" | "click")`: loaded → exists → not owned ("owned", no charge) → visible ("locked") →
HRP within `Pads.Reach` 12 of the pad spot ("far") → rate 2/s → `Currency.spend(price)` ("funds"; a click then runs the
Kit Offers can't-afford flow, M2) → `Store.update`: mark owned → `Ctx.saveSoon(h)` → `World.applyPad(id, true)` →
reveal the next pads → GameEvent `PadBought`. Spend and mark happen in one server frame with no yield between them,
so a double step can never charge twice. Step-on = a 10 Hz server check of HRP inside the pad disc (r 4, ≤ 5 above);
one attempt per entry. **A pad arms only after the HRP has been outside its disc** (a pad that pops up under you
never buys itself; re-armed on leaving). A ProximityPrompt `BuyPrompt` (server Triggered) is the accessibility path
and calls the same function. **Rebirth never buys on step:** the altar opens the confirm card (GameEvent
`RebirthCard`); only KitAction `Prestige(true)` spends.
**Saves are coalesced:** `Ctx.saveSoon(h)` sets a dirty flag; `Players.step` flushes with `Store.save` (async, never
yields Step) at most once per 7 s, plus the 60 s autosave and the leave save. Test: 10 buys in 2 s → ≤ 2 writes.

### 2.3 The board is the cliff face, rebuilt per board state
- Plane z = `Layout.Board.Z` 9 (ball centres); back panel face z 5.5, pegs Ø1.6 × 6 span z 6..12, invisible front
  pane z 12.5; the panel and the pane are joined by side and top walls (no slot to fall into). Playfield x −60..60, y 0..252. Ledge deck x −62..62, z 0..6, top y 250. Balls spawn at (x, 252, 9),
  x = clamp(HRP.x, −56, 56).
- 16 row slots, row k at y = 236 − 13(k−1) (row 16 at y 41). Odd rows: 11 pegs x −50..50 step 10; even rows: 10 pegs
  x −45..45 plus a 002 side kicker capsule on each wall (no ball can rest between an edge peg and a wall). Slot id =
  `k*100 + col`. Re-frozen in 4A step 1 after the stuck/settle measurement (§9 test 1).
- **Element slots** are fixed per slot id (seeded shuffle of rows ≥ 4, 002's spacing rules: never a row end, never
  beside another element). Each type owns a fixed slot list in GDD §5.8 shares (Bumper 12%, Gold 10%, Spinner 8%,
  Bounce 6%, Splitter 5%, Comet 5%, 1 Portal pair entry rows 4-8 → exit ≥ 3 rows lower, 1 Vortex in rows 12-15). A
  type bought converts its slots in owned rows and in every row bought later; earlier types never move.
- `Layout.build(board: Board): BoardLayout` with `Board = { rows: number, types: { [string]: true }, bins: number }`,
  cached by `Layout.key(board)`; `Sim.compiled` caches per layout table. Server and clients build the same layout
  from replicated attributes (§4.1), so element visuals always match the sim.
- **Sim tuning (step 1 measured):** below the lowest built row an air drag (`Sim.AirDrag`: vx × 0.4 every 0.15 s, an
  anchor event each) and lateral caps after bounces (`VxCap` 10 pegs, `ElCap` 16 elements) make balls land near
  where they leave the pegs; without them the 244-stud fall drifted ~40 studs and a centre drop paid 0.6× random.
- **Bins** (always y 0..8): n ∈ {3, 5, 7, 9, 11, 13, 15}, equal widths 120/n (15 → 8 studs). Values per GDD §5.9.
  **M2 (rev 2):** at 15 bins a gold cup (7-stud mouth) drifts x −20..20 at 2.4 studs/s: `Layout.cupX(t)` (= `Motion.cupX`,
  server time, ping-pong from −20 at t 0); a landing within `Bins.Cup.Catch` of it pays ×100 instead of its bin
  (`path.jackpot`, wire flag 4). `layout.cup`/`cupX` are set at 15 bins; the world/client draw the cup at `cupX(now)`.
- **Gold Portals:** entries slots 604 and 807; warp = ×1.5 (`path.portal`, flag 16), out at `layout.PortalExit`
  (x 0, above row 14, vx 0); slot 1008 stays a plain peg. **Vortex:** slots 1306 and 1506 (centre line); the first
  holds 0.8 s and ×2 (`path.vortex`, flag 32), once per ball, then it falls straight to the centre bin.

### 2.4 Factory, belt and platform (pure belt time, no physics)
- **Tank:** FIFO list of rocks (`{ tier, rich? }`), cap `derive.tank`. Loading = HRP on `TankPad` (10 Hz check): moves
  every rock that fits from the pack, toast the rest.
- **Furnace:** while the tank has a rock, the belt runs and nothing blocks: take the oldest rock, after `smelt` s emit
  `mold` (+1 in Double Smelt) balls of that tier at belt s = 0, 0.4 s apart. Elemental producers (M2) emit a ball
  every 2 s at s = 0 while the belt runs. **No rocks are ever destroyed by a pause.**
- **Belt time:** one belt τ that advances only while running. workspace `BeltTauAt`, `BeltSince`, `BeltRunning`:
  `Motion.beltTau(a, t) = BeltTauAt + (BeltRunning and t − BeltSince or 0)`. A ball entered at τe sits at
  `s = min(L, Belt.Speed 8 × (τ − τe))`, `L = Layout.Belt.Length` (from `Anchors.BeltPath`), `Motion.beltPos(s)` → world.
- **Gates:** slot i sits at `Layout.Belt.GateS[i]`. On the server step where a ball's s crosses GateS[i] and gate i is
  owned at that moment, `v *= Config.Gates[i]`. Bought later = only balls not yet past it.
- **Platform:** a ball reaching s = L moves to `platform` if `count < derive.platform`; else the belt STOPS (all balls
  freeze in place, the furnace pauses, toast). It restarts the moment there is room. Platform list = runs
  `{ k, v, n }` (equal kind and value merge), oldest first.
- **Pick-up:** HRP within `Platform.Reach` 9 of the dais (10 Hz) with balls on it: every ball moves to `carry`
  (cap `Carry.Max` 2000). Carrying never blocks mining, loading or buying (owner: keep moving).

### 2.5 Mining
Vein ids are explicit and **append-only** in `Anchors.Veins` (`{ id = "quarry_07", pos, big }`); tier and rocks
come from `Config.Areas[area].veins` in the same order (test: counts equal per area).
`Mine(veinId)` starts holding, `Mine("")` stops; the server swings every `derive.swing` s while: area open, rocks left,
pickaxe ≥ tier ("NeedPickaxe"), HRP ≤ `Mine.Reach` 10 + vein radius ("TooFar"), pack not full ("PackFull"). Each
swing +1 hit; at `Formula.hits(tier, pickaxe)` a rock goes to the pack (`rich` during Rich Rocks), `veins[id] -= 1`,
`World.setVein(id, left)`. Moving out of reach or 1 s without a `Mine` refresh (the client resends every 0.5 s
while held) stops it. Clicks can't speed it: the server owns the swing clock.

### 2.6 The drop (002's pour, heterogeneous values)
`Pour(true)` while on the ledge (HRP in `Layout.Ledge.Zone`) with carry > 0 opens a drop: N = carried balls, M =
min(N, `Pour.Reps` 16); balls are taken oldest first into M groups by `Formula.weights(N, M)`; each rep carries
`w` (count) and `vSum` (Σ v of its group) and its look `kind` (the group's highest tier). One rep every 0.2 s at the
current server HRP x; release pauses; walking along the ledge sweeps. Rep pay (`Formula.repPay`, at release fixes
boost and Gold Hour): `floor(vSum × (1 + pegRate × pts) × bin × binBoost × comet × goldHour × boost)`; a Splitter child
is another rep with the same `vSum`. Slam: when closed, nothing queued and all landed (or `Slam.Grace` after 90%):
credit Σ pay, Best, last10, stats, `Kit.count`, GameEvent `Slam`. Caps: 60 live sims, 16 children per drop.
**First drop** (stats.drops 0): the server tries ≤ 16 seeds for the first rep (spread over frames) until it lands in
the ×2 centre bin; the 3 starter balls pay ≥ $30 by construction (bins ≥ ×1).
**Best lane:** after every board change, `Board.measure()` runs `Batch.lanes` (14 lanes of 8 studs over x −56..56,
≥ 120 balls per lane with fixed seeds per lane, spread over frames at ≤ 3 ms each, cached by `Layout.key` + bins)
→ workspace `BestLaneX`, `LaneMeans` (JSON). The old glow stays until the new result is ready. `Board.measureNow`
(synchronous) is for tests. The ×100 bin is aimable: pacing checks the aimed case too.

### 2.7 Areas
Area pads (`area1..area5`) open quarry, cave, magma, diamond, elemental. `World.applyPad` tumbles the gate boulders
(collidable until then). The Edge is open from the start. M1: `area2` plays the CRYSTAL CAVE banner and opens the cave
shell (veins in M2).

### 2.8 Safety net (last resort, owner)
Checked every 5 s; fires only when ALL hold: pack, tank, belt, platform and carry empty; no rock in the furnace;
no pour or drop in flight; no
reachable vein the pickaxe can mine (area open, tier ≤ pickaxe, rocks > 0); no producer owned; no visible pad
affordable; 60 s since the last one. Then 3 Starter balls ($10 each, before the drop's multipliers) land on the platform, toast
`SafetyNet`, `stats.nets += 1`. QA: 0 fires in both bots.

### 2.9 Guide (derived, `GameState.guide`)
`grab → drop → pick1 → tank → furnace → mine → load → wait → grab2 → drop2 → gate1 → fill → area1 → mineIron → done`,
each computed from state (carry, stats.drops, pads, pack, tank, belt, platform). `tutorial` saves only `intro` (card
seen) and `done`; `Guide.of` returns "done" whenever `tutorial.done` (also after rebirth). Targets: platform,
ledge, pad `Pad_<id>`, nearest Edge vein, TankPad, the area gate.

### 2.10 Leave, death, falls and rebirth (synchronous)
- **Leave** runs inside Kit `onLeave` with **no yields**: credit pours in flight (landed reps paid, the rest paid at
  their sim result, as 002), move carry and belt balls (current v) onto the platform (it may go over its cap), put the
  in-smelt rock back at the FRONT of the tank, then the Kit leave save.
- **Death or HRP.y < 150** (off the plot): respawn at the spawn; the carry goes back to the platform; the pack stays.
- **Rebirth runtime reset** via `Hooks.on("Prestige")` (after Kit's `reset` rewrote data.game): clear belt, furnace,
  carry and the P record; `World.resetPads()`; `World.setVein` for every vein; `Board.apply` + `Board.measure`;
  WalkSpeed and every attribute re-published; State pushed.

## 3. Remotes (`ReplicatedStorage.Remotes`, created by Kit `Net.Start`; specs in `Game/KitConfig`)
| Name | Kind / dir | Args | Validation / limits |
|---|---|---|---|
| `Pour` | event in | `bool` | loaded; HRP in the ledge zone; carry > 0 (false always allowed). 10/s, burst 12 |
| `Mine` | event in | `{str ≤ 24}` | "" = stop; else a known vein id + §2.5 checks. 6/s, burst 8 |
| `BuyPad` | function in | `{id}` | §2.2 (click path; distance 12). 2/s, burst 3 → `{ ok, reason?, balance }` |
| `SetAuto` | event in (M2) | `bool` | owns `autobelt` (or the Auto Carry pass). 2/s, burst 2. The belt is bought OFF; the choice is saved (`g.autoDrop`, kept through a rebirth) |
| `GameSync` | function in | none | 2/s → `GameState` |
| `GuideSeen` | event in | `{str ≤ 16}` | only `"intro"` (sets tutorial.intro). 2/s |
| `ClientError` | event in | `{str ≤ 300}` | client error beacon; works before load; 1/s burst 5 + 5/min per player → `Game/Beacon` ring (50) + DataStore `RT_ClientErrors_v1` key "ring" (30 s flush) |
| (kit) | KitAction | `CantAfford`, `Quote` | Kit Offers / Robux replace the planned CantAfford / StoreQuote remotes. A BuyPad click or a BuyPrompt press that fails for funds runs `Offers.cantAfford(h, "pad:<id>")`; a step or the auto-buy never does |
| `GameEvent` | event out | `(name, payload)` | to the owner only (§4.4) |
| `Balls` | event out | `buffer` | Wire batches every 0.1 s; first rep of a drop sent at once |
Kit `KitAction`: Sync, Buy, Equip, UseAbility, ClaimDaily, ClaimMilestone, Prestige, RobuxBuy (M2 items).
Anti-exploit: the client never sends positions, values or counts. Ball values exist only on the server; reps are
built from the server's carry list (ball ownership). A 10 Hz HRP sample flags a horizontal jump > `2 × walk × dt + 8`
as a teleport: mining, loading, pick-up and buying pause 2 s (falls and the respawn are exempt).

## 4. Replicated state
### 4.1 Attributes
**workspace:** `BeltTauAt`, `BeltSince`, `BeltRunning`, `BoardRows`, `BoardTypes` (comma list), `Bins`, `BinBoost`,
`BestLaneX`, `LaneMeans`, `TankCount`, `TankCap`, `PlatformCount`, `PlatformCap`, `PlatformValue`, `AutoDrop`,
`ChuteT0`, `AutoBelt` (owned: show the Cliff Belt; pad or Auto Carry pass), `Owner`, Kit `KitEvent*`, `KitHype`, `KitFeverEndsAt`.
**Player:** `Carry` (count), `CarryValue`, `CarryKind`, `Pack`, `PackCap`, `Pickaxe` (level 0-6), `Mining` (vein id
or ""), `MineHits`, `MineNeed`, `OnLedge`, `Pouring`, `BallTrail`, `PickSkin`, Kit `KitCoins`, `KitPrestige`,
`KitPass_*`, M2: `RichLeft` (s of the Rich Rocks boost), `MagnetUntil`, `SprintUntil` (server time). **Vein model:** `VeinId`, `Area`, `Tier`, `Rocks`, `Max`. **Pad model:** `PadId`, `Price`, `Chain`.
**Built model:** `BuiltAt` (server time; the client animates the build-in if recent).

### 4.2 `GameState` (GameSync + GameEvent `State`; owner only)
```lua
type GameState = { pads: { string }, visible: { string }, derived: Derived, pack: { string }, tank: { string },
	platform: { { k: string, v: number, n: number } }, carry: { n: number, value: number },
	veins: { [string]: number }, areasLeft: { [string]: number }, lifetime: number, best: number, avg: number,
	guide: string, guidePad: string?, guideMine: boolean (F3: on "wait", arrow to the nearest Edge vein), goal: { kind: string, id: string?, progress: number, target: number }?,
	stats: { rocks: number, drops: number, pads: number, smelted: number, jackpots: number, nets: number },
	tutorial: { intro: boolean, done: boolean },  -- the intro card never reshows once intro is true
	rebirth: { level: number, cost: number, mult: number } }
type Derived = { pickaxe: number, swing: number, pack: number, walk: number, tank: number, smelt: number,
	mold: number, platform: number, gates: { number }, pegRate: number, rows: number, types: { string },
	bins: number, binValues: { number }, binBoost: number, areas: { [string]: boolean },
	producers: { string }, autobelt: boolean }
```

### 4.3 `Balls` wire (rev 005-1, `Shared/Wire`)
Header 44 B: f64 t0, u32 ballId, u32 dropId, u8 flags (value 1 child, 2 comet, 4 jackpot bin, 8 auto), u8 kind
(`Config.BallKinds` index), u8 bin, u8 bins (count at release), f32 landT, f64 pay, f64 pegPop (one point at this
rep: vSum × pegRate × boost), u16 w, u8 nEvents, u8 trail. Events: 002's 13/15-byte format and kinds unchanged.

### 4.4 GameEvents
`State`; `Toast { key, params? }` (Content path); `PadBought { id }`; `PadDenied { id, reason, need? }`;
`RockMined { vein, tier, left, pack }`; `TankLoaded { n, kept }`; `Smelted { kind, n }`; `BeltAdd { id, kind, tau,
v }`; `BeltGate { id, gate, v }`; `BeltTake { ids }`; `Platform { count, value }`; `Grabbed { n, value }`;
`Slam { dropId, total, balls, reps, hits, best, newBest, lines, balance }`; `AreaOpened { area }`; `BoardChanged
{ rows, types, bins, boost }`; `SafetyNet`; M2: `RebirthCard` (Kit Prestige.preview + `locked`, `thisRun`, `lastRun`? (s), `lastRunText`? for Content.Rebirth.LastRun; the altar step or
prompt; confirm = KitAction Prestige(true)), `Rebirth { level, mult }`, `AutoBelt { n, value, travel }` (balls leave
the platform; the chute pours `travel` s later); `Slam` adds `auto`, `jackpots`. Kit: `Prestige`, `ServerEvent`, `Fever`.

## 5. Module APIs (server; `Handle` = Kit handle, `P` = the runtime record)
```lua
-- Game (init): wiring + test hooks
Game.Start(): ()   Game.Step(dt: number): ()   Game.state(h): GameState
Game.SimulateDrops(n: number, o: { board: Board, x: number?, seed: number?, value: number? }): DropStats
	-- DropStats = { n, avgPay, avgBinMult, binHist, avgPts, avgHits, avgFall, p95Fall, maxFall, maxEvents, nudges,
	--   settles, outs, msPerBall, bytesPerBall, children, comets }
Game.BestLane(board: Board): (number, { number })   -- lane centre x, lane means
-- Systems (each: Start(), step(dt), onJoin(P), onLeave(P) where relevant)
Pads.visible(h): { string }   Pads.buy(h, id, via): (boolean, string?)   Pads.owned(h, id): boolean
Mining.start(P, veinId): (boolean, string?)   Mining.stop(P)   Mining.left(veinId): number
Factory.load(P): (number, number)   -- loaded, kept     Factory.tank(): { string }
Belt.items(): { BeltItem }   Belt.running(): boolean   Belt.take(): ()   -- to the platform
Carry.grab(P): number   Carry.returnAll(P)   -- death/fall/leave: carried → platform
Balls.pour(P, on: boolean)   Balls.step(dt)   Balls.onLeave(P)   Balls.liveCount(): number
Board.current(): Board   Board.layout(): BoardLayout   Board.apply()   Board.measure()
SafetyNet.check(P): boolean   Guide.of(P): string   Goals.next(h)   Stats.avg(h): number
Rebirth.reset(h, d) / busy(h): string? ("locked" | "busy") / after(h, level) (Hooks Prestige) / card(P)
Pads.onPrompt(P, prompt): (ok, reason?)   AutoDrop.set(P, on)   Balls.openAuto(P, runs, delay)   Balls.clear(P)
Beacon.report(h, line): boolean   Beacon.ring   Abilities.use(h, item) / magnet(P) / walk(P)
Events: the kit's schedule; effects read KitEventKind/Active (Mining rich, Factory +1, Balls ×2); a manual slam adds hype
-- Shared pure modules
Formula.derive(pads: { [string]: boolean }, passes: { [string]: boolean }?): Derived
Formula.hits(tier: string, pickaxe: number): number   Formula.repPay(c: { vSum, pegRate, pts, bin, binBoost,
	comet: boolean?, goldHour: boolean?, boost: number }): number
Formula.weights(N, M): { number }   Formula.groups(list: { {k,v,n} }, M): { { w, vSum, kind } }
Formula.binValues(n): { number }   Formula.visible(pads, id): boolean   Formula.ballValue(kind, rich): number
Layout.build(board): BoardLayout   Layout.key(board): string   Layout.spawn(x): (number, number)
Layout.binAt(x, n): number   Layout.Ledge.Zone   Layout.Belt { Length, GateS, Path }   Layout.walk(a, b): number
Motion.sample(msg, t)   Motion.beltTau(a, t)   Motion.beltPos(s): Vector3   Motion.chuteX(t0, t)
Sim.drop(layout, cfg, p)   Batch.drops(n, o)   Batch.lanes(board, n)   Batch.pour(board, x, N, policy)
Wire.encode(msgs)   Wire.decode(buf)   Wire.size(msgs)   CarryPose.transforms(rig, t, carry)
-- World (world-builder), called by the game
World.Build(): Model   World.applyPad(id: string, animate: boolean)   World.resetPads()
World.setBoard(layout: BoardLayout, rows: number)   World.setBins(n: number, values: { number }, boost: number)
World.setVein(id: string, left: number)   World.padSpot(id: string): CFrame   World.spawnPad(id): Model   World.removePad(id)
```
Rules: every system ticks from `Game.Step` (Kit Clock); no `task.wait` in game logic; every wait has a timeout;
per-drop `pcall` (an error refunds the unpaid balls to the platform); character code uses CharacterAdded +
`WaitForChild("Humanoid", 10)`.

## 6. Saved data (`data.game`, store `RockTycoon_v1`)
```lua
{ pads = { [id]: true }, veins = { [veinId]: number },   -- only touched veins; absent = full (they never regrow)
  pack = { string }, tank = { string },                  -- tier ids; "stone*" = a Rich Rocks rock
  platform = { { k, v, n } },                            -- default { { k = "starter", v = 10, n = 3 } }
  autoDrop = false, tutorial = { intro = false, done = false },
  stats = { rocks, drops, pads, smelted, jackpots, nets, treks }, lifetime = 0, last10 = { number } }
```
Plus `savedAt` (server time) and `saveSeq` (+1 per write). Kit keys: `coins`, `best`, `prestige`, `shop`, `daily`,
`miles`, `robux` ledger. Areas, levels and the board are derived (§2.1). Leave: §2.10. Saves: §2.2 (coalesced).
**Load guard:** unknown pad and vein ids are dropped; vein counts clamped to [0, max]; a loaded blob whose `saveSeq`
is lower than the session's last write (a stale read after a fast rejoin) is retried 3 × 2 s before use, so a solo
rejoin never rolls back. **Rebirth reset:** pads, veins, pack, tank,
platform (back to the 3 starters), lifetime → defaults; stats, tutorial, Kit keys and the AUTO choice (`autoDrop`) kept.

## 7. World anchors (world-builder; under `workspace.World`; `World.Build()` idempotent, ≤ 6,000 parts)
Positions come from `Shared/Anchors` (world-builder, pure data, read by Layout): `Spawn`, `Platform { center,
radius }`, `Ledge`, `TankPad`, `Furnace`, `BeltPath { Vector3 }` (furnace mouth → platform chute, ~110), `GateS { 8 }`,
`Pads { [id]: CFrame }` (all 81 + Rebirth), `Veins { [area]: { { pos, big } } }` (counts = Config), `Areas { [id]:
{ gate: CFrame, trailhead, zone: { cf, size } } }`, `Rack`, `Elementals { [id]: CFrame }`, `AutoBelt`, `Altar`.
| Anchor | Contract |
|---|---|
| `Plot`, `Spawn` (SpawnLocation), `Railings` | style "Layout notes"; spawn (0, 250, −115) facing south |
| `Board.Panel`, `Board.Frame`, `Board.FrontPane` | §2.3; FrontPane invisible, CanCollide on |
| `Board.Pegs.Peg_<id>` | every slot of all 16 rows, one direct-child BasePart per slot, attributes `PegId`, `Row`, `Element`; `World.setBoard` shows owned rows, swaps element looks (002 `Models/Elements`) |
| `Board.Bins.Bin_<i>`, `Board.BinLabels.Value_<i>` | rebuilt by `World.setBins`; slab attribute `Bin`, SurfaceGui TextLabel `Value` |
| `Ledge.Deck`, `Ledge.DropLine` | DropLine = Neon strip along the lip (the client lights the best lane) |
| `Platform.Dais`, `Platform.Sign` | Ø 16 at `Anchors.Platform` |
| `Factory.Tank`, `Factory.TankPad`, `Factory.Furnace.Mouth`, `Factory.Belt`, `Factory.Gates.Gate_<i>` | built by `World.applyPad` (tank, furnace → furnace + belt, gate1..8); `Tank.Counter` SurfaceGui |
| `Factory.Elementals.<water\|fire\|lightning\|void>`, `Factory.AutoBelt`, `Factory.Chute` | M2 |
| `Rack` | pickaxe rack; shows the owned pickaxe level |
| `Pads` (folder) | `Pad_<id>` from `Models.Pad.build`, spawned/removed by `Game/Pads` via `World.spawnPad`; `BuyPrompt` inside |
| `Veins.Vein_<id>` | Model, PrimaryPart `Core`, attributes §4.1; `World.setVein` shrinks, 0 = flat stump |
| (rev 3 ids) | Economy rev 3 (2026-12-18, pre-launch): `magma_01..24` and `diamond_01..20` renumbered, quarry/cave spots moved; ids stay explicit. Every vein has a no-jump PathfindingService path from the tank pad (v40). |
| `Areas.<id>.Gate` / `.Zone` / `.Trail` / `.Landmark` / `.Arch` | Gate collidable until opened; Zone = ZoneVolume (attribute `Zone`); Arch.Sign.Gui.Line2 = live rocks left (attributes `RocksLeft`, `RocksMax` on `Areas.<id>`) |
| `Rebirth`, `BoardWall`, `Booths`, `Pebble` (Goals board) | M2: Rebirth (altar, from `area5`; Count SurfaceGui), BoardWall.BoardFace (KitBoardFace), Booths.PassStand/CashSign/StarterSign (Kit Booth), Pebble KitAction Goals; `Board.Sockets` = next-row ghost rings; `Factory.Chute.Hopper` slides MinX..MaxX |
| `Scenery` | mountain, valley, river, pines (non-colliding where off-path) |
Attributes on `workspace.World`: `HeroCamera`, `HeroCameraAlt` (CFrame), `PartCount`.
**Model names** (`src/shared/Models`, style.md "Model list"): `Plot.build/railing/spawn`, `Board.build/peg/ledge`,
`Bins.build/jackpot`, `Factory.platform/tank/furnace/belt/gate/autoBelt`, `Ball.build/rock/carryStack`,
`Mine.vein/stump`, `Pad.build/rebirth`, `Gear.rack/pickaxe/backpack`, `Area.gate/trail/edge/quarry/cave/magma/core`,
`Elemental.water/fire/lightning/void`, `Scenery.build`.

## 8. Solo servers and performance
- **One player per server:** the place's `serverSize` = 1, set through Open Cloud on every publish
  (`PATCH /cloud/v2/universes/{u}/places/{p}?updateMask=serverSize`, from `game.json` `"serverSize": 1`). Slots are
  reused across games: `store_page.py` writes it from `game.json` on every publish and reads it back (done).
- **Fallback in the game:** a second real player is kicked with a friendly `Content` "This mountain is taken. Rejoin
  for your own!" (serverSize 1 makes it rare). Studio/headless: fakes are allowed (tests use one).
- **GameEvent `State`** is coalesced: a dirty flag, pushed at most 4 times per second.
- **Budgets:** ≤ 16 reps per pour + ≤ 16 children, ≤ 60 live sims, sim ≤ 4 ms/frame (best-lane batch ≤ 3 ms), Wire
  < 12 KB per 16-rep pour; belt ≤ 150 balls (client pooled parts), platform shows ≤ 40 balls + a badge; world
  ≈ 3,200 parts at full build (measured 3,165 on v46; hard cap 6,000); `StreamingEnabled` false.

## 9. Test hooks (`Game.Test`; Kit.Server.Test underneath; one fake Clock; no task.wait)
```lua
Test.start()  Test.reset()  Test.step(dt?)  Test.run(seconds, dt?)  Test.addFake(name?, id?): Handle  Test.P(h)
Test.grant(h, cash)  Test.setPads(h, { id })  Test.buy(h, id): (boolean, string?)   -- moves the fake to the pad first
Test.moveTo(h, where: string | Vector3)    -- fakes have a virtual HRP; names: "platform" "ledge" "tank" "pad:<id>" "vein:<id>"
Test.mine(h, veinId, seconds): number      -- rocks gained       Test.load(h): number
Test.waitPlatform(h, n, maxSeconds): boolean                     Test.grab(h): number
Test.pour(h, x?): SlamResult               -- pours everything at x (default: ledge centre), steps until the slam
Test.drop(h, x?): SlamResult               -- grab + ledge + pour
Test.setVeins(h, { [id]: number })  Test.setPack(h, { string })  Test.setTank(h, { string })
Test.setPlatform(h, { {k,v,n} })  Test.setCarry(h, { {k,v,n} })  Test.stepOn(h, padId): (boolean, string?)
Test.rejoin(h): Handle  Test.fallOff(h)  Test.die(h)  Test.saveCount(h): number  Test.measure(board) -- synchronous
Test.leave(h)  Test.outbox(h, name?)  Test.liveBalls()  Test.belt()
Test.safetyNet(h): boolean   Test.rebirth(h, confirm): ActionResult   Test.forceEvent(kind?, s?)   Test.setAuto(h, on)
Test.clientError(h, line): (ok, res)   Test.errorRing()   Test.prompt(h, padId): (ok, reason?)  -- the BuyPrompt path
Test.session(o: { minutes, seed?, policy: "model" | "careless" | "worst", aim: boolean?, wallMax: number? }): SessionResult
-- SessionResult = { lifetimeAt = { [1e3|1e6|1e9|1e12]: min }, padAt = { [id]: min }, areaAt = { [id]: min },
--   rebirthAt: number?, gaps = { median, longest }, nets: number, rocks = { [area]: { mined, total } },
--   drops: number, minutes: number, wall: number, truncated: boolean }
```
`Session` plays like GDD §12's model (cheapest visible pad first, best reachable rock, walk time = `Layout.walk / walk`,
real mining/smelt/belt/sim on the fake Clock; `careless` = a random visible pad, never aims). Real sims for every
drop, big clock steps while walking. Wall ≤ 120 s per call (use `--per-file`). `Test.moveTo` and Session clock
steps are exempt from the teleport check.
**QA checks:** (1) sim per board state: settles < 1/200, outs 0, p95 fall ≤ 15 s at 16 rows (measured 12.2 pegs, 13.7 full), maxEvents ≤ 200,
measured bin means vs GDD §12 (±15%); (2) Wire round trip; (3) pay: Σ pay = credit, Σ w = N (Splitter children excluded), Σ vSum = carried value;
(4) aimed (best lane) ≥ 1.2× unaimed per split level; (5) pads: order, visibility, funds, distance, idempotent double
buy, rate; (6) mining: reach, tier, pack full, swing pacing under spam, veins saved and never regrow; (7) factory:
FIFO, smelt time, belt stop/restart on a full platform, gates only after purchase; (8) leave mid-pour/mid-belt
(nothing lost), rejoin rebuilds from pads in < 2 s; (9) safety net never fires in both bots, fires in the exact
empty state; (10) pacing vs GDD §2 bands; (11) world: idempotent, every §7 anchor, part count; HudLayout.check.

## 10. Kit change (4A, backward compatible; REQUEST for kit)
`Kit.Prestige`: new settings `curve = "linear" | "pow"` (default "linear") and `factor` (default 2).
`mult(h)` = `1 + bonus × level` (linear, unchanged) or `factor ^ level` (pow). `preview` fills `bonus`/`nextBonus`
from the same function, so `Kit.boost`, `Tags` and the UI follow. Header and README updated. kitdemo test
(`scripts/kitdemo/tests/150_kit_fixes.luau`): linear preview byte-identical to today; pow with factor 2 gives 1, 2,
4, 8 over three requests and `Kit.boost` = 8; `cap = 1e300` lets the 1e12 × 3^n cost run past 2^53.

## 11. Conflicts and requests
1. **Jackpot width:** GDD §5.9 says a 4-stud cup; a Ø5 ball can't enter it. The ×100 bin is the normal 8-stud centre
   slot with the cup look (geometry wins; QA measures its rate). Not a design change, so no DESIGN ISSUE.
2. **Ledge:** the ball plane sits at z 9 (past the 6-stud ledge lip) so balls pour visibly off the lip; the board
   panel stands 5.5 studs proud of the cliff face, framed by the buttresses (world-builder).
3. serverSize 1: done by the Producer (`store_page.py`, read back). The advisor approved rev 1 with §2.2/§2.10 fixes.
4. **REQUEST for kit:** §10 (gameplay-engineer does it in 4A step 1, with the kitdemo test, before the rebirth work).
5. Store client: `Kit.UI.Robux` (generalised from 002's `Store.luau`), not a fork, per RULES (kit first; fix the kit).

## 12. File tree and owners
| Path | Owner | Purpose |
|---|---|---|
| `default.project.json`, `game.json` (`serverSize`) | gameplay-engineer | Rojo tree (shared, client, server, `../../lib` → `ReplicatedStorage.Lib`) |
| `src/server/Main.server.luau` | gameplay-engineer | `World.Build()` then `Game.Start()` |
| `src/server/Game/init.luau`, `Ctx`, `KitConfig`, `Players` | gameplay-engineer | wiring, Step, Test (§9); kit config (§1.1); records, solo gate, saves |
| `src/server/Game/Pads`, `Mining`, `Factory`, `Belt`, `Carry`, `Balls`, `Board` | gameplay-engineer | §2.1-§2.6 |
| `src/server/Game/SafetyNet`, `Guide`, `Goals`, `Stats` | gameplay-engineer | §2.8, §2.9, NextGoal + counters, leaderstats/avg |
| `src/server/Game/Rebirth`, `AutoDrop`, `Abilities`, `Beacon` (M2) | gameplay-engineer | rebirth, Cliff Belt, Rock Magnet/Sprint, client error ring; Kit extras wired in `KitConfig` (data in `Config`) |
| `store/products.json` | gameplay-engineer | GDD §13 passes/products (ids 0 until the owner says go) |
| `src/server/Game/Session` | gameplay-engineer | pacing bot (tests only) |
| `src/shared/Config`, `Layout`, `Formula`, `Motion`, `Wire`, `Sim/*`, `CarryPose` | gameplay-engineer | §2, §4.3, §5 |
| `src/shared/Anchors.luau` | world-builder | pure spot data (§7) |
| `src/shared/Models/*`, `src/server/World/*` | world-builder | §7 builders, `World.*` API |
| `src/shared/Theme.luau` | art-director | tokens (exists) |
| `src/shared/Content.luau` | game-designer | strings (exists; add `Solo.Taken`) |
| `src/shared/AudioIds.luau`, `audio/*` | audio-composer | §1.2 (002's IDs copied in 4A step 1 by gameplay-engineer for the client) |
| `src/client/*` | ui-engineer | Fall feel: a **Plunge** stage for Cruise segments > 1 s (002 Whoosh + Riser, speed streaks), a camera tuned for 250-stud travel; Fall/*, Elements, Carry, Pointer, Guide, App, Ctx, Hud, Tutorial, Pads, Mining, Belt, Platform, Ledge, Backpack, Zones, Banner, Main.client |
| `tests/1x-3x_ge_*.luau` | gameplay-engineer | shared layer, server loop, kit change |
| `tests/5x-9x_qa_*.luau` | qa-playtester | §9 QA checks |

## 13. M1 / M2 (GDD §17) and build order
**M1 (4A):** 1. (hard gate) Kit Prestige change + kitdemo test; the forked Sim with a golden test (same x + seed →
byte-identical events on a pegs-only layout, before and after each cut); measure EVERY board state (rows 3-16, each
element type, bins 3-15) → economy.py inputs before prices freeze; Layout frozen. 2. Pads 1-28,
`derive`, Players/saves, solo gate. 3. Mining + veins (Edge, Quarry), pack, tank, furnace, belt, gates 1-3, platform,
carry. 4. Balls (pour, reps, slam, first-drop search), Board (rows 1-8, bumpers, bins 3/5/7, Bin Boost 1), best lane.
5. Safety net, Guide, Goals line, Stats; `Session` (stages 1-2 bands). Cave shell banner on `area2`.
**M2 (4B):** stages 3-6 pads, cave/magma/diamond veins, elementals, Cliff Belt + chute, Rebirth (Prestige pow), Shop,
GOALS, Daily, Events/FEVER, boards, Robux/Offers (ids 0), the full `Session` to $1T and rebirth.
