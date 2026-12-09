# Style guide: Mega Ball Drop

Binding inputs: `design/owner-notes.md` (low-poly arcade, a literal giant machine outside, simple is better) and
the "Final (owner changes)" pitch. Every token below is mirrored in `src/shared/Theme.luau`. Nothing else is allowed.

## Mood words (3)
**Sunny. Toy-chunky. Neon-arcade.** A giant arcade cabinet dropped into a bright low-poly park, like a toy left on a
lawn. Daylight everywhere; the dark cabinet face is the only "night" so the neon pegs and bins pop.

## Palette (8 core tokens)
| Token | RGB | Job |
|-------|-----|-----|
| `Cabinet` | 58, 40, 130 | Machine body, side towers, crown. Deep violet so it silhouettes against the sky. |
| `Backboard` | 22, 20, 54 | Playfield back panel, UI panels. The dark stage every glow sits on. |
| `Peg` | 120, 235, 255 | Pegs at rest (SmoothPlastic). Flash to `Flash` white Neon on hit. |
| `Pink` | 255, 64, 160 | Trim, bin dividers (Neon), the Slide, the DROP button. The "arcade" accent. |
| `Gold` | 255, 200, 40 | Gold Ring, gold ball, Jackpot Bin, Tickets. **Reserved for value; never decor.** |
| `Stairs` | 255, 150, 50 | Stair treads, Ball Pile ring, arrows. Orange = "go up this way". |
| `Plaza` | 248, 234, 206 | Plaza tiles (alt tile `PlazaAlt` 236, 214, 180). Warm, light, calm. |
| `MegaBall` | 250, 250, 255 | The default Mega Ball (pearl white); skins and Supersize tiers recolour it. |

Support tokens (scenery, never on gameplay pieces): `Grass` 110, 205, 120; `GrassDark` 80, 170, 105; `Hill` 130, 175,
215 (distant, cool blue); `TreeTrunk` 150, 100, 70; `Cloud` 255, 255, 255; `Metal` 190, 200, 220; `Flash` 255, 255, 255.
Rule (art-director lesson): scenery stays cool or neutral, so warm/neon colours only mean "gameplay".

### Prize Bin colours (11 bins, edge to centre, symmetric)
Rainbow ramp from cool (low) to hot (high), so value reads by colour from the plaza before the numbers do.
Bins 1/11 `Bin1` 80, 140, 255 (blue) · 2/10 `Bin2` 60, 200, 230 (teal) · 3/9 `Bin3` 90, 220, 120 (green) ·
4/8 `Bin4` 250, 220, 60 (yellow) · 5/7 `Bin5` 255, 140, 40 (orange) · 6 centre `Bin6` 255, 50, 90 (hot red).
The **Jackpot Bin** is not on the ramp: `Gold` body, `Flash` white Neon rim, its own light.
Values are the game-designer's; colours follow tier index, so a rebalance never needs a re-colour.

## Materials (4)
- **SmoothPlastic:** everything by default (low-poly toy look; no textures).
- **Neon:** only for things that *mean something*: bin dividers, bin value strips, the Gold Ring, the drop line, the
  ×1,000 sign, the Hype Meter fill, a peg *while flashing*. Never more than ~10% of the visible frame at rest.
- **Metal:** the Drop Rail track, stair handrails, Ball Pile bowl rim.
- **Glass:** the playfield front pane only (Transparency 0.9, `Peg` tint), so balls stay in and the camera sees through.

## Lighting and atmosphere (preset `Theme.Lighting.Base`)
ClockTime 14 · Brightness 2.6 · Ambient 110, 110, 135 · OutdoorAmbient 150, 150, 175 · EnvironmentDiffuseScale 0.5 ·
EnvironmentSpecularScale 0.2 · GlobalShadows on · Technology ShadowMap.
Atmosphere: Density 0.22, Offset 0.05, Color 200, 225, 255, Decay 110, 150, 215, Glare 0.15, Haze 0.8. No extra fog
(the Atmosphere softens the hills; the machine must stay crisp from spawn).
ColorCorrection: Saturation 0.15, Contrast 0.08, Brightness 0.02, Tint white. Bloom: Intensity 0.5, Size 24,
Threshold 1.4 (only Neon blooms). SunRays: Intensity 0.04. Sky: built-in default sky, CelestialBodiesShown.
- **Golden Hour event** (`Lighting.GoldenHour`, tween 3 s): ClockTime 17.4, Brightness 2.2, OutdoorAmbient 190, 150,
  120, ColorCorrection Tint 255, 235, 200, Atmosphere Color 255, 210, 160. The event is literally golden light.
