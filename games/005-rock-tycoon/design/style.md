# Style guide: Rock Tycoon

Binding inputs: `design/owner-notes.md` "Current binding rules" and `design/plan.md` (v2.1). Chunky **low poly**, one
player's own mountain edge, the drop keeps game 002's look and feel, and the owner's 002 taste applies: **not too
vibrant, slightly muted, simple but filled in.** The rolled art style ("Marble and gold") survives as the core plot's
look: marble floors and pad bases, gold pegs and gold for money. Every token below is mirrored in
`src/shared/Theme.luau`. Nothing else is allowed.

## Mood words (3)
**Rugged. Toy-chunky. Rich.** A bare slate mountain edge that you slowly turn into a marble-and-gold money machine.
The mountain is cool and muted; everything you build (factory, belt, pads, pegs) is warm, so "warm = mine, it makes money".

## Palette (8 core tokens)
| Token | RGB | Job |
|-------|-----|-----|
| `Cliff` | 112, 116, 130 | The mountain: cliff body, ledges, cave walls, boulders (Slate). Cool blue-grey so warm builds pop. |
| `Marble` | 228, 222, 210 | Core plot floor tiles, Ball Platform, Drop Ledge, pad bases (Marble). Alt tile `MarbleAlt` 210, 202, 188. |
| `Board` | 38, 42, 58 | The playfield panel set into the cliff face, and UI panels. The dark stage the gold pegs sit on. |
| `Gold` | 232, 186, 70 | Pegs, money, value labels, trim on things that pay. **Reserved for value; never scenery.** |
| `Forge` | 196, 110, 62 | The factory: Tank, Furnace, conveyor rails, Factory pads. "Machine" orange-rust. |
| `Ember` | 255, 130, 50 | Neon heat: the furnace mouth, a ball just smelted, magma cracks. Neon only. |
| `Buy` | 96, 196, 120 | Affordable pads, BUY buttons, "+$" pops. The one green that means "go". |
| `Gate` | 96, 196, 220 | Conveyor multiplier gates (first tier) and Belt pads, the Drop Ledge line. |

Support tokens (scenery; never on gameplay pieces): `CliffDark` 82, 86, 100 (shadow faces, depleted stumps);
`CliffLight` 140, 142, 152 (top faces); `Grass` 118, 150, 100; `GrassDark` 92, 124, 84; `Pine` 70, 110, 80; `Snow`
232, 236, 242; `Wood` 130, 92, 64 (planks, lantern posts, pickaxe handle); `Rubber` 48, 48, 56 (belt surface);
`Steel` 150, 156, 170 (Metal rails, tank bands); `River` 90, 130, 170; `Haze` 120, 140, 170 (distant hills);
`Flash` 255, 255, 255; `BinRed` 215, 85, 100 (Bins pads, Hot fall stage).
Rule: scenery is cool or neutral; warm and Neon colours only ever mean gameplay or money.

### Bins (always at the bottom; 3 → 5 → 7 → 9 → 11 → 13 → 15 by upgrades)
002's toned ramp, cool edge to hot centre, recomputed for any bin count by `Theme.BinColor(i, n)` (distance from the
centre mapped onto 6 tiers): blue 85, 140, 235 · teal 70, 190, 215 · green 95, 205, 120 · yellow 240, 210, 75 ·
orange 240, 140, 55 · red 235, 60, 95 (centre). The **Jackpot bin** (Magma stage) replaces the centre: `Gold` body,
white Neon rim, its own light. A bin split plays: the old slab flashes white, splits along new Neon dividers that rise
out of the floor (0.4 s), new labels pop 1.4 → 1.

