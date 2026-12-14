# Style guide: Don't Shoot the Pigeons! (v3, redesign 2026-12-14)

Art Style (roll): snowy holiday, worn as **set dressing** on a bright cartoony army base. v3 field: a **Start nest** and a
**Goal nest** (glowing magenta domes) at each end, cover to weave through in between, and **the turret dome on a tower
in the centre**. Read from the air first: Start, Goal, Turret and the incoming snowball must be readable in under 2 s
from anywhere. Snow is the clean white "paper" the colours sit on. Mirrored in `src/shared/Theme.luau` (owner:
art-director). The vault, keycards, Golden Loaf (except as an M2 cosmetic) and SGT. SNOWCONE NPC are gone.

## Mood words (3)
**Cheeky, crisp, toy-army.** A clear blue winter afternoon, chunky plastic-toy army hardware, comedy faces (the turret's
default skin is a snowman face with a carrot nose and a beret), plump plain pigeons (no helmet by default; owner
2026-12-14), never grim or realistic-military. Hits poof into feathers.

## Palette (8 core tokens, each with ONE job)
| Token | RGB | Job |
|-------|-----|-----|
| PigeonSlate | 124, 138, 170 | the pigeons' feathers (default skin). Blue-grey so it reads against white snow AND blue sky |
| BrainMagenta | 236, 64, 196 | **the pigeon team / safety.** Both nest domes and their rims, the gate, the pigeons' name tags and UI, the default pigeon wing-tip Trail. Never on the turret, its upgrades or scenery |
| LaserRed | 255, 44, 56 | **THREAT only.** Snowball trails, the turret's crosshair and cooldown ring, aim line, the turret's eyes when firing, the PIGEON SWEEP alarm and timer at <= 10 s, the turret's side of the UI. Never on scenery (no red barns, no red bulbs) |
| LoafGold | 255, 198, 40 | **reward / win.** Crumbs, the Goal nest's "GOAL" sign and finish ring, round survived, results, rewards |
| KeyCyan | 70, 224, 255 | **pigeon MOVES.** The DASH feather streak and speed lines, the DASH and ability buttons' rims and cooldown wipes, Feather Shield bubbles, the "this way" chevrons to the Goal |
| ArmyOlive | 104, 124, 72 | military hardware: the turret dome and tower, hangars, crates, bunkers, the water tower tank |
| SteelSlate | 62, 74, 96 | the heavy dark masses: the tower shaft, concrete walls, runway and pads, the turret visor |
| Snow | 232, 240, 252 | ground, roofs, drifts. Slightly blue-white so pure-white snowballs and splats still pop |

Support (scenery and character details only): OliveDark 74, 90, 52 / SnowShade 196, 212, 236 / PineGreen 46, 98, 76 /
Bark 108, 76, 52 / Straw 214, 178, 112 (nest weave) / Coal 34, 36, 44 / Carrot 255, 132, 36 (the snowman skin's nose
only) / BeretMaroon 120, 40, 64 / NeckTeal 40, 170, 150 + NeckPurple 130, 80, 190 (neck sheen) / EyeOrange 255, 150, 40 /
BeakCream 236, 222, 196 / FootPink 236, 140, 150 / Ink 22, 26, 48 (UI stroke) / SplatWhite 252, 252, 244 (snowballs, poop).
Holiday bulbs: **only** KeyCyan, LoafGold, BrainMagenta, BulbGreen 90, 220, 130.

### Rarity colours (cards and upgrades; never used for anything else)
Chosen so none collides with a colour job: no magenta (team), no red (threat), no gold (reward), no cyan (moves).
| Rarity | Colour | RGB | Card treatment |
|--------|--------|-----|----------------|
| Common | Frost | 176, 190, 214 | flat frame, no glow |
| Rare | Sky Blue | 52, 120, 255 | frame + soft outer glow (hue 220°, clearly bluer than KeyCyan 191°) |
| Epic | Violet | 146, 76, 255 | frame + glow + slow shine sweep |
| Legendary | Ember | 255, 116, 20 | frame with a UIGradient Ember -> 255, 214, 96, shine sweep + 8 sparkles + a 2-s rays burst on flip |
Rule: the rarity colour is the **frame, ribbon and glow** only; the card face stays navy so icons and text read.
Pigeon cards and turret upgrades use the same rarity frames; the **side** is told by the header strip (BrainMagenta =
pigeon card, LaserRed = turret upgrade) and the icon background.