- **FEVER** (`Lighting.Fever`, tween 1 s): Saturation 0.35, Tint 255, 230, 245, Bloom Intensity 0.9. Pegs at rest
  shift from `Peg` to `Pink`; the cabinet crown chases pink/gold.

## Shapes and silhouette rules
- Chunky, few, big parts. Minimum visible thickness 1 stud. No detail smaller than 0.5 studs.
- **Low-poly** = flat-shaded primitives: Wedges for slopes and roofs, Blocks, Balls, Cylinders. No meshes.
- Round things are only gameplay (balls, pegs, ring); everything structural is boxy. Players learn "round = play".
- The cabinet reads as one shape from 300 studs: a tall violet box, a pink-trimmed crown, a bright bin row at its feet.

## The giant machine
- **Cabinet:** 104 W × 120 H × 16 D, front facing the plaza (south). Two side towers (12 W) in `Cabinet`, a 3-stud
  `Pink` Neon trim frame around the playfield, a `Backboard` back panel. The **crown** on top: a chunky wedge roof,
  a `TitleSign` "MEGA BALL DROP" (Kit NeonSign, Gold text) and 6 chase bulbs (Balls, Neon, cycling Pink/Gold).
- **Pegs:** Cylinders 1.6 diameter × 3 long, axis into the board, `Peg` SmoothPlastic. Triangular grid (spacing per
  GDD, about 8 studs). Hit: Neon `Flash` white for 0.08 s, then tween back to `Peg` over 0.25 s. In a combo of 25+
  the flash tints to the ball's trail colour (the storm "paints" the board).
- **Prize Bins:** 11 slots along the bottom, `BinN` coloured floor slab + Neon `Pink` dividers + a SurfaceGui value
  strip ("×25") in FredokaOne, white with `Backboard` stroke. Landing: the bin's strip pulses Neon for 0.3 s.
- **Gold Ring:** a 12-segment ring (Neon `Gold` blocks) hanging just below the Drop Rail, 9 studs across (Gold Ring
  Size upgrade scales it). It slides to its new lane over 1.5 s with a white streak. A thin Gold Beam marks its lane down
  the board at 0.8 transparency so players can aim. A ball passing through turns Neon `Gold` with a gold Trail.
- **Jackpot Bin:** a narrow cup (6 W) drifting along the bin row, above the normal bins. `Gold` body, white Neon rim,
  a PointLight (Gold, range 14), a BillboardGui "×1,000" that bobs. Its own NeonSign "×1,000 JACKPOT" on the crown
  blinks slowly at rest and fast when the ring lines up with it.
- **Drop Rail:** a Metal track across the top with a `Stairs`-orange carriage (10 × 1 × 8). The **drop line**: a
  Neon `Gold` Beam/thin part from the carriage straight down to the first peg row, so the entry point is never a guess.
- **Hype Meter:** a 60-stud vertical tube on the right tower: `Backboard` tube, fill is Neon `Pink`→`Gold` gradient,
  "HYPE" label on top. Full = the whole crown chases and FEVER starts.

## Fall visual effects (client only; stages follow the pitch's fall)
| Stage | Trigger | Vignette (ImageLabel-free: 4 edge Frames with UIGradient) | Screen / world |
|-------|---------|------------------------------------|----------------|
| Pour | DROP held | `Peg` cyan, 0.85 transparent | FOV 70→78 pull-back; balls get the trail colour |
| Fall | combo 1-24 | cyan 0.8 | peg flash white + 4-spark burst (default sparkle, trail colour→white, 0.25 s) |
| Hot | combo 25-49 | `Pink` 0.7, pulses per ladder step | flashes take the trail colour; Bloom 0.5→0.8; shake 0.15 |
| Blazing | combo 50+ | `Gold` 0.6, pulses | Saturation +0.2; spark bursts 6; shake 0.3 |
| Last rows | lowest ball in last 3 rows | tightens 0.5 | 0.4 s dolly in, Contrast +0.1 |
| Bin reveal | each landing | none | a 0.12 s edge flash in that bin's `BinN` colour (0.75 transparent) |
| Total slam | last ball lands | clears | 0.15 s `Flash` white→`Gold` full-screen flash at 0.6, shake 0.5, ticket burst |
| Jackpot | gold ball in Jackpot Bin | `Gold` 0.4 | **freeze 0.6 s**: Saturation −0.7 (world goes grey) with a Gold Highlight on the gold ball, then a full white flash (0 → 1 over 0.25 s), "JACKPOT ×1,000", confetti and a ticket fountain from the crown (server-wide) |
Combo ladder colours follow the same ramp: ×10 cyan, ×25 pink, ×50 gold, ×100 white-gold with stroke glow.
Particles: one pooled emitter set per client (move it, then `:Emit(n)`), never one emitter per peg. Ticket burst and
fountain: `Gold` and `MegaBall` squares, Squash 0.5, spin. Confetti: Bin1-Bin6 colours. Cap: 300 live particles.
Other players' storms get the peg flash only (no screen effects, no sparks) so your own fall always reads loudest.