## Ores and rocks (readable by tier from 60+ studs: hue first, then glow, then the label)
| Tier | Vein rock (body) | Ore nuggets | Glow | Carried rock / ball |
|------|------------------|-------------|------|---------------------|
| Stone | 128, 120, 112 Slate (warmer than `Cliff`) | 205, 205, 210 SmoothPlastic | none | grey |
| Iron | 110, 100, 96 Slate | 196, 112, 72 rust, Metal | none | rust |
| Gold | 110, 100, 96 Slate | 240, 190, 60, Reflectance 0.25 | Sparkles off; small PointLight 6 | gold |
| Crystal | 70, 64, 96 Slate | 165, 120, 240 Neon | violet PointLight 8 | violet |
| Magma | 40, 34, 38 Basalt (Slate) | 255, 110, 40 Neon cracks | orange PointLight 10, rising embers | orange |
| Diamond | 70, 80, 100 Slate | 200, 245, 255 Neon | Sparkles, white light 10 | ice white |
Every vein shows a BillboardGui within 70 studs: "IRON" in the tier colour over "4 ROCKS" white (FredokaOne, 2 px
`Board` stroke). Mining: each swing chips a nugget off (a 3-cube burst in the ore colour), the vein drops a
depletion stage (4 stages by rocks left, no extra parts); when it's empty it leaves a **flat `CliffDark` rubble stump** that never regrows (finite, readable).

## Balls (dropped Ø 5, like 002; each kind distinct by colour AND finish)
`Starter` marble 228, 222, 210 with a gold Neon band (the 3 starting balls) · `Stone` 150, 150, 155 Slate ·
`Iron` 170, 105, 75 Metal · `Gold` 240, 190, 60 SmoothPlastic Reflectance 0.3 · `Crystal` 165, 120, 240 Neon ·
`Magma` 255, 110, 30 Neon + dark band + embers (002 Lava skin) · `Diamond` 215, 250, 255 Neon + Sparkles ·
`Water` 70, 160, 230 Reflectance 0.3 + drip particles · `Fire` 255, 80, 40 Neon + flame particles ·
`Lightning` 255, 235, 80 Neon, flickering band + sparks · `Void` 30, 15, 50 + violet Neon band + violet light (002 Black Hole).
Each multiplier gate a ball passes adds nothing to its body; instead the ball flashes white and a small "×2" pops; balls
on the platform show their worth on a BillboardGui ("$1.2K", Gold) within 30 studs.

## Materials
- **SmoothPlastic:** default for everything built (factory, belt, pads, UI-like signs, balls).
- **Slate:** the mountain, cliffs, boulders, veins, cave walls (the low-poly rock read).
- **Marble:** the core plot floor, Ball Platform, Drop Ledge, pad bases (the "marble and gold" core).
- **Metal:** belt rails, tank bands, gate posts, railings, pickaxe heads.
- **Neon (sparingly, ≤ 10% of any frame at rest):** furnace mouth, affordable pad tops, gate inner frames, bin
  dividers and value strips, ore glow from Crystal up, magma cracks, a peg *while flashing*.
- **No Glass anywhere** (002 lesson: Glass hides semi-transparent parts). The board's front pane is an invisible
  collider; the edge reads from the solid `Gold` trim frame.

## Lighting (`Theme.Lighting.Base`, plus per-area `Theme.Zones`)
Base (core plot, The Edge, the cliff board): ClockTime 15.2 · Brightness 2.0 · Ambient 105, 108, 125 · OutdoorAmbient
140, 142, 160 · EnvironmentDiffuse 0.5 / Specular 0.2 · GlobalShadows on · FogEnd 100000 (no fog; Atmosphere instead).
Atmosphere Density 0.25, Offset 0.1, Color 205, 215, 230, Decay 120, 135, 165, Glare 0.1, Haze 1.0 (the valley floor
250 below looks deep and hazy; the fall camera is close so the bins stay crisp). ColorCorrection Saturation −0.05,
Contrast 0.08, Tint 255, 250, 245. Bloom 0.3 / Size 24 / Threshold 1.7. SunRays 0.03.
**Areas** (client, by `ZoneVolume` parts; partial presets over Base, tween 1.5 s):
| Zone | Feel | Key changes |
|------|------|-------------|
| Core, Edge | crisp afternoon | Base |
| Quarry | warm dusty | ClockTime 16.3, OutdoorAmbient 160, 140, 120, Atmosphere 225, 205, 175 at 0.3, Tint 255, 245, 230 |
| Crystal | dim violet cave | Brightness 0.6, Ambient 95, 80, 140, Atmosphere 120, 100, 170 at 0.35, Bloom 0.55 (Threshold 1.3) |
| Magma | hot red haze | ClockTime 17.8, Brightness 1.4, Ambient 140, 80, 60, Atmosphere 255, 150, 100 at 0.42 (Haze 2), Tint 255, 225, 205, Bloom 0.55 |
| Diamond | cold deep glitter | Brightness 0.8, Ambient 100, 125, 155, Atmosphere 170, 210, 240 at 0.3, Tint 230, 242, 255, Bloom 0.6 |
Events: **Gold Hour** (golden light, 002 preset), **Double Smelt** (warm tint, furnace Bloom), **FEVER** (Saturation
+0.2, pegs at rest shift to `BinRed`). Events layer tint/saturation only; zones own ClockTime.

