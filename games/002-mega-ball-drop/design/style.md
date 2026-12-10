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
| `Pink` | 255, 64, 160 | Trim, bin dividers (Neon), the DROP button, Strength. The "arcade" accent. |
| `Gold` | 255, 200, 40 | Golden ring, gold ball, Jackpot Bin, Tickets. **Reserved for value; never decor.** |
| `Stairs` | 255, 150, 50 | Stair treads, Ball Pile ring, arrows, Speed. Orange = "go up this way". |
| `Plaza` | 248, 234, 206 | Plaza tiles (alt tile `PlazaAlt` 236, 214, 180). Warm, light, calm. |
| `MegaBall` | 250, 250, 255 | The default Mega Ball (pearl white); skins and Supersize tiers recolour it. |

Support tokens (scenery, never on gameplay pieces): `Grass` 110, 205, 120; `GrassDark` 80, 170, 105; `Hill` 130, 175,
215 (distant, cool blue); `TreeTrunk` 150, 100, 70; `Cloud` 255, 255, 255; `Metal` 190, 200, 220; `Flash` 255, 255, 255; `Moon` 225, 225, 240; `MoonShade` 180, 180, 205; `Mint` 90, 230, 170
(Jump); `Violet` 170, 90, 255 (Abilities); `StairsLanding` 225, 120, 40 (stair landings).
Rule (art-director lesson): scenery stays cool or neutral, so warm/neon colours only mean "gameplay".

### Prize Bin colours (11 bins, edge to centre, symmetric)
Rainbow ramp from cool (low) to hot (high), so value reads by colour from the plaza before the numbers do.
Bins 1/11 `Bin1` 80, 140, 255 (blue) · 2/10 `Bin2` 60, 200, 230 (teal) · 3/9 `Bin3` 90, 220, 120 (green) ·
4/8 `Bin4` 250, 220, 60 (yellow) · 5/7 `Bin5` 255, 140, 40 (orange) · 6 centre `Bin6` 255, 50, 90 (hot red).
The **Jackpot Bin** is not on the ramp: `Gold` body, `Flash` white Neon rim, its own light.
Values are the game-designer's; colours follow tier index, so a rebalance never needs a re-colour.

## Materials (4)
- **SmoothPlastic:** everything by default (low-poly toy look; no textures).
- **Neon:** only for things that *mean something*: bin dividers, bin value strips, the gem rings, floor stripes, the drop line, the
  ×1,000 sign, the Hype Meter fill, a peg *while flashing*. Never more than ~10% of the visible frame at rest.
- **Metal:** the Drop Rail tracks, stair handrails, Ball Pile bowl rim, gym bars.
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

## The giant machine (10 floors, Gate C)
- **Cabinet:** 134 W outer (110 playfield + two 12-wide towers) × **about 263 H** to the top deck, plus the crown (~12)
  × 16 D, front facing the plaza (south). Towers in `Cabinet`, a 3-stud `Pink` Neon trim frame round the playfield, a
  `Backboard` back panel. The **crown** sits on At the Top: a chunky wedge roof, `TitleSign` "MEGA BALL DROP" (Kit
  NeonSign, Gold text) and 6 chase bulbs (Balls, Neon, cycling Pink/Gold).