**Hue balance rule:** blue sky + white ground + olive/slate hardware + small saturated accents. If a render looks grey,
raise ColorCorrection saturation before adding colours. No grey default parts.

## Materials (5 + Neon)
| Material | Use |
|----------|-----|
| SmoothPlastic | default: hardware, characters' fallbacks, signs (toy look) |
| ForceField | nest domes, the Start gate, shield bubbles only (see-through shimmer) |
| Snow | ground and roof caps only (large flat parts) |
| Metal | tower collar, fences, water tower legs |
| Concrete | runway, pads, bunker shells, the tower base |
| **Neon (accents only)** | nest dome rims and gate, finish ring, snowball trail tips, bulbs, chevrons. Neon < 3 % of world volume; never a whole wall |
No Glass anywhere (Roblox hides semi-transparent parts behind it). **Nest domes** are BrainMagenta
**ForceField** material at Transparency 0.35 (animated shimmer, see-through, no Glass sorting issue) over a Neon rim.

## Lighting and atmosphere (Theme.Lighting.Base; crisp winter afternoon)
| Setting | Value |
|---------|-------|
| Lighting | Technology Future, ClockTime 14.2, GeographicLatitude 35, Brightness 2.6, Ambient 112, 122, 150, OutdoorAmbient 150, 164, 198, EnvironmentDiffuseScale 0.6, EnvironmentSpecularScale 0.4, GlobalShadows true, ShadowSoftness 0.35, ExposureCompensation -0.15, FogEnd 100000 |
| Atmosphere | Density 0.24, Offset 0.1, Color 206, 224, 248, Decay 120, 150, 204, Glare 0, Haze 0.6 |
| ColorCorrection | Brightness 0, Contrast 0.12, Saturation 0.18, TintColor 248, 250, 255 |
| Bloom | Intensity 0.6, Size 24, Threshold 1.35 (only Neon blooms) |
| SunRays | Intensity 0.05, Spread 0.4 |
| Snowfall | client ParticleEmitter 40 studs above the camera: Rate 35, Size 0.15-0.35, Speed 6-10. OFF in the turret view |
Presets layered over Base (partial; tween seconds in `Tween`):
- **Draft** (draft + reveal): Saturation 0.08, Contrast 0.06, Blur 10 (world behind the cards, calm).
- **Crossing**: back to Base in 0.4 s.
- **Sweep** (PIGEON SWEEP, last 10 s): Tint 255, 222, 222 pulsing 1 Hz. Cheeky, not scary.
- **Results**: Saturation 0.1, Contrast 0.08.

## Shapes and silhouette rules
1. **Chunky and toy-like.** Minimum detail thickness 0.6 studs; bevels faked with a darker 0.3-stud trim band.
2. **Three silhouettes own the skyline:** Start nest = low magenta dome (south), Goal nest = magenta dome with a gold
   "GOAL" arch (north), Turret = a tall thin tower with a ball on top (lollipop) in the centre. Cover is <= 26 studs tall
   so the turret (dome centre y 40) always looks over it, and pigeons hide by flying **low behind** cover.
3. **The snowball reads at any range:** white Ball Ø1.6 + a LaserRed Trail; incoming = red. It is the only fast red
   thing on screen.
4. **Characters face the action.** The turret dome looks at its aim; pigeons' heads lead their velocity.
5. **Cover is boxy and readable**: hangars, water tower, radar dish, crate stacks, bunkers, snowy pines = line-of-sight
   breakers. Gaps between cover >= 18 studs (pigeon wingspan 7.2).
6. **Comedy over threat** in faces: googly eyes, round shapes. Threat is told by colour (LaserRed), not by spikes.