## Shapes and silhouette rules
- Low poly = flat-shaded Blocks, Wedges, CornerWedges, Balls, Cylinders. No meshes. Minimum thickness 1 stud.
- **Rock is faceted** (Wedges and CornerWedges at odd angles); **built things are boxy and level**; **round = play**
  (balls, pegs, pads, the platform). A player learns: angled = mountain, boxy = machine, round = touch it.
- Read at 300 studs: the mountain is a dark-blue-grey wedge stack with snow caps; the cliff board is a tall dark panel
  framed in gold with a bright bin row at its foot; the factory is the warm orange cluster with a smoking chimney.
- Every area has one **landmark** taller than 20 studs in its ore colour, visible from the core plot.

## The drop (reuse 002: same feel, recoloured)
- **Pegs:** Cylinders Ø 1.6 × 6 along Z, `Gold` SmoothPlastic, on a 10 × 8 offset grid. Hit: Neon white flash 0.08 s,
  tween back 0.25 s; 25+ combo flashes take the ball's colour. Every peg collides (002 lesson).
- **Peg types** (board upgrades) reuse 002's Elements builders and hit feedback, retinted: Bumper red 215, 85, 100 with
  white ring · Spinner `Gold` bar, white tips · Bounce Pad `Buy` green · Splitter `Gate` cyan Neon · Portal `Ember`
  orange / `Gate` blue pair · Comet white Neon + cyan tail · Vortex 70, 20, 120 disc with violet arms.
- **Fall FX** (`Theme.Fall`): 002's stages (Pour, Fall, Hot, Blazing, Last rows, Bin reveal, Slam, Jackpot), the
  vignette, shake, flashes, combo ladder, ticket burst (now gold coins and white squares), all retinted to this palette.
  Sounds and timings are 002's unchanged.

## UI look (002's chunky layout, muted marble-and-gold skin; mobile first)
- Fonts: `Enum.Font.FredokaOne` for numbers and titles; `Enum.Font.GothamBold` for small body text.
- Panels `Board` 38, 42, 58 at 0.08 transparency, UICorner 12, UIStroke 3 `StrokeSlate` 70, 74, 92; headers and the
  money pill get a 3 px `Gold` stroke. Buttons: `Buy` green (primary / buy), `Gold` (value, rebirth), `Forge`
  (factory), `Gate` (secondary); UIStroke 3 white at 0.45, white text with a 2 px `Board` stroke.
- Sizes: buttons ≥ 56 px tall, never under 44. The DROP button (when carrying at the ledge) is 002's 132 px circle,
  `Buy` with a `Gold` ring. Text: Slam 110, Tally 64, Big 40, Body 24, Small 18.
- HUD: money top-centre in a gold-stroked pill ("$1.24M", pop 1.25 → 1 on change); **backpack slots** under it: one
  44 px rounded square per slot, filled with the rock's tier colour, empty slots `Board` at 0.4; "3/5" beside them.
  All always-on HUD is a `Kit.UI.HudLayout` slot.