- **Two sections:** the dense bottom board (8 peg rows, floors Low and Mid enter it), then eight **24-stud ring shafts**
  for floors 3-10, each with **one sparse kicker row**. Exact y values come from `Layout` (advisor entry #3).
- **Floor bands (how height reads from the plaza):** every floor has a 1-stud Neon stripe in **its gem colour** across
  both tower fronts at deck height, and a floor sign on each tower face ("4 · EXTRA HIGH", FredokaOne, white on
  `Backboard`). From spawn the machine reads as a colour-coded tower: gold at the bottom, rainbow at the top.
- **Pegs:** Cylinders Ø1.6 × **6 long**, axis Z, `Peg` SmoothPlastic, 10 apart, rows 8 apart. Shaft kicker rows use the
  same peg look. Hit: Neon `Flash` white for 0.08 s, then tween back over 0.25 s. In a combo of 25+ the flash takes the
  ball's trail colour.
- **Prize Bins:** 11 slots, 10 wide: `BinN` floor slab, Neon `Pink` dividers (6 tall), and a **live value label**
  (`Value` SurfaceGui on the front of each slab, plus a matching tilted label strip on the plinth below the glass,
  readable from the plaza): "×2" in FredokaOne 90% height, white with a 3 px `Backboard` stroke. On an upgrade the
  label pops 1.4→1, flashes `Gold` for 0.4 s and a small "▲" rises off it. Landing: the slab pulses Neon for 0.3 s.
- **Gem Rings, one per floor:** the same model as the old Gold Ring: an oval that **faces the camera**, 9 W × ≤ 5 H,
  tube ≤ 0.6, depth 1, in the board plane, CanCollide off. Ring k sits in floor k's section (ring 1 at y 34; shaft rings
  midway up their shaft, ≥ 3 studs clear of the kicker row). Each ping-pongs at its own speed. At rest: Neon at 0.25
  transparency, a gem nameplate BillboardGui ("RUBY") under it. Ball passes: the ring flashes white 0.1 s and the ball
  turns Neon `Gold` (threaded ≥ 1 ring) with a Trail in the **last** ring's gem colour. The size upgrade widens rings.
- **Drop line (client):** a 0.3-wide Neon part from the rail point straight down to the bins. White above the first
  ring it crosses; every ring whose span it currently crosses lights (Transparency 0, PointLight in its gem colour) and
  shows a **"×N" tag** (BillboardGui, FredokaOne, gem colour, white stroke) with the running stack count from the top:
  first crossed ×2, second ×3, and so on. Below the first crossed ring the line turns `Gold`. It updates every frame.
- **Jackpot Bin:** a cup with a **7 opening, 9 outer**, walls y 7..11, drifting along the bin row. `Gold` body, white
  Neon rim, a PointLight (Gold, range 14), a bobbing "×1,000" BillboardGui. The crown's "×1,000 JACKPOT" sign blinks.
- **Decks and Drop Rails ×10:** each deck slab is `Cabinet` violet with a Metal track and a Neon front edge in its gem
  colour. Locked decks show the **floor-unlock banner** (below). 100 studs of rail travel (x −50..50).
- **Hype Meter:** a 60-stud tube on the east tower front at ground level: `Backboard` tube, Neon `Pink`→`Gold` fill.

