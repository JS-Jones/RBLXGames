# Game design: Rock Tycoon, rev 3.3 (economy: worst-order proof, capped Goals, aimed bot calibrated to QA test 88) (at most 400 lines; keep design/sheet.md in sync)

Binding: `design/owner-notes.md` "Current binding rules" and `design/plan.md` v2.1. The owner's design is the core.
Single player: one player per server, the whole mountain edge is yours. Tycoon: no lives, no rounds, no PvP.
Every number lives in `src/shared/Config.luau`; the economy is modelled in `design/economy.py` (quoted in §12).
Reference feel (owner): a classic Roblox resource tycoon: a steady chain of cheap pads early, carry a resource to a
machine, each upgrade pad appears next to what it upgrades. Everything here is our own (names, layout, text).

## 1. Kit configuration
| Kit part | Setting |
|---|---|
| `Currency` | **Cash** ("$"), credited at each ball's slam. Round payout off. `UI.Format`: 1,234 under 10K, then 12.3K / 4.56M / 7.8B / 1.2T. |
| `Rounds`, `Lives`, `Podium`, `Collection`, `Social`, `Invites` | Off (single player, a tycoon has no rounds or lives). |
| `Score` | leaderstats **Cash**, **Rebirths**, **Best Drop**. Kit Top-10 = Best Drop (all servers). |
| `Boards` | `richest` (lifetime Cash this run, mode max), `rebirths` (current). Board wall at the plot's west back. |
| `Shop` | Cash-priced **ball trails**, **pickaxe skins** and 2 **abilities** (§9). Kept through Rebirth. `abilityNeedsRound = false`. |
| `Prestige` | **Rebirth**: `base = 1e12, growth = 3, spendAll = true`, money ×2 per rebirth **compounding** (×2, ×4, ×8...). `reset` = §8. REQUEST for kit: a `curve = "pow"` option (mult = 2^level); today the kit is linear (1 + bonus × level). |
| `Milestones` | GOALS board tracks (§10). |
| `Daily` | (rev 3.3) 7-day streak + 3 daily quests; quest = max($10, min(1 × your last-10 average drop, 2% of the cheapest visible pad)); §10. |
| `Events` | Solo events (§10): `order = { "RichRocks", "DoubleSmelt", "GoldHour" }`, `length = 120`, `gap = 300`; hype = your own drops → FEVER 30 s ×2 Cash (`perPlayer = 15`). |
| `NextGoal` | the HUD line (§11). |
| `Robux`, `Offers` | §13. Every id 0 ("SOON") until the owner approves. |
| `Stations` | Off (the tycoon's own automation is the idle path: §6.6). |
| `UI` | `HudLayout` slots for every HUD element; `Tooltip`, `Feed`, `Tags` (rebirth chip), `Goals`, `Robux`, `BoardWall`, `ProgressMap` (§11). |

## 2. Targets (QA measures with a headless bot, like 002's Session)
| Metric | Band |
|---|---|
| Lifetime Cash $1K / $1M / $1B / $1T (rev 3.3, aimed model = QA's bot: 5.0 / 31.5 / 59.9 / 121; unaimed 4.9 / 38.3 / 70.6 / 132 min) | 4-6 / 25-38 / 60-80 / 110-135 min |
| Rebirth ($1T in hand; rev 3.3: aimed model 123, unaimed 135, careless 124-141, worst-order 159; test 88 ran ~5% faster than the aimed model) | aimed model 115-125 on the server, unaimed ≤ 140, careless ≥ 105, worst-order ≤ 165 |
| (rev 3.3) Goals + Daily cash by Rebirth | ≤ ~6% of $1T, < 1% of lifetime (model $59B; v46 paid $487B) |
| Opening: starter drop → first 3 pads bought | ≤ 60 s from spawn; ≥ 12 pads by minute 5 |
| Gap between pad purchases | median ≤ 100 s, longest ≤ 6.5 min (unaimed model rev 3.3: 92 s / 6.4 min) |
| Safety-net refills: model, "careless" bot (random affordable pad, never aims) AND (rev 3) the "worst-order" bot (§6.2) | 0, 0 and 0; all three reach Rebirth |
| (rev 3) Rocks of each area the model has mined by the next gate | 50-70% (model rev 3: Edge 47 (kept), Quarry 54, Cave 56, Magma 56, Diamond 62) |
| Aimed drop (at the glowing best lane) vs unaimed, same board | ≥ 1.2× mean (measured 1.18-1.45); (rev 3.2, Producer) **≥ 1.1× at stage 6** (measured 1.14: portals and the vortex steer unaimed balls to the centre) |
| Jackpot cup hits at 15 bins | (rev 3.2) measured ~8% aimed, ~6% unaimed (catch 1.25 studs); accepted and modelled (§12). If the stage-6 pace drops below 110 min, narrow Catch to ~1.0 |
| Fall time, full board | ≤ 14 s p95 (measured 12-14) |
| Mining a full backpack at the newest area, incl. the walk back | 45-200 s (trek grows by area) |
| Live sim balls | ≤ 16 reps per pour (002), ≤ 60 in flight |

**Difficulty (why it's challenging):** rocks are finite and never regrow, each area is a longer trek, prices climb
×10-50 per stage, and a careless spender drains an area's rocks before its gate. You can't "die"; you can waste.

## 3. Loops
- **30 s:** mine a vein → rocks fly into your backpack → walk back → the tank swallows them → the furnace pops balls
  onto the belt → they flash through the gates → walk into the Ball Platform (stack overhead) → Drop Ledge → hold
  DROP → plinks, tally, slam → step on the next glowing pad.
- **5 min:** a stage's chain of pads (factory, belt, board, bins, gear); every pad changes something you see.
- **Session (~2 h):** 5 areas further and further away, the board grows to 16 rows and 15 bins, elemental producers,
  **$1T → Rebirth** (×2 Cash forever, veins refill, start again faster).

## 4. The opening (exact)
1. **Spawn** (0, 250, −115) facing south: the Ball Platform 75 studs ahead holds **3 Starter balls** (marble, gold
   band); beyond it the Drop Ledge and the gold-framed board. Intro card (3 lines, ≤ 6 s). Arrow → platform.
2. **Pick up:** walk into the platform: the 3 balls jump onto your head (002 two-arm carry). Arrow → Drop Ledge.
3. **Drop:** at the ledge, "Hold DROP!". 3 balls pour (0.2 s apart) through the **3 starter peg rows** and fall
   the whole cliff into **3 bins (×1 ×2 ×1)**. 002's fall camera, plinks, tally and slam. Starter ball value $10.
   The server picks the pour seed so the 3 balls pay **≥ $30** (sim is deterministic). Slam: "+$34!".
4. **First pads glow** (only these 3 exist): **Wooden Pickaxe $5** (tool rack by spawn) → **Rock Tank $8** →
   **Furnace + Conveyor $12**. Buying the furnace builds the 110-stud belt piece by piece to the platform (2 s).
5. Arrow → **The Edge** (70 studs east). "Tap a rock to mine it!" A small Stone vein: 3 rocks × 3 hits. Each rock
   pops out and arcs into your backpack (3/3). Arrow → tank: walking onto its step pad loads it ("+3 rocks").
6. The furnace takes **one rock every 3 s** → a Stone ball rides the belt (8 studs/s) to the platform. Arrow →
   platform → ledge. First stone drop ≈ $28 → **Rinse Gate $12** and **Backpack 5 $14** glow. The chain is on.
7. Typical: Quarry bridge at 3 min, $1K at 4.6 min. The arrow guide (§11) runs until the Quarry Ledge is open.

## 5. Mechanics
**5.1 Pads (tycoon buttons).** Step on a glowing pad (touch, both platforms; also a "Buy" ProximityPrompt for
accessibility). Server checks: the pad is visible (§7 rules), not owned, Cash ≥ price; then spends, saves, builds the
thing with a build-in animation (parts rise and scale in, 0.35 s each) and reveals the next pad of that chain.
Unaffordable pads show their price in red and never prompt Robux by walking (can't-afford flow only on a click, §13).
**5.2 Mining.** Desktop: click and hold on a vein within 10 studs (or hold E near it). Mobile/gamepad: a MINE button
appears near a vein (hold). Auto-swing every `swing` s. Server checks: distance ≤ 10, pickaxe level ≥ rock tier, swing
rate, backpack room ("Backpack full! Go to the tank."), rocks left. Each rock takes `hits` swings (−15% hits per
pickaxe level above the rock, min 40%); it pops out with a chip burst, "+1 IRON" and flies into the backpack.
The vein shrinks one step per rock; at 0 it becomes a flat rubble stump forever (saved).
**5.3 Backpack.** Holds `pack` rocks (3 → 5 → 8 → 12 → 18 → 25 → 35 → 50 → 70). HUD slot row tinted by tier. Rocks are
kept on death or leave. Walk speed 16, Boots raise it (19 / 22 / 25 / 28) with footstep dust.
**5.4 Tank → Furnace.** Walking onto the tank's step pad loads every rock that fits (`tank` 10 → 25 → 60 → 150);
the rest stay in your backpack ("Tank full!"). The tank feeds the furnace **one rock at a time, oldest first**; each
smelt takes `smelt` s (3 → 2 → 1.5 → 1 → 0.6) and makes `mold` balls (1; Twin Mold 2) of that rock's tier. The
furnace mouth flashes per ball; the tank counter shows "7/25".
**5.5 Conveyor and gates.** Balls ride the belt (8 studs/s, ~14 s) to the platform. Each owned **gate** multiplies a
ball's value as it passes (flash in the gate colour, "×1.5" pop, rising tick). A ball's **value V** = rock base ×
product of the gates it passed; platform balls show "$1.2K". 8 gate slots along the belt (§7).
**5.6 Ball Platform.** Holds `platform` balls (20 → 50 → 200). Full: the belt stops at the end and the furnace pauses
("Platform full! Drop your balls."). Walk in: you pick up **every** ball (overhead stack, ×N badge).
**5.7 The drop (forked from 002).** At the Drop Ledge (124 studs wide), hold DROP (mobile button, hold E / click, R2).
Balls pour from **your x on the ledge**, one every 0.2 s; at most 16 representative balls per pour, each carrying
weight w (002's rule). Release pauses. Server path sim (002's deterministic 2D sim, every peg collides); clients replay.
- Per peg/element hit: pop "+$" = V × pegRate × points (002's pentatonic plink chain, combo rungs).
- At the bins: **pay = V × (1 + pegRate × Σpoints) × bin × binBoost × splits × comets × portal × vortex × rebirth × boosts**.
  `boosts` = event × FEVER × passes (Kit.boost). Credited at each ball's slam; tally and slam card per pour.
- **Aim (readable hidden info):** the ledge's cyan drop line shows a **glowing best lane** (the 8-stud stretch whose
  drops land highest on average, measured by the server with a 200-ball sim batch whenever the board changes) and
  faint bin-colour ticks. Aimed ≥ 1.2× unaimed. Hint: "Drop from the glow for the big bins!".
- Fall camera: on by default for pours ≥ 3 balls; a SKIP CAM button returns control (credit still at the slam).
**5.8 Board (the cliff face).** Playfield x −60..60, y 244 → bins at y 0-8. **16 peg-row slots**, row k at
y = 236 − 13(k−1); pegs every 10 studs, odd rows offset 5. Rows 1-3 exist at the start; each Peg Row pad fills the
next slot down (pegs pop in top to bottom with plinks). Below the last row balls free-fall to the bins.
**Peg types** (002 Elements, retinted) take over a share of slots from row 4 down when bought:
| Type | Stage | Slots | Points | Effect (measured pay vs no type, rev 2) |
|---|---|---|---|---|
| Peg | start | rest | 1 | bounce (base `pegRate` 0.10; Peg Value 2 → 0.20) |
| Bumper | 2 | 12% | 3 | kicks at 30 studs/s, flashes (+20%) |
| Gold Peg | 3 | 10% | 5 | big coin ting (+37%) |
| Spinner | 4 | 8% | 2 | sideways fling 12 studs/s (+10%) |
| Bounce Pad | 4 | 6% | 2 | launches up 20 studs/s (more hits) |
| Splitter | 5 | 5% | 0 | once per ball: 2 balls (each keeps w) (×1.54) |
| Portal | 6 | 2 pairs | 4 | **rev 2 GOLD PORTAL:** a warped ball is worth ×1.5 and exits above the centre lane (row 14); measured +0% before (est. +25%) |
| Comet Peg | 6 | 5% | 3 | once per ball: value ×1.5 (×1.22) |
| Vortex | 6 | 2 | 10 | **rev 2:** holds 0.8 s, the held ball is worth ×2, then drops straight into the centre bins; measured +3% before (est. +20%) |
**5.9 Bins (always at the bottom).** One 120-stud row at y 0. **Bin Split** pads re-cut the same row into more,
narrower bins (split animation: dividers slide, values roll). **Bin Boost** pads multiply every bin (shown on the bin
faces, "×3.75"). Values:
| Bins | Values (left → right) |
|---|---|
| 3 | 1 2 1 |
| 5 | 1 2 4 2 1 |
| 7 | 1 2 3 8 3 2 1 |
| 9 | 1 2 3 5 15 5 3 2 1 |
| 11 | 1 2 3 4 8 25 8 4 3 2 1 |
| 13 | 1 2 3 4 6 12 50 12 6 4 3 2 1 |
| 15 | 1 2 3 4 5 8 20 **20** 20 8 5 4 3 2 1, plus the **JACKPOT cup ×100** (rev 2): a 4-stud gold cup that drifts along the middle third (x −20..20, 2.4 studs/s, 002's look and siren); a ball that lands in it pays ×100 instead of its bin |
Bin Boost: ×1.25, ×1.5, ×1.75, ×2, ×3 (each replaces the last).

## 6. The twist (finite rocks) and the systems around it
**6.1 Areas, rocks and distance** (walk distance from the tank, matching `design/style.md`):
| # | Area | Opened by | Walk | Rocks (veins × rocks each) | Rock $ (base V) | Hits | Pickaxe |
|---|---|---|---|---|---|---|---|
| 1 | The Edge (east shelf) | start | 70 | Stone 15 × 3 = 45 | Stone 5 | 3 | Wooden |
| 2 | Quarry Ledge (west, switchback) | Rope Bridge | 302 | (rev 3) Stone 8 × 3 + Iron 32 × 12 = 408 | Iron 25 | 4 | Stone |
| 3 | Crystal Cave (in the mountain) | Cave Door | 344 | (rev 3.3) Gold 14 × 12 + Crystal 14 × 16 = 392 | Gold 500, Crystal 3,500 | 5 / 6 | Iron / Gold |
| 4 | Magma Vent (north, basalt bridge) | Basalt Bridge | 455 | (rev 3) Magma 24 × 37 = 888 | Magma 7K | 7 | Crystal |
| 5 | Diamond Core (north-east spiral) | Spiral Ramp | 575 | (rev 3.3) Diamond 20 × 44 = 880 | Diamond 60K | 8 | Diamond |
| 6 | Elemental row (at the core, no rocks) | Elemental Altar | 0 | producers §6.5 | §6.5 | - | - |
Starter balls $10. Pickaxe swing s: Wooden 0.45, Stone 0.42, Iron 0.40, Gold 0.38, Crystal 0.35, Diamond 0.32.
Each vein's billboard: "IRON" over "12 ROCKS" (70 studs). Big veins (≥ 24 rocks) use the 9 × 7 × 9 model.
(rev 3.1) Walk = the mean tank → vein path walk. Quarry 302 and Cave 344 are MEASURED (v40 paths); Magma and Diamond
are the route walk + ~20% path overhead. Longer treks are the challenge; the world-builder keeps them within ~15%.
**Veins never grow back** (only Rebirth refills them). (rev 3) The model player uses 50-70% of each area by the next
gate; a wasteful order uses 75-92%. The rest is the no-softlock reserve (§6.2): spending badly is felt.
**6.2 Why the next area is always affordable (rev 3: worst-order proof).** Prices are set; each area's rocks are
derived (`economy.py proof()`). Stage k starts with every earlier pad owned and $0. The **worst-order bot** gets only
area k's rocks ÷ **1.15**, no elemental income, never aims, and buys every non-income pad of the stage (backpack,
boots, pickaxe, tank, furnace speed, platform, Cliff Belt) before ANY income pad (gates, rows, peg types, bins, Twin
Mold, producers). It must still buy the whole stage, next pickaxe and gate included, with 0 safety nets. Any real
order is at least as good, and leftover rocks or cash from earlier stages only add margin. Rocks are then cut to just
above that need, so the reserve is ~15% for a bad order and 30-50% for a sensible one.
**6.3 Safety net (last resort, owner).** Only when ALL hold: backpack, tank, belt, platform and hands are empty, no
balls in flight, no unmined rock you can reach and mine, no elemental producer, and no visible pad affordable. Then
the platform gets **3 Starter balls** (worth $10 × your multipliers), at most once per 60 s, toast "The mountain
spares you 3 balls." QA target: never fires in normal play.
**6.4 Trek pressure.** Rocks are only worth something once carried home; the backpack (§5.3), boots and pickaxe
levels are the trek upgrades. Lower tiers mine faster with a better pickaxe, so old areas become quick top-ups.
**6.5 Elemental producers (late game, at the core, behind the furnace).** Bought as pads; each makes balls with no
rocks, straight into the belt head (they pass every gate):
| Producer | Balls/s | Base V | Ball look |
|---|---|---|---|
| Water Well | 0.5 | 200K | blue, drip particles |
| Fire Brazier | 0.5 | 1M | orange neon, embers |
| Lightning Coil | 0.5 | 5M | yellow flicker |
| Void Rift | 0.5 | 25M | black, violet rim |
**6.6 Cliff Belt (late automation, Stage 4, ~$1B lifetime).** A second belt from the platform to the ledge; a chute
slides back and forth along the ledge (ping-pong, 6 studs/s) and pours every ball that reaches the platform
(unaimed average). A toggle sign on the platform: AUTO ON / OFF (OFF = carry and aim yourself, ≥ 1.2×).
Mining and trekking stay manual (owner).

## 7. Button table (every pad, in purchase order per stage; prices from `economy.py`)
Chains and where their pads sit (next to what they upgrade): **Gear** by the tool rack, **Factory** by the tank and
furnace, **Belt** beside the conveyor (gate slot n), **Board** and **Bins** along the ledge, **Area** at that trailhead.
Within a chain the next pad appears when the previous is bought; stage k+1 pads appear when stage k's gate is bought.
| # | St | Chain | Pad | Price | Effect | Needs |
|---|---|---|---|---|---|---|
| 1 | 0 | Gear | Wooden Pickaxe | $5 | mine Stone (swing 0.45 s) | starter drop |
| 2 | 0 | Factory | Rock Tank | $8 | tank holds 10 | 1 |
| 3 | 0 | Factory | Furnace + Conveyor | $12 | 1 rock → 1 ball per 3 s; builds the belt and gate slots | 2 |
| 4 | 1 | Belt | Rinse Gate | $12 | gate 1: ×1.5 | 3 |
| 5 | 1 | Gear | Backpack 5 | $14 | backpack 5 | 3 |
| 6 | 1 | Board | Peg Row 4 | $16 | +1 row | 3 |
| 7 | 1 | Board | Peg Value 2 | $18 | pegRate 0.10 → 0.20 | 6 |
| 8 | 1 | Factory | Furnace Fan | $20 | smelt 2 s | 3 |
| 9 | 1 | Bins | Bin Split 5 | $22 | 5 bins | 3 |
| 10 | 1 | Board | Peg Row 5 | $25 | +1 row | 7 |
| 11 | 1 | Belt | Polish Gate | $28 | gate 2: ×1.5 | 4 |
| 12 | 1 | Gear | Stone Pickaxe | $32 | mine Iron, swing 0.42 | 5 |
| 13 | 1 | Area | Rope Bridge | $40 | opens Quarry Ledge | all of stage 1 |
| 14 | 2 | Gear | Backpack 8 | $500 | backpack 8 | 13 |
| 15 | 2 | Board | Peg Row 6 | $1.4K | +1 row | 13 |
| 16 | 2 | Factory | Tank 25 | $800 | tank 25 | 13 |
| 17 | 2 | Board | Bumpers | $2.5K | bumpers (3 pts) | 15 |
| 18 | 2 | Gear | Trail Boots | $1.2K | walk 19 | 14 |
| 19 | 2 | Belt | Heat Gate | $4K | gate 3: ×1.5 | 13 |
| 20 | 2 | Board | Peg Row 7 | $5.3K | +1 row | 17 |
| 21 | 2 | Factory | Bellows | $2.4K | smelt 1.5 s | 16 |
| 22 | 2 | Bins | Bin Split 7 | $9K | 7 bins | 13 |
| 23 | 2 | Bins | Bin Boost 1 | $18K | bins ×1.25 | 22 |
| 24 | 2 | Gear | Backpack 12 | $5K | backpack 12 | 18 |
| 25 | 2 | Board | Peg Row 8 | $30K | +1 row | 20 |
| 26 | 2 | Factory | Platform 50 | $7K | platform holds 50 | 21 |
| 27 | 2 | Gear | Iron Pickaxe | $10K | mine Gold, swing 0.40 | 24 |
| 28 | 2 | Area | Cave Door | $65K | opens Crystal Cave | all of stage 2 |
| 29 | 3 | Board | Peg Row 9 | $150K | +1 row | 28 |
| 30 | 3 | Factory | Tank 60 | $130K | tank 60 | 28 |
| 31 | 3 | Gear | Backpack 18 | $180K | backpack 18 | 28 |
| 32 | 3 | Board | Gold Pegs | $450K | gold pegs (5 pts) | 29 |
| 33 | 3 | Gear | Gold Pickaxe | $400K | mine Crystal, swing 0.38 | 31 |
| 34 | 3 | Bins | Bin Split 9 | $1M | 9 bins | 28 |
| 35 | 3 | Bins | Bin Boost 2 | $1.5M | bins ×1.5 | 34 |
| 36 | 3 | Gear | Cave Boots | $1.2M | walk 22 | 33 |
| 37 | 3 | Board | Peg Row 10 | $2.6M | +1 row | 32 |
| 38 | 3 | Factory | Blast Furnace | $2M | smelt 1 s | 30 |
| 39 | 3 | Gear | Backpack 25 | $2.6M | backpack 25 | 36 |
| 40 | 3 | Factory | Twin Mold | $5.6M | 2 balls per rock | 38 |
| 41 | 3 | Board | Peg Row 11 | $7.3M | +1 row | 37 |
| 42 | 3 | Gear | Crystal Pickaxe | $5.7M | mine Magma, swing 0.35 | 39 |
| 43 | 3 | Area | Basalt Bridge | $30M | opens Magma Vent | all of stage 3 |
| 44 | 4 | Board | Peg Row 12 | $14M | +1 row | 43 |
| 45 | 4 | Factory | Tank 150 | $17M | tank 150 | 43 |
| 46 | 4 | Gear | Backpack 35 | $20M | backpack 35 | 43 |
| 47 | 4 | Board | Spinners | $24M | spinners (2 pts) | 44 |
| 48 | 4 | Belt | Lava Gate | $28M | gate 4: ×1.5 | 43 |
| 49 | 4 | Gear | Lava Boots | $33M | walk 25 | 46 |
| 50 | 4 | Board | Peg Row 13 | $40M | +1 row | 47 |
| 51 | 4 | Factory | Magma Core | $48M | smelt 0.6 s | 45 |
| 52 | 4 | Bins | Bin Split 11 | $57M | 11 bins | 43 |
| 53 | 4 | Bins | Bin Boost 3 | $68M | bins ×1.75 | 52 |
| 54 | 4 | Factory | Platform 200 | $84M | platform holds 200 | 51 |
| 55 | 4 | Board | Bounce Pads | $110M | bounce pads | 50 |
| 56 | 4 | Factory | Cliff Belt | $140M | auto drop (§6.6) | 54 |
| 57 | 4 | Gear | Backpack 50 | $180M | backpack 50 | 49 |
| 58 | 4 | Board | Peg Row 14 | $240M | +1 row | 55 |
| 59 | 4 | Gear | Diamond Pickaxe | $310M | mine Diamond, swing 0.32 | 57 |
| 60 | 4 | Area | Spiral Ramp | $400M | opens Diamond Core | all of stage 4 |
| 61 | 5 | Board | Peg Row 15 | $1.5B | +1 row | 60 |
| 62 | 5 | Gear | Backpack 70 | $1.9B | backpack 70 | 60 |
| 63 | 5 | Board | Splitters | $2.5B | splitters | 61 |
| 64 | 5 | Gear | Rocket Boots | $3.3B | walk 28 | 62 |
| 65 | 5 | Belt | Diamond Gate | $4.3B | gate 5: ×2 | 60 |
| 66 | 5 | Board | Peg Row 16 | $5.7B | +1 row (full board) | 63 |
| 67 | 5 | Bins | Bin Split 13 | $7.3B | 13 bins | 60 |
| 68 | 5 | Bins | Bin Boost 4 | $9.6B | bins ×2 | 67 |
| 69 | 5 | Factory | Water Well | $12B | Water balls (§6.5) | 60 |
| 70 | 5 | Area | Elemental Altar | $16B | elemental row + **Rebirth Altar** appear | all of stage 5 |
| 71 | 6 | Board | Gold Portals | $40B | 2 gold portal pairs (×1.5, centre exit) | 70 |
| 72 | 6 | Factory | Fire Brazier | $70B | Fire balls | 70 |
| 73 | 6 | Belt | Ember Gate | $120B | gate 6: ×2 | 70 |
| 74 | 6 | Bins | Bin Split 15 | $200B | 15 bins + drifting JACKPOT cup ×100 | 70 |
| 75 | 6 | Factory | Lightning Coil | $320B | Lightning balls | 72 |
| 76 | 6 | Board | Comet Pegs | $450B | comet pegs | 71 |
| 77 | 6 | Belt | Storm Gate | $600B | gate 7: ×2 | 73 |
| 78 | 6 | Factory | Void Rift | $750B | Void balls | 75 |
| 79 | 6 | Bins | Bin Boost 5 | $850B | bins ×3 | 74 |
| 80 | 6 | Board | Vortex | $950B | 2 vortexes (held ball ×2, centre drop) | 76 |
| 81 | 6 | Belt | Prism Gate | $1T | gate 8: ×2.5 | 77 |
| R | 6 | - | REBIRTH | $1T in hand | §8 | 70 |
Stage-6 pads are optional for Rebirth (they speed it up) and none costs more than the $1T Rebirth.
(rev 3.3) Stages 2-3: trek gear, factory and pickaxes cheap; income pads and the area gates (Cave Door $65K, Basalt
Bridge $30M: big builds) dear. Every order pays the gate at full multipliers, so the worst order needs only ~1.3× the
aimed model's rocks, and Quarry/Cave can be cut to where a real player uses about half. Stage 5 ×1.5, stage 6
$40B-$1T: model Rebirth ~123 min aimed. A new stage may start below the last gate's price (a new area restarts).

## 8. Rebirth
The Rebirth Altar (plot west back) shows "$X / $1T" and a gold bar under the money pill from the Elemental Altar on.
Step on it → confirm card (what resets, what stays, "×2 → ×4 Cash forever") → Kit Prestige. **Resets:** Cash (all of
it), every pad (the plot rebuilds to the opening; the 3 Starter balls return), areas, tank, platform, backpack,
belt. **Veins refill** (every area is full again). **Keeps:** Rebirths, the ×2^n Cash multiplier, shop items, Goals
progress, daily streak, Best Drop, boards. Rebirth n+1 costs $1T × 3^n. Overhead chip "R2" and leaderstat.
Arrow guide doesn't repeat. Rebirth fanfare + toast "REBIRTH 1! All Cash ×2 forever!".

## 9. Shop (Kit Shop, Cash; owned items survive Rebirth)
Ball trails (on every dropped ball): Dust $500, Sparkle $25K, Ember $2M, Comet $200M, Rainbow $20B, Starfall $500B.
Pickaxe skins (looks only): Copper $2K, Jade $500K, Obsidian $50M, Prism $5B.
Abilities (one equipped, HUD button): **Rock Magnet** $5K (mined rocks fly in from 20 studs and you mine 2 veins at
once, 20 s, cooldown 120 s) · **Sprint** $50K (walk ×1.3 for 15 s, cooldown 90 s). Modest by design.

## 10. Single-player extras
- **GOALS** (Kit Milestones; HUD button with badge, a board at the plot). Tracks, reward = max($10, min(k × your
  average drop, **2% of the cheapest visible pad**)) (rev 3.3 cap: without it Goals paid $487B, half the $1T):
  Pads bought (5, 10, 15 … 81; 0.5×) · Rocks mined (25, 100, 250, 500, 1K, 2.5K, 5K; 0.5×) · Drops (10, 25, 50,
  100, 250, 500, 1K; 0.5×) · Areas opened (2-6; 2.5×) · Best Drop (×10 steps from $100; 1×) · Jackpots (1, 5, 25; 5×)
  · Rebirths (info row). (rev 3.2) Reward = max($10, k × avg); the old $50 floor and larger k paid most of stage 1 and
  pulled the Cave from 29 to 23 min.
- **Daily** (Kit Daily, rev 3.2): 7-day streak, day d pays max(base_d, avg × base_d / 25) with base $10, 20, 30, 50,
  75, 100, 250 (a $100 day 1 at the first join was half of stage 1); quests pay max($10, min(1 × avg, 2% of the cheapest visible pad)). Pool: mine N rocks, drop N
  times, buy N pads, land N balls in the centre bin, smelt N balls, trek to your newest area N times.
- **Solo events** every 5 min for 2 min (Kit Events; HUD chip "RICH ROCKS IN 3:12" with (i)):
  **Rich Rocks** (rocks mined during it are worth ×2 as balls; veins still never regrow) · **Double Smelt** (each
  smelt makes +1 ball) · **Gold Hour** (all bins ×2, gold sky tint). FEVER: your drops fill a hype bar → 30 s ×2 Cash.
- **Global leaderboards** (all servers): Best Drop, Richest run, Rebirths, on the board wall with your rank row.

## 11. HUD and onboarding
- HUD (HudLayout slots): money pill top-centre (+ Rebirth bar after the Altar), backpack slots under it, next-goal
  line, right-edge **progress map** (6 areas: name, lock + gate price, YOU), event chip, GOALS / SHOP / STORE
  buttons, DROP (on the ledge) / MINE (near veins) context buttons bottom-right, AUTO toggle.
- **Arrow guide** (one step at a time, world arrow + top line; tutorial saved): Grab balls → Drop → Buy Pickaxe →
  Buy Tank → Buy Furnace → Mine a rock → Load the tank → Wait for balls → Grab → Drop → Buy a gate → Fill your
  backpack → Buy Rope Bridge → Mine Iron. Then the next-goal line takes over.
- Next-goal priority: affordable pad ("BUY HEAT GATE!") → cheapest pad ("$1.2K for BUMPERS") → area gate → Rebirth.
- Tooltips (stay until dismissed) on every pad (hover/tap its billboard), area tick, event, ability, peg type
  (first unlock pops its tip once).

## 12. Economy model (`python3 games/005-rock-tycoon/design/economy.py`, rev 3.3)
Bots: **model-aim** (cheapest visible pad first, aims at the best lane until the Cliff Belt pours for it; this is QA's
test-88 bot and the pacing reference), **model** (same, unaimed), **careless** (random affordable pad, seeds 1-5),
**worst-order** (§6.2). Inputs MEASURED on the forked sim (GE tests 11-13, Saved v29): 1.0 hits per row; aimed bin
means 2.0 / 2.64 / 3.62 / 6.03 / 7.37 / ~12 for 3-13 bins, 21.2 at 15 (cup measured 6% unaimed); unaimed 0.77
(stage 6: aimed only 1.14× unaimed); Bumper ×1.20, Gold ×1.37, Spinner ×1.10, Splitter ×1.54, Comet ×1.22; Portal ×1.25
and Vortex ×1.2 estimates. Walks measured (§6.1). Goals and Daily paid (capped, §10); the proof gets none.
Calibration: with v46's rules the aimed model ran Cave/Magma/Diamond/Altar/Rebirth at 20/39/65/91/104 min against
test 88's 18.9/35.9/63.3/85.8/98.0, so the real server runs ~5% faster than model-aim.
```
              $1K   $1M   $1B   $1T  Rebirth  nets  areas open (min)
model-aim     5.0  31.5  59.9  121   123      0     3 26 41 71 109
model         4.9  38.3  70.6  132   135      0     3 31 50 82 120   (median gap 92 s, longest 385 s)
careless 1-5  4.8-5.1 37-40 72-79 124-136 124-141 0 3 30-33 51-54 83-87 111-120
worst-order   5.0  43.0  96.7  158   159      0     3 36 59 107 146
Goals + Daily by Rebirth: ~$55-59B (≤ 6% of $1T)
Rocks used by the next gate, aimed / unaimed / worst: Quarry 53/65/80%, Cave 47/56/75%, Magma 52/56/88%,
  Diamond 73/73/75% (Edge 36%: kept at 45 for the tutorial)
Proof (worst order, area ÷ 1.15, $0, no elementals, no Goals/Daily): stages 1-5 all OK, 0 nets
Worst-order need (bisected): Edge 18, Quarry 334, Cave 330, Magma 754, Diamond 563 rocks
```
**Diamond running out (intended).** Diamond is the last finite area: a run mines it out during stage 6, after the
Altar, while the elemental producers (which never run dry) carry the last ~15 min to $1T. Rev 3.3 adds ~10% reserve
over the proof (880) so stage 5 itself never runs dry. Quarry and Cave are trimmed as far as the proof allows; an
aimed player using under half of them is the cost of keeping a bad spender safe.
If later measurements differ by > 15% (15-bin cup, portals, vortex), re-run the model, then re-check the proof.

## 13. Monetization (honest; Kit Robux + Offers; every id 0 = "SOON" until the owner approves)
| Kind | Name | R$ | Gives |
|---|---|---|---|
| Pass | x2 Cash | 299 | all Cash ×2 forever |
| Pass | Big Backpack | 199 | backpack capacity ×2 |
| Pass | Fast Furnace | 149 | smelt time ÷2 |
| Pass | Golden Pickaxe | 199 | swings 30% faster, gold pickaxe look |
| Pass | Auto Carry | 249 | the Cliff Belt works from the start (unaimed auto drops) |
| Pass | VIP | 199 | +10% Cash, VIP tag, gold ball trail |
| Product | Cash Handful / Bag / Crate / Vault | 19 / 79 / 249 / 699 | 10 / 50 / 200 / 700 × your last-10 average drop (min $100 / $500 / $2K / $7K), exact amount shown |
| Product | Rich Rocks Boost | 49 | your rocks are worth ×2 for 10 min of play |
| Offer | Starter Bundle | 79 | first 24 h: max($500, 100 × avg) + 30 min ×2 Cash + Copper pickaxe skin; once |
| Offer | Daily Deal | - | one Cash pack +50% per UTC day (real countdown) |
Rules (002, owner): prompts only from your own click; can't-afford flow (toast, 0.5 s, smallest covering pack; never in
a pour or fall, ≤ 1 per 60 s, 5 min per item after a decline, not in the first 2 min, never for Rebirth). Purchase
signs: a Pass Stand by the board wall, a Cash booth by the tank. No paid rocks or vein refills (veins never regrow).

## 14. Balance table (Config)
| Value | Number | Why |
|---|---|---|
| Starter balls | 3 × $10, drop pays ≥ $30 | buys the first 3 pads ($25) |
| Rock base V | Stone 5, Iron 25, Gold 500, Crystal 3.5K, Magma 7K, Diamond 60K (rev 2) | each area a big visible jump |
| Hits per rock | 3, 4, 5, 6, 7, 8 (−15%/pickaxe level above, min 40%) | mining time grows with value |
| Walk / boots | 16 → 19 / 22 / 25 / 28 | trek upgrade |
| Belt speed / gates | 8 studs/s / ×1.5, 1.5, 1.5, 1.5, 2, 2, 2, 2.5 | 8 slots |
| pegRate | 0.10 → 0.20 | per point, × V |
| Drop | 0.2 s per ball, 16 reps max; fall ≤ 14 s p95 | 002 feel |
| Elementals | 0.5 balls/s; V 200K / 1M / 5M / 25M (rev 2) | stage 6 ~12 min |
| Prices | §7 (set; rocks derived, rev 3) | worst-order proof §6.2 |
| Events | 120 s every 300 s, ×2 effects; FEVER 30 s ×2 | solo peaks |
| Rebirth | $1T × 3^n, Cash ×2^n | ~2 h first run |

## 15. Saved data (game keys)
`pads` (owned ids), `veins` (id → rocks left), `pack` (tier list), `tank` (tier list), `platform` (balls: tier,
V), `areas`, `autoDrop` (bool), `tutorial` (step), `stats = { rocks, drops, jackpots, pads, smelted }`,
`lifetime` (Cash this run), `bestDrop`. Kit saves Cash, Rebirths, shop, milestones, daily. Balls on the belt or in
your hands at leave are saved onto the platform list (nothing lost). Autosave 60 s + on leave + after every pad.

## 16. Players and edge cases
- **Solo by design:** one player per server (MaxPlayers 1). Leave mid-anything: state saved (§15); pours in flight
  are credited on leave. Rejoin rebuilds the plot from `pads` (no animations, < 2 s).
- **Fall off the plot:** respawn at spawn, backpack kept; carried balls go back to the platform.
- **AFK:** nothing breaks; elementals + Cliff Belt keep earning; Roblox idle kick after 20 min is fine (saved).
- **Full tank / platform / backpack:** clear toasts; nothing is lost. **Stuck ball:** nudge at 6 s, settle at 12 s (002).
- **Data failure:** Kit Store retry; never wipe on a failed load (Kit loading guard blocks buying).
- **Pad spam / exploits:** server checks visibility, order, funds, rate (2 buys per s), distance ≤ 12 from the pad.

## 17. M1 / M2
- **M1 (core):** the opening (§4) exactly; pads 1-28 (stages 1-2); The Edge and Quarry Ledge with veins, mining,
  backpack, tank → furnace → belt with gates 1-3 → platform; carry and the drop with 002's sim, sounds, camera, tally,
  slam; rows 1-8, bumpers, bins 3/5/7 + Bin Boost 1, best-lane glow; safety net; arrow guide; HUD (money, backpack,
  next goal, progress map); saving. Buying pad 28 plays the "CRYSTAL CAVE" banner and opens the cave shell
  (M1 is an internal milestone, never published Public; M2 fills the cave).
- **M2:** stages 3-6, elementals, Cliff Belt, Rebirth, Shop, GOALS, Daily, events/FEVER, boards, monetization,
  audio, polish, store page; pacing bot measured against §2.

## 18. Story and characters (light)
No NPCs needed. The world tells it: a bare slate cliff becomes a marble-and-gold money machine. One sign at spawn:
"THE EDGE. Rocks in. Balls out. Cash down there." Old Pebble, a boxy prospector statue (Block body, Ball head, Wedge
hat, Cylinder pickaxe) by the tool rack, holds the Goals board.