- Numbers abbreviated: K, M, B, T. The $1T rebirth goal shows as a thin gold progress bar under the money pill.
- **Area-unlock banner:** full-width ribbon in the area's ore colour, "NEW AREA" (Big) over "CRYSTAL CAVE" (Slam), holds 2.5 s.

## Tycoon pads (classic step-on buttons)
- Model: a round Marble base Cylinder Ø 8 × 0.6, a Ø 6.5 × 0.3 top disc, and a 0.4 rim ring in the category colour.
  Categories: Factory `Forge`, Belt `Gate`, Board `Gold`, Bins `BinRed`, Gear (backpack/pickaxe) 90, 170, 170 teal,
  Area (that area's ore colour), Elemental (that element's colour), Rebirth white-gold.
- **Affordable:** top disc Neon in the category colour, a slow brightness pulse (1.2 s; colour only, never
  transparency), PointLight range 8, price `Buy` green. **Not affordable:** top disc SmoothPlastic `CliffDark`, rim
  stays coloured, price 220, 110, 100. Never grey default.
- Label: BillboardGui 3 studs above, MaxDistance 80: item name (white, Big) over the price (Body), FredokaOne, 2 px stroke.
- Buy: the pad sinks 0.6 and vanishes (0.3 s); the item **builds in**: its parts rise from 4 below and scale 0.6 → 1,
  staggered 0.04 s each, with a puff of `Marble` cubes; the next pad(s) pop up out of the floor.
- Only the next pads in each chain exist; locked ones aren't built (keeps the plot readable).