## UI look
| Token | Value |
|-------|-------|
| Fonts | Titles and stamps: FredokaOne ("POOF!", "ROUND 4", card names); callouts: Bangers ("TURRET GOT: PIERCING SHOT", "PIGEON SWEEP!"); body: GothamBold |
| Panels | PanelNavy 28, 36, 72 at 0.1 transparency, corner radius 14, UIStroke 3 Ink; padding 12 |
| Text | White with a 2-px Ink stroke; dim text 196, 208, 236 |
| Buttons | min 56 px on touch (>= 44 rule), bottom-right cluster: **FLAP** 128 px round (white, BrainMagenta stroke); **DASH** 104 px round left of FLAP (white face, KeyCyan stroke 4, a feather-arrow icon, radial Ink cooldown wipe 3 s, a charge pip per Dash+ charge); up to **3 ability buttons** 80 px in an arc above FLAP (KeyCyan stroke, card icon, uses left as a badge); passives = 36 px chips in a row above the arc. Turret: **FIRE** 128 px LaserRed (phone), a crosshair with a LaserRed cooldown ring that fills over the reload |
| Stamps | rotate -6°, scale-pop 0.6 -> 1.15 -> 1 in 0.25 s, hold 0.8 s |

### Card-draft screen (10 s, both sides at once)
- World dims (Draft lighting). Title "ROUND 3: PICK A CARD" (FredokaOne 44) with a 10-s bar under it (white; LaserRed at <= 3 s).
- 3 cards (4 for a 10+ server turret) centred: **220 x 300 px** desktop, **150 x 210 px** phone (still >= 44 rule), gap 24.
  Card = navy face, rarity frame 6 px + ribbon with the rarity name at the top, side header strip (magenta/red),
  a 96 px icon disc, the name (FredokaOne 26), one-line effect (GothamBold 18), "x2" stack badge if you own it.
- Deal: cards fly in face-down 0.08 s apart, flip at 0.3 s (Legendary: 0.3 s pause + rays). Hover/tap = lift 8 px + scale 1.05.
  Pick = the card stamps to centre, others fall away; "WAITING FOR OTHERS 4/6" chips.
- Owned cards: a row of 36 px chips at the bottom (the pigeon's or turret's build).
- Auto-pick on timeout = the leftmost card, with a "AUTO-PICKED" tag.

### Reveal banner (3 s)
Full-width ribbon across the upper third, LaserRed (turret upgrade) background with a white snowflake-and-crosshair
icon, Bangers 56 "TURRET GOT: PIERCING SHOT" + the upgrade's rarity frame around the icon, a one-line counter tip in
GothamBold 22 ("Tip: spread out"). Slides in 0.25 s, holds, slides out. The turret player sees the flock's picks as a
row of chips ("FLOCK GOT: 2x Invisibility, Speed Feathers ...").

### HUD in the crossing
Top centre: round chip "ROUND 4/10" + the 30-s timer (white; LaserRed + pulse at <= 10 s) + flock count
"6 left" with magenta pigeon icons. Recap card (4 s): "6 CROSSED, 2 POOFED" with Crumbs earned in LoafGold.

## DASH VFX (base pigeon ability, 0.3 s burst)
- **Feather streak:** 2 Trails on the wing tips switch from the 0.3-s magenta glide trail to a KeyCyan -> white
  Trail, Lifetime 0.35, WidthScale 1 -> 0, LightEmission 0.6, for the dash + 0.15 s.
- **Feather burst:** 6 feather particles (white/PigeonSlate) shed backwards at the start.
- **Speed lines:** a client ScreenGui of 14 white lines (2 px x 80-200 px, Transparency 0.3) radiating from the screen
  edges toward centre, 0.25 s, only for the dashing player. FOV kick +8 over 0.08 s, back over 0.3 s; camera kick 0.4 stud.
- **Wing tuck pose** (Dash in Poses) + a whoosh sound (audio).
- Others see the streak and burst only. Dash ready = a single KeyCyan ring pulse on the button.

## Mesh vs part-built (decisions, unchanged pipeline)
- **Mesh** for the 2 hero subjects: the **Pigeon** and the **Turret** (default skin = snowman face). IDs in
  `src/shared/MeshIds.luau` (Pigeon, Snowcone = the turret mesh). Everything else is part-built.
- One GLB per model, one node per posable piece, Roblox frame (+Y up, facing -Z, studs), base-colour PNG only,
  <= 10k tris per node. Code anchors/welds, RenderFidelity Automatic, CollisionFidelity Box, CanCollide false on
  visual nodes (gameplay uses hitbox parts). Every mesh has a finished part-built fallback with the same node names.