## The Mega Ball and the carry stack
- **Scale:** the base Mega Ball is **5 studs** across: about the height of a default R15 avatar, so it reads as GIANT
  in every clip. It's held overhead with both arms raised (pose: upper arms up, hands touching the ball's lower
  sides); the ball's bottom sits 0.3 studs above the head.
- **Stack (Strength):** each extra ball sits on the one below at **0.9× the size** (5, 4.5, 4.05, 3.65, 3.3, 2.95):
  a wobbling cone-shaped totem up to 6 visible balls, about 23 studs tall. The wobble is a client-side sway
  (±6° at the top, 1.2 s period), bigger the taller the stack.
- **Beyond 6:** the top ball wears a BillboardGui badge "×N" (FredokaOne, Gold, white stroke) and the arms and balls get
  a soft PointLight in the trail colour that grows with N (Brightness 0.5 + 0.1 per 10 balls, max 2).
- **Supersize tiers:** the carried ball grows 0.4 studs per level (cap 7 studs) and changes colour tier:
  0 `MegaBall` white → 1 `Bin3` green → 2 `Bin2` teal → 3 `Bin1` blue → 4 violet 170, 90, 255 → 5+ `Gold` with a Neon band.
- **Dropped balls** are always 5 studs (physics stay fixed); they take the player's trail colour, SmoothPlastic, a short
  Trail. Model: 1 Ball part (+1 Neon band on the carried ball only).

## UI look (chunky arcade, mobile first)
- Fonts: `Enum.Font.FredokaOne` for every number and title; `Enum.Font.GothamBold` for small body text.
- Panels `Backboard` at 0.08 transparency, UICorner 14 px, UIStroke 3 px `Cabinet`; buttons `Pink` (primary), `Gold`
  (buy/value), `Peg` (secondary), UIStroke 3 px white at 0.4, text white with a 2 px `Backboard` stroke.
- Sizes: touch buttons ≥ 56 px tall (never under 44); the **DROP** button is a 132 px circle bottom-right, `Pink` with a
  `Gold` ring that fills while held. Text: Slam 110, Tally 64, Big 40, Body 24, Small 18 (scale with UITextSizeConstraint).
- HUD: Tickets top-centre (gold ticket shape: a Gold frame with notched ends via two small circles); Hype Meter as a
  thin bar under it; event countdown top-right. During the fall: the tally centre-top, the combo ladder on the left edge.
- Numbers always abbreviated (1.2K, 3.4M) and pop-scale 1.25→1 on change.

## Thumbnail concept
Low camera from the plaza: a player bottom-left holding a 3-ball totem overhead (cyan trail balls), the giant violet
machine filling the right two-thirds with a storm of 30+ coloured balls mid-fall, one Neon gold ball dropping into the
glowing Jackpot Bin. Big text "MEGA BALL DROP" top-left, "×1,000!" in Gold over the bin. Blue sky behind; no clutter.

