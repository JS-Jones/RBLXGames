# Style guide: Bird Brain Heist

Art Style (roll): snowy holiday, worn as **set dressing** on a bright cartoony army base. The read from the air comes
first: four landmarks (Vault, SGT. SNOWCONE, Silo Nest, Lobby Barn) and two pickups (keycards, the Golden Loaf) must
be readable in under 2 s from anywhere in the play space. Snow is the clean white "paper" the colours sit on, never mud.
Mirrored in `src/shared/Theme.luau` (owner: art-director).

## Mood words (3)
**Cheeky, crisp, toy-army.** A clear blue winter afternoon, chunky plastic-toy army hardware, comedy faces (a snowman
turret with a beret, pigeons in tinfoil-chrome mind-control helmets), never grim or realistic-military.

## Palette (8 core tokens, each with ONE job)
| Token | RGB | Job |
|-------|-----|-----|
| PigeonSlate | 124, 138, 170 | the pigeons' feathers (default skin). Blue-grey so it reads against white snow AND blue sky |
| BrainMagenta | 236, 64, 196 | **the pigeon team.** Helmet antenna bulbs, the Silo Nest bands and beacon, the pigeon half of the vault meter, pigeon UI. Never on the turret or scenery |
| LaserRed | 255, 44, 56 | **THREAT only.** The laser, the lock-on ring, pellet trails, the turret's eyes when locked, the ALARM, the turret half of the meter. Never on scenery (no red barns, no red holiday bulbs) |
| LoafGold | 255, 198, 40 | **the prize / good for you.** Gold keycards, the Golden Loaf, the vault's lock lights and progress fill, Breadcrumbs, rewards |
| KeyCyan | 70, 224, 255 | **pick up / deliver here.** The white keycard's rim and light pillar, the vault's card slot target, "go here" arrows |
| ArmyOlive | 104, 124, 72 | military hardware: the turret dome and tower, bunkers, hangars, crates, tents, the vault's bunker trim |
| SteelSlate | 62, 74, 96 | the heavy dark masses that anchor the frame: the vault face, concrete walls, runway and pads, the tower shaft |
| Snow | 232, 240, 252 | ground, roofs, drifts. Slightly blue-white so pure-white objects (cards, splats) still pop |

Support (scenery and character details only, never compete with the 8 jobs):
OliveDark 74, 90, 52 (trim, shadows of hardware) / SnowShade 196, 212, 236 (drift sides, ice) / PineGreen 46, 98, 76 /
Bark 108, 76, 52 / Straw 214, 178, 112 (nest) / SiloSilver 196, 204, 214 / Coal 34, 36, 44 / Carrot 255, 132, 36
(SNOWCONE's nose only) / BeretMaroon 120, 40, 64 / NeckTeal 40, 170, 150 + NeckPurple 130, 80, 190 (the pigeon's
neck sheen) / EyeOrange 255, 150, 40 / BeakCream 236, 222, 196 / FootPink 236, 140, 150 / Chrome 214, 222, 232
(helmets) / Ink 22, 26, 48 (UI stroke, outlines) / SplatWhite 252, 252, 244 (poop splats, jam frosting).
Holiday bulbs on fences and the Lobby Barn: **only** KeyCyan, LoafGold, BrainMagenta, PineGreen-light 90, 220, 130.

**Hue balance rule:** the frame should read as blue sky + white ground + olive/slate hardware + small saturated
accents. If a render looks grey, raise ColorCorrection saturation before adding colours. No grey default parts.

## Materials (4 + Neon)
| Material | Use |
|----------|-----|
| SmoothPlastic | default: hardware, characters' part-built fallbacks, signs. The toy look |
| Snow | the ground and roof caps only (large flat parts). Not on small props (noisy) |
| Metal | the vault face and door frame, the silo body, the turret tower collar, fences |
| Concrete | runway, pads, the vault bunker walls, bunker shells |
| **Neon (accents only)** | laser, card rims and light pillars, vault slot ring, lock lights, the loaf beacon, helmet bulbs, holiday bulbs, silo beacon. Rule: Neon < 3% of world parts by volume; never a whole wall |
No Glass anywhere (Roblox hides semi-transparent parts behind it). Windows are SteelSlate SmoothPlastic with a
KeyCyan-tinted 0.4-Transparency pane only where nothing gameplay-relevant sits behind.

