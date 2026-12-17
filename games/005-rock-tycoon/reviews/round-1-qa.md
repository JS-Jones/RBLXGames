# Round 1 QA: Rock Tycoon M1 core (Saved v33, slot 3)

Run: `python3 scripts/luau_test.py 005-rock-tycoon --version 33 --per-file --jobs 3 tests/*.luau` on a real headless
server (World.Build + Game.Test hooks, fake Clock, one fake owner). Every number below comes from that run.

## Test results

**RESULT: 40 passed, 6 failed (11 files, 46 tests).**

| File | Owner | Pass / total | Notes |
|---|---|---|---|
| 10_ge_golden | GE | 3/3 | fork replays 002's sim byte for byte |
| 11_ge_board_rows | GE | 1/1 | |
| 12_ge_board_bins | GE | 1/2 | FAIL aimed/unaimed at GDD stage 4 = 1.18 (< 1.2); see M-4 |
| 13_ge_board_types | GE | 1/1 | |
| 20_ge_core | GE | 11/11 | |
| 21_ge_session | GE | 2/2 | model + careless bots, 0 nets |
| 50_qa_world (new) | QA | 5/6 | FAIL `Content.Solo.Taken` missing (m-1) |
| 60_qa_integration (new) | QA | 6/10 | FAIL bought pads never removed (B-1, 2 tests); guide gaps (M-1, M-2); client mine reach (m-3) |
| 70_qa_solid (new) | QA | 2/2 | every peg collides |
| 75_qa_exploits (new) | QA | 5/5 | |
| 80_qa_pacing (new) | QA | 3/3 | |

What passed (ran, not assumed):
- 86 modules load (Shared, Server.Game, Server.World, Lib; client FallMath + HudSlots).
- World.Build: every contract §7 anchor, 168 peg slots with Row attributes, 55 veins with PrimaryPart + attributes,
  1,172 parts at build, 1,343 with every stage 0-2 pad built + spawned and 15 bins (budget 3,000 / 6,000), 0 unanchored,
  idempotent (same model, same count, one World). resetPads clears the factory and closes gates. All 27 model builders
  build with a PrimaryPart.
- **Bins always at the bottom:** 3/5/7/9/11/13/15 all sit at y <= 8 across x -60..60; split5/split7 bought in game
  rebuild `Bin_i` at the layout's centres with the right `Bin`/`Value` attributes and labels; Bin Boost shows x10 on the
  centre and pays >= x1.25.
- **Every peg collides:** M1 board (r8, bumpers, 7 bins) and full board (r16, all types, 15 bins): every shown peg /
  element / kicker part has a sim collider at its spot (worst art overhang 0.25 studs, a kicker), 112 drops each,
  56 replayed through Wire + Motion.sample at 240 Hz: worst overlap 0.22 studs, 0 samples deeper than 0.5. Pegs never
  hit in 112 spread drops: 1 (M1, edge peg 701) and 6 (full).
- **Opening on the real world:** fresh save = 0 pad models, PlatformCount 3 / $30; walking into the dais grabs 3
  (Carry 3, CarryKind starter); Pour off the ledge ignored; on the ledge Pouring flips, first drop paid **$78**
  (>= $30), KitCoins = the slam, then exactly one model `Pad_pick1` (with BuyPrompt). Pickaxe -> tank -> furnace by
  step-on build Rack.Pickaxe, Tank, TankPad (at its anchor), Furnace, Belt (length = anchor).
- **Every M1 pad (28) buildable in the world:** each one spawns when visible, on ground, with nothing collidable in its
  standing volume; Gate_1-3 built at their belt slots; quarry and cave gates open; BoardRows 8, Bins 7, BinBoost 1.25,
  BoardTypes Bumper; the world board matches the layout (rows 1-8 shown with bumpers where the layout says, 9+ hidden).
  No two pads that can be visible together share a spot (200 random buy orders over all 81 pads).