## Model list (for the world-builder; **M1** = needed for the core loop; reuse noted)
| Model | Function name | Size (studs) | Description (primitives) | Parts | M |
|-------|---------------|--------------|--------------------------|------:|---|
| Core plot | `Models.Plot.build()` | 180 W × 132 D, top y 250 | Slate cliff body (8-12 big faceted Wedges/Blocks) under a Marble floor of 20-stud tiles (alternating `Marble`/`MarbleAlt`), a 1-stud `Gold` inlay strip framing it | ≤ 60 | M1 |
| Cliff railing | `Models.Plot.railing(a, b)` | 3.5 tall | Metal posts (Cylinders Ø 0.8) every 8 + 2 `Steel` rails; along every cliff edge except the Drop Ledge | ≤ 3 per 8 studs | M1 |
| Spawn | `Models.Plot.spawn()` | Ø 10 | SpawnLocation Cylinder `Marble` + `Gold` rim Cylinder | 2 | M1 |
| Cliff board | `Models.Board.build(rows)` | playfield 120 W × 234 H, face at z 0 | `Board` back panel (3 stacked Blocks), `Gold` trim frame (4 Blocks, 3 wide), faceted `Cliff` buttresses both sides (6 Wedges), invisible front pane collider, per-row hidden peg slots | ≤ 30 + pegs | M1 |
| Peg | `Models.Board.peg(kind)` | Ø 1.6 × 6 | Cylinder `Gold` (kinds reuse 002 `Elements`) | 1 (types ≤ 6) | M1 |
| Bin row | `Models.Bins.build(n, values)` | 120 W, slabs y 0-8 | per bin: `BinColor` floor slab + Neon divider (6 tall) + value SurfaceGui; a tilted value strip on the Marble plinth; split animation | ≤ 3 per bin + 8 | M1 |
| Jackpot bin | `Models.Bins.jackpot()` | 8 W cup | 002 Jackpot cup: `Gold` body Blocks, white Neon rim, PointLight, a bobbing value billboard | ≤ 8 | M2 |
| Drop Ledge | `Models.Board.ledge()` | 124 W × 10 D, juts 6 past the edge | Marble deck Block, `Gold` waist rail (Metal posts), `Gate` Neon drop line along its lip, a small "DROP HERE" sign | ≤ 20 | M1 |
| Ball Platform | `Models.Factory.platform()` | Ø 16 × 1.5 | Marble Cylinder dais, `Gold` rim Cylinder, 4 low Marble Block bumpers so balls rest, a sign "BALLS"; belt end chute | ≤ 10 | M1 |
| Ball | `Models.Ball.build(kind)` | Ø 5 (carried stack 002) | Ball + up to 2 band Cylinders; finish from `Theme.Balls` (reuse 002 `Models/Ball` + `CarryPose`) | ≤ 3 | M1 |
| Rock chunk | `Models.Ball.rock(tier)` | 2 × 2 × 2 | 2 CornerWedges + 1 Block in the ore colour; shown in the backpack and on the ground when a vein breaks | 3 | M1 |
| Vein (small, 3 rocks) | `Models.Mine.vein(tier, rocks)` | 6 × 5 × 6 | one chunky boulder: 2 Wedges + 1 CornerWedge in the vein body colour + 1 rotated Block nugget in the ore colour | ≤ 5 | M1 |
| Vein (medium, Quarry) | same | 7 × 6 × 7 | 3 Wedges/CornerWedges + 1 Block core + 2-3 nuggets | ≤ 7 | M1 |
| Vein (big, ≥ 24 rocks) | same | 9 × 7 × 9 | 4-5 faceted Wedges/CornerWedges + 1 Block core + 4-5 nuggets (Neon from Crystal up; lights are PointLights, not parts) | ≤ 12 | M2 |
| Vein depletion | `vein:setStage(k)` | | **no extra parts:** 4 stages (full, 2/3, 1/3, empty) by rocks left; each stage hides a nugget or two and scales the body down 15%; empty = the body parts hide and the core Block becomes the flat `CliffDark` stump (0.8 tall) | 0 | M1 |
| Tank | `Models.Factory.tank(level)` | Ø 10 × 12 | `Forge` Cylinder hopper on 4 Metal legs, 2 `Steel` band Cylinders, a Wedge funnel + Block chute into the furnace, a `Board` counter panel "3/10" | ≤ 15 | M1 |
| Furnace | `Models.Factory.furnace(level)` | 12 × 12 × 12 + chimney 16 | `Forge`-brick (Slate 150, 80, 60) body Blocks, a Wedge roof, `Ember` Neon mouth with PointLight, Cylinder chimney with smoke particles, an output chute onto the belt; level 2+ adds a second chimney | ≤ 18 | M1 |
| Conveyor | `Models.Factory.belt(points)` | 6 W, ~130 long (L shape) | per 16-stud run: `Rubber` belt Block, 2 `Forge` Metal side rails, 1 leg pair; end rollers (Cylinders); a SurfaceGui of faint chevrons the client scrolls at belt speed | ≤ 4 per 16 studs | M1 |
| Multiplier gate | `Models.Factory.gate(i)` | 8 W × 9 H over the belt | 2 Metal posts, a top beam, a 4-Block Neon inner frame in `Theme.Gates[i]`, a "×2" sign on the beam | ≤ 9 | M1 |
| Tycoon pad | `Models.Pad.build(category, label, price)` | Ø 8 | see "Tycoon pads": base Cylinder, top disc, rim ring + BillboardGui | 3 | M1 |
| Pickaxe rack | `Models.Gear.rack()` | 4 × 6 × 2 | Wood Block stand + a displayed pickaxe | ≤ 6 | M1 |
| Pickaxe tool | `Models.Gear.pickaxe(level)` | 4.5 long | Wood Cylinder handle + 2 Wedge head halves + Block cap; head colour by level (`Theme.Pickaxes`) | ≤ 4 | M1 |
| Backpack | `Models.Gear.backpack(level)` | 2.4 × 3 × 1.4 | Block body + Wedge flap + 2 strap Blocks, colour by level; carried rocks poke out of the top (up to 3 rock chunks shown) | ≤ 5 (+3) | M1 |
| Area gate | `Models.Area.gate(area)` | 16 W × 10 H | a heap of 4-5 faceted boulders + 2 crossed Wood planks + a sign "QUARRY LEDGE · $X" in the area colour; unlock = boulders tumble outward and fade | ≤ 10 | M1 |
| Trail | `Models.Area.trail(points)` | 10 W | Slate path Blocks, Wedge ramps (slope ≤ 30°, no jumps), Wood lantern posts every 30 studs with a Neon cap in the area colour | ≤ 3 per 20 studs | M1 |
| The Edge | `Models.Area.edge()` | 60 × 70 shelf | rock shelf east of the factory, **15 small Stone veins** in loose clusters of 3-4, a leaning Wood mine sign, 2 small pines | ≤ 30 + veins | M1 |
| Quarry Ledge | `Models.Area.quarry()` | 120 × 90, y 220 (3 terraces) | stepped quarry cuts (stair-like Slate Blocks, Wedge ramps between terraces), a Wood crane landmark (Blocks + a Cylinder pulley, 24 tall), ore carts (Block + 4 Cylinders), **40 medium Stone/Iron veins** on the terraces | ≤ 80 + veins | M1 |
| Mountain + valley | `Models.Scenery.build()` | world | faceted peaks behind the plot to y ~420 with `Snow` caps, the cliff face around the board, the valley floor y 0 with `River`, `Pine` clusters (Cylinder + 2 Wedge crowns), distant `Haze` hills (reuse 002 `Models/Scenery` low-poly trees) | ≤ 450 | M1 |
| Crystal Cave | `Models.Area.cave()` | 100 × 90 (two chambers), y 250 | Slate wedge walls and roof (faceted), violet crystal clusters (Wedges, 3 Neon) as the landmark, **28 big Gold/Crystal veins** along the walls | ≤ 120 + veins | M2 |
| Magma Vent | `Models.Area.magma()` | 110 × 90, y 270 | dark basalt ledges, a Neon `Ember` lava channel under a stone arch bridge (Blocks), smoking vent cones (Cylinders + Wedges), **26 big Magma veins** on the ledges | ≤ 120 + veins | M2 |
| Diamond Core | `Models.Area.core()` | 100 × 100, y 200 | a spiral ramp down, a cold-blue cavern, a giant diamond landmark (2 stacked rotated Blocks + 4 Wedges, Neon), **24 big Diamond veins** in a ring round the landmark | ≤ 120 + veins | M2 |
| Elemental: Water Well | `Models.Elemental.water()` | 10 × 14 × 10 | Marble Cylinder well, Wood roof Wedges, a `Water` Cylinder surface, a crank, chute to the belt | ≤ 30 | M2 |
| Elemental: Fire Brazier | `Models.Elemental.fire()` | 10 × 14 × 10 | Metal bowl Cylinders on a Marble plinth, Neon flame Wedges + Fire particles | ≤ 30 | M2 |
| Elemental: Lightning Coil | `Models.Elemental.lightning()` | 8 × 20 × 8 | stacked Metal Cylinder rings on a post, a Neon Ball top, client-side zap Beams | ≤ 30 | M2 |
| Elemental: Void Rift | `Models.Elemental.void()` | 10 × 16 × 6 | a stone arch (Blocks + Wedges) framing a dark disc Cylinder with a violet Neon rim and slow spin | ≤ 30 | M2 |
| Peg types | `Models.Board.peg(kind)` | Ø ≤ 5 | reuse 002 `Models/Elements` (Bumper, Spinner, BouncePad, Splitter, Portal, Comet, Vortex), recoloured | ≤ 6 each | M2 |
| Auto belt | `Models.Factory.autoBelt()` | ~40 long | a second belt from the platform to the Drop Ledge, same parts as the conveyor | ≤ 15 | M2 |
| Rebirth altar | `Models.Pad.rebirth()` | 14 × 12 × 14 | a Marble stepped plinth (3 Blocks), 4 `Gold` pillars (Cylinders), a floating gold Ball with a slow spin, a "$1T REBIRTH" sign | ≤ 25 | M2 |
| Boards and booths | Kit `World.Booth`, `BoardWall` | | leaderboards, Goals board, pass stands (Kit v2), Marble counters with `Gold` trim | Kit | M2 |
**Vein budget (133 veins):** Edge 15 × 5 = 75 · Quarry 40 × 7 = 280 · Crystal 28 × 12 = 336 · Magma 26 × 12 = 312 ·
Diamond 24 × 12 = 288 → **≈ 1,290 parts** (cap 1,300; depletion adds none). The elemental row (GDD §6.5) is 4 × ≤ 30 = 120
plus 4 pads and 4 short feeder chutes (≤ 4 each).
Part estimate at full build: board + up to ~400 pegs ≈ 430, bins ~55, core ~300, elemental row ~140, area dressing
~500, veins ~1,290, scenery ~450, client FX pooled ~300 → **≈ 3,470** (≤ 6,000).