## Lighting and atmosphere (Theme.Lighting.Base; crisp winter afternoon)
| Setting | Value |
|---------|-------|
| Lighting | Technology Future (project), ClockTime 14.2, GeographicLatitude 35, Brightness 2.6, Ambient 112, 122, 150, OutdoorAmbient 150, 164, 198, EnvironmentDiffuseScale 0.6, EnvironmentSpecularScale 0.4, GlobalShadows true, ShadowSoftness 0.35, ExposureCompensation -0.15 (snow is bright), FogEnd 100000 |
| Atmosphere | Density 0.24, Offset 0.1, Color 206, 224, 248, Decay 120, 150, 204, Glare 0, Haze 0.6 (far hills go soft blue; the 4 landmarks inside 300 studs stay sharp) |
| ColorCorrection | Brightness 0, Contrast 0.12, Saturation 0.18, TintColor 248, 250, 255 |
| Bloom | Intensity 0.6, Size 24, Threshold 1.35 (only Neon blooms; the snow must not glow) |
| SunRays | Intensity 0.05, Spread 0.4 |
| Snowfall | client-only ParticleEmitter on a part 40 studs above the camera: Rate 35, Size 0.15-0.35, Speed 6-10, light drift, Transparency 0.2. Turned OFF inside the turret view (clean aim) |
Presets layered over Base (partial; tween seconds in `Tween`):
- **LoafOut** (vault open / loaf climax): ColorCorrection Tint 255, 244, 214, Saturation 0.26, Bloom 0.9. Warm and exciting.
- **Alarm** (ALARM MALFUNCTION, 3 s): Tint 255, 214, 214 pulsing 0.5 Hz, then back to LoafOut. The red alarm beacons spin on the vault.
- **Results**: Saturation 0.1, Contrast 0.08 (calm).

## Shapes and silhouette rules
1. **Chunky and toy-like.** Minimum detail thickness 0.6 studs; bevels faked with a darker 0.3-stud trim band, not small parts.
2. **One landmark per compass point**, each with a unique silhouette against the sky: Vault = a wide flat bunker with a
   huge ROUND door (circle); Turret = a tall thin tower with a ball on top (lollipop); Silo = a tall cylinder with a
   dome and a nest crown (cylinder); Radar = a tilted dish (disc). Nothing else in the base may be taller than 30 studs.
3. **Pickups float and glow.** Every pickup has a vertical light pillar (Neon cylinder Ø0.6, 40 studs tall,
   Transparency 0.35) in its job colour, bobs 0.5 stud at 1 Hz and spins 90°/s. Visible from 300 studs.
4. **Characters face the action.** SNOWCONE's face looks at its target; pigeons' heads lead their velocity.
5. **Cover is boxy and readable**: hangars, water tower, crate stacks, bunkers = solid line-of-sight breakers for juking
   the laser. Keep gaps between cover >= 18 studs so a pigeon (7-stud wingspan) flies through without clipping.
6. **Comedy over threat** in faces: big googly eyes, round shapes. Threat is told by colour (LaserRed), not by spikes.