## Height bands: sky → clouds → moon → space → the top (`Theme.Floors[k].Band`)
The client tweens Lighting (2 s) to the band of the floor the local player is on or above (by HRP y against `Layout`
deck heights; back to `Sky` at the Pile). Events (Golden Hour, FEVER) only add their tint on top; the band owns ClockTime.
| Band | Floors | Lighting | Part-built backdrop (world-builder, behind and around the machine) |
|------|--------|----------|--------------------------------------------------------------------|
| `Sky` | 1-3 Low, Mid, High | Base (ClockTime 14) | plaza, trees, hills, 6 low clouds |
| `Clouds` | 4-5 Extra High, Really High | ClockTime 14, Atmosphere Density 0.1, Color 170, 210, 255 (deeper blue) | a **cloud deck** at y ≈ 140: 20-25 flat white low-poly Block/Wedge clusters in a ring 150-400 studs out; the machine pokes through it |
| `High` | 6-7 Crazy High, Sky High | ClockTime 16.5, Density 0.05, Color 150, 170, 255, Saturation 0.25 | the cloud deck below you; 4 high wisps |
| `Moon` | 8 Over the Moon | ClockTime 18.6, Brightness 1.6, Color 140, 120, 220, Tint 230, 220, 255 | **the Moon**: a 60-stud Ball (`Moon` 225, 225, 240, SmoothPlastic) with 5 crater Balls (`MoonShade`), 350 studs north-east at y ≈ 300, so it rises beside the cabinet |
| `Space` | 9 In Space | ClockTime 0.5, Brightness 0.8, Ambient 90, 90, 140, Sky StarCount 5000, Atmosphere Density 0 | 60 small Neon star Balls (Ø1-2, white/`Peg`) on a dome 300-500 out above y 220, 2 ringed planets (Ball + flat Cylinder ring, `Violet`/`Pink`) |
| `Top` | 10 At the Top | Space + Bloom 0.9, Tint 255, 240, 220 | the crown glows; a `Gold` Neon halo ring (16 Blocks) circles the crown |
Built-in Sky only (default stars and moon are Roblox's own sky, no uploaded textures). Every backdrop piece is
anchored, CanCollide/CanQuery off, and outside the playfield's camera line so it never hides balls.

## The 10 gems (`Theme.Gems[k]`, floor k). Names are proposals; the game-designer's names win, colours stay by index.
| k | Floor | Gem | Ring colour | Material / extra |
|---|-------|-----|-------------|------------------|
| 1 | Low | Golden | 255, 200, 40 | Neon |
| 2 | Mid | Emerald | 40, 220, 110 | Neon |
| 3 | High | Ruby | 240, 30, 70 | Neon |
| 4 | Extra High | Obsidian | 30, 20, 45 body + 255, 70, 200 inner edge | SmoothPlastic body, Neon inner rim (two-tone so it reads on the dark board) |
| 5 | Really High | Diamond | 215, 250, 255 | Neon + white Sparkles on the nameplate part |
| 6 | Crazy High | Sapphire | 40, 110, 255 | Neon |
| 7 | Sky High | Amethyst | 170, 80, 255 | Neon |
| 8 | Over the Moon | Moonstone | 200, 210, 255 | Neon, slow pulse 0.1-0.35 transparency |
| 9 | In Space | Stardust | 25, 20, 50 body + 150, 240, 255 inner edge | SmoothPlastic body, Neon cyan inner rim, white/cyan Sparkles twinkling on the rim |
| 10 | At the Top | Rainbow | full hue cycle (3 s) | Neon, client colour tween; segments offset in hue so the ring shimmers |
Each gem differs in hue *and* order of value, so the chain of tags on the drop line reads like a ladder.

## Fall visual effects (client only; stages follow the pitch's fall)
| Stage | Trigger | Vignette (ImageLabel-free: 4 edge Frames with UIGradient) | Screen / world |
|-------|---------|------------------------------------|----------------|
| Pour | DROP held | `Peg` cyan, 0.85 transparent | FOV 70→78 pull-back; balls get the trail colour |
| Fall | combo 1-24 | cyan 0.8 | peg flash white + 4-spark burst (default sparkle, trail colour→white, 0.25 s) |
| Hot | combo 25-49 | `Pink` 0.7, pulses per ladder step | flashes take the trail colour; Bloom 0.5→0.8; shake 0.15 |
| Blazing | combo 50+ | `Gold` 0.6, pulses | Saturation +0.2; spark bursts 6; shake 0.3 |
| Ring pass | a ball threads ring k | — | 0.1 s edge flash in that gem's colour (0.8 transparent), pop "RUBY ×3" near the ring, combo ladder +1 step |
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
- **Stat colours** (bars, level-up pops, station glow): Strength `Pink`, Speed `Stairs` orange, Jump `Mint`.
  Jump's bar shows a lock icon and "Speed N" until it unlocks.
- **Floor-unlock banner (screen):** a full-width ribbon across the top third in the floor's gem colour, 0.15 s slide-in,
  "FLOOR 4 UNLOCKED" (Big) over "EXTRA HIGH" (Slam), a white edge flash, holds 2.5 s. The world sign lights at once.
- **Abilities tab** in the shop: `Violet` header and cards; each card has a big glyph frame, the price in a Gold ticket
  pill, and an active-time ring that drains on the HUD ability button (56 px circles stacked above DROP). The final
  ability card gets a Rainbow (hue-cycling) stroke so its "millions" price reads as the ultimate goal.
- **Passes / Ticket packs panel (ui-engineer):** a Shop tab "PASSES" with a `Gold` header; each card shows its 512 icon
  (`ImageIds`, falling back to a coloured tile with the label text until moderation), the Robux price in a green
  `Good` pill with the Robux text glyph, and an "OWNED ✓" `Mint` ribbon once bought. Tools also get a HUD toggle button (56 px).
- **Teleport to the Pile:** a 0.15 s `Backboard` fade out/in and a white ring burst on arrival at the Pile.

## Thumbnail concept
Low camera from the plaza, looking up: a player bottom-left holding a 3-ball totem overhead, the giant violet tower
rising out of frame through its rainbow floor stripes, a storm of coloured balls threading two lit gem rings (gold and
emerald "×2", "×3" tags), and one Neon gold ball dropping into the glowing Jackpot Bin. Big "MEGA BALL DROP" top-left,
"×1,000!" in Gold over the bin. The sky shades from blue (bottom) to a starry top-right corner with the Moon: the 10 floors in one picture.

## Model list (for the world-builder; **core** = the existing M1 builds, kept; **4B** = new for the full game)
| Model | Function name | Size (studs) | Description | Parts budget |
|-------|---------------|--------------|-------------|--------------|
| **core** Cabinet (grown) | `buildCabinet` | 134 W × ~275 H (crown incl.) × 16 D | towers in ~4 stacked Blocks each, back panel per section, Neon trim frame, plinth, Wedge crown roof, 6 chase bulbs, Glass front | 60 |
| **core** Peg field | `buildPegs` | 110 × board + shafts | dense 8-row board + 8 sparse kicker rows (1 Cylinder each), from `Layout` | 140 |
| **core** Prize Bins + live labels | `buildBins` | 11 × (10 × 6 × 6) | floor Block + Neon divider + `Value` SurfaceGui; plinth label strip (1 Block, 11 labels) | 40 |
| **core** Jackpot Bin | `buildJackpotBin` | 9 outer (7 opening) × 4 × 6 | Gold cup + white Neon rim + light + billboard | 10 |
| **core** Gem Ring ×10 | `buildGemRing(k)` (was `buildGoldRing`) | 9 W × 5 H, tube 0.6 | 12 Neon Blocks oval in `Theme.Gems[k]`; Obsidian and Stardust add a 12-Block inner Neon rim; nameplate billboard | 13 (Obsidian, Stardust 25) → 154 |
| **core** Decks + Drop Rails ×10 | `buildDropRail(deck)` | 110 × 2 × 8 each | violet slab, Metal track ×2, gem-colour Neon front edge, 2 Pink end stops | 6 each → 60 |
| **core** Stairs ×2 (mirrored) | `buildStairs(side)` | 20 W (two 10-wide lanes), west x −87..−67 and east x 67..87, to ~263 | see "Stair form" below: the straight Low run, then one stacked two-flight module per floor; orange Block treads, `StairsLanding` landings, one Metal rail per flight | 240 each → 480 |
| **core** Ball Pile | `buildBallPile` | 16 Ø × 6 | Orange Cylinder ring + Metal rim + 8 white Balls | 12 |
| **core** Mega Ball / stack | `buildMegaBall(tier)`, `buildCarryStack(n, tier)` | 5 Ø | client-only, see above | 2 / 13 |
| **core** Plaza | Kit `Lobby.Build` | 160 × 120 | **Reuse Kit.World.Lobby** (Collection/Podium/EntryPad off) | Kit (~200) |
| **4B** Floor stripes + signs | `buildFloorBand(k)` | 134 × 1 + 2 signs 14 × 4 | Neon gem stripe across both towers, 2 `Backboard` sign Blocks with SurfaceGui | 3 each → 30 |
| **4B** Floor-unlock banner | `buildFloorBanner(k)` | 14 × 5 at each deck's stair entries | **Kit NeonSign** "FLOOR k · NAME / SPEED N", gem colour, unlit while locked, + Pink lock bar | ~8 each → 72 |
| **4B** Treadmill (Speed) | `buildTreadmill` | 6 × 3 × 10 | `Backboard` deck, orange rails, Neon speed strip, `TrainPrompt` | 8 ×4 → 32 |
| **4B** Gym station (Strength) | `buildGymStation` | 8 × 6 × 5 | bench Blocks, Metal Cylinder bar, 2 Pink Ball weights, `TrainPrompt` | 10 ×4 → 40 |
| **4B** Jumping-jacks pad (Jump) | `buildJumpPad` | 6 × 1 × 6 | Mint Cylinder pad, white Neon ring, floating "JUMP" sign Block, `TrainPrompt`; locked look = 0.6 transparent + lock sign | 5 ×4 → 20 |
| **4B** Abilities stand | `buildAbilityStand` | 14 × 9 × 8 | Kit `ShopStand` shape in `Violet`: counter, awning Wedges, 5 pedestal Cylinders each with a gem-coloured Ball, NeonSign "ABILITIES" | 18 |
| **4B** Upgrade booth / Shop | Kit stands | Kit | **Reuse** (Gold / Pink) | Kit |
| **4B** Hype Meter | `buildHypeMeter` | 4 × 60 × 4 | `Backboard` tube, Neon fill, label | 6 |
| **4B** Cloud deck | `buildCloudDeck` | ring 150-400 out, y ≈ 140 | 22 low-poly clusters of 3 Blocks/Wedges | 66 |
| **4B** Moon / planets | `buildMoon`, `buildPlanet(seed)` | 60 Ø / 30 Ø | Ball + 5 crater Balls; Ball + flat ring Cylinder | 6 / 2 ×2 |
| **4B** Star field | `buildStars` | dome 300-500 out | 60 small Neon Balls | 60 |
| **4B** Crown halo | `buildHalo` | 40 Ø | 16 Neon Gold Blocks | 16 |
| Ticket fountain | `buildTicketFountain` | on the crown | 1 part + emitters | 2 |
| Scenery | `buildTree`, `buildHill`, `buildCloud`, `buildLamp` | as before | trees ×20, hills ×6, low clouds ×6, lamps ×10 | 80 + 36 + 24 + 30 |
| **4B** Slide (restored, owner note 2026-12-09) | `buildSlide` | 12 W trough, top deck → ground, ends by the Pile | east side, **outside** the east stairs' lanes (x 89..101) so it never crosses a flight: straight Pink Block chute segments with low Wedge lips, a short level entry spur at every deck's east end, and the ground run-out to an orange catch pad ~12 studs from the Pile. Same "no crossing" render check as the stairs | ~120 |
| **4B** Robux pass stand | `buildPassStand` (world-builder) | 16 × 10 × 8 | lobby, beside the Shop: `Cabinet` counter, `Gold` Neon top trim, Wedge awning in alternating `Pink`/`Gold`, 3 display pedestals (Speed Coil, Jump Coil, a mini carpet built by the same builders at 0.5 scale) and a NeonSign "PASSES" with a Gold ticket glyph. Prompt `KitAction = "Passes"` opens the ui-engineer's pass panel | 30 |
| **4B** Speed Coil (held tool) | `buildSpeedCoil` (world-builder model, tool wiring by the gameplay-engineer) | 1.2 × 2.6 × 1.2 | Handle: `Cabinet` Cylinder grip; the coil = 6 stacked thin Neon Cylinder rings (Ø1.2 × 0.18) in `Stairs` orange with 0.25 gaps, a `Gold` Ball cap. Equipped: orange Trail on the feet. Iconic silhouette = the stacked rings | 9 |
| **4B** Jump Coil (held tool) | `buildJumpCoil` | 1.2 × 2.6 × 1.2 | the same model in `Mint` with a `Flash` white Ball cap; on jump a Mint ring puff (one emitter burst) | 9 |
| **4B** Flying Carpet (rideable) | `buildCarpet` (world-builder model, ride logic by the gameplay-engineer) | 6 W × 0.4 × 9 L | low-poly: a `Pink` Block body, a `Violet` inner Block, a `Gold` centre Block, a 0.3-stud `Gold` Neon trim edge (4 Blocks), 4 Gold Ball tassels on the corners, a gentle bob (±0.3, 1.5 s) and a short white sparkle Trail at the back | 14 |
| Product icons (ui-engineer shows them) | `store/products/<id>.png` | 512 × 512 | passes `pass_x2tickets`, `pass_x2balls`, `pass_speedcoil`, `pass_jumpcoil`, `pass_carpet`, `pass_autopour`, `pass_vip`; products `dp_handful`, `dp_bucket`, `dp_crate`, `dp_vault`, `dp_serverfever` (GDD rev 7 §16): one style (dark `Backboard` tile, sunburst in the item colour, thick colour frame, white-stroke caps) | — |

### Stair form (owner note: "broken up" above the first floor; render `reviews/renders/stairs.png`)
One continuous, readable form, identical and mirrored on both sides (east = west with x negated):
- **Floor 1 stays as it is:** the single straight run from the plaza to the Low deck, in the **outer lane**, running
  north toward the machine. It's the owner's favourite: never change its angle or width.
- **Above Low, one module per floor gap, stacked:** flight A rises half the gap in the **inner lane** (x −77..−67), running
  south from the deck landing to a **turn landing**; flight B rises the other half in the **outer lane** (x −87..−77),
  running north to the next **deck landing**. Every module has the same footprint, so floor k+1's flights sit directly
  above floor k's, ≥ 12 studs higher. Flights never cross, never overlap a landing, and never change direction mid-flight.
- Same tread everywhere: 1.5 rise × 3 run, 10 wide. A flight's step count = its rise / 1.5 (round; the top step absorbs
  the remainder). No winders, no spirals, no diagonal flights.
