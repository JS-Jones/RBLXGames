# Style guide: Don't Shoot the Pigeons! (v3, redesign 2026-12-14)

Owner (2026-12-14): **no snowy theme.** The look is a **bright, sunny cartoon military base**: green grass, sand and
concrete tarmac, olive drab and steel hardware, a deep blue sky. The field: a **Start nest** and a **Goal nest**
(glowing magenta domes) at each end, cover to weave through in between, and **the turret (a real-looking military
sentry/AA unit) on a tower in the centre**. Read from the air first: Start, Goal, Turret and the incoming shot must be
readable in under 2 s from anywhere. Mirrored in `src/shared/Theme.luau` (owner: art-director). The vault, keycards,
loaf, the snowman face and all snow/holiday dressing are gone.

## Mood words (3)
**Sunny, cheeky, toy-army.** A bright summer afternoon on a chunky plastic-toy army base. The hardware looks like a real
(but rounded, chunky) military kit; the comedy comes from the plump plain pigeons (no helmet by default) and the poofs
of feathers, never from gore or grim realism.

## Palette (8 core tokens, each with ONE job)
| Token | RGB | Job |
|-------|-----|-----|
| PigeonSlate | 104, 116, 150 | the pigeons' feathers (default skin). Darkened so it reads against bright grass AND blue sky |
| BrainMagenta | 236, 64, 196 | **the pigeon team / safety.** Both nest domes and rims, the gate, pigeon name tags and UI, the default wing-tip glide Trail. Never on the turret, its upgrades or scenery |
| LaserRed | 255, 44, 56 | **THREAT only.** The turret's **status light / sight** (lit = shot ready, dark while reloading), shot trails, crosshair and cooldown ring, aim line, the PIGEON SWEEP alarm and timer at <= 10 s, the turret's side of the UI. Never on scenery (no red roofs, no red barrels, no red signs) |
| LoafGold | 255, 198, 40 | **reward / win.** Crumbs, the Goal nest's "GOAL" arch and finish ring, round survived, results |
| KeyCyan | 70, 224, 255 | **pigeon MOVES.** DASH streak and speed lines, DASH and ability buttons, Feather Shield bubbles, the "this way" chevrons to the Goal |
| ArmyOlive | 96, 112, 60 | military hardware: the turret housing, tower buttresses, hangars, crates, jeeps, the water tower tank |
| SteelSlate | 70, 80, 96 | steel and heavy masses: the turret barrels and mount, tower shaft, hangar end walls, radar base, fences |
| Grass | 118, 192, 78 | the ground. A bright yellow-green, lighter than the olive hardware so every prop stands out |