## Layout notes (for the world-builder)
Axes: **+Z = south = out over the cliff**. The cliff edge runs along z 0. The plot top is y 250; the valley floor is y 0.
- **The board** is the cliff face itself: playfield x −60..60, from y 244 down to the bin row at y 0..8 on a Marble
  plinth in the valley. Faceted `Cliff` buttresses frame it so it reads as "carved into the mountain". Starts with 3 peg
  rows at the top; rows fill downward with upgrades.
- **Drop Ledge** along the top of the board (x −62..62, z 0..6), with the gold rail; the rest of the cliff edge is
  railed (no invisible walls; a fall off the plot respawns you at the spawn pad).
- **Core plot** (x −90..90, z −8..−140): spawn at (0, −115) facing south, so the first view is the platform, the
  ledge, the gold board frame and the valley. **Ball Platform** at (0, −40), 34 studs from the ledge.
  **Factory** east: Tank (62, −112) → Furnace (62, −88) → conveyor south to (62, −40), then west into the platform
  (~110 studs; 8 gate slots spaced ~13). **Pickaxe rack** by the spawn (−14, −105). **Elemental row** (GDD §6.5) behind
  the tank: 4 bays at x 4 / 18 / 32 / 46, z −132 (Water, Fire, Lightning, Void, left to right; pads in front at z −122),
  joined by one feeder belt along z −126 that runs east to x 76, then south past the tank into the belt head beside the
  furnace output, so elemental balls pass every gate (~10 belt parts). Rebirth altar and boards at the
  plot's west back (−60, −120).