- **Deck landing** (20 W × 12 D, at deck height, against the tower, a 7-stud bridge to the deck end at x ±60): colour
  `StairsLanding`, a 1-stud Neon edge in the floor's gem colour, the floor-unlock banner on its tower side. **Turn
  landing** (20 W × 10 D at the south end of the module): plain `StairsLanding`.
- Supports: one violet `Cabinet` post under each turn landing's outer corners only, nothing under the flights.
- Side view (from the west) reads as one clean zig-zag ribbon climbing the tower, with a wide, flat step-off at every floor.
- **Render check (world-builder, then the art-director):** after each build, render
  `--shot stairsW:-260,140,-40:-77,140,-40:1600x900` (side) and `--shot stairsSW:-200,60,60:-77,100,-50:1600x900`
  (3/4 from the plaza). Pass = every flight one unbroken diagonal, no two flights overlapping except where they meet a
  landing, every deck landing level with its deck, and the east side matches (mirror the shots).

**Part budget (static world):** about **1,800** (with the slide and pass stand) parts (machine and pegs ~420, stairs 480, rings/decks/bands/banners ~300,
plaza Kit ~200, stations and stands ~120, backdrop and scenery ~330). That leaves > 4,000 under the 6,000 cap.
Dynamic parts are **client-only and pooled**: rendered falling balls capped at 300 per client (the rest are skipped
visually, never in payout), carry stacks ≤ 7 parts per player. Only the stairs are big; if a cut is ever needed, merge each
flight's treads into one Wedge ramp + 3 stripe Blocks (≈ 120 per side).
**Reuse:** Kit `World.Lobby`, `NeonSign`, `Util`; from 001 `World/Sky.luau`, `UI/LightingFx.luau` (now the height-band
tweener), `Models/Scenery`.