Support (scenery and character details only): OliveDark 66, 80, 40 (trim, tyres' rims, stencils) / Tarmac 196, 186,
160 (runway, pads, paths: warm sand-concrete) / Sand 226, 204, 150 (sandbags, dirt patches) / LeafGreen 52, 128, 60
(tree crowns, darker than Grass) / Bark 108, 76, 52 / Straw 214, 178, 112 (nest weave) / Coal 34, 36, 44 (tyres, gun
ports) / Stencil 240, 236, 220 (white stencil numbers, stars, runway stripes) / NeckTeal 40, 170, 150 + NeckPurple
130, 80, 190 / EyeOrange 255, 150, 40 / BeakCream 236, 222, 196 / FootPink 236, 140, 150 / Ink 22, 26, 48 (UI stroke) /
SplatWhite 252, 252, 244 (poop) / Smoke 222, 226, 232.

### Rarity colours (cards and upgrades; never used for anything else)
Chosen so none collides with a colour job: no magenta (team), no red (threat), no gold (reward), no cyan (moves).
| Rarity | Colour | RGB | Card treatment |
|--------|--------|-----|----------------|
| Common | Frost | 176, 190, 214 | flat frame, no glow |
| Rare | Sky Blue | 52, 120, 255 | frame + soft outer glow (hue 220°, clearly bluer than KeyCyan 191°) |
| Epic | Violet | 146, 76, 255 | frame + glow + slow shine sweep |
| Legendary | Ember | 255, 116, 20 | frame with a UIGradient Ember -> 255, 214, 96, shine sweep + 8 sparkles + a 2-s rays burst on flip |
Rule: the rarity colour is the **frame, ribbon and glow** only; the card face stays navy so icons and text read.
Pigeon cards and turret upgrades share the rarity frames; the **side** is the header strip (BrainMagenta = pigeon card,
LaserRed = turret upgrade).

**Hue balance rule:** blue sky + green ground + tan tarmac + olive/steel hardware + small saturated accents. Olive must
never sit on olive-coloured ground: every hardware piece stands on tarmac or has a Stencil/Tarmac base so its silhouette
reads. No grey default parts.

## Materials (4 + ForceField + Neon)
| Material | Use |
|----------|-----|
| SmoothPlastic | default: hardware, characters' fallbacks, signs, sandbags (toy look) |
| Grass | the big ground slabs only |
| Concrete | runway, pads, paths, bunker shells, the tower base |
| Metal | the turret barrels and mount, tower shaft, fences, water tower legs, radar dish |
| ForceField | nest domes, the Start gate, shield bubbles only (see-through shimmer) |
| **Neon (accents only)** | the turret's status light, nest rims and gate bar, the finish ring, chevrons, runway edge lights (KeyCyan/LoafGold only). Neon < 3 % of world volume; never a whole wall |
No Glass anywhere (Roblox hides semi-transparent parts behind it). Nest domes are BrainMagenta ForceField at
Transparency 0.35 over a Neon rim.

## Lighting and atmosphere (Theme.Lighting.Base; sunny afternoon)
| Setting | Value |
|---------|-------|
| Lighting | Technology Future, ClockTime 14.5, GeographicLatitude 30, Brightness 3, Ambient 120, 118, 112, OutdoorAmbient 150, 148, 140, EnvironmentDiffuseScale 0.7, EnvironmentSpecularScale 0.4, GlobalShadows true, ShadowSoftness 0.25, ExposureCompensation 0, FogEnd 100000 |
| Atmosphere | Density 0.26, Offset 0.15, Color 199, 222, 255, Decay 106, 140, 200, Glare 0.2, Haze 1.2 (far hills go soft blue; the field stays sharp) |
| ColorCorrection | Brightness 0.02, Contrast 0.1, Saturation 0.2, TintColor 255, 252, 244 (a touch warm) |
| Bloom | Intensity 0.5, Size 24, Threshold 1.3 (only Neon blooms) |
| SunRays | Intensity 0.08, Spread 0.5 |
| Clouds | Terrain.Clouds: Cover 0.5, Density 0.6, Color 255, 255, 255 (puffy summer clouds; no weather particles) |
Presets layered over Base (partial; tween seconds in `Tween`):
- **Draft** (draft + reveal): Saturation 0.08, Contrast 0.06, Blur 10 (world behind the cards, calm).
- **Crossing**: back to Base in 0.4 s.
- **Sweep** (PIGEON SWEEP, last 10 s): Tint 255, 222, 222 pulsing 1 Hz. Cheeky, not scary.
- **Results**: Saturation 0.12, Contrast 0.08.

## Shapes and silhouette rules
1. **Chunky and toy-like.** Minimum detail thickness 0.6 studs; bevels faked with a darker 0.3-stud trim band. The
   hardware is believable military kit (sentry gun, jeeps, hangars) rounded and simplified, like a good toy.
2. **Three silhouettes own the skyline:** Start nest = low magenta dome (south), Goal nest = magenta dome with a gold
   "GOAL" arch (north), Turret = a tall tower with a boxy twin-barrel sentry on top in the centre. Cover is <= 26
   studs tall so the turret (sight at y ~40) looks over it, and pigeons hide by flying **low behind** cover.
3. **The turret's tell:** one LaserRed Neon status light/sight on the housing (and a matching light on the tower):
   **lit = a shot is ready**, dark during the reload, a 0.15 s white flash on firing. Pigeons read the timing from it.
4. **The shot reads at any range:** a bright white round (GDD radius) with a LaserRed Trail; incoming = red. It is the
   only fast red thing on screen.
5. **Characters face the action.** The sentry yaws/pitches to its aim; pigeons' heads lead their velocity.
6. **Cover is boxy and readable**: hangars, sandbag walls, crate stacks, jeeps, radar, water tower, round trees =
   line-of-sight breakers. Gaps between cover >= 18 studs (pigeon wingspan 7.2).
7. **Threat is told by colour (LaserRed), not by spikes**; comedy lives in the pigeons and the poofs.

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

### Card art (draft screen icons; `Ui.CardIcon(id)`, Theme.CardArt)
One family: every icon is a **96 px disc** (IconDisc navy 44, 56, 104, 3 px Ink stroke) holding a **chunky flat
glyph built from UI Frames** (UICorner circles/pills, rotated bars, UIStroke 3 Ink; no images, nothing to moderate),
max 4 shapes, one category colour + white, readable at the 36 px owned-chip size. Stack badge "x2" top-right
(LoafGold pill, Ink text). Rarity stays on the frame only; the glyph never uses rarity colours.
| Side / category | Glyph colour | Motif | Cards (glyph) |
|---|---|---|---|
| Pigeon **Movement** | KeyCyan | arrows and wings | SpeedFeathers 3 chevrons; DashPlus feather-arrow + "+"; BiggerFlap wing + up arrow; GlideMaster flat wing + level line; HeadStart gate bar + arrow; Hover wing + "=" bars; Blink 2 dashed circles + arrow; Adrenaline lightning over a clock pie |
| Pigeon **Defence** | white (KeyCyan ring) | bubbles and feathers | FeatherShield bubble ring + feather; LuckyFeather 4-leaf of 4 circles; Boing spring zig-zag + up arrow; SecondChance egg + curved arrow; MirrorFeathers 2 bars with a bounce arrow |
| Pigeon **Stealth** | Mist 170, 200, 230 | half-transparent shapes | Invisibility dashed pigeon outline (3 circles at 0.5 transparency); QuietWings wing at 0.5 transparency; SmokeCloud 3 grey puffs; CrateDisguise crate with 2 eyes; DecoyPigeon 2 pigeon heads (one hollow); FeatherBomb puff of 5 feathers; SmallerBird big + small circle with an arrow |
| Pigeon **Tricks** | PartyPink 255, 120, 180 + white | silly props | PoopBomb white drop with a pink outline; MindSwap spiral (3 nested rings, rotated); DiscoPigeon mirror ball (circle + 4 white tiles); ShowOff pigeon head + 3 star sparkles; BulletTime hourglass (2 Wedge-shaped Frames) |
| Pigeon **Flock** | BrainMagenta | 2-3 pigeon heads | FlockUp 3 heads + arrow; FlockShield 3 heads in one bubble; Bodyguard big head before a small one; NestEgg egg in a nest bowl |
| Turret **Fire rate** | LaserRed + white | clocks and bullets | FasterReload clock pie with a red wedge; OpeningSalvo gate bar + 2 bullets; HotStreak bullet with a flame tail; Barrage 4 bullets in a fan |
| Turret **Shells** | white shell, LaserRed trail | one big round + trail | BiggerShells big ball + small ball; FasterShot ball + 3 speed lines; SplashShot ball + burst ring; DoubleShot 2 balls in a V; Piercing ball through a ring; Ricochet ball + bent arrow; FlakBurst ball + 8 dots ring; ScatterShot 5 small balls fan; Homing ball + curved arrow; MegaShell huge ball filling the disc |
| Turret **Vision** | SightAmber 255, 176, 60 | crosshairs and eyes | Scope crosshair circle + 4 ticks; RadarPing 3 concentric arcs; TracerRounds dotted line; StickyPaint orange blob; CamoBarrel crosshair with a slash; Bounty gold star in a crosshair (LoafGold allowed: it is a Crumbs reward) |
| Turret **Control** | Stencil white on a Sand/Coal hazard-stripe disc | hazard and zones | ShieldBreaker cracked bubble; NetShot 3 x 3 grid; WindCannon 3 curved lines; EmpPulse lightning bolt; JammerField ring + 3 inward ticks; Lockdown 3 vertical bars |
| Turret **Air support** | ArmyOlive glyph on a Tarmac disc | toy army hardware | SpotterDrone circle + 2 rotor pills; Mortar arc + ball; SentryDrone mini turret (box + barrel); AirStrike plane (pill body + wing bar) + red dashed line |
Fallback for any id without a recipe: the card's first letter in FredokaOne 56, category colour, Ink stroke 3.

### Reveal banner (3 s)
Full-width ribbon across the upper third, LaserRed (turret upgrade) background with a white crosshair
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
- **Mesh** for the 2 hero subjects: the **Pigeon** (owner-approved mesh) and the **Turret**. The turret is being
  redesigned by the world-builder as a military sentry/AA unit (olive drab + steel, LaserRed status light, no
  snowman); its new ID replaces `MeshIds.Snowcone`. Everything else is part-built.
- One GLB per model, one node per posable piece, Roblox frame (+Y up, facing -Z, studs), base-colour PNG only,
  <= 10k tris per node. Code anchors/welds, RenderFidelity Automatic, CollisionFidelity Box, CanCollide false on
  visual nodes (gameplay uses hitbox parts). Every mesh has a finished part-built fallback with the same node names.
- **Pigeon: no helmet by default** (owner). If the Head mesh still has the helmet baked in, regenerate it without
  `helmet()` and drop the AntennaBulb code part; the helmet becomes an M2 cosmetic accessory node. Feather skins:
  Color shows through texture alpha (so the darker PigeonSlate is a token change only).
- Generators: `assets/<model>/build.py` (reusing 003's meshkit/sdf by import path). Posing from code (003 BossRig).

## Model list (for the world-builder; ★ = CORE M1)
Pivot: local origin at the **base centre (y = 0), facing -Z**, unless noted.
| Model | Function name | Size (studs) | Description (primitives) | Budget | Reuse |
|-------|---------------|--------------|--------------------------|--------|-------|
| ★ Pigeon (hero, mesh) | `Models.Pigeon.build(skin?)` | body 2.6 W x 3.0 H x 4.4 L; wingspan 7.2 | Nodes `Body`, `Head` (big round head, googly eyes with EyeOrange rims, cream cere, neck sheen; **no helmet**), `WingL`/`WingR` (shoulder pivots), `Tail`. 2 wing-tip Attachments for the trails | 6.5k tris | existing mesh |
| ★ Pigeon fallback | `Models.Pigeon.fallback(skin?)` | same | Body Ball, chest Ball, Head Ball 2.0, beak Wedge, eyes 2 Balls + 2 pupils, neck band Cylinder (NeckTeal), wings 2 flattened Balls, tail Wedge, feet 2 Blocks | <= 18 parts | 001 primitive style |
| ★ Turret: sentry/AA unit (hero, mesh), skin "Sentry" | `Models.Turret.build(skin?)` | ~12 W x 10 H x 16 L | Nodes `Base` (static steel ring mount), `Housing` (yaw: chunky ArmyOlive armoured box with rounded edges, OliveDark trim bands, white Stencil number and star, a small SteelSlate gunner's sight hood), `Mount` (pitch: steel trunnion yoke), `Barrels` (twin SteelSlate barrels with fat muzzle brakes, recoil 0.4 stud). **Status light** = a part-built Neon Ball Ø1.2 (or a Neon lens Block) on the housing front, LaserRed when ready, Coal while reloading, white 0.15 s flash on fire | <= 20k tris + 1-2 parts | world-builder redesign (replaces the snowman) |
| ★ Turret fallback | `Models.Turret.fallback()` | same | housing Block + 2 trim Blocks + front Wedge, sight hood Block, yoke 2 Blocks, 2 barrel Cylinders + 2 brake Cylinders, ring mount Cylinder, status light Ball, stencil SurfaceGui | <= 16 parts | new |
| ★ Turret Tower | `Models.Tower.build()` | 18 x 34 H x 18 | Concrete base Block 18x4x18, SteelSlate Metal shaft Cylinder Ø10, 4 ArmyOlive buttress Wedges, OliveDark platform Cylinder Ø16 at y 34 with a Stencil hazard-stripe band, a ladder Block, a 2nd LaserRed status light under the platform (mirrors the housing light, visible from below) | <= 18 parts | 004 v2 tower, re-dressed |
| ★ Shot + trail | `Fx.shot()` | radius per GDD | SplatWhite Ball (Neon core Ball half size inside), LaserRed -> white Trail 0.4 s; miss = a dust puff (Tarmac Ball 0->5 in 0.2 s) | 2 parts | new |
| ★ Turret aim line (turret player only) | `Fx.aimLine()` | Beam | LaserRed Beam Width 0.15, Transparency 0.5, 120 studs from the muzzle; pigeons don't see it | 1 beam | new |
| ★ Nest dome (Start/Goal) | `Models.Nest.build(kind)` | dome Ø44 (r 22) x 18 H | squashed Ball 44 x 36 x 44 centred at y 0, BrainMagenta ForceField 0.35, CanCollide false; Neon rim Cylinder ring Ø44 x 1.2; Straw nest bowl inside (Cylinder Ø16 + 10 twig Wedges + 2 egg Balls) on a Tarmac pad; "Start": white "START" sign + the **gate** (BrainMagenta ForceField wall with a Neon top bar across the open side, drops at Countdown 0); "Goal": a LoafGold arch (3 Blocks) with "GOAL" SurfaceGui + a LoafGold Neon finish ring | <= 28 parts | new |
| ★ Field ground | `Models.Ground.build()` | 260 x 580 | 4 big Grass slabs, a Tarmac Concrete runway down the centreline with Stencil dashes, 2 Tarmac pads under the nests, a Tarmac ring (r 40) around the tower = the open zone, a few Sand dirt patches | <= 24 parts | new |
| ★ Perimeter fence | `Models.Fence.segment(len)` | 40 L x 8 H | 2 SteelSlate posts, 2 Metal rails, SteelSlate 0.5-transparency mesh Block, a Stencil "RESTRICTED" sign every 3rd segment. The visible boundary | <= 7 per segment | new |
| ★ Hangar (cover) | `Models.Cover.hangar()` | 44 W x 22 H x 32 D | half-Cylinder ArmyOlive roof, SteelSlate end walls, door Block, OliveDark ribs (2), Stencil number SurfaceGui | <= 12 | new |
| ★ Sandbag wall (cover) | `Models.Cover.sandbags(len)` | 16-24 L x 5 H x 4 | 2 rows of Sand rounded Blocks (merged into 3-4 long Blocks + end Balls) | <= 8 | new |
| ★ Crate stack (cover) | `Models.Cover.crates(seed)` | 8-16 | ArmyOlive crates, OliveDark bands, Stencil star/number on one face | <= 8 | new |
| ★ Jeep (cover) | `Models.Cover.jeep()` | 8 W x 6 H x 13 L | ArmyOlive body Block, hood Wedge, windshield frame (2 thin Blocks), 4 Coal wheel Cylinders, spare wheel, Stencil star on the hood | <= 12 | new |
| ★ Water tower (cover/landmark) | `Models.Cover.waterTower()` | 14 W x 26 H | 4 SteelSlate leg Cylinders, 2 brace Blocks, ArmyOlive tank Cylinder, Ball-half roof, Stencil number band | <= 11 | new |
| ★ Radar dish (cover/landmark) | `Models.Cover.radar()` | 20 W x 24 H | SteelSlate base, yoke, tilted dish (flattened Ball + Cylinder rim, Stencil white) rotating 10°/s, feed horn | <= 10 | new |
| ★ Round tree | `Models.Scenery.tree(h)` | Ø8-12 x 12-20 | Bark trunk Cylinder + 2-3 overlapping LeafGreen Balls (cartoon puff crown) | <= 5 | adapt 002 Scenery trees |
| ★ Lobby | `Lib.Kit.World.Lobby.Build` + `Models.Lobby.board()` | kit lobby, raised 30 studs behind the Start nest, facing -Z | Kit lobby themed as an olive barracks deck (Tarmac floor, ArmyOlive walls); board "NEXT TURRET: <name>" / "Waiting for 1 more player..."; the balcony frames Start, Turret and Goal in one view | kit ~230 + <= 8 | Kit.World.Lobby, NeonSign |
| ★ Feather poof FX | `Fx.poof(pos, color)` | radius 6 | 24 feather particles (PigeonSlate + white) + white puff Ball 0->4 in 0.3 s + "POOF!" stamp | 1 part, 1 emitter | 003 Fx pattern |
| ★ DASH FX | `Fx.dash(pigeon)` | see DASH VFX | wing-tip Trails, feather burst emitter, client speed lines + FOV kick | 2 trails, 1 emitter | new |
| ★ Glide trail | in `Models.Pigeon` | wing tips | BrainMagenta Trail Transparency 0.6, Lifetime 0.3 | 2 trails | new |
| ★ Shield bubble (Feather Shield) | `Fx.shield(pigeon)` | Ø6 | KeyCyan ForceField Ball 0.5; pops into 8 white feathers on a hit | 1 part | new |
| ★ Poop splat (Poop Bomb) | `Fx.poopDrop(pos)` + window splat | Ø0.8 / screen | SplatWhite Ball falling with a white Trail; the turret player gets a SplatWhite ScreenGui blob (3-5 ovals) for 1.5 s + "SPLAT!" | 1 part | new |
| ★ Card art (UI) | `Ui.CardIcon(id)` | 96 px | each icon drawn in UI frames (no images needed): see "Card art" (category colour + glyph per card); fallback a big FredokaOne letter | UI | new |
| M2 Decoy pigeon | `Models.Pigeon.fallback()` | as pigeon | reuses the fallback, no trail | 18 | above |
| M2 Smoke cloud | `Fx.smoke(pos, r)` | GDD radius | 6 big Smoke Balls, 0.2 transparency, slow swell; Radar Ping outlines pigeons inside with a LaserRed Highlight 0.5 s | <= 8 | new |
| M2 Invisibility | in code | | pigeon Transparency 0.85 + a faint KeyCyan Highlight seen only by its owner | 0 | new |
| M2 Net shot / Freeze field | `Fx.net()` / `Fx.freeze()` | Ø6 / Ø30 | net = Stencil Cylinder ring + 4 rope Blocks; freeze = white ForceField floor disc around the tower | <= 6 / 1 | new |
| M2 Ghost pigeon | in code | as pigeon | Transparency 0.6, white, no trail, a halo Cylinder | +1 | new |
| M2 Hazards | `Models.Hazard.searchlight()`, wind socks | 6 x 14 | searchlight = SteelSlate Cylinder + pale-yellow Beam cone sweeping (reveals, never red); wind = windsock poles (Stencil/OliveDark stripes, never red) with dust streak particles | <= 6 each | new |
| B2 Cosmetics | `Models.Cosmetics.*` | | **all looks in `design/cosmetics.md`** (14 birds on the one pigeon rig, 10 hats, 7 trails, 6 poofs, 8 turret skins on the turret mesh, 8 shell skins) | per cosmetics.md | pigeon + turret meshes |
| B2 Hangar Deck booths, boards, podium | Kit `Booth.stand` + dressing, `BoardWall`, `Podium` | kit | 5 booths + preview plinths: `design/cosmetics.md` | <= 40 dressing each | Kit |

**Part total estimate (M1):** lobby ~240 + 2 nests ~56 + tower + turret ~35 + cover ~260 + 30 trees ~150 + fences
~16 x 7 ~110 + ground ~24 = **~880 parts**, far under 6,000.

## Poses (code-driven; degrees, pitch + = up)
| Pose | Pigeon joints |
|------|---------------|
| Glide | WingL/R roll ±8° dihedral, Tail spread, Head pitch = velocity pitch x 0.5 |
| Flap (Jump held) | wings roll +55 -> -35 at 4 Hz, Body bob 0.3, Tail pitch -10 |
| Dash | wings tucked: yaw 70, roll -20; Head pitch -10; Tail closed; 0.3 s, then back to Glide over 0.15 s |
| Dive | wings yaw 55, roll 20; Tail closed |
| Nest idle | wings folded (roll -30, yaw 80), head bob 2 Hz |
| Turret | Housing yaw follows the aim (max 180°/s for a human), Mount pitch -10..+70, Barrels kick back 0.4 stud per shot (0.08 s out, 0.2 s back), status light LaserRed when ready / Coal reloading / white flash on fire |

## Layout notes (for the world-builder; numbers from GDD v3, which win)
Field 260 (X) x 580 (Z), ground y 0, ceiling y 110. Centreline runs Start (south, +Z) -> Goal (north, -Z).
- **Start nest** dome r 22 at (0, 0, 260), open side facing -Z with the gate. **Goal nest** r 22 at (0, 0, -260),
  open side facing +Z. Crossing 12-15 s at flight speed.
- **Turret tower** at (0, 0, 0), sight at y ~40: ~240 studs from each dome edge, so a shot (150 studs/s) needs
  ~1.6 s at the ends (easy to dodge) and gets fast near the tower.
- **Open zone r 40 around the tower:** no cover inside it (the danger ring every lane must cross). It is a Tarmac
  disc on the grass so pigeons see where cover ends.
- **Lobby** at (0, 30, 350) behind the Start nest, facing -Z: spawn view frames Start (front), Turret (middle) and the
  Goal's gold arch (back) in one shot.
- **Lanes and cover:** 3 lanes: centre runway (x 0, fast, exposed), flanks (x ±80). Along each lane, one cover piece
  every **60-100 studs** (all <= 26 tall), staggered between lanes so no straight sightline runs through: e.g. crates
  and sandbag walls at z ±190, jeeps parked in pairs at (±50, 0, ±220), hangars at (±80, 0, ±120), water tower (-80, 0, 60), radar (80, 0, -60), sandbag walls on the
  runway edge (±20, 0, ±150) under 8 tall. Mirror left/right but not identically so routes differ. Trees only on the
  outer edges (|x| > 105). Gaps >= 18 studs.
- **Colour leads the eye:** magenta domes at both ends (safety), LoafGold arch on the Goal only (where to finish),
  LaserRed only on the turret and its shots (danger in the middle), KeyCyan chevrons on the ground every 60 studs
  along the runway pointing to the Goal.
- **Sightlines:** nothing on the centreline taller than 8 studs, so Start, Turret and Goal always see each other; the
  Goal arch top (y 30) is visible over every cover piece from the Start.
- Far backdrop (no collision): low rolling green hills (LeafGreen/Grass Wedges and squashed Balls) and tree clumps
  under 40 tall, so the blue sky stays the backdrop for the flying pigeons.
