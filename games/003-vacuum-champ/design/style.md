# Style guide v2: Knock Out the Vacuum

**v2 (2026-12-12): co-op boss shooter against ONE high-poly boss, realistic style.** Built from `owner-notes.md` (all
of it; binding: one boss, no levels; the Mix gun ladder; a likeness in the spirit of the image with no real name; the
close-up reference rulings), `pitch.md`, `mesh-pipeline.md` and **THE reference `inspiration/003/owner-reference-vacuum.jpg`**
(the full-size vacuum panel; it replaces the grid). The v1 palette, den and lighting stay (lighting retuned to the
photo). The v1 Part-built villain becomes the **fallback** model only.

From the reference we take, as closely as our rules allow:
- a human-proportioned, hugely muscular bald man on all fours in a push-up stance, hands flat on the floor head
- the fusion layout: the handle loop and red trigger on the upper back, the cyclone cones over the shoulder blades,
  the clear dust bin as the belly/side, the vented motor at the hips, the ribbed hose collar at the neck, the chrome
  wand with a red button, the striped floor head with 3 white LEDs, thighs kneeling onto wheel hubs
- the warm golden-hour den: sunset through big windows, a patterned rug, leather chairs, a lamp, framed B&W boxing art
We do not take: the vacuum maker's purple trade dress, logo or name; the caption; any real name; a portrait copy of a
real face; the leg tattoo; a traced face mark. Our colours: brushed gunmetal and chrome with copper accents.