## Layout notes (for the world-builder)
- **Machine at the north**, playfield facing south (board plane z −60, playfield x −55..55). **Spawn at about
  (0, 3, 70)** facing it: the bottom board, bins and the first floor stripes fill the opening view; tilt up to see the tower.
- **The loop:** Ball Pile front-left at (−40, 0, −35) → **either stairs** (west x −87..−67 or east x 67..87, mirrored,
  orange treads, the stair form above) → a deck landing and bridge onto any unlocked deck → ride the Drop Rail and pour → **teleport back to the Pile** after the
  drop (or take the restored east **slide** down; it runs outside the east stairs and never crosses them). Nothing
  blocks the stairs; each deck's banner faces the stairs at its entry.
- Colour leads the eye: orange = the way up, gem colours = which floor and which ring, gold = value. Gold is only ever on value.
- **Gym zone (west plaza, around (−70, 0, −10)):** a 2×2 cluster each of treadmills, gym stations and jump pads in three
  short rows, colour-coded orange / pink / mint, with a NeonSign "GYM" facing spawn. Spaced 8 apart so AFK players
  never overlap. Upgrade booth, Shop, **Abilities stand** and the **Robux pass stand** on the east-front plaza in a row facing south-west.
- **Backdrop:** trees and lamps ring the plaza; blue hills beyond; the cloud deck, moon, planets and stars sit around
  and above the tower (keep the strip in front of the board, x −70..70, clear of backdrop so the Fall Cam never hits them).
- Keep a clear strip from z −38 to 0 in front of the bins (apart from the Pile): it's the viewing area.