## UI look
| Token | Value |
|-------|-------|
| Fonts | Titles and stamps: FredokaOne ("POOF!", "SPLAT!", "VAULT OPEN!"); big callouts: Bangers ("ALARM MALFUNCTION!", "TURRET JAMMED!"); body/labels: GothamBold |
| Panels | Ink-navy 28, 36, 72 at 0.1 transparency, corner radius 14, UIStroke 3 Ink 22, 26, 48; inner padding 12 |
| Text | White 255, 255, 255 with a 2-px Ink stroke (TextStrokeTransparency 0); dim text 196, 208, 236 |
| Buttons | min 56 px on touch (>= 44 rule); **FLAP** 128 px round, bottom-right, white with BrainMagenta stroke; **POOP** 96 px round above it, SplatWhite with a Straw-brown "POOP" label and a radial cooldown wipe; turret **FIRE** 128 px LaserRed |
| Vault meter | top centre, 420 x 34 px (mobile 300 x 28): left half BrainMagenta (cards slotted), right half LaserRed (time), a LoafGold lock icon in the middle that pops open |
| Stamps | rotate -6°, scale-pop 0.6 → 1.15 → 1 in 0.25 s, hold 0.8 s |
| Card carry icon | a 64 px card chip at the left of the meter while carrying (KeyCyan or LoafGold rim) |
Kit tokens map into Theme.Colors (Accent = LoafGold, Accent2 = KeyCyan, Good, Bad = LaserRed, Panel, ...).

## Mesh vs part-built (decisions)
The 003 mesh pipeline is proven (`scripts/mesh_glb.py` → `upload_asset.py` → `InsertService:LoadAsset`). Rules for 004:
- **Mesh** only for the 4 hero subjects the owner looks at all round: the **Pigeon**, **SGT. SNOWCONE**, the **Vault
  Door** and the **Golden Loaf**. Everything else is part-built (cheaper, recolourable, instant).
- One GLB per model, one glTF node per posable piece, authored in the Roblox frame (+Y up, facing -Z, studs) and
  exported with Z negated (Roblox mirrors Z). Colour by a **base-colour PNG only** (TextureID, proven); no PBR maps in M1.
- **<= 10k tris per node** (20k is the hard cap), totals in the table below. Code anchors/welds, sets
  RenderFidelity Automatic and CollisionFidelity Box, CanCollide false on visual nodes (gameplay uses hitbox parts).
- **Recolourable skins (pigeon)**: paint the Body/Wing texture with alpha 0 where the feather colour goes, so
  `MeshPart.Color` shows through (M2 feather skins = just a Color). Opaque pixels: eyes, beak, neck sheen, wing bars
  (Ink at 35% alpha). Verify in the first render; if Color doesn't show through, fall back to opaque textures +
  one texture per skin (M2 only).
- **Every mesh model has a part-built fallback** with the same node names and pivots (used if LoadAsset fails or the
  ID is 0). Fallbacks must look finished, not grey (budgets below).
- Mesh generators live in `games/004-bird-brain-heist/assets/<model>/build.py`, reusing 003's
  `assets/boss/meshkit.py` (lathe, sweep, rounded box, xatlas UVs), `sdf.py` (smooth-union organic shapes: the pigeon
  body and head), `raster.py`/`render.py` (offline preview PNGs) by import path, not by copy. IDs go into
  `src/shared/MeshIds.luau` (0 = use fallback). Posing in code follows 003's `BossRig` pattern (Motor6D.Transform
  from a pure pose table; no AnimationTrack uploads).