- **Veins:** the model goes 3 -> 2 -> 1 -> 0 (stump) as rocks come out; Mining/MineHits attributes move; a rejoin on a
  "fresh server" world (all veins reset to full first) restores edge_01 = 0, edge_02 = 2, others full; areasLeft 41.
- **Tank -> furnace -> belt -> platform:** stepping on the tank pad loads; tank + furnace + belt + platform = 3 at every
  0.25 s step; 3 stone balls ($15) on the platform in 21.5 s.
- **Gates:** a ball already past gate 1's slot when gate 1 is bought stays $5; the next gets $7.5; iron through gates
  1-3 = $84.375; PlatformValue follows; BeltGate events fire.
- **Safety net, last resort:** 0 fires over 130 s with the pickaxe affordable, 0 with Edge rocks left (broke), 0 with
  a rock in the tank; exactly 1 in the true dead end (3 starters back, one SafetyNet event). Both bots: 0 nets.
- **Exploits:** Pour/Mine/BuyPad with wrong types rejected; unknown pad "bad", locked "locked", far "far";
  GuideSeen("done") can't finish the tutorial; SetAuto refused without the Cliff Belt; burst limits hold (BuyPad <= 3,
  Mine <= 8, Pour <= 12); 60 pour on/off toggles while sweeping keep all 70 balls (Σw = 70, credited = lifetime, no
  open drop, no live sims); a teleport pauses pick-up for 2 s; a second fake can't take the plot.
- **HUD:** `HudLayout.check(HudSlots.slots, HudSlots.opts)` = 0 problems on every device (phone, small phone, tablet,
  laptop, desktop/4K).

## Pacing (GDD §2 / §12; real sim, fake Clock; M1 = to the Cave Door, pad 28)

| Metric | GDD band / model | Model bot (aims) | Model bot, never aims | Careless bot (GE test 21) |
|---|---|---|---|---|
| First 3 pads bought | <= 60 s | **29 s** | 32 s | n/a |
| Lifetime $1K | 4-6 min (model 4.9) | **4.7 min** | 6.1 min | 6.4 min |
| Pads by minute 5 | >= 12 | **14** | 13 | 13 |
| Quarry bridge (area1) | model 3 min | **2.8 min** | 3.8 min | 4.1 min |
| Cave Door (area2) | model 25 min | **26.0 min** (+4%) | 34.9 min | 32.5 min |
| Lifetime at the Cave Door | model $144K | $151K | $152K | $153K |
| Pad gap median / longest | <= 100 s / <= 6.5 min | **19 s / 181 s** | 25 s / 178 s | 22 s / 320 s |
| Safety-net refills | 0 and 0 | **0** | 0 | 0 |
| Rocks used by the Cave Door: Edge / Quarry | model 21/45, 222/800 (whole game) | 10/45, 162/800 | 16/45, 218/800 | 20/45, 202/800 |
| Trek, full pack at the Quarry incl. walk back | 45-200 s | **45 s** at the bridge (8 s mining + 36 s walking, mean iron vein; 35 s to the nearest), 50 s at stage 2 end | | |
| Aimed vs unaimed (same board) | >= 1.2x | stages 1-3 >= 1.2; **stage 4 = 1.18** (GE test 12) | cave 26.0 vs 34.9 min = 1.34x slower unaimed | |

Verdict: M1 pacing is **inside every band** (the trek sits on its 45 s floor). $1M / $1B / $1T and rebirth can't be
measured until M2 (no cave veins yet).

## Issues (priority order)

### BLOCKER
**B-1 Bought pads never disappear.** Owner: **gameplay-engineer** (`src/server/Game/Pads.luau:75`) + **world-builder**
(`src/server/World/init.luau`, no `World.removePad`). `Pads.refresh` calls `Ctx.world("removePad", id)`, but World has no
`removePad`, and `Ctx.world` silently returns nil. Every bought pad stays standing with its name, price and (client) the
pulsing "affordable" glow; the next pad of a chain spawns on top of it (`Pad_pick1` and `Pad_pick2` overlap at the rack).
Repro: tests/60 "the first buys" and "every M1 pad": after 28 buys, 28 stale models. The tycoon's core "button vanishes,
thing appears" feedback is broken and the player can't tell bought pads from new ones.
Fix: add `World.removePad(id)` (destroy `Pads.Pad_<id>`; optional sink/fade using the `BuiltAt` pattern) and make
`Ctx.world` record an error for a missing function so this can't hide again.