- **Pads:** each chain sits next to what it builds: Factory pads by the tank, Belt pads beside the belt, Board and Bin
  pads along the ledge (z −14, either side of the platform), Gear pads by the rack, Area pads at each **trailhead**.
- **Areas, each further from the tank** (walk distance): The Edge east cliff shelf (x 100..160, z −10..−80; ~70) ·
  Quarry Ledge west, down a switchback ramp (x −110..−230, z −10..−100, y 220; ~200) · Crystal Cave off the quarry trail into the
  mountain (x −120..−220, z −170..−260; ~290) · Magma Vent north over a basalt bridge (x −50..60, z −300..−390, y 270;
  ~380) · Diamond Core north-east down a spiral (x 100..200, z −320..−420, y 200; ~480). Distances are walked from the tank (62, −112) along the trail to the area's
  first vein; they match GDD §6.1 (70 / 200 / 290 / 380 / 480), so trails must not shortcut. Each area has a `ZoneVolume`
  (invisible, CanCollide off, attribute `Zone`) for the lighting.
- **Sightlines:** from the spawn you see the board (gold frame) ahead, the factory chimney smoke east, and each area's
  landmark (crane, crystal glow, magma smoke, diamond spark) over the ridgeline, so the next goal is always visible.
  Trail lanterns glow in the area's ore colour, so colour leads you to the right trail.
- **Colour draws the eye:** affordable pads are the only Neon green in the world; the platform's gold rim and the
  ledge's cyan line mark the carry path; the board's gold frame is the brightest shape on the cliff.