## Model list (for the world-builder; ★ = CORE M1)
Pivot convention: every model is built around its local origin at the **base centre (y = 0), facing -Z**, unless noted.
| Model | Function name | Size (studs) | Description (primitives) | Budget | Reuse |
|-------|---------------|--------------|--------------------------|--------|-------|
| ★ Pigeon (hero, mesh) | `Models.Pigeon.build(skin?)` | body 2.6 W x 3.0 H x 4.4 L; wingspan 7.2 glide | Nodes: `Body` (root: plump teardrop, tucked pink feet; 2.0k tris), `Head` (big round cartoon head 40% of body height, googly eyes with EyeOrange rims, cream cere on a short beak, NeckTeal→NeckPurple sheen on the neck; **mind-control helmet**: Chrome half-ball cap, 2 coiled wires, a 1.2-stud antenna with a BrainMagenta bulb = separate Neon fallback part; 2.2k), `WingL`/`WingR` (broad rounded wings, 2 dark wing bars, pivot at the shoulder; 0.8k each), `Tail` (fan, dark tip band; 0.4k). Total <= 6.5k tris (many on screen). Antenna bulb = a real Neon Ball (Ø0.5) welded to Head | 6.5k tris + 1 part | new; rig pattern from 003 BossRig |
| ★ Pigeon fallback | `Models.Pigeon.fallback(skin?)` | same | Body Ball 2.6x2.8x4.0, chest Ball, Head Ball 2.0, beak Wedge, eyes 2 Balls + 2 pupils, helmet half-Ball (Ball cut by a Block) + antenna Cylinder + bulb, wings 2 flattened Balls 3.4x0.4x2.2, tail Wedge, feet 2 Blocks | <= 22 parts | 001 Ghosts primitive style |
| ★ SGT. SNOWCONE (hero, mesh) | `Models.Snowcone.build()` | head dome Ø12; with barrels 14 W x 14 H x 18 L; sits on the tower | Nodes: `Ring` (static OliveDark armoured collar Ø13 with rivets, 3k), `Dome` (yaw: an ArmyOlive helmet-dome over a **snowman face**: white faceplate, coal-lump eyes in a SteelSlate **visor band** (the screen pigeons splat), coal-pebble grin, OliveDark chin strap; 8k), `Nose` (Carrot cone 3 studs, weld to Dome; 0.6k), `Beret` (BeretMaroon floppy beret, tilted 15°, with a LoafGold star badge; 2k), `Mount` (pitch: yoke under the chin; 2k), `Barrels` (spin: 4-barrel pellet minigun, OliveDark with a SteelSlate muzzle plate and a LaserRed muzzle ring; 4k). Total <= 20k tris. **Eyes** = 2 part-built Neon Balls (Ø1.2) in the visor: Coal idle, LaserRed when locking | 20k tris + 4 parts | new |
| ★ Snowcone fallback | `Models.Snowcone.fallback()` | same | dome Ball + Block cut, faceplate Cylinder, visor Block, eyes 2 Balls, nose Cylinder+Ball tip, grin 5 Balls, beret squashed Ball + badge, yoke 2 Blocks, barrels 4 Cylinders + plate, collar Cylinder | <= 34 parts | new |
| ★ Turret laser + lock FX | `Models.Snowcone.laser(eye)` | Beam from the eye to the target | Beam (LaserRed, Width 0.35, LightEmission 1, texture none) + a lock ring (Neon Cylinder ring Ø5 → Ø2 over 0.5 s around the target pigeon, client); pellet = white Ball Ø0.8 with a LaserRed Trail 0.6 s | 1 beam + 2 parts | new |
| ★ Jam / splat overlay | `Models.Snowcone.jamShell()` | Ø12.6 | SplatWhite Ball shell (Block-cut) over the dome + 6 drip Balls; visor splats = 3-5 flattened SplatWhite Balls on the visor (0.2 thick) that grow then fade 1.5 s | <= 12 parts | new |
| ★ Turret Tower | `Models.Tower.build()` | 16 x 48 H x 16 | SteelSlate octagon shaft (Cylinder Ø10), 4 ArmyOlive buttress Wedges, OliveDark platform Cylinder Ø16, ladder (2 Blocks + 6 rungs merged as 1 Block grid), a SnowShade snow cap ring, 2 holiday bulb strings (Neon Balls, 8 total) | <= 30 parts | new |
| ★ Vault Bunker | `Models.Vault.bunker()` | 96 W x 46 H x 40 D | Concrete SteelSlate face slab with a round opening Ø34, ArmyOlive side blocks, Snow roof cap with drift Wedges, 2 spinning alarm beacons (Cylinder + Neon Ball, LaserRed, ALARM only), a big SurfaceGui sign "VAULT" + count "7/20" in LoafGold above the door | <= 36 parts | NeonSign (Kit.World) for the sign |
| ★ Vault Door (hero, mesh) | `Models.Vault.door()` | Ø32 x 5 thick | Nodes: `Door` (round steel door, 24 radial bolts, a stepped rim, a LoafGold inlay ring, a slice-of-bread emblem embossed in the centre; Metal colour 150, 162, 182 painted in texture; 10k), `Wheel` (3-spoke spin handle Ø12, spins 120° per card; 2.5k), `Hinge` (2 chunky barrels, 1.5k). Lock lights = **12 part-built Neon Balls** (Ø1.6) in a ring on the frame: dark Coal → LoafGold as the meter fills (12 even steps of the needed cards). Opening: the Door swings 100° on the Hinge in 1.2 s, gold light spills out | 14k tris + 12 parts | new |
| ★ Vault Door fallback | `Models.Vault.doorFallback()` | same | Cylinder door, Cylinder rim, 8 bolt Balls, 3 wheel Blocks + hub, inlay Neon ring (thin Cylinder), emblem Block | <= 18 parts | new |
| ★ Card Slot | `Models.Vault.slot()` | ring Ø14, 1 thick | KeyCyan Neon ring (Cylinder rim, 4 Block segments) floating 4 studs in front of the door's centre (y 23), an inner SteelSlate "card reader" Block with a KeyCyan slit, a down-arrow chevron above; flashes white + BEEP on delivery | <= 8 parts | new |
| ★ Keycard (white / gold) | `Models.Card.build(kind)` | 3.2 x 2.0 x 0.3 (gold x1.3) | white Block body, a KeyCyan (gold: LoafGold) Neon border frame (4 thin Blocks), a LoafGold chip Block, a SteelSlate stripe; light pillar Neon Cylinder; gold adds a Sparkles-style ParticleEmitter. **Dropped** state: pillar pulses 2 Hz + a shrinking ground ring (8 s) | <= 9 parts | 001 Pickups float/bob pattern |
| ★ Carried card | `Models.Card.carried(kind)` | 2.4 x 1.5 x 0.2 | the card in the pigeon's feet (welded under `Body`), no pillar, rim stays Neon; **gold carrier glow** = Highlight (LoafGold, FillTransparency 0.8) on the pigeon | <= 6 parts | new |
| ★ Golden Loaf (hero, mesh) | `Models.Loaf.build()` | 5.0 L x 2.8 H x 3.0 W (carried: 0.8 scale) | Node `Loaf`: a plump bread loaf with 3 scoring slashes, a glossy LoafGold crust, toasted 214, 140, 40 edges, a shine streak (3k tris). Beacon: LoafGold Neon light pillar Ø1.2 x 120 tall (Transparency 0.3) + a PointLight 255, 210, 120 range 16; when carried a Trail of gold crumbs. Pedestal: SteelSlate Cylinder + LoafGold Neon top ring | 3k tris + 5 parts | new |
| ★ Loaf fallback | `Models.Loaf.fallback()` | same | 3 overlapping Balls (squashed) + 3 slash Blocks (toasted colour) + shine Block | <= 8 parts | new |
| ★ Silo Nest (home) | `Models.Silo.build()` | Ø24 x 56 H (nest Ø30) | SiloSilver Metal Cylinder body with 3 BrainMagenta bands, a dome cap (Ball half), a giant Straw nest crown on top (12 Wedges/Cylinders in a ring + 3 big white egg Balls), a **launch ring** (BrainMagenta Neon Cylinder ring Ø10, tilted 35° towards the base) where the flock catapults out, a BrainMagenta beacon pillar that turns on when the loaf is out ("BRING IT HOME"). The loaf delivery zone = the nest bowl | <= 40 parts | new |
| ★ Launch pad / flock gate | `Models.Silo.launchPad()` | 20 x 1 x 20 | the lobby-side pad that queues the next flock wave: Straw floor Cylinder, BrainMagenta Neon chevron arrows (3), a countdown SurfaceGui "NEXT FLOCK 5" | <= 8 parts | Kit Lobby EntryPad pattern |
| ★ Lobby Barn + balcony | `Lib.Kit.World.Lobby.Build` + `Models.Barn.facade()` | Kit lobby 120 x 90 raised 30 studs on the barn loft | Kit lobby (spawn, shop stand, entry pad, board wall, podium) themed via Theme; the barn facade: Bark-brown plank walls (WoodPlanks allowed here only), Snow roof, holiday bulb strings, a "BIRD BRAIN HQ" sign. The balcony rail faces the base so the turret and vault are in view at spawn | Kit ~230 + <= 30 | Kit.World.Lobby, Kit.World.NeonSign |
| ★ Base ground | `Models.Ground.build()` | 420 x 520 | 6 big Snow slabs, a SteelSlate runway (silo → vault centreline) and 3 concrete pads, SnowShade drift Wedges along the edges | <= 20 parts | new |
| ★ Perimeter fence | `Models.Fence.segment(len)` | 40 L x 10 H | 2 OliveDark posts, 2 Metal rails, chain-link look via a SteelSlate 0.4-transparency Block, a holiday bulb string (4 Neon Balls). Marks the play-space edge (the boundary is visible, never invisible) | <= 8 per segment | new |
| ★ Hangar (cover) | `Models.Cover.hangar()` | 44 W x 22 H x 32 D | half-Cylinder ArmyOlive Quonset roof (Cylinder, cut by the ground), SteelSlate end walls, a big door Block, Snow cap stripe, stencil number SurfaceGui | <= 12 parts | new |
| ★ Water tower (cover) | `Models.Cover.waterTower()` | 14 W x 30 H | 4 leg Cylinders, cross braces (2 Blocks), ArmyOlive tank Cylinder, cone roof (CornerWedges x4 or a Cylinder + Ball cap), Snow cap | <= 12 parts | new |
| ★ Radar dish (landmark/cover) | `Models.Cover.radar()` | 20 W x 26 H | SteelSlate base Block, yoke, a tilted dish (flattened Ball + Cylinder rim) slowly rotating 10°/s, a KeyCyan-free white feed horn | <= 10 parts | new |
| ★ Crate stack / sandbag bunker | `Models.Cover.crates(seed)` / `bunker()` | 8-16 / 18 x 8 x 10 | ArmyOlive crates with OliveDark band Blocks and Snow lids; bunker: Concrete Block + sandbag Ball rows | <= 8 / <= 10 | new |
| ★ Snowy pine | `Models.Scenery.pine(h)` | Ø8 x 14-24 H | Bark Cylinder trunk, 3 stacked PineGreen Cylinders tapering (or 3 Wedge-pairs), Snow caps on each tier; 1 in 4 gets 4 holiday bulbs | <= 7 | adapt 002 `Models/Scenery.luau` low-poly trees |
| ★ Feather poof FX | `Fx.poof(pos, color)` | burst radius 6 | client: ParticleEmitter Burst 24 (feather image or Square fallback, PigeonSlate + white, rotate, drag, 1.2 s) + a white Ball puff 0→4 studs fading in 0.3 s + "POOF!" BillboardGui stamp | 1 part, 1 emitter | new; 003 Fx juice pattern |
| ★ Splat FX (poop) | `Fx.poopDrop(pos)` | Ø0.8 drop | a SplatWhite Ball falling with a short white Trail; on a hit: visor splat (see Jam overlay) + "SPLAT!" stamp | 1 part | new |
| M2 Rocket Pigeon pickup | `Models.Pickup.rocket()` | 3 x 4 x 3 | a holiday firework rocket (Cylinder body KeyCyan/white stripes, cone tip, fins Wedges) floating with a LoafGold-free green pillar (90, 220, 130) | <= 10 | 001 Pickups pattern |
| M2 Weapon roulette board | `Models.Board.roulette()` | 16 x 10 | lobby SurfaceGui board, 3 weapon cards | <= 6 | Kit.World.NeonSign |
| M2 Fastest Heist board | `Lib.Kit.UI.BoardWall` | kit | kit board wall in the lobby | kit | Kit |
| M2 MVP crown | `Models.Pickup.crown()` | 1.6 W | LoafGold crown over the leader pigeon | <= 8 | 001 Pickups crown |
| M2 Shop booth, podium | Kit `Booth`, `Podium` | kit | kit pieces themed | kit | Kit |
| M2 Holiday set dressing | `Models.Scenery.presents()`, `snowmanDecoy()` | 2-6 | present stacks (Block + 2 ribbon Blocks in the 4 bulb colours), decoy snowmen (3 Balls, coal eyes) as comedy cover | <= 6 / <= 8 | new |