- **Pigeon: no helmet by default** (owner). The current Head mesh has the helmet baked in: it must be regenerated
  without `helmet()` and the AntennaBulb code part removed; the helmet becomes a separate M2 cosmetic accessory node.
  Recolourable skins: feather Color shows through texture alpha (M2 skins = a Color).
- Generators: `assets/<model>/build.py` (reusing 003's meshkit/sdf by import path). Posing from code (003 BossRig).

## Model list (for the world-builder; ★ = CORE M1)
Pivot: local origin at the **base centre (y = 0), facing -Z**, unless noted.
| Model | Function name | Size (studs) | Description (primitives) | Budget | Reuse |
|-------|---------------|--------------|--------------------------|--------|-------|
| ★ Pigeon (hero, mesh) | `Models.Pigeon.build(skin?)` | body 2.6 W x 3.0 H x 4.4 L; wingspan 7.2 | Nodes `Body`, `Head` (big round head, googly eyes with EyeOrange rims, cream cere, neck sheen; **no helmet**), `WingL`/`WingR` (shoulder pivots), `Tail`. Plus 2 wing-tip Attachments for the trails | 6.5k tris | existing mesh, Head regen (above) |
| ★ Pigeon fallback | `Models.Pigeon.fallback(skin?)` | same | Body Ball, chest Ball, Head Ball 2.0, beak Wedge, eyes 2 Balls + 2 pupils, neck band Cylinder (NeckTeal), wings 2 flattened Balls, tail Wedge, feet 2 Blocks | <= 18 parts | 001 primitive style |
| ★ Turret (hero, mesh), skin "Snowman" | `Models.Turret.build(skin?)` | dome Ø12; 14 W x 14 H x 18 L | Nodes `Ring` (static collar), `Dome` (yaw: ArmyOlive helmet-dome over the **snowman face**: white faceplate, coal eyes in a SteelSlate visor band, coal grin), `Nose` (carrot), `Beret` (maroon, gold star), `Mount` (pitch), `Barrels` (one fat snowball cannon look; spins on fire). Eyes = 2 Neon Balls Ø1.2: Coal idle, LaserRed for 0.3 s on each shot | 15.8k tris + 2 parts | existing Snowcone mesh, renamed skin |
| ★ Turret fallback | `Models.Turret.fallback()` | same | dome Ball + Block cut, faceplate Cylinder, visor Block, eyes 2 Balls, nose Cylinder, grin 5 Balls, beret squashed Ball + badge, yoke 2 Blocks, barrel Cylinder + muzzle ring, collar Cylinder | <= 30 parts | new |
| ★ Turret Tower | `Models.Tower.build()` | 18 x 34 H x 18 | Concrete base Block 18x4x18, SteelSlate shaft Cylinder Ø10, 4 ArmyOlive buttress Wedges, OliveDark platform Cylinder Ø16 at y 34, SnowShade cap ring, 8 bulbs. Dome centre at y 40 | <= 22 parts | was the 004 v2 tower (shorter) |
| ★ Snowball + trail | `Fx.snowball()` | Ø1.6 | SplatWhite Ball, LaserRed->white Trail 0.4 s, Width 1.2; hit = a white puff Ball 0->5 in 0.2 s | 1 part | new |
| ★ Turret aim line (turret player only) | `Fx.aimLine()` | Beam | LaserRed Beam Width 0.15, Transparency 0.5, from the muzzle 120 studs; pigeons don't see it | 1 beam | new |
| ★ Nest dome (Start/Goal) | `Models.Nest.build(kind)` | dome Ø44 (r 22) x 18 H | squashed Ball 44 x 36 x 44 centred at y 0 (ground hides the lower half), BrainMagenta ForceField 0.35, CanCollide false; Neon rim Cylinder ring Ø44 x 1.2; a Straw nest bowl inside (Cylinder Ø16 + 10 twig Wedges in a ring + 2 egg Balls); kind "Start": white "START" sign + the **gate** (a BrainMagenta ForceField wall with a Neon top bar across the open side, drops into the ground at Countdown 0); kind "Goal": a LoafGold arch (3 Blocks) with "GOAL" SurfaceGui + a LoafGold Neon finish ring on the floor | <= 28 parts | new (silo nest twig ring idea) |
| ★ Field ground | `Models.Ground.build()` | 260 x 580 | 4 big Snow slabs, a SteelSlate runway down the centreline, 2 Concrete pads under the nests, SnowShade drift Wedges along the edges | <= 16 parts | new |
| ★ Perimeter fence | `Models.Fence.segment(len)` | 40 L x 10 H | 2 OliveDark posts, 2 Metal rails, SteelSlate 0.4-transparency mesh Block, 4 bulbs. Visible boundary; the ceiling (y 110) is shown by a faint snow-cloud layer | <= 8 per segment | new |
| ★ Hangar (cover) | `Models.Cover.hangar()` | 44 W x 22 H x 32 D | half-Cylinder ArmyOlive roof, SteelSlate end walls, door Block, Snow cap, stencil number SurfaceGui | <= 12 | new |
| ★ Water tower (cover) | `Models.Cover.waterTower()` | 14 W x 26 H | 4 leg Cylinders, 2 brace Blocks, ArmyOlive tank Cylinder, Ball-half roof, Snow cap | <= 12 | new |
| ★ Radar dish (cover) | `Models.Cover.radar()` | 20 W x 24 H | SteelSlate base, yoke, tilted dish (flattened Ball + Cylinder rim) rotating 10°/s, white feed horn | <= 10 | new |
| ★ Crates / bunker | `Models.Cover.crates(seed)` / `bunker()` | 8-16 / 18 x 8 x 10 | ArmyOlive crates, OliveDark bands, Snow lids; bunker Concrete Block + sandbag Ball row | <= 8 / <= 10 | new |
| ★ Snowy pine | `Models.Scenery.pine(h)` | Ø8 x 14-24 | Bark trunk, 3 PineGreen tiers, Snow caps; 1 in 4 with 4 bulbs | <= 7 | adapt 002 Scenery trees |
| ★ Lobby | `Lib.Kit.World.Lobby.Build` + `Models.Lobby.board()` | kit lobby, raised 30 studs behind the Start nest, facing -Z | Kit lobby themed; a big SurfaceGui board "NEXT TURRET: <name>" / "Waiting for 1 more player..." in LaserRed/White; the balcony frames Start, Turret and Goal in one view | kit ~230 + <= 8 | Kit.World.Lobby, NeonSign |
| ★ Feather poof FX | `Fx.poof(pos, color)` | radius 6 | 24 feather particles (PigeonSlate + white) + white puff Ball 0->4 in 0.3 s + "POOF!" stamp | 1 part, 1 emitter | 003 Fx pattern |
| ★ DASH FX | `Fx.dash(pigeon)` | see DASH VFX | wing-tip Trails, feather burst emitter, client speed lines + FOV kick | 2 trails, 1 emitter | new |
| ★ Glide trail | in `Models.Pigeon` | wing tips | BrainMagenta Trail Transparency 0.6, Lifetime 0.3 (team read from the turret's view) | 2 trails | new |
| ★ Shield bubble (Feather Shield) | `Fx.shield(pigeon)` | Ø6 | KeyCyan ForceField Ball 0.5 transparency; pops into 8 white feathers on a hit | 1 part | new |
| ★ Poop splat (Poop Bomb) | `Fx.poopDrop(pos)` + turret window splat | Ø0.8 / screen | SplatWhite Ball falling with a white Trail; the turret player gets a SplatWhite ScreenGui blob (3-5 ovals) for 1.5 s + "SPLAT!" | 1 part | new |
| ★ Card art (UI) | `Ui.CardIcon(id)` | 96 px | each card's icon drawn in UI frames (no images needed): e.g. Speed Feathers = 3 KeyCyan chevrons; fall back to a big emoji-free letter glyph in FredokaOne | UI | new |
| M2 Decoy pigeon | `Models.Pigeon.fallback()` at 0.6 alpha | as pigeon | reuses the fallback, no trail glow | 18 | above |
| M2 Smoke cloud | `Fx.smoke(pos, r)` | Ø24 | 6 big SnowShade Balls, 0.2 transparency, slow swell; Radar Ping outlines pigeons inside with LaserRed Highlight 0.5 s | <= 8 | new |
| M2 Invisibility | in code | | pigeon parts Transparency 0.85 + a faint KeyCyan Highlight seen only by its owner | 0 | new |
| M2 Net shot / Freeze field | `Fx.net()` / `Fx.freeze()` | Ø6 / Ø30 | net = white Cylinder ring + 4 rope Blocks; freeze = SnowShade ForceField floor disc around the tower | <= 6 / 1 | new |
| M2 Ghost pigeon | in code | as pigeon | pigeon at Transparency 0.6, white, no trail, a halo Cylinder | +1 | new |
| M2 Hazards | `Models.Hazard.searchlight()`, wind flags | 6 x 14 | searchlight = SteelSlate Cylinder + yellow-white Beam cone sweeping (white, not red: it reveals, the turret shoots); wind = flag poles with SnowShade streak particles | <= 6 each | new |
| M2 Cosmetics | `Models.Cosmetics.*` | | pigeon **mind-control helmet** (Chrome half-Ball cap, 2 coils, antenna + BrainMagenta bulb; the old Head helmet as its own node), feather skins (Color), trails (colour from the bulb set), poof effects, Golden Loaf hat; turret skins (Snowman default, Gingerbread, Robo, Penguin) and snowball skins | <= 12 each | old helmet build |
| M2 Shop booth, boards, podium | Kit `Booth`, `BoardWall`, `Podium` | kit | kit pieces themed | kit | Kit |

**Part total estimate (M1):** lobby ~240 + 2 nests ~56 + tower + turret ~55 + cover ~220 + 30 pines ~210 + fences
~15 x 8 ~120 + ground ~16 = **~920 parts**, far under 6,000.

## Poses (code-driven; degrees, pitch + = up)
| Pose | Pigeon joints |
|------|---------------|
| Glide | WingL/R roll ±8° dihedral, Tail spread, Head pitch = velocity pitch x 0.5 |
| Flap (Jump held) | wings roll +55 -> -35 at 4 Hz, Body bob 0.3, Tail pitch -10 |
| Dash | wings tucked: yaw 70, roll -20; Head pitch -10; Tail closed; 0.3 s, then back to Glide over 0.15 s |
| Dive | wings yaw 55, roll 20; Tail closed |
| Nest idle | wings folded (roll -30, yaw 80), head bob 2 Hz |
| Turret | Dome yaw follows the aim (max 180°/s for a human), Mount pitch -10..+70, Barrels kick back 0.4 stud + spin 90° per shot, Beret wobble ±4°, Nose wiggle on a poof |

## Layout notes (for the world-builder; numbers from GDD v3, which win)
Field 260 (X) x 580 (Z), ground y 0, ceiling y 110. Centreline runs Start (south, +Z) -> Goal (north, -Z).
- **Start nest** dome r 22 at (0, 0, 260), open side facing -Z with the gate. **Goal nest** r 22 at (0, 0, -260),
  open side facing +Z. Crossing 12-15 s at flight speed.
- **Turret tower** at (0, 0, 0), dome centre y 40: ~240 studs from each dome edge, so a snowball (150 studs/s) needs
  ~1.6 s at the ends (easy to dodge) and gets fast near the tower.
- **Open zone r 40 around the tower:** no cover inside it (the danger ring every lane must cross). Mark its edge with
  a SnowShade drift ring so pigeons see where cover ends.
- **Lobby** at (0, 30, 350) behind the Start nest, facing -Z: spawn view frames Start (front), Turret (middle) and the
  Goal's gold arch (back) in one shot.
- **Lanes and cover:** 3 lanes: centre runway (x 0, fast, exposed), flanks (x ±80). Along each lane, one cover piece
  every **60-100 studs** (all <= 26 tall), staggered between lanes so no straight sightline runs through: e.g. crates
  and bunkers at z ±190, hangars at (±80, 0, ±120), water tower (-80, 0, 60), radar (80, 0, -60), crate stacks on the
  runway edge (±20, 0, ±150) under 8 tall. Mirror left/right but not identically so routes differ. Pines only on the
  outer edges (|x| > 105). Gaps >= 18 studs.
- **Colour leads the eye:** magenta domes at both ends (safety), LoafGold arch on the Goal only (where to finish),
  LaserRed only on the turret and its shots (danger in the middle), KeyCyan chevrons on the ground every 60 studs
  along the runway pointing to the Goal.
- **Sightlines:** nothing on the centreline taller than 8 studs, so Start, Turret and Goal always see each other; the
  Goal arch top (y 30) is visible over every cover piece from the Start.
- Far backdrop (no collision): low snowy hills (SnowShade Wedges) and pine clumps under 40 tall.