## 4B art pass (from the Saved v31 renders; world-builder, in priority order; ≈ +450 parts, total ≈ 3,950 ≤ 6,000)
Problems seen: grey everywhere, plain box cliffs, a near-black board slab, box-like veins and an empty valley. Stay low poly and muted.
1. **Board reads as marble and gold.** Backing → `BoardStone` **214, 206, 192** pale warm marble (v40 fix: 74, 80, 96
   rendered near-black), pegs `PegGold` 196, 140, 36, peg flash Neon 255, 214, 90. Add a 4-stud darker stone inner border (176, 164, 146) inside the gold frame and a thin `Gold` row tick
   on the border every 8 rows (rows read as levels). Pegs must be **Cylinders with the axis on Z** (round face to the
   camera; v31 looks boxy, but renders draw cylinders as boxes, so check in Studio). Bins: `Theme.BinColor` slabs on a lit
   `Marble` plinth with a `Gold` lip, and a big tilted value strip facing up the cliff. Theme: `Board.Panel` → BoardStone.
2. **Break up the grey cliff.** (a) **Strata:** a protruding ledge band (2 out, 3 tall) every ~40 studs of height across
   the cliff faces: `CliffLight` top Wedge, `CliffDark` underside. (b) **Colour bands:** alternate the cliff body
   between `Cliff` and a muted sandstone `Strata` 150, 132, 112 (2-3 bands), so the 250-stud wall has rhythm.
   (c) Replace axis-aligned slabs with **rotated Wedge/CornerWedge facets** (5-20° off-axis); no plain box faces over
   40 × 40. (d) **Pines** (Cylinder + 2 Wedge crowns, `Pine`) in clumps of 2-4 on the strata ledges and the plot's
   side shelves (~30 trees). (e) **Snow:** each back peak ends in a Wedge-pair pyramid with a `Snow` cap covering its
   top 15%; peaks stepped back in 3 depth layers, the furthest tinted `Haze`. ≈ 200 parts.
3. **Veins read by tier.** Fewer, bigger nuggets: 2-3 per vein, ≥ 1.6 studs, on the faces that look at the trail
   (≥ 25% of the visible face in ore colour). Gold and up get a Neon ore cap + PointLight (Theme.Ores). Place veins in
   loose clusters of 3-5 with walkable gaps and 10-20° random yaw; never a grid. Empty → stump (Theme.Stump). 0 parts.
4. **Plot dressing** (≈ 80 parts). The checker floor is too bare. Add 1-wide `Gold` inlay paths: spawn → platform →
   ledge, and furnace → platform alongside the belt (the carry path reads at a glance). Add 4 Marble planters with a
   pine at the plot corners and 8 lamp posts (Metal post + `Gold` Neon cap) along the paths. Put a low Marble wall with a `Gold` cap
   along the back edge, and a Marble arch with an area-colour sign at each trailhead.
5. **The valley** (≈ 150 parts). Bend the river in 4-5 angled segments with `CliffLight` bank Wedges, and add a
   Wood plank bridge. Add pine groves of 5-8 along the cliff foot and the river, a few boulders, and 3-4 big flat
   `GrassDark` patches to break the green. Replace the box hills with Wedge-pair ridges in `Haze` blues (2 layers).
   The bin plinth sits on a small Marble plaza at the cliff foot.
6. **Hero framing.** It should show the board, the plot and the depth together, not the slab head-on. Hero: a 3/4 view from the east,
   eye (95, 265, 120) → target (−10, 200, −30): the gold frame runs diagonally, pegs recede, the factory and platform on
   top, and the valley below. Hero_alt: from the valley up the board, eye (30, 40, 90) → target (0, 160, 0). Render
   with balls mid-fall (QA dump) for the icon. Re-render offline (`render_map.py --from-json`) to check items 1-2 before playtest.
7. **v40 follow-up (Theme retinted: cliffs now warm grey 126, 120, 114 with sandstone `Strata` 176, 146, 112; Starter
   balls are dark night marble 60, 72, 100 so they pop on the pale board).** The world-builder only needs to: (a) cycle the cliff bands
   through 3 tones, `Cliff` / `Strata` / `StrataClay` (150, 118, 100), not 2, in `Scenery` (`b % 3`); (b) give the plain east and west cliff
   walls beside the board (the big faces in hero.png) the same bands and strata ledges as the other faces; (c) break any
   remaining face over 40 × 40 with 2-3 rotated `CliffDark`/`CliffLight` Wedge facets. Nothing else changes; the rest is Theme.