**Part total estimate (M1):** lobby ~260 + base hardware ~600 + 40 pines ~280 + fences ~13 x 8 ~110 + pickups ~200
= **~1,450 parts**, well under 6,000. Pigeons and the turret are mostly MeshParts.

## Poses (code-driven, 003 BossRig pattern; degrees: pitch + = up)
| Pose | Pigeon joints |
|------|---------------|
| Glide (default, Jump released) | WingL/R roll ±8° dihedral, Tail spread, Head pitch = velocity pitch x 0.5 |
| Flap (Jump held) | wings cycle roll +65° → -35° at 4 Hz (sine), Body bobs 0.3 stud, Tail pitch -10° |
| Dive (steep descent) | wings swept back yaw 55°, roll +20°; Tail closed |
| Carry | feet node lowered (fallback: feet Blocks move down 0.4), card welded below `Body` |
| Lobby idle | wings folded (roll -80° against the body), head bob 2 Hz (pigeon walk) |
| Snowcone | Dome yaw tracks the target (max 120°/s), Mount pitch -10..+70°, Barrels spin 720°/s while firing, Beret wobble ±4° on each shot, Nose wiggle on taunts, "MY EYES!" = Dome shakes ±6° yaw 0.6 s |

## Layout notes (for the world-builder)
Play space 420 (X) x 520 (Z), ground at y 0, the **runway centreline** runs from the Silo (south, +Z) to the Vault (north, -Z).
- **Lobby Barn + balcony** at (0, 30, 300) behind the silo, facing -Z: the spawn view frames the Silo launch ring in
  the foreground, SNOWCONE in the middle and the Vault's round door at the end of the runway, all in one shot (the 10-s hook).