### MAJOR
**M-1 Guide step "fill" can't be finished by doing what it says.** Owner: **gameplay-engineer**
(`src/server/Game/Guide.luau:63`) with **ui-engineer** (`src/client/Guide.luau:106`, `src/client/Hud.luau:187`) and
**game-designer** (`Content.Guide.FillPack`). After gate1 the line reads "12/14 Fill your backpack!" and the arrow points
at an Edge vein, but the step only ends when the **pack5 pad ($14)** is bought. Repro: tests/60 "guide": fill the pack
to 3/3, the step stays "fill". New players mine the Edge dry following the arrow (Edge rocks are finite) and never get
pointed at the Backpack pad. Fix: make the step "Buy the BACKPACK!" targeting `Pad_pack5` (and keep FillPack, if
wanted, as its own step that ends when the pack is full).

**M-2 Guide step "area1" points at a pad that doesn't exist for 7 more purchases.** Owner: **gameplay-engineer**
(`src/server/Game/Guide.luau:66`) + **ui-engineer** (`src/client/Hud.luau:256`, guide text wins over the goal line).
After pack5 the line says "13/14 Buy the ROPE BRIDGE!" but `Pad_area1` appears only after row4, pegv1, smelt2, split5,
row5, gate2, pick2 (visible then: row4, smelt2, split5, gate2, pick2). No arrow (Pads.spot = nil), and the useful
next-goal line ("BUY ROW 4!") is hidden behind the guide text. Repro: tests/60 "guide". Fix: while area1 isn't
visible, the step should be "buy the next pad" (target the cheapest visible pad, or fall through to `Goals.next`), and
switch to the bridge when it appears.

**M-3 BuyPrompt does nothing.** Owner: **gameplay-engineer** (`src/server/Game/init.luau:116` bindRemotes; prompt made in
`src/shared/Models/Pad.luau:42`). Every pad shows a "Buy [F]" ProximityPrompt (and a tap button on mobile), but no
server `Triggered` handler and no client `BuyPad` call exists (grep: no `Triggered`/`BuyPad` use anywhere). Contract
§2.2 names it the accessibility path. Repro: stand near any pad, press F or tap Buy: nothing. Fix: connect
`ProximityPromptService.PromptTriggered` on the server for prompts named `BuyPrompt` -> `Pads.buy(P, PadId, "click")`
(the funds reason already fires PadDenied), or remove the prompt.

**M-4 Aimed / unaimed below 1.2x on the stage 4 board (1.18).** Owner: **game-designer** (GDD §2 band) with
**gameplay-engineer** (`tests/12_ge_board_bins.luau:81`). The GDD itself says "measured 1.18-1.45"; either widen the
band to >= 1.15 for stage 4 or nudge the stage-4 bin values so the best lane pays >= 1.2x. M2 board, not M1-blocking.

### MINOR
**m-1 `Content.Solo.Taken` missing.** Owner: **game-designer** (`src/shared/Content.luau`; used at
`src/server/Game/Players.luau:215`, contract §12 "add Solo.Taken"). The hardcoded fallback text is used today.

**m-2 Duplicate toasts.** Owner: **gameplay-engineer** (`src/server/Game/Factory.luau:62-66`,
`src/server/Game/SafetyNet.luau:77-78`) or **ui-engineer** (`src/client/Hud.luau:607-622`). The server sends both a
`Toast` (Mining.TankLoaded / Mining.TankFull / SafetyNet.Toast) and the `TankLoaded` / `SafetyNet` events, and the client
toasts on both: every tank load shows "+3 rocks in the tank" twice; the safety net toasts twice. Fix: one path only.