## Model list (for the world-builder; **core** = needed for M1)
| Model | Function name | Size (studs) | Description | Parts budget |
|-------|---------------|--------------|-------------|--------------|
| **core** Cabinet | `buildCabinet` | 104 × 120 × 16 | Blocks: 2 towers, back panel, Neon trim frame, base plinth; Wedge crown roof; 6 Ball chase bulbs; Glass front | 40 |
| **core** Peg field | `buildPegs` | 88 × 90 face | 1 Cylinder per peg (~130 pegs), grid from Layout | 140 |
| **core** Prize Bins | `buildBins` | 11 × (8 × 6 × 14) | per bin: floor Block + Neon divider + value strip SurfaceGui | 36 |
| **core** Jackpot Bin | `buildJackpotBin` | 6 × 5 × 12 | Gold Block cup (3) + Neon rim (3) + light + billboard | 10 |
| **core** Gold Ring | `buildGoldRing` | 9 Ø × 2 | 12 Neon Gold Blocks in a ring + 1 Beam lane marker | 14 |
| **core** Drop Rail | `buildDropRail` | 96 × 3 × 10 | Metal track Block ×2, orange carriage Block, Neon drop line, 2 end stops | 10 |
| **core** Stairs + ledges | `buildStairs` | 20 W, rises to 120 | switchback flights on the west tower: orange Block treads (1.5 rise × 3 run), landings, Metal rails; 3 ledges (1/3, 2/3, top) | 150 |
| **core** Slide | `buildSlide` | 14 W, 120 → 0 | east side: 3 zigzag flights of Pink Block floor + low Wedge walls, a catch pad | 40 |
| **core** Ball Pile | `buildBallPile` | 16 Ø × 6 | Orange Cylinder ring + Metal rim + 8 white Balls heaped | 12 |
| **core** Mega Ball / stack | `buildMegaBall(tier)`, `buildCarryStack(n, tier)` | 5 Ø (see stack) | Ball + Neon band; stack of up to 6 + badge | 2 / 13 |
| **core** Plaza | Kit `Lobby.Build` | 160 × 120 | **Reuse Kit.World.Lobby** with include Collection/Podium/EntryPad = false; Floor = `Plaza`/`PlazaAlt` | Kit (~200) |
| Hype Meter | `buildHypeMeter` | 4 × 60 × 4 | Backboard tube, Neon fill Block (scaled), label | 6 |
| Signs | Kit `NeonSign.new` | 12-40 wide | **Reuse Kit NeonSign:** TitleSign, "×1,000 JACKPOT", "CLIMB!" arrow at the Pile, "UPGRADES" | Kit |
| Upgrade stand | Kit Lobby `ShopStand` | Kit | **Reuse**; recolour Gold; a second stand for Upgrades vs skins | Kit |
| Lift Bench | `buildLiftBench` | 8 × 5 × 4 | Blocks bench, Cylinder bar, 2 Ball weights (Gold) | 10 |
| Treadmill | `buildTreadmill` | 6 × 3 × 10 | Block deck (Backboard), Pink rails, Neon speed strip | 8 |
| Ticket fountain | `buildTicketFountain` | emitter on crown | 1 invisible part + ParticleEmitters | 2 |
| Low-poly tree | `buildTree(seed)` | 8 × 14 | Cylinder trunk + 2 stacked Wedge/Block crowns (`Grass`/`GrassDark`) | 4 |
| Hill / cloud | `buildHill`, `buildCloud` | 60-200 / 30 | Wedges in `Hill`; 3-4 white Blocks | 6 / 4 |
| Lamp post | `buildLamp` | 2 × 14 | Cylinder + Neon Ball (Peg) | 3 |
**Adapt from 001:** `World/Sky.luau` (applies a Lighting preset), `UI/LightingFx.luau` (tween presets), `Models/Scenery`
(tree/rock helpers), `UI/Juice` → Kit `Feedback`. Kit `World.Util` for every part. Total target < 1,200 parts.

## Layout notes (for the world-builder)
- **Machine at the north**, playfield facing south. **Spawn 130 studs south**, facing it: the whole cabinet, crown sign
  and bin row fit in the opening view while other storms fall.
- **One loop, clockwise:** Ball Pile front-left of the machine (orange arrow + "CLIMB!" sign from spawn) → Stairs up
  the **west** tower → Drop Rail across the top → Slide down the **east** side → land by the Upgrade stands (east plaza)
  → walk back west along the bin row (you see your bins and others' landings) to the Pile. Nothing blocks the path.
- Colour leads the eye: orange = the way up (Pile, treads), pink = the way down (Slide), gold = value (ring, jackpot,
  upgrades). Gold is only ever on the goal.
- Lift Bench and Treadmill sit by the Pile (west); Shop (skins) and Upgrades on the east; leaderboard wall (Kit
  BoardWall) faces the spawn on the plaza's south-east.
- Scenery: a ring of low-poly trees and lamp posts around the plaza edge, blue hills beyond, 5-6 block clouds. Keep a
  clear 40-stud strip in front of the bins: it's the camera's and the crowd's viewing area.