- **Silo Nest** at (0, 0, 230). The launch ring points over the south fence to the first card line (catapult arc
  lands the flock at about y 45, z 120).
- **SGT. SNOWCONE** on its tower at (0, 0, -40): dome centre y ~56. Central so it sees everything, but the cover
  pieces create **shadow lanes** (line-of-sight breaks) on both flanks.
- **Vault** at (0, 0, -230), door centre y 23 facing +Z; the card slot floats at (0, 23, -208). The approach is a
  wide funnel (60 studs) between two hangars so pigeons commit to a dangerous final run (turret 190 studs away).
- **Cover** (all <= 30 tall): hangars at (±90, 0, -150) and (±120, 0, 60); water tower (-150, 0, -40); radar
  (150, 0, -40) as the east landmark; crate stacks and bunkers sprinkled along both flanks; pines in clumps on the
  outer edges only (never on flight lines).
- **Cards:** white cards on the two flank lanes (x ±100) and along the runway near the silo (the first one sits on
  the catapult arc, pitch 0:08 beat). **Gold cards** within 40-70 studs of the tower (risk = reward), each with its
  pillar so the turret player sees who is going for them.
- **Colour leads the eye:** BrainMagenta lives at the silo end (home), LoafGold/KeyCyan at the vault end (goal),
  LaserRed only on the turret (danger in the middle). A pigeon always knows: magenta = home, cyan/gold = go, red = dodge.
- **Sightlines:** keep the runway corridor clear of anything over 8 studs so silo ↔ turret ↔ vault always see each
  other; the loaf pillar (120 tall) must clear every roof so a fumble is visible from the whole map.
- Far backdrop (outside the fence, no collision): snowy hills (big SnowShade Wedges) and a ring of pine clumps; keep
  them low (< 40) so the sky stays the backdrop for the flying pigeons.