**m-3 The client's MINE reach is larger than the server's.** Owner: **ui-engineer** (`src/client/Mining.luau:84-110`).
The client uses the model's bounding-box radius around the core part; the server uses `Config.Mine.Small/BigRadius`
around `Anchors` floor centres. 48 of 55 veins show MINE (and the hold highlight) up to **1.9 studs** past the server's
reach (worst quarry_22), so the player holds MINE and gets "Get closer to mine!". Repro: tests/60 "mining reach". Fix:
client reach = `Config.Mine.Reach + (big ? BigRadius : SmallRadius)` from the vein pivot (= Anchors pos), maybe -0.5.

**m-4 Mining is silent.** Owner: **audio-composer** (`src/shared/AudioIds.luau`: Mine, RockBreak = 0) +
**ui-engineer** (`src/client/Mining.luau:359,381` have no fallback, unlike Smelt/Gate/PadBuy). The most repeated action
in the 30 s loop has no sound until the uploads land. Fix: fallback to Click/Whump (as Belt.luau does) and upload the two.

**m-5 Pacing bot under-counts trek walking.** Owner: **gameplay-engineer** (`src/server/Game/Session.luau:67,178-180`).
The bot walks `Layout.areaWalk` (tank -> the area's FIRST vein) home from any vein; the mean iron vein is ~10 s further
per round trip (36 s vs 26 s). Pacing may be slightly optimistic in later areas; measure the real vein -> tank walk.

**m-6 Trek band sits on its floor.** Owner: **game-designer**. A full backpack at the Quarry incl. the walk back is 45 s
at the bridge (band 45-200) and 50 s at stage 2 end. Fine for M1; check later areas keep it well inside the band.

**m-7 Finite rocks aren't felt in M1.** Owner: **game-designer** (GDD §6). By the Cave Door bots used 10-20 of 45 Edge
rocks and 162-218 of 800 Quarry rocks (both by design per the §12 model). The "don't waste rocks" pressure only starts
in M2; consider fewer Quarry rocks or showing "rocks left" more prominently so the twist reads early.

**m-8 Standing on a pad you couldn't afford never buys it once you can.** Owner: **gameplay-engineer**
(`src/server/Game/Pads.luau` step: one attempt per entry). A player waiting on the pad for a drop's payout must step off
and on. Common in tycoons, but a re-try when the balance crosses the price while inside is friendlier.

## Play-through notes (code walk as a player)
- Join -> intro card (once; GuideSeen("intro") is the only accepted value) -> arrow to the platform -> grab -> ledge
  -> hold DROP -> slam -> pickaxe pad: solid, and verified end to end on the real world. Mid-round leave, death and
  fall all return balls (GE test 20 + QA 75). No softlock found: every state with something left (balls, rocks, a
  mineable vein, an affordable pad) keeps the net off, and the true dead end refills once.
- The arrow covers grab, drop, pick1, tank, furnace, mine, load, wait (top line only), grab2, drop2, gate1; it breaks at
  "fill" (M-1) and "area1" (M-2); mineIron then targets the nearest Quarry vein (pick2 is guaranteed by then).
- Remotes: the client never sends positions, values or counts; all validated (75 passes). No yield without timeout in
  game logic (only the stale-read retry, 3 x 2 s, real players only).
- Audio: drop sounds are 002's IDs (plinks, bins, slam, coin roll, fanfare); music "Main" at 0.35, ducked 0.7x during a
  drop. Silent: Mine, RockBreak (m-4); Smelt / Gate / PadBuy fall back to Glug / Chime / Buy-Unlock.

## Requests
- REQUEST for gameplay-engineer: B-1 (with world-builder), M-1, M-2, M-3, m-2, m-5, m-8.
- REQUEST for world-builder: `World.removePad(id)` (B-1).
- REQUEST for ui-engineer: M-1/M-2 client side, m-3, m-4 fallback.
- REQUEST for game-designer: M-4, m-1, m-6, m-7. REQUEST for audio-composer: m-4.