**Preview:** `design/nozzle-v2-preview.png`: a rough SDF + marching-cubes study, flat-shaded with no textures, in 3
views (the reference's 3/4 crawl with a 5-stud player, a face close-up, and the rear-up punch). It shows the layout,
proportions and silhouette. It is **not** the realism target: the textures, normal maps and refined anatomy below do
that. Regenerate it from `design/preview/`:
```
python3 nozzle_sdf.py 0.12 crawl /tmp/c.pkl; python3 nozzle_sdf.py 0.16 punch /tmp/p.pkl
python3 nozzle_sdf.py 0.04 crawl /tmp/f.pkl -3.2,3.2,11.5,18.5,-15.6,-9
python3 render_preview.py /tmp/c.pkl /tmp/p.pkl out.png /tmp/f.pkl
```
Every primitive centre and radius below comes from `nozzle_sdf.py`.

## Mood words (3)
**Golden-hour, heavyweight, deadpan.** The den is a cosy, sunlit room, lit like the owner's photo. The champ is a huge,
realistic, scowling, dead-serious bodybuilder, and the joke is that he's a vacuum.

## Palette
Eight core colours. Each one has a single job, so players read danger and goals from colour alone.
| Token | RGB | Use |
|-------|-----|-----|
| ChampSkin | 140, 84, 54 | Nozzle's muscle body. SkinShadow (106, 62, 40) for the brow, nose and muscle accents |
| Brass | 214, 160, 70 | gun metal trims (tiers 4-8), trophies, the gun rack pegs (v2: the vacuum itself is gunmetal + copper) |
| Copper | 190, 104, 56 | **our vacuum accent** (instead of the photo's purple): bin ring, motor ring, brush-roll stripes, wheel rims; shop trim |
| FightRed | 220, 36, 40 | **a PUNCH is coming.** His gloves (punch poses only), punch/slam floor telegraphs, danger UI; small fixed touches: his trigger and wand button. Never on scenery |
| SuctionBlue | 70, 150, 255 | **SUCTION is coming.** The LEDs turn blue, the blue floor cone, the sucked-up vignette. Never on scenery or tracers |
| ChampGold | 255, 196, 56 | **good for you.** Weak-spot glows, coins and cash, the Hot Gun case, gold guns, trophies, the gold tooth |
| DenTeal | 46, 84, 78 | the den walls: the cool backdrop the warm champ pops against |
| RugNavy | 38, 52, 92 | the rug field under the chase, so his brown and brass read |

Support (scenery and details only): HoneyOak floor 196,140,84 · Walnut wainscot, frames and furniture wood 92,56,36 ·
Oxblood leather 110,48,34 · Mustard curtains 196,146,58 · RugBurgundy 128,36,44 · Cream rug border, poster mats and text
246,232,200 · HearthStone 158,112,88 · Ember 255,120,40 · SunPane 255,170,90 · TvGlow 120,170,255 · Chrome 205,210,218 ·
Charcoal 52,48,50 · Ink 32,24,24 · BinClear 220,240,245 · **Gunmetal 74,76,84** (v2 vacuum) · Dust 128,124,118. Mirrored in `src/shared/Theme.luau` (`Theme.Colors`, `Theme.Den`).

**Rules:**
- No grey default parts anywhere.
- Red and blue appear only on the champ and his tells.
- Gold always means "this helps you": weak spots, cash, the Hot Gun. His gold tooth is gold because it IS a weak spot.
- Player tracers never use FightRed or SuctionBlue (`Theme.Guns`).

## Materials
- Core: SmoothPlastic (props), WoodPlanks (floor, frames, mantel), Fabric (rug, curtains, the lobby mat), Metal
  (trophies, coins, the gun rack pegs). The boss and the guns are MeshParts with baked textures (see their sections).
- Neon accents only: the weak-spot glows, the 3 floor-head LEDs, gun Glow nodes, floor telegraphs, the Hot Gun trim,
  window panes and embers.
- One-use exceptions: **Leather** for the armchairs, sofa and ottoman; **Brick** for the fireplace surround.
- **No Glass anywhere.** Roblox hides semi-transparent parts behind Glass, which would hide the clear bin and its dust. Windows are Neon SunPane parts (Transparency 0.35, CastShadow false).

## Lighting and atmosphere (golden hour)
`Theme.Lighting.Base`; set `Lighting.Technology = Future` in `default.project.json`.

| Setting | Value |
|---|---|
| Lighting | ClockTime 17.6, GeographicLatitude 23, Brightness 3.2, Ambient 84,60,50, OutdoorAmbient 156,108,82, EnvironmentDiffuseScale 0.5, EnvironmentSpecularScale 1 (chrome and sweat gleam), ShadowSoftness 0.25, ExposureCompensation 0.1, FogEnd 100000 |
| Atmosphere | Density 0.26, Color 255,198,146, Decay 176,96,72, Glare 0.5, Haze 1.8 (warm dusty air) |
| ColorCorrection | Contrast 0.16, Saturation 0.1, Tint 255,226,196 (the photo's warm grade) |
| Bloom / SunRays | 0.7, Size 30, Threshold 1.15 / 0.16, Spread 0.6 |
| Sky | SunAngularSize 18 (a big low sun in the windows) |

- **Sun through windows:** the den has a solid ceiling (CastShadow on). The low sun enters only through the west
  windows, whose panes don't cast shadows, and throws long warm stripes across the rug. The world-builder checks
  `Lighting:GetSunDirection()` at ClockTime 17.5 and puts the window wall on the side the sun comes from. Each window
  also gets an inward SurfaceLight (`Theme.Lights.WindowSun`).
- **Interior lights** (`Theme.Lights`): floor lamp (warm, shadows), fireplace (orange, flickering ±0.4), TV
  (cool blue SurfaceLight, the only cool light), trophy SpotLights.
- **Fight states (v2, no levels):** the light never changes between fights; only moments flash.
  - GASSED (3 s): ColorCorrection Saturation +0.1, and the vent and tooth glows go full gold.
  - K.O.: a white flash (`Theme.Fx.KoFlash`) and FOV punch +8 for 0.3 s.
  - Final 10% HP: a slow red pulse on the boss HP bar only (never on the world).
  - `Theme.Lighting.Bell2/Bell3/LightsOut` are v1 leftovers; v2 code does not use them.

## Shapes and silhouette rules
- **The boss is the only high-detail thing in the world.** Everything else stays chunky Parts, so he pops.
- **Read at 150 studs (phone, silhouette only):** a human bodybuilder in a push-up crawl, a bald head held up and
  forward, straight pillar arms down to a wide glowing floor head, a looped handle standing up off his back, a crown of
  cyclone cones, a big clear bin with dust under it, and two big wheels at the knees. Rearing up into a boxer's guard
  with red gloves is the punch tell: the whole shape changes.
- **Guns read at arm's length and in the shop:** each tier is a clearly bigger, shinier silhouette (see "The 10 guns").
- **Telegraphs are shapes plus colour:** red floor shapes for punches and slams, a blue cone for suction.

## v2 boss: K.O. Nozzle, high-poly (★ core)
**THE reference is `inspiration/003/owner-reference-vacuum.jpg`** (owner, "Make it look more like this"; replaces the
grid). **Style target: realistic** (owner: "More realistic"): realistic anatomy, PBR-style skin and metal, the
photo's warm sunset light. The face stays **our own sculpt in his style**, never a portrait copy.

### What this can and can't reach (honest)
The reference is an AI photo. A procedural mesh in Roblox will not look like a photograph. What we can reach is a
**premium collectible-figure look** in a photo-matched room:
- **Can:** the exact silhouette and fusion layout; realistic proportions and muscle masses; baked veins, striations,
  pores and creases in normal maps (up close); real-time sunset shadows, rim light and glossy chrome/sweat highlights
  under Future lighting; a clear bin you can see dust through.
- **Can't:** subsurface scattering, skin micro-folds and true photo detail (texture maps cap at 1024² per MeshPart,
  so a 25-stud body gets about 40-60 texels per stud: pores show within ~10 studs, not at 40-stud fight range);
  chrome that reflects the room (Roblox reflects a generic environment); volumetric dust (it's a textured shell);
  skin that deforms at joints (rigid Motor6D nodes: keep bends ≤ 150° and hide seams under overlapping muscle).
- **The likeness at fight range comes from shape and value:** head shape, brow, stare, mark, skin tone, the stance.
  Detail maps are a bonus for close-ups, the lobby statue and store art.
- **Unverified (probe first, see "Realism"):** whether Open Cloud GLB uploads keep normal/roughness maps. If neither PBR
  route works, the boss ships with baked colour textures only; it still reads, but flatter.

### Scale and frame (numbers from `design/preview/nozzle_sdf.py`)
- **Authored in the Roblox frame at final size** (studs; MeshScale 1): +Y up, **facing -Z**, character-left = -X.
  Origin = the floor point under the body centre.
- **Crawl:** 14.8 W x 19.6 H (handle top; head top 17.7; shoulders 13) x 25.4 L (floor-head LEDs at z -15.5 to the
  vent cap at z +9.9). A 5-stud player reaches his elbows.
- **Reared up (punch pose): head top ~27-28 studs = 5.5x player height.** Verified in the preview.
- **Export (Z mirror):** glTF arrives with Z negated (mesh-pipeline.md). Negate Z **and flip triangle winding**
  (`pos[:,2] *= -1; tri = tri[:, ::-1]`) at export, so he lands exactly as authored. Without the Z flip the face mark
  ends up on the wrong temple; without the winding flip he renders inside out. The probe test checks that the
  loaded `Head` centre z < `Legs` centre z.

### Likeness checklist (the world-builder ticks each one; the review checks each one)
A **realistic-styled high-poly sculpt in the spirit of the reference**: not a portrait copy of a real face, **no real
name** anywhere (assets, node names, textures, code, store), **no brand marks or text** on the vacuum, the face mark is
**our own drawing** (never a trace of a real tattoo), no leg tattoo.
| # | Trait | Pass when |
|---|---|---|
| L1 | Head shape | Shaved, rounded human head, slightly taller than wide (4.4 W x 5.2 H), held UP and forward of the shoulders (face vertical, looking at the player), no hair |
| L2 | Neck and traps | A neck nearly as wide as the jaw, flowing with no seam into massive traps that slope down to the deltoids |
| L3 | Brow | A heavy human brow ridge (protruding ~0.45) with the inner ends pulled down into a scowl; not a ledge or visor |
| L4 | Eyes | Deep-set under the brow, a hard level stare: iris centred, upper lid covering the top of the iris, little white showing |
| L5 | Nose, mouth, jaw | A broad nose with wide nostril wings; full lips pressed into a flat line; a wide square jaw and square chin |
| L6 | Gold tooth | One gold tooth visible in the lip line, his upper-left; it is also a weak spot |
| L7 | Skin | Warm brown (base 140,84,54) with darker creases, warm red-orange terminator (fake SSS) and a sweat sheen (low roughness on the dome, shoulders, chest, forearms) |
| L8 | Face mark | Bold, clean tribal-style curls starting at his **LEFT** eyebrow (character-left = -X; viewer's right when he faces you) and curling up over the temple: 4 strokes as in "Face mark". Never on his right side |
| L9 | Stance | Human proportions, push-up crawl: straight arms, hands FLAT on top of the floor head, shoulders over the hands, body sloping back to the hips, thighs kneeling straight down onto the wheel hubs (no feet) |
| L10 | Anatomy | Readable deltoids (3 heads), traps, pecs, biceps, triceps (long and lateral heads), forearm flexors and brachioradialis, lats and shoulder blades, glutes, quads and hamstrings; forearm and biceps veins; striations on the deltoids and pecs |
| L11 | Vacuum fusion | Looped handle with a red trigger standing up off the upper back; a crown of cyclone cones over the shoulder blades; a large CLEAR bin with grey dust forming the belly/side; a vented motor cylinder at the rear (hips); a ribbed hose collar at the neck; a chrome wand with a red button down to a wide floor head with a striped brush roll and 3 white LEDs |
| L12 | Our colours | Brushed gunmetal 74,76,84 and chrome 205,210,218 with OUR copper 190,104,56 accents (rings, brush stripes) and red 220,36,40 only on the trigger and wand button. No purple, no logo, no text |
| L13 | Gloves | No gloves and no belt in the crawl. Red gloves appear only in punch poses (rear-up, jab, haymaker, slam) |

### Nodes (one GLB, 14 MeshParts, ≈ 110k triangles)
Every node is authored **in place** (crawl-pose world coordinates); Luau builds Motor6Ds from the pivots. Every node
≤ 18k (hard cap 20k). The brief said ~8-10 nodes: rearing onto the knees needs a hip joint (Torso vs Legs) and the
guard needs elbows, so arms are 3 nodes each.
| Node | Contains | Extent (studs) | Tris | Joint: Part0 → Part1 at pivot |
|---|---|---|---|---|
| `Torso` | chest, pecs, traps, neck, shoulder blades, lats, serratus | x ±5, y 7-14.2, z -12 to -5 | 16k | Hip: Legs → Torso at (0, 9.8, 4.4). **PrimaryPart** is `Root` |
| `Legs` | glutes wrapped round the motor, thighs, quads, hamstrings, knees fused onto the hubs | x ±6.3, y 1.5-12.4, z 2-9.5 | 14k | Axle: Root → Legs at (0, 2.4, 7.5) |
| `Head` | cranium, face, ears, the gold tooth geometry, a neck stub tucked 0.6 into the Torso | 4.4 x 5.2 x 5.0 round centre (0, 15.0, -12.5) | 18k | Neck: Torso → Head at (0, 12.4, -10.4) |
| `UpperArmL/R` | deltoid, biceps, triceps to the elbow | round (±5.1, 9.6, -10) | 7k each | Shoulder: Torso → UpperArm at (±5.0, 11.9, -9.7) |
| `ForearmL/R` | elbow, flexors, brachioradialis, wrist and the flat open hand (fingers forward, thumb in) | round (±4.8, 5.0, -11.5) | 7k each | Elbow: UpperArm → Forearm at (±4.95, 7.2, -10.6) |
| `GloveL/R` | red boxing glove that fully encloses the hand (fist 2.9 x 2.5 x 3.5 + thumb + laced cuff); Transparency 1 in crawl | round (±4.7, 2.6, -12.6) | 4k each | weld to Forearm |
| `VacBody` | cone plate (Ø7.5, y 12.3-13) with 9 outer cones (ring radius 2.75, to y 15) and 4 inner cones (to y 15.7); copper bin ring (Ø7.7, y 11.9-12.35); the motor cylinder (Ø6.2, axis Z, y 12.4, z -1.5 to 6.5) with a copper rear ring and a vented end cap (Ø5.3, 18 radial slots); the looped handle (tube Ø1.2-1.4: front post (0, 15.2, -2.0)→(0, 18.6, -1.6), grip (0, 18.9, -1.2)→(0, 18.9, 3.6), rear post → (0, 15.2, 4.6)) with the red trigger at (0, 18.05, -0.9) | 7.7 x 7.6 x 11.5 | 14k | weld to Torso |
| `Bin` | the clear bin shell: cylinder Ø7.4 on the tilted axis (0, 5.6, -3.0)→(0, 12.0, -4.3) with a 0.15 wall and a rounded bottom rim | | 3k | weld to Torso |
| `Dust` | inside the bin: grey dust mass filling it to y 9.4 (lumpy top, value-noise displaced) + the chrome inner shroud (Ø3.0 core) | | 4k | weld to Torso |
| `Wand` | ribbed hose collar under the chin ((0, 8.6, -12.75)→(0, 11.9, -12.4), Ø1.84 with 9 ribs); chrome wand Ø1.24 down to (0, 3.2, -13.4); red button at (0, 5.4, -13.95); the floor-head neck; the **floor head**: a gunmetal rear body 12.4 x 2.0 x 1.9 at (0, 1.35, -12.8), a brush roll Ø2.16 x 11.7 at (0, 1.2, -14.25) under a clear cover, gunmetal end caps, a front lip with **3 LED sockets** at x -3.2, 0, 3.2 | 12.9 x 11.9 x 3.6 | 12k | Inlet: Torso → Wand at (0, 11.9, -12.4) |
| `Wheels` | both wheels on the shared axle: rubber tyres Ø4.8 x 2.6 (x 3.5 to 6.1) with tread, copper rim rings, chrome hub caps | 12.7 x 4.8 x 4.8 | 6k | Spin: Root → Wheels at (0, 2.4, 7.5), axis X |

**Code-made parts** (Parts; welded; `Theme.NozzleMesh`):
- `Root`: invisible anchored Block 15 x 20 x 26 at (0, 10, -3), CanCollide off; base of the Motor6Ds.
- `Leds` (3): Neon Blocks 0.76 x 0.32 x 0.16 in the LED sockets (y 0.42, z -15.42) on the Wand; warm white, SuctionBlue
  while sucking. They are also the realistic "3 white LEDs".
- `ToothGlow`: Neon ChampGold Ball Ø0.4 at the tooth (-0.27, 13.42, -15.05) + PointLight; **weak spot** hitbox Ø1.4.
- `VentGlow`: Neon ChampGold Cylinder Ø5 x 0.12 on the vent cap at (0, 12.4, 7.35), facing +Z; Transparency 0.6 (dimly
  visible: the vent is always a 2x weak spot), 0.15 while GASSED; **weak spot** hitbox Ø5.4.
- Hitboxes: invisible Blocks (head, torso, legs, 2 arms, vacuum, bin) for raycasts. MeshParts: CanQuery false,
  CanCollide false, CanTouch false, CollisionFidelity Box, RenderFidelity Precise, DoubleSided false.

### Realism: SurfaceAppearance plan (probe first)
Each skin, vacuum and tyre node gets 3 baked maps: **ColorMap** (albedo, no lighting baked except cavity AO),
**NormalMap** (tangent space, OpenGL green-up; verify the green channel with the probe's test bump) and
**RoughnessMap** (plus a **MetalnessMap** for the vacuum: chrome 1, gunmetal 0.8, plastics 0).
Facts and the route:
- Today's proven pipeline carries only the base colour (embedded PNG → `MeshPart.TextureID`); no SurfaceAppearance
  was created. Scripts can't set `SurfaceAppearance.ColorMap/NormalMap/...` at runtime; they can only parent an
  existing SurfaceAppearance.
- **Route A (try first):** extend `scripts/mesh_glb.py` to embed `normalTexture` and `metallicRoughnessTexture`
  (glTF packs roughness in G, metalness in B). Upload a 1-node test GLB and LoadAsset it: if the MeshPart arrives with
  a SurfaceAppearance child, done. (REQUEST for the tech owner of `scripts/`.)
- **Route B (if A doesn't):** upload each map as an Image (`upload_asset.py`), write an `.rbxmx` holding one
  SurfaceAppearance per node (`ColorMap = rbxassetid://...` etc., named after the node), upload that as a Model, and
  at runtime `InsertService:LoadAsset` it and parent each SurfaceAppearance into its MeshPart. A probe confirms the
  upload type is accepted and the properties survive.
- **Route C (fallback, always ready):** `TextureID` = the ColorMap with the normal detail and sheen **baked in** as
  light/dark (AO, creases, veins, sweat highlights). Ships if A and B fail; looks flatter, still reads.
- `Bin` stays a plain textured MeshPart with Transparency 0.5 (SurfaceAppearance transparency needs alpha-mode setup
  and can hide the dust).
**Baking with numpy + PIL** (per node, after UV unwrap; method in "Mesh authoring"):
- **Normal map from the analytic SDF:** the low-poly mesh (15k) is the cage, and the full-detail SDF is the high-poly:
  for every texel, take its 3D position from the position map, evaluate ∇SDF_detail there (central differences,
  h = 0.01), convert to tangent space with the texel's TBN frame and store `n * 0.5 + 0.5`.
  SDF_detail = the sculpt SDF + micro detail that is too small for triangles:
  - **pores:** 3D value noise, cell 0.035 studs, amplitude 0.004 (skin only; weaker on the dome and lips)
  - **veins:** capsules r 0.05-0.1 with a smooth union k 0.08, along forearms (3 branching each), biceps (1 each),
    the front of the deltoids, the neck sides and one on his left temple; amplitude by radius
  - **striations:** `0.008 * sin(fibre_coord * 2π / 0.12)` on deltoids and pecs, fibre direction from the muscle's
    capsule axis
  - **skin folds:** 2 forehead creases, nasolabial folds, crow's feet (thin capsules subtracted, r 0.03-0.05)
  - **metal:** brushed streaks along the cylinder axis (amplitude 0.002), knurling on the grip, rubber tread on tyres
- **Roughness:** skin 0.55 base; **sweat** 0.25 on the dome, brow, nose, shoulders, chest and forearms (curvature +
  "faces up" mask, blurred); lips 0.45; pores rougher (+0.1). Chrome 0.1, gunmetal 0.35 with brushed noise ±0.05,
  copper 0.3, plastic 0.5, rubber 0.85, clear cover 0.05.
- **ColorMap:** base tones plus cavity AO (SDF-sampled, 5 steps along the normal) and a **fake-SSS warm tint**:
  creases and thin areas (ears, nostrils, knuckles, lips) shift toward 150,70,48; tops of masses lighten toward
  176,112,74. Mottling: low-frequency value noise ±5% so the skin isn't flat. Vein colour: barely darker and slightly
  green-brown (120,82,60) at 30% under the vein mask. No baked sun direction.

### Textures per node (1024² for Head, Torso, Legs, VacBody, Wand; 512² for the rest)
| Node | Colour plan |
|---|---|
| Head | skin as above; brows almost hairless (a faint darker stipple on the ridge); lips 110,60,46; eye whites 196,180,164 (never pure white), iris 46,28,20 with a tiny cream catch-light; **the face mark** Ink 32,24,24 at 90% with crisp 1-px edges; the gold tooth 255,196,56 with a white highlight |
| Torso, Legs, arms | skin as above; knuckles and wrist creases darker; the flat palms lighter (170,112,84) where visible |
| Glove | FightRed 220,36,40 leather, roughness 0.35 (shiny); a darker 150,20,24 in the thumb crease; cream laces; black cuff band. No text |
| VacBody | brushed gunmetal 74,76,84 (metalness 0.8, roughness 0.35); the cones a lighter satin gunmetal 104,106,114; copper rings; the handle in charcoal rubberised plastic with a knurled grip; the trigger red; the vent slots black. **No logo, no lettering**: a small stamped gold star on the motor's side is our only mark |
| Bin / Dust | bin: BinClear 220,240,245 with a white rim; dust: grey 128,124,118 with lighter fluff and darker lint threads (value noise + a few 1-px strands), and two tiny colour flecks (a red, a gold: "swallowed stuff") |
| Wand | chrome (metalness 1, roughness 0.1); collar ribs gunmetal; red button; floor head gunmetal body; the **brush roll** in copper and charcoal diagonal stripes (2 helical copper bands) under a clear cover; LED sockets black |
| Wheels | rubber tyre 40,38,40 with a chevron tread (roughness 0.85); copper rim ring; chrome cap |

### Face mark (our own design, L8)
Four tapered brush strokes in the head's front projection (studs; x across with **his left = -x**, y up; origin
between the eyes; values before the 1.12 head scale), drawn with PIL as polylines of rising width and mapped through
the position map. Exactly as `MARK` in `design/preview/nozzle_sdf.py`:
1. **Main curl:** from the tail of his left brow, up the temple and spiralling inward: a spiral centred (-1.2, 1.0),
   radius 0.62 → 0.18, angle -95° → 250°. Width 0.11 → 0.025.
2. **Inner hook:** an arc over the left brow centred (-0.85, 0.15), radius 0.5-0.58, 20° → 125°, flowing into a small
   hook centred (-1.0, 1.0). Width 0.09 → 0.02.
3. **Temple flame:** a sweep up and back toward the ear, centred (-2.35, 0.2), radius 0.75 → 0.6, 10° → 75°.
   Width 0.085 → 0.015.
4. **Counter-curl:** a small arc at the outer eye corner, centred (-1.9, -0.55), radius 0.45 → 0.35, 150° → 95°.
   Width 0.06 → 0.015.
Bold, clean, solid strokes with pointed tails (no scribbles, no hatching). Nothing on his right side.

### Face sculpt (head-local, before the 1.12 scale; centre (0, 15.0, -12.5))
- Cranium (0, 0.3, 0.1) radii (1.95, 2.15, 2.15); face mass (0, -0.8, -0.75) (1.72, 1.6, 1.45); square jaw = a
  rounded box (0, -1.7, -0.6) half-size (1.62, 0.85, 1.35) radius 0.7. Smooth-union k 0.22 (crisper than the body).
- Brow ridge (0, 0.4, -1.9) (1.45, 0.3, 0.4) + scowl knots (±0.58, 0.3, -2.02) (0.62, 0.28, 0.32).
- Eye sockets subtracted at (±0.7, 0.02, -2.02) (0.42, 0.19, 0.3); eyeballs (±0.7, -0.01, -1.82) (0.27, 0.095, 0.17);
  the iris is painted, centred.
- Nose bridge capsule (0, 0, -2.05) → (0, -0.6, -2.32) r 0.22; nose (0, -0.78, -2.28) (0.66, 0.36, 0.36); wings
  (±0.42, -0.84, -2.12) (0.3, 0.27, 0.28); nostrils subtracted (±0.3, -0.95, -2.3) (0.13, 0.08, 0.1).
- Lips: upper (0, -1.27, -2.04) (0.74, 0.19, 0.27), lower (0, -1.54, -1.98) (0.68, 0.2, 0.27); mouth line capsule
  r 0.045 at y -1.41; corners 0.04 lower (scowl). Gold tooth: rounded box (-0.24, -1.41, -2.27) half (0.12, 0.11, 0.06).
- Chin (0, -2.12, -1.7) half (0.7, 0.42, 0.42) r 0.36; cheekbones (±1.12, -0.32, -1.6) (0.45, 0.32, 0.36); flat ears
  (±1.93, -0.2, 0.05) (0.2, 0.48, 0.32).
- Refinement beyond the preview (the preview face is still too soft): sharpen the planes with a final pass at grid 0.03:
  flatten the cheek fronts (intersect with a plane at z -1.75, k 0.15), add the orbital rim under each eye, a philtrum
  groove, the cheek-to-jaw hollow and a temple hollow. Keep it asymmetric by 2% (his left brow 0.03 higher).

### Joints and poses
Motor6Ds: **Axle** (Root → Legs, pitch), **Hip** (Legs → Torso, pitch), **Neck**, **ShoulderL/R**, **ElbowL/R**,
**Inlet** (Torso → Wand, pitch), **Spin** (Root → Wheels). Gloves, VacBody, Bin and Dust are welds. Animate with
`Motor6D.Transform` on the client from a replicated pose attribute (v1 pattern). Degrees; pitch + = nose up.
| Pose | Axle (legs) | Hip (torso) | Neck | Shoulders / Elbows | Inlet | Gloves | FX |
|---|---|---|---|---|---|---|---|
| IDLE CRAWL | 0 | 0; breathe ±0.6 at 0.4 Hz | 0, slow yaw tracking the nearest player ±25 | push-up walk: shoulders alternate ±12 at 1.4 Hz, elbows 0 / -8 | 0 | hidden | wheels roll (speed / 2.4 rad/s); LEDs warm white |
| REAR-UP (punch tell 0.6-0.9 s) | +23 (thighs vertical) | +45 (torso up: total 68) | -55 (stare stays on target) | guard: shoulder -65, elbow +150 (gloves at the jaw) | -68 (wand hangs) | **shown** | bob-and-weave: Hip roll ±7 at 2 Hz + Neck yaw ±6; GloveTell Highlight; red floor telegraph |
| JAB | +23 | +45 | -55 | lead (his left) shoulder +22, elbow 0, in 0.12 s; the other stays in guard | -68 | shown | white flash at the glove; dust ring |
| HAYMAKER | +23 | +45 → +10 | -30 | rear arm (his right): +40 → -40 over the top, elbow -20, 0.25 s | -68 → -20 | shown | red glow; dust ring; screen shake within 20 studs |
| SUCTION (2-3 s) | 0 | -6 (low) | +5 (chin up, glaring) | shoulders splay out (roll ±12), elbows -15 | +8 | hidden | LEDs SuctionBlue; blue floor cone; dust streaks into the brush roll; the bin dust swirls (a ParticleEmitter inside the bin) |
| SLAM (both arms) | +23 | +55 → -5 | -40 | both shoulders -150 (overhead), elbows -30, then down to the floor 5 ahead | -68 → 0 | shown | red disc telegraph Ø24 with a cream outer ring; at impact a cream shockwave ring |
| GASSED (3 s) | 0 | -8; heave ±0.4 at 1.2 Hz | -25 (head hangs) | elbows -25 (buckled) | -4 | hidden | steam from the cones and vent; VentGlow + ToothGlow full gold; LEDs dim |
| FLINCH (on hit) | 0 | +2 | snap back +8, return in 0.12 s | | | | Torso yaw ±3, scaled by gun tier |
| KO FLOP | roll 95° onto his right side in 0.4 s (overshoot 105 → 95) | 0 | +20, limp | shoulders +30, elbows 0 | limp | hidden | wheels spin free; the coin burst from the bin; 3 gold stars circle the head |
| GET UP / FLEX | → 0 | → +45 | +10 (chin up) | double biceps: shoulder -150, elbow -110 | -68 | shown | tooth glint; a Sparkles burst |

## The 10 guns (★ core: guns 1-4 for the core build, 5-10 in 4B)
**Names, tiers and prices: GDD §8 is the source of truth** (the boss attack keeps the name Haymaker; the tier-4 gun
is the Knockdown Pump). **The Mix ladder (owner's choice):** tiers 1-4 are **realistic-shaped** (pistol, SMG, shotgun, rifle silhouettes) in
believable materials, with **no real brands, model names, logos or serial text**, and no copied real-gun profile:
proportions are chunky, toy-like and slightly oversized. Tiers 5-6 are **transitional** (a real-gun base with a
sci-fi part grafted on). Tiers 7-10 are **over-the-top sci-fi cannons**, ending in gold.
**"Clearly better than the last"** is built from 5 levers, each going up monotonically:
1. **Size** in the hand (length below).
2. **Finish:** matte polymer → anodised colour → polished steel/copper → chrome + violet energy → **gold**.
3. **Glow:** none (1) → a small emitter (2-5) → glowing coils/cells (6-8) → a full gold core (9-10).
4. **Part count / detail:** 3 nodes → 6 nodes; triangles 3k → 8k.
5. **Tracer:** thin and fast → thick beams, bigger muzzle flashes, screen shake (7-10).

**Shared rules:**
- One GLB per gun, authored facing **-Z** (muzzle at -Z), +Y up, the **grip point at the origin** (the Tool's Handle
  attaches there; R15 RightGripAttachment). Same Z-mirror export rule as the boss.
- Nodes: `Body` (receiver/frame + grip), `Barrel`, `Mag` (or drum/cell), `Detail` (sights, rails, rings, coils),
  `Glow` (untextured; Neon, coloured `Theme.Guns[i].Muzzle` in code) and `Muzzle` (a 0.1 invisible marker node at the
  muzzle tip for the tracer origin; 12 tris). Spinning parts get their own node (`Spin`).
- One 512² texture atlas per gun, shared by its textured nodes (UV islands in one atlas). Polymer and paint nodes use
  `Theme.GunMaterials.Body` (SmoothPlastic), metal nodes use `Metal`.
- Bevel every hard edge (rounded-box projection, r 0.03-0.08): sharp 90° edges look cheap at Roblox scale.
- Baked edge wear: a 1-2 px lighter line on convex edges (curvature from the position map), darker in grooves.
- Third-person scale = the length below. A 5-stud R15 avatar's arm is ~2 studs, so a 1.3-stud pistol is a big toy pistol.
- **Part fallback** (if LoadAsset fails): 3-5 Blocks/Cylinders in the gun's two main colours + the Glow Part.
- **Realism:** the guns use the same map set and route as the boss (ColorMap + NormalMap + Roughness/Metalness via
  SurfaceAppearance if the probe passes, else baked colour only). Metal reads best: brushed steel, chrome, gold.

| # | Gun (price) | Silhouette | Nodes and key parts | Materials and texture colours | Length (studs) | Muzzle / tracer | Tris |
|---|---|---|---|---|---|---|---|
| 1 | **Pop Pistol** (free) | A chunky compact semi-auto pistol: boxy slide, short barrel, a fat angled grip with a trigger guard | Body (frame + grip, lofted superellipse; stippled grip panels), Barrel (slide top + barrel bushing), Mag (baseplate showing under the grip), Detail (3-dot sights, slide serrations as 8 grooves), Glow (none; a tiny cream muzzle disk only on fire) | matte black polymer 34,32,34 frame; slide warm gunmetal 88,88,92 with lighter edge wear; an **orange** 255,140,40 safety-tip band at the muzzle (reads as "toy", family-friendly) | 1.3 | cream-yellow 255,236,170, thin 0.08; small star flash | 3k |
| 2 | **Jab Revolver** ($2,000) | A heavy-frame revolver: long top-ribbed barrel, a big cylinder, a hammer spur, a wood-panel grip | Body (frame + grip), Barrel (with a full-length top rib + under-lug), Mag = Cylinder (6 flutes; its own node, rotates 60° per shot), Detail (hammer, ejector rod, sights), Glow (a thin violet-white coil wrapped round the barrel's base: the "static") | polished steel 170,174,182 with a darker blued 70,74,88 cylinder; walnut grips 92,56,36 with a fine grain; Glow 236,222,255 | 1.6 | violet-white 205,180,255 with a 0.2 s crackle (2 Beam segments jittered) | 4k |
| 3 | **Combo SMG** ($7,500) | A compact SMG: boxy receiver, a long straight stick magazine, a folded wire stock, a front vertical grip | Body (receiver, grip, stock), Barrel (shroud with 3 rows of vent holes), Mag (long straight mag), Detail (folding stock struts, charging handle, rail with a red-dot sight), Glow (the sight lens + a lime stripe) | anodised **lime** 120,200,70 receiver panels on black polymer; silver mag 180,184,190; Glow lime 214,255,170 | 2.2 | lime 170,255,120 fast tracers + tiny bubble particles at the muzzle | 5k |
| 4 | **Knockdown Pump** ($22,500) | A pump-action shotgun with a big drum magazine: long barrel over a fat tube, a ribbed pump, a full stock | Body (receiver + stock with a rubber recoil pad), Barrel (barrel + under-tube), Mag (a 12-round drum under the receiver), Detail (ribbed pump grip, bead sight, a side-saddle holding 4 copper-cased shells), Glow (none; a big orange flash on fire) | copper 190,104,56 receiver with brass 214,160,70 trim; dark walnut stock 92,56,36; black rubber pad; gunmetal barrel | 3.4 | orange 255,150,60, a 7-pellet spread of short thick tracers; big flash; the pump slides back 0.3 each shot | 6k |
| 5 | **Southpaw Rifle** ($65,000) | A bullpup assault rifle with a frost core: real rifle body, but the magazine is a glowing ice cell and the barrel has frost fins | Body (bullpup stock + grip), Barrel (barrel + 5 radiator fins), Mag (a translucent ice cell: Glow sub-node), Detail (carry handle with a scope, rail), Glow (the ice cell + 2 fin edge lines) | white 236,240,244 and pale steel 196,208,218 body; ice-mint Glow 225,255,250; frost speckle on the fins | 3.6 | ice-mint 170,255,235 tracer; frost puff on hit | 6k |
| 6 | **Straight Right** ($165,000) | A long rail sniper: two parallel rails with a hot core between them, a big scope, a bipod | Body (skeleton stock + grip), Barrel (**twin rails**, a gap between them showing the Glow core), Mag (a power cell at the back), Detail (long scope with copper rings, bipod folded, muzzle brake), Glow (the core between the rails + the scope lens) | gunmetal 60,62,68 with copper 190,104,56 rail bands; Glow magenta 255,210,240 | 4.6 | **magenta** 255,90,200 instant rail beam (width 0.22) with a white core; 0.6 s charge glow ramp | 7k |
| 7 | **Bell Ringer** ($450,000) | A sci-fi tesla blaster: a bulbous body with 3 copper coils and a little brass **boxing bell** on top as the emitter | Body (bulbous chrome shell), Barrel (3 stacked coils, each a swept helix), Mag (a glass-look capacitor on the side), Detail (the brass bell on a post, fins, cables), Glow (the coils' inner cores + capacitor) | chrome 205,210,218 shell; copper coils; brass bell 214,160,70; violet Glow 214,190,255 + gold 255,214,90 sparks | 3.6 | violet 180,120,255 chain arcs (Beam with jittered CurveSize) between weak spots; DING on hit; light shake 0.15 | 7k |
| 8 | **Uppercut Launcher** ($1.1M) | A shoulder launcher shaped like a fist-cannon: a wide tube whose muzzle is a **red-free** chrome glove-shaped rocket nose peeking out | Body (the tube + shoulder pad + grip), Barrel (front flared bell with 8 vents), Mag (the rocket: a chrome boxing-glove nose on a spring body, its own node, hidden on fire), Detail (sight frame, side handle, warning stripes), Glow (rear exhaust ring + vents) | gunmetal tube with **gold** 255,196,56 warning chevrons; chrome rocket glove; orange Glow 255,230,150 | 4.8 | orange 255,170,50 rocket with a smoke Trail; splash ring Ø10; shake 0.3 | 8k |
| 9 | **Flurry** ($2.7M) | A triple-barrel gold minigun held at the hip: a rotating barrel cluster, a big ammo drum, a carry handle | Body (receiver + rear grip + carry handle), Spin (3 barrels + 2 clamp rings: spins at 12 rev/s while firing), Mag (side drum), Detail (cable from drum to receiver, vents), Glow (barrel tips + a ring on the drum) | **gold** 255,196,56 barrels and rings, black 34,32,34 receiver with gold trim; gold Glow 255,240,180 | 4.6 | gold 255,210,80 stream (10/s), heat haze on the barrels after 2 s; shake 0.25 | 8k |
| 10 | **Title Belt Cannon** ($7.5M) | **A championship belt turned into a cannon:** the big oval belt plate is the gun's side armour, the belt strap wraps the barrel, a huge flared gold muzzle, a glowing gold core in the plate's centre | Body (receiver hidden inside the belt plate; grip + foregrip), Barrel (a fat flared barrel with 4 cooling rings), Mag (the belt strap: a swept band with 6 small gold side-plates), Detail (the oval main plate with a raised star and a laurel rim, studs), Glow (the star core + the muzzle ring + strap gems) | polished **gold** 255,196,56 with a deep 196,140,40 shadow tone and white 255,248,220 highlights; black leather strap 26,22,24 with gold stitching; gold Glow 255,255,230 | 5.5 | a **huge gold beam** (width 0.6, white core) + a ring burst at the muzzle; shake 0.6; a gold shockwave on hit | 8k |

Hot Gun drops use the same models with a **gold Highlight** outline on the gun while the 20 s timer runs.

## Effects (`Theme.Fx`)
- **Hot Gun case** (Parts, 11): a chrome flight case 4 x 1.4 x 2.8 (Block, Metal, Chrome) with gold **Neon** edge trims
  (4 thin Blocks), 2 latches (gold Blocks), a handle (Cylinder), and a lid SurfaceGui with a flame icon + "HOT" in
  Bangers. It drops from the ceiling with a gold Trail, lands with a dust ring, then bobs 0.5 and spins slowly. A gold
  Beam pillar 60 tall marks it across the den; Sparkles on top. While carried, the hot gun has a gold Highlight
  outline and a 20 s ring timer on the HUD.
- **KO cash burst:** the bin hatch pops and 60 gold coins (Cylinders 0.9 x 0.16, Metal ChampGold) spray in arcs
  (speed 25-40, up 30-50°), bounce once, then magnet to players by damage share. Plus a white flash
  (`Theme.Fx.KoFlash`), confetti (gold, cream, red), a "K.O.!" stamp (Bangers 120, gold slab) and the Final Blow name
  banner. Coins are client-side visuals; the server pays.
- **Floating damage numbers:** BillboardGui (AlwaysOnTop, LightInfluence 0), Bangers with a 3 px Ink stroke. Rise
  3.5 studs and fade over 0.85 s, random x jitter ±1.5, pop scale 1.4 → 1. Colour by type: normal Cream size 30;
  weak spot ChampGold 40; GASSED crit orange 255,150,40 size 48 with "CRIT"; Final Blow ChampGold 72. Size also
  grows with log10(damage). Max 12 per player on screen; extra hits merge into the newest number.
- **Weak-spot glow:** `ToothGlow` (a gold Neon Ball + PointLight, pulse 1.2 Hz) is always on, a small glint you can
  learn to aim at. `VentGlow` (the gold Neon disc on the motor's vent cap) is dim (Transparency 0.6) at all times
  and goes full gold while GASSED, pulsing at 2.5 Hz, with steam. While aiming, a gold ring (UI) snaps onto a weak spot for mobile aim assist.
- **Red floor telegraphs** (Neon, 0.12 tall, CanCollide off, CastShadow off): the fill tweens Transparency 0.75 → 0.25
  over the tell time, with a 0.4-wide cream outline ring; at impact a white flash and they vanish.
  - punch: a red lane Block, glove width x 18 long, in front of the punching glove
  - haymaker: a red wedge arc 90° x 16 radius
  - slam: a red disc Ø24 with a cream outer ring (0.6 wide); at impact a cream shockwave ring expands to Ø36 and fades
  - suction: a **blue** cone (SuctionBlue, Transparency 0.8 → 0.45) 40 long x 30 wide from the floor head (blue means
    suction, never red)

## Mesh authoring approach (for the world-builder's generators)
Tools: `numpy`, `scikit-image` (marching cubes), `trimesh` (cleanup, smoothing), `fast-simplification` (decimation,
via `trimesh.simplify_quadric_decimation`), `xatlas` (UV unwrap), `PIL` (painting). All pip-installed and tested
here: a 335k-triangle marching-cubes body decimated to 15k in about 1 s, and xatlas unwrapped it in about 1 s.
`scripts/mesh_glb.py` writes the GLB. The starting code is `design/preview/nozzle_sdf.py` (SDF primitives, smooth
union, pose transforms, crop grids) and `design/preview/render_preview.py` (an offline z-buffer preview).

**1. Organic parts (body, head, arms): SDF + marching cubes.**
- Build each node as a signed distance function from primitives: ellipsoids, tapered capsules, rounded boxes,
  combined with **smooth union** `smin(a, b, k)` (k 0.5-0.9 for big muscle blends, 0.2-0.3 for the face) and
  subtraction `max(a, -b)` (eye sockets, mouth, nostrils).
- One muscle = one or two primitives along its real direction (biceps along the humerus, a deltoid as 3 heads, traps
  from neck to shoulder blade). Check proportions against the reference at the reference camera every time.
- Evaluate on a crop grid around the node only (bbox + 0.5): 0.06 for the head, 0.1 for arms, 0.12 for torso and legs.
  Evaluate slab by slab (one x-slice at a time) to keep memory low. `skimage.measure.marching_cubes(field, 0,
  spacing=(res,)*3)`, then offset by the grid origin and flip the winding to face outward (check with a render).
- **Neighbouring nodes overlap by 0.4-0.6** past their joint (a neck stub inside the torso, the deltoid cap over the
  shoulder) so no gap opens when a joint rotates. Cut each node's field with a soft plane at the joint.
- Cleanup: `trimesh.Trimesh(v, f)`, keep the largest connected component, `trimesh.smoothing.filter_taubin(m,
  lamb=0.5, nu=-0.53, iterations=10)` (smooths the voxel steps without shrinking), then
  `m.simplify_quadric_decimation(face_count=budget)`.
**2. Hard-surface parts (vacuum, guns): parametric meshes, not voxels.** Edges must stay crisp.
- **Lathe** (`mesh_glb.lathe(profile, seg)`): anything round. The canister, motor, cones, wheels, hubs, collars,
  barrels, scopes and drums. Put bevel points in the profile (3 points per edge, r 0.03-0.08). 48-64 segments for
  big parts and 24 for small ones. Ribs come from zig-zag profiles (the hose collar, a gun's cooling rings).
- **Rounded box by projection:** subdivide each face of a box into n x n, then for every vertex
  `p = clamp(p, -inner, inner) + r * normalize(p - clamp(p, -inner, inner))`. That gives perfect bevels and per-face
  UVs. Use it for receivers, slides, floor heads, cases and plates.
- **Loft:** a list of 2D sections (superellipse `|x/a|^n + |y/b|^n = 1` with n = 4-6 for a machined look, resampled to
  the same point count) placed along Z and joined into a skin. Use it for gun bodies, stocks, grips and the belt plate.
- **Sweep:** a circle or rounded-rect profile along a Catmull-Rom path, with parallel-transport frames (no twist
  flips). Use it for the handle loop, trigger guards, cables, coils (helix paths), the belt strap and wand bends.
- Hard-edge shading: when building normals, split vertices where the face angle is over 40° (`mesh_glb` averages
  shared vertices, so duplicate those along hard edges).
- Small details are geometry only if they change the silhouette. Grooves, vents, screws and knurling go in the normal
  and colour maps.
**3. UVs.**
- Lathe, loft and sweep: UVs come free from the parameters (u = around, v = along). Scale v by the real length so the
  texel density is even.
- SDF meshes: `vmapping, idx, uv = xatlas.parametrize(v, f)` after decimation; remap the vertices with `vmapping`.
- Pack one atlas per node (per gun: one atlas for all its textured nodes) with 4 px of padding.
**4. Baking and painting (numpy + PIL).**
- **Position and normal maps:** rasterise every triangle into UV space (bounding box per triangle, barycentric weights,
  vectorised in numpy). For each texel, store the interpolated 3D position, normal and tangent frame. After that,
  every paint step is a function of the texel's 3D position.
- **Colour:** base tone by region (masks from position: "inside the trunks", "on the gloves", "z > ..."), then cavity AO
  (`ao = 1 - Σ_i (i*h - sdf(p + n*i*h)) / 2^i`, 5 steps, h = 0.08), the crease mask from the smooth-union blend depth
  (`min(a, b) - smin(a, b, k)` > 0 means a crease; darken by it), value noise, and the projected decals (the face mark:
  draw the strokes in a 2048² PIL image of the face plane, then sample it at each texel's projected (x, y), only on
  front-facing texels).
- **Normal map:** ∇SDF_detail at each texel (central differences), into tangent space, `* 0.5 + 0.5`.
- **Roughness / metalness:** masks as above, then blurred.
- **Dilate** every map by 8 px past the island edges (repeat a 3x3 max-filter using a coverage mask) so mip levels don't
  bleed seams. Save 8-bit PNG; sRGB for colour, linear for the rest.
**5. Export and verify.**
- Z mirror + winding flip; one glTF node per MeshPart; the triangle count printed per node (each ≤ 18k).
- Render offline before every upload (`render_preview.py` style: the reference camera, the face close-up and a punch
  pose) and compare it side by side with `inspiration/003/owner-reference-vacuum.jpg`. Tick the likeness checklist.
- Upload, LoadAsset probe (node names, sizes, the facing check), then the in-game render via `render_map.py`.

## UI look: fight-night poster (`Theme.UI`, `Theme.UI.Shooter`)
- **Fonts:** `Bangers` for stamps, titles, damage numbers and cash; `Oswald` (UPPERCASE) for labels and the boss
  name; `GothamBold` for body text.
- **Shapes:** radius 6 (cards 4), 3 px strokes, padding 12.
- **Panels** (shop / gun rack, results): near-black 28,22,24, a 3 px gold stroke and a red ribbon header in cream
  Bangers. **Gun cards** are framed by tier band: steel (1-3), copper (4-6), violet (7-9), gold (10), each with a
  rotating 3D ViewportFrame of the gun mesh (a Part fallback if the mesh isn't loaded), the name, DPS bars and the
  price button.
- **HUD:**
  - top centre: the **boss bar**, 50% width x 34 px, FightRed fill on near-black, a gold stroke, "K.O. NOZZLE" in
    Oswald above it and the HP % in Bangers
  - top right: Cash in gold Bangers with a coin icon, plus a NextGoal bar ("Knockdown Pump: $18,412 / $22,500")
  - right: the live damage board (5 rows of 30 px; you highlighted in gold; the MVP crown on row 1)
  - centre: a cream crosshair 28 px with an Ink stroke; it flashes gold on a hit and shows a gold ring on weak spots
- **Stamps:** Bangers 96-120, tilted -6°, popping 1.3 → 1. Bad news ("RAGDOLLED!", "SUCKED UP!") on a red slab; good
  news ("K.O.!", "FINAL BLOW!", "HOT GUN!", "GASSED! HIT THE VENT!") on a gold slab with Ink text.
- **Buttons** (≥ 44 px; standard height 56): Primary red with cream text; Buy gold with Ink text; 3 px Ink stroke.
- **Mobile:** a 120 px round red **FIRE** button (hold to fire) at bottom right, a 84 px reload/swap button above it,
  and the soft aim assist ring.

## Model list (for the world-builder; ★ = core)
Mesh models: generators in `games/003-vacuum-champ/meshes/` (world-builder), IDs in `src/shared/MeshIds.luau`.
Part models: `src/shared/Models/`, pivot at base centre y = 0, facing -Z, a `Role` attribute on every part.
| Model | Function / file | Size (studs) | Description | Budget |
|---|---|---|---|---|
| ★ K.O. Nozzle (mesh) | `meshes/nozzle.py` → GLB; `Models.NozzleMesh(meshModel)` rigs Motor6Ds + glow parts; `SetPose(model, pose, t)` | 14.8 x 19.6 x 25.4 crawl; ~28 reared | the v2 boss spec above | 14 nodes, ≈110k tris + ~12 Parts |
| ★ K.O. Nozzle fallback | the existing `Models.Nozzle` at `Theme.NozzleMesh.FallbackScale` | ~27 L | v1 Parts, only used if LoadAsset fails | 40 |
| ★ Guns 1-4 (mesh) | `meshes/guns.py` → 1 GLB per gun; `Models.Gun(tier, meshModel?)` | table | "The 10 guns" | 3-6k tris |
| Guns 5-10 (mesh) | same | table | same | 6-8k tris |
| ★ Gun fallbacks | `Models.GunParts(tier)` | table | 3-5 Blocks/Cylinders in the gun's colours + a Glow Part | ≤ 6 |
| ★ Floor telegraph | `Models.Telegraph(kind)` | per kind | a Neon Block lane / Cylinder disc / Wedge arc + an outline ring | 2 |
| ★ Coin | `Models.Coin()` | 0.9 x 0.16 | gold Metal Cylinder | 1 |
| Hot Gun case | `Models.HotGunCase()` | 4 x 1.4 x 2.8 | in "Effects" | 11 |
| ★ Gun rack (shop) | `Models.GunRack()` | 24 x 12 x 3 | a Walnut back board, 10 brass pegs (Cylinders), a gold Neon title strip, 10 gun displays (the gun mesh or its fallback at 1.5x on each peg, greyed until owned) | 14 + guns |
| ★ Den shell | `World.Den` | 150 x 60 x 110 | v1 (reuse) | ≤ 40 |
| ★ Window (x3), Rug, Armchair (x2), Sofa, Fireplace, TV cabinet, Floor lamp | v1 `Models.*` (reuse) | v1 | v1, moved to the perimeter (layout) | v1 |
| Memorabilia wall, trophy shelf, mounted gloves, side table, bookshelf, plant | v1 `Models.*` (reuse) | v1 | v1 | v1 |
| Lobby statue | `Models.NozzleMesh` posed FLEX, anchored, at 0.6 scale on a Walnut plinth | ~17 tall | the boss mesh (`Model:ScaleTo(0.6)`) | mesh + 2 |
| Cut from v1 | Spring Glove, Strike zone, Crank, Popcorn, Gap sign, Bin latch, Mouse hole, Hatch door, Dust Bunny, Golden kernel, size gates | | the survival mechanics are gone | |

**Catalog reuse:** the v1 den models (this game), `Kit.World.Lobby` / `NeonSign` / `Util`, 002 `World/Sky.luau` for the
lighting presets, the 001 `Models/Ghosts.luau` pose-setter pattern, `scripts/mesh_glb.py` + `upload_asset.py` +
`mesh_probe.luau` (mesh pipeline).

## Layout notes (for the world-builder)
**The den's centre is cleared into a fight ring.** Same 150 x 110 den (x -75..75, z -55..55), walls 60, origin the
floor centre, north = -Z.
| Place | Where | Notes |
|---|---|---|
| **Fight ring** | the rug, 100 x 72 centred (0, 0, 0), plus 6 studs of wood floor round it | **No furniture inside x ±56, z ±42.** The boss roams the whole ring (he's 15 wide and 25 long; reared, 28 tall). The medallion is the visual centre |
| West window wall | x = -75; windows at z -35, 0, 35; sill y 8 | The sunset key. The boss starts at (-40, 0, 0) facing east, backlit, so the first frame is his silhouette against the sun |
| Players' spawn + Gun rack | spawn at (66, 0, 0) facing west; the gun rack on the east wall at (74, 0, 0); the TV cabinet beside it at (70, 0, -30) | From spawn: the boss, the sunset windows behind him and the fight ring in one view |
| Sofa | against the south wall, centre (30, 0, 48), facing north | cover-free decoration (outside the ring) |
| Armchairs A / B | NW corner (-62, 0, -46) and NE corner (58, 0, -46), angled 45° toward the ring | the photo's leather chairs; A sits by the floor lamp (-68, 0, -50) |
| Fireplace | south wall centre (-20, 0, 52) | warm side light; trophies on the mantel |
| Memorabilia wall | north wall, z = -55, x -40..40 | the B&W boxing posters (our own art) at y 16-44, a trophy shelf at y 13: the photo's background |
| Hot Gun drop zone | anywhere in the ring at least 20 studs from the boss | it lands on the rug and its gold beam shows from everywhere |
- **Sightlines and colour:** the brightest saturated things in any frame are the boss's gold weak spots, the red/blue
  telegraphs, the gold Hot Gun beam and the players' tracers. The den stays warm wood, teal and leather.
- **Light on the boss:** add a big warm SpotLight from each west window (Brightness 3, Range 80, Angle 60,
  255,170,100, Shadows on) aimed at the ring centre: the photo's strong sunset rim on his back and shoulders.

## Store art concept (Phase 7)
Recreate the reference photo's composition with our boss: an offline render or an in-game render at the reference
camera (3/4 front, low, the sunset window behind him on the right).
- **Icon (512):** his head, the brow, the stare and the face mark, big in frame, with the chrome hose collar under the
  chin and a gold tracer streak across the corner. No text. Test it at 64 px.
- **Thumb 1:** the reference angle: him crawling on the rug toward the camera, the sun behind, 4 avatars firing glowing
  tracers into him, damage numbers popping, "KNOCK OUT THE VACUUM" in Bangers on a red ribbon.
- **Thumb 2:** reared up with red gloves, punching, an avatar ragdolling, a red floor telegraph: "DODGE THE PUNCH!"
- **Thumb 3:** the gun ladder from the Pop Pistol to the gold Title Belt Cannon in a row, a "$" shower: "EVERY HIT =
  CASH".
- **Accent for `store_art.py --accent`:** FightRed `#DC2428` (secondary: ChampGold `#FFC438`).
