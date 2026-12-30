# Style guide: Spud Gets Up (Phase 2, 2026-12-30)

Owner: art-director. Mirrored token for token in `src/shared/Theme.luau`. Source: `pitch.md` (locked) and the binding
rules in `owner-notes.md`. The GDD's numbers (heights, reach, timings) win over any non-visual number here.
Kept from the roll: **Bubblegum pink** (the kitchen and the cake) and **midnight** (ClockTime 0 all game).

## Mood words (3)
**Cosy, plump, bittersweet.** A picture-book kitchen at midnight, lit like a fridge left open. It looks like a
cartoon at first. The higher Spud climbs, the quieter and greyer the house gets, then it opens onto a huge
moon and a garden that glows warm. Melancholy and mystery, never fright: nothing jumps out, nothing chases you,
nothing is hurt, and every sleeper is visibly breathing.

## The drift (the one rule behind every zone)
The art tells the lore before any note does. Four dials move together with height:
| Dial | Bottom (Kitchen) | Middle (Pantry to Stairwell) | Upper (Attic) | Top (Roof, Garden) |
|---|---|---|---|---|
| Saturation (ColorCorrection) | +0.30, candy | +0.15 to -0.05 | -0.25, grey-green | Roof -0.10 cool; Garden +0.25 warm |
| Light | warm fridge glow, bright | amber, then pastel, then dim blue with small warm nightlights | fog, a few slow-swaying bulbs | blue moonlight; the garden is rose-gold |
| Shapes | round, plump, bouncy, everything bevelled 0.4+ | longer verticals, things lean 2-4 degrees | sagging, drooping, soft edges | clean slates, open sky; round blooms again |
| Clutter | lots of cute props | fewer, older, labelled | sparse, dust-sheeted | almost nothing but sky, then flowers |

- **Never frightening for a young child:** no faces in the dark, no red eyes, no teeth, no slime or bugs, no sudden
  sounds or lights. Bulbs dim and brighten slowly (one cycle every 3 s or slower, never a strobe: photosensitivity).
  The Rot is grey dust and soft fuzz like felt, never wet or oozing. The darkest background value stays at or above
  25 % so a phone in daylight still reads every hold.
- **Sleepers are tender, not tragic:** eyes closed, a small smile, a slow 4 s breathing bob, a soft "z" BillboardGui,
  a little blanket and a warm nightlight beside each one. Someone tucked them in.
- **Mum is alive and blooming:** eyes open, smiling, swaying, flowers lit. Growth, never an ending.

## Palette
### Core (8 tokens, one job each)
| Token | RGB | Job (never used for anything else) |
|-------|-----|-----|
| CakePink | 255, 64, 140 | **The goal:** every cake, the cherry, tonight's cake glow at the top, the cake on the height bar. The most saturated colour on screen, always |
| CrumbGold | 255, 198, 52 | **Currency:** Golden Crumbs, prices, gold rims on rebirth repeats |
| GripHoney | 222, 150, 80 | **Grip:** the toothed top lip of every grip surface (wood, soil, fabric) |
| SlipIce | 190, 232, 255 | **Slip:** the diagonal shine streaks on glass, metal and wet surfaces |
| SpringMint | 96, 226, 176 | **Spring:** puffy surfaces and their visible coil springs |
| RotGrey | 152, 160, 142 | **The Rot:** rot boards, grey sleepers, the grey creep (one colour for one idea) |
| NoteCream | 252, 244, 226 | **Lore and UI paper:** notes, tags, UI panels |
| Ink | 48, 34, 62 | Outlines, text, pupils, the play-surface edge line |

Support (no job of their own): SpudSkin 222, 178, 112 (default skin), RootBrown 118, 80, 50 (swing roots and Spud's
roots), MoonWhite 236, 242, 255, ForkSteel 206, 214, 226, LeafGreen 96, 176, 84, MumLilac 196, 160, 240
(potato flowers), FlowerYolk 255, 214, 80 (flower centres), plus the zone backdrop colours below.
**Colour-jobs check:** no zone backdrop may use CakePink, CrumbGold or SpringMint at more than 50 % saturation. The
kitchen's pink is BlushPink (pale and soft), so the cake still pops.

### Zone backdrops (background planes, walls, far props; the play surfaces keep their material colours)
| Zone | Wall | Shadow / far | Accent light | Notes |
|---|---|---|---|---|
| Prologue + 1 Kitchen Heights | BlushPink 255, 206, 222 | Plum 140, 84, 120 | FridgeGlow 255, 244, 214 | checker floor BlushPink/NoteCream, mint fridge off-white |
| 2 Pantry | Apricot 246, 196, 140 | Toffee 150, 96, 60 | JarAmber 255, 180, 70 | jars glow warm when the light is behind them |
| 3 Laundry Chute | Lilac 206, 196, 240 | Periwinkle 120, 118, 180 | SoapBlue 200, 230, 255 | pastel pipes, soap bubbles drift slowly |
| 4 Stairwell of Chairs | Dusk 120, 128, 160 | Slate 68, 72, 100 | NightLamp 255, 200, 140 | each sleeper has its own small warm lamp |
| 5 Damp Attic | Damp 128, 138, 124 | Moss 78, 90, 80 | Bulb 255, 226, 160 | fog, dust sheets, the broken window's moon beam |
| 6 Moonlit Roof | NightBlue 44, 60, 112 | Deep 26, 34, 70 | MoonWhite | huge moon disc, slow clouds, stars |
| Garden (top) | RoseGold 255, 196, 170 | Dusk 120, 128, 160 | FlowerGlow 255, 220, 180 | Mum's flowers are the warmest light in the game |

## Materials (4 + Neon)
Meshes carry the painted look in their baked textures (SmoothPlastic + TextureID). Part fallbacks use:
- **SmoothPlastic:** default for everything cute and painted (Spud, cakes, props, notes).
- **WoodPlanks / Fabric / Ground:** grip surfaces in the fallback (wood, fabric, soil). Grip is matte.
- **Glass (Reflectance 0.15) / Metal (Reflectance 0.2):** slip surfaces in the fallback. Slip is glossy. Never put a
  gameplay part behind Glass (learning: Glass hides semi-transparent parts behind it).
- **Neon (under 2 % of what's on screen):** only the cake glow and candle flame, note pins, Golden Crumbs, the moon
  rim, Mum's flower centres, the fork tip flash. Bloom threshold is set so only Neon blooms.

## Lighting and atmosphere (`Theme.Lighting`)
Technology **ShadowMap** (phone frame rate; Future costs too much with many small lamps). ClockTime 0, moon up.
`Theme.Lighting.Base` is the Kitchen preset; each zone has a full preset and the client blends between adjacent
zones over the 30 studs either side of a zone line by **camera height** (002's Environment pattern), Tween 1.2 s.
| Preset | Brightness | Ambient | OutdoorAmbient | Atmosphere (Density, Haze, Color) | CC (Sat, Contrast, Tint) | Bloom (Int, Size, Thr) |
|---|---|---|---|---|---|---|
| Kitchen | 2.2 | 150, 120, 140 | 170, 140, 160 | 0.25, 1.0, 255 214 230 | +0.30, 0.10, 255 246 250 | 0.7, 24, 1.6 |
| Pantry | 2.0 | 150, 120, 96 | 160, 130, 104 | 0.28, 1.2, 246 210 160 | +0.18, 0.10, 255 240 220 | 0.7, 24, 1.6 |
| Laundry | 2.0 | 136, 132, 170 | 150, 150, 190 | 0.28, 1.0, 214 210 245 | +0.10, 0.08, 245 245 255 | 0.6, 24, 1.6 |
| Stairwell | 1.4 | 96, 100, 132 | 104, 108, 140 | 0.35, 1.4, 120 128 160 | -0.05, 0.12, 225 232 255 | 0.8, 28, 1.5 |
| Attic | 1.2 | 100, 108, 98 | 104, 112, 104 | 0.48, 2.2, 140 150 136 | -0.25, 0.10, 232 240 226 | 0.8, 28, 1.5 |
| Roof | 1.8 | 90, 100, 150 | 110, 124, 180 | 0.22, 0.6, 90 110 170 | -0.10, 0.14, 220 232 255 | 0.9, 32, 1.4 |
| Garden | 2.4 | 170, 140, 140 | 190, 160, 160 | 0.20, 0.8, 255 210 196 | +0.25, 0.10, 255 236 226 | 1.0, 32, 1.4 |
| Turn (one-off, 4 s) | -0.4 | | | | Sat -0.35 over 4 s, then Kitchen 1 | |
EnvironmentDiffuseScale 1, EnvironmentSpecularScale 0.3 (slip surfaces need a highlight), ShadowSoftness 0.3,
GlobalShadows on. Fog properties stay off (Atmosphere replaces them). Lamps: at most 6 PointLights in the 3 loaded
zones, Shadows off, Range 16-24. Rebirth decay: `Theme.Lighting.Decay[n]` lowers Kitchen saturation by 0.08 per
rebirth (to -0.1 at 5) and adds RotGrey dust: the cute opening reads as a warning the second time.

## The play plane (side-on 2D)
- Physics lives in the XY plane at **z = 0**. The camera sits at -Z looking +Z. Every play surface is the GDD's 2D
  polygon **extruded from z = -3 to z = +3** (6 deep; the chair is 3.5 deep), so what you see is exactly what
  collides. Polygons live in one data file read by both Luau and Python (see REQUEST in the model list).
- **Depth layers:** z -3..+3 play surfaces only. z +5..+9 the "near wall": lore props, notes, landmarks (never
  collide). z +12..+40 backdrop walls and far props. z +60 and beyond: the house impostor and the sky. **Nothing
  ever sits in front of the play plane (z < -3)** except particles that never cover the chair.
- **The stand-out rule (play vs scenery at a glance):** every play surface has all three, scenery has none:
  1. a **0.6-stud-thick top lip** in its class colour and pattern (below);
  2. an **Ink edge line** 0.25 wide along the front face silhouette (a thin Ink part or a painted band on the mesh);
  3. **full value contrast**: play surfaces are lit, saturated and at least 30 % lighter or darker than the wall
     directly behind them; backdrops are pushed toward the zone Shadow colour and desaturated 40 %.
  Background props that look climbable (a shelf behind the play plane) get no lip and no Ink line, and sit at least
  6 studs back so parallax separates them when the camera moves.

### One unmistakable look per material class (shape + pattern + motion + feedback; never colour alone)
| Class | Shape (silhouette) | Surface pattern | Motion | Fork-hit feedback |
|---|---|---|---|---|
| **Grip** (wood, cork, paper/books, cardboard, carpet, flat cloth, soil, brick, matte slate) | **toothed top lip**: small 0.3-stud bumps every 0.8 studs, like a cracker edge | matte; wood grain / soil crumbs / dashed stitch line, all in GripHoney on the lip | still | tines sink in 0.3; 3 chips or crumbs fly; "thunk" |
| **Slip** (glass, glaze, metal, paint, wet) | **perfectly smooth rounded lip**, no teeth | glossy; **two diagonal white-blue shine streaks** (SlipIce) repeated every 4 studs; wet adds 2-3 hanging drip beads | streaks glint slowly as the camera passes (texture offset) | white sparkle + a skid line; "squeak" |
| **Spring** | **puffy bulge** (top 0.6 higher at the middle), visible **coil spring** at each end | SpringMint quilting (diamond stitches) | idle breathing bob 0.1 studs / 2 s; wobbles 0.4 s on impact | mint ring pops outward; "boing" |
| **Swinging root** | a **hanging twisted rope** with knobbly bumps and a big knot ball at the pivot | RootBrown bark spiral, 2 small leaf buds near the bottom | always sways a little; the pivot knot never moves | bark flecks; "creak" |
| **Rot** | **drooping, sagging** lip (edges curl down 0.4), soft rounded holes | RotGrey fuzz blotches with darker spots | dust motes drift down slowly; when held: shakes harder at 0.5, 1.0 and 1.4 s, cracks spread across it, then it drops | grey puff; "squish" |
**Surface sub-looks** (same class signature; the pattern tells you what it is): wood = grain; cork = speckled dots;
books = cloth spines with page edges on the lip; cardboard = corrugated flutes on the lip; carpet = short pile
tufts; flat cloth = dashed stitch line; soil = crumbs; brick = mortar courses (teeth follow the brick tops); matte
slate = chalky rough slates. Glass = clear-ish with a bright rim; glaze = shiny ceramic (mugs, tiles) with a white
highlight blob plus the streaks; metal = brushed steel with an edge line; paint = smooth gloss wall/door colour
with the streaks (the shaft side walls are always paint); wet = darker with drip beads. A polygon whose edges are
different classes (a wood front lip on a glossy oilcloth shelf top) shows the class per edge segment. Cakes are
their own class: never a lip, always CakePink with the glow ring.
Colour-blind check: grip = teeth, slip = smooth + diagonal streaks, spring = bulge + coils, root = hanging rope,
rot = drooping + motes. Each reads in greyscale at 64 px. The QA test is a greyscale render of each zone.

## Shapes and silhouette rules
- Chunky and readable at the zoomed-out distance: minimum detail 0.4 studs; bevel every edge 0.15-0.4 studs on meshes.
- Spud + chair + fork is the most important silhouette: it must read as "potato in a wheelie chair with a fork" at
  60 px tall. Spud's face is at least 30 % of his front view.
- Cute zones are round (radius everything); upper zones get longer, leaning shapes. Keep the climb's holds chunky
  everywhere, even when the scenery gets thin and sad.
- Hand-made, never perfectly straight: shelves sag 0.1, frames lean 1 degree, plank seams wander (mesh only).

## Characters
### Spud (player; mesh `MeshIds.Spud`, part fallback)
- Body 3.0 W x 3.6 H x 2.6 D, a lumpy potato (SDF with 3-4 soft bumps and 5 painted eyes/dimples), a tiny sprout
  with 2 leaves on top, stubby arms (hands are mitten balls) gripping the fork, curly roots from his bottom through
  the seat around the gas lift. Skin texture with baked AO and soft freckles; at 24 px/stud, face 32 px/stud.
- **Face nodes** (expressions without image uploads): EyeL, EyeR (white), PupilL, PupilR (Ink, moved/scaled in
  code), LidL, LidR (skin-coloured half caps, rotated to close), BrowL, BrowR (rotated), Cheeks (blush, shown when
  straining or seeing cake), Sweat (one drop), and 8 mouth nodes (only one visible): Smile, Grin, O, Strain, Wail,
  Flat, Chomp, Pout. Swaps are instant; brows and lids tween 0.08 s. Comedy first: change fast, exaggerate.
| Expression | Shows when | Face |
|---|---|---|
| Bored | idle 3+ s, cake prologue start | lids half closed, Flat mouth, pupils drift to the cake |
| Determined | aiming / moving with no grip | brows angled down, Smile with one corner up |
| Straining | HOLD planted and hauling (load above 40 %) | eyes squeezed (lids 80 %), Strain mouth (gritted, tongue corner), Cheeks on, tiny shake 0.05 |
| Slipping | tine slides (dynamic friction) or rot shakes | eyes wide, pupils shrink to 60 %, brows up, O mouth, Sweat drop |
| Falling | 0.4 s of free fall | huge eyes (pupils 50 %), brows high, Wail mouth (wobbles); after 2 s of falling: **Deadpan** (Flat mouth, lids half, pupils look at the camera) for the joke |
| Landing | contact after a fall over 10 studs | squash (body 1.15 x 0.85 for 0.12 s), eyes shut tight, then Pout for 1.2 s; over 40 studs: 3 cartoon stars circle his head 1.5 s |
| Seeing cake | cake within 15 studs and on screen | sparkle (pupils 130 % with a white glint), Grin, Cheeks, a little hop |
| Eating | cake reaches his mouth | Chomp mouth x3, eyes happy-closed (lids as upside-down arcs) |
| Reading a note | a note card is open | soft eyes (pupils 110 %, brows tilted up inside), Smile; zones 4+: one teary shine |
| Near the Rot / sleepers | within 10 studs of a sleeper | worried brows, small O, then soft Smile |
| Meeting Mum | the top | eyes closed happy, Grin, Cheeks, a tear glint |
- **6 variety skins** (same mesh; a Body texture each, `ImageIds.Skin*`; fallback = Body Color tint): Classic
  (SpudSkin), Russet (164, 104, 64, dark netted), Sweet (236, 132, 92, smooth orange-pink), Purple (132, 82, 160,
  violet with a cream eye-dot), Golden (238, 196, 96, buttery, faint shine), Hash Brown (214, 160, 70, crispy
  shredded strands painted, darker toasted edges). Repeats after 5 rebirths add a CrumbGold rim to the chair.
- **Grey sleeping relative:** the Spud mesh with the RotGrey "Sleeper" texture, lids closed, Smile, a nightcap and a
  knitted blanket (mesh `Sleeper` nodes), their chair rooted into the stair by long roots. One unique prop each
  (Uncle Mash: a crossword; Grandspud: knitting) so they read as people.
- **Mum in bloom:** a Spud-shaped body sitting in a soil bed (1.2 x Spud), open kind eyes and a smile, a crown of
  leafy stalks and 5 big star-shaped potato flowers (MumLilac petals, FlowerYolk Neon centres), sways 6 s cycle. Her
  vine (RootBrown with LeafGreen leaves) curls over the roof edge and down the chimney holding tonight's cake.

### The chair and the fork
- **Chair** (`MeshIds.Chair`): office wheelie chair, seat 3.4 W x 0.8 H x 3.2 D, backrest 3.0 x 3.2, armrests, gas
  lift, 5-star base 4.2 across, 5 casters (one node, spun in code while rolling). Plum fabric seat (140, 84, 120) with
  piping, ForkSteel base. Total 4.5 W x 6 H. Nodes Seat, Back, Arms, Lift, Base, Casters, Flower (rebirth perk),
  GoldRim (repeat rebirths). Chair skins tint Seat and Back (alpha-tint texture, 004 pattern).
- **Fork** (`MeshIds.Fork`): a giant dinner fork, 9-stud reach from the chair's centre, shaft 0.5 thick tapering to a
  1.6-wide head with 4 rounded tines (tine tips are the 0.3-radius physics circle; the drawn tips match it).
  ForkSteel, glossy, a bright edge line; a Plum handle with a stitched grip. Nodes Handle, Shaft,
  Head, TipFlash (Neon, shown 0.1 s on a plant). Fork skins tint Handle and Head.

### Cakes (one job: CakePink frosting, a cherry, a soft Neon glow ring under each)
Sponge slice (prologue 1), Choc slice with pink drizzle (2), Strawberry roll (3), Tall cupcake (4), **the Mouldy cake**
(5: the same sponge shape with a soft grey fuzz cap and grey cherry; fuzzy like a dust bunny, not gross), **Tonight's
cake** (the top: a fresh slice with a lit candle, the brightest CakePink in the game).

## The turn (visual beats, 11 s per GDD 6; skippable from the second time)
0 s cake 5 lands in Spud's lap and is grey and furry (Slipping, then Flat face); 1 s the Turn preset tweens
saturation down over 4 s; 2 s the fridge note unfolds big on screen; 4 s soft grey fuzz creeps 20 studs across the
floor from under the cellar door and stops; 5.5 s Spud strains to stand, the chair lifts with him, Determined face;
7 s the camera pulls up once (4 s) to show the shaft above the fridge fading into dark and the tiny CakePink glow of
tonight's cake at the very top, then returns to the chair with the SPUD GETS UP stamp; 11 s control returns on the
counter.

## Camera framing (fair camera; the UI engineer owns the code)
- Side-on, FieldOfView 30 from far away (low perspective, clean 2D read; the backdrop still parallaxes).
- Rest: chair at 40 % from the bottom of the screen, 50 studs of world visible vertically, at least 25 studs above
  the chair. **Hanging** (tine planted and the chair off the ground): zoom out to 70 studs over 0.6 s. Never cut.
- Horizontal: centre on the chair, biased 30 % toward the fork tip; dead zone 3 studs so small hauls don't wobble it.
- **Falling:** follow with a 0.15 s lag and zoom out to 90 studs with a downward bias so the landing is visible
  before Spud hits it. Speed lines (white, 0.6 transparency, vertical streaks at the screen edges) after 1 s of fall.
- **Landing:** dust ring in the zone's wall colour, a camera shake only over 40 studs (0.2 s, 0.3 studs). No shake
  ever during normal play.
- Phone: the same world height on screen (landscape is short, so the chair sits at 36 % on phones).

## Fall effects (the comedy and the sting)
Falling Spud gets the Falling face, a whistle-y trail (Trail on the chair, NoteCream, 0.3 s), and the HUD shows a
quiet height-lost counter ("-42") in Ink handwriting on a paper tag under the height bar for 3 s after landing (no
red, no "FAIL"). After a 40+ stud fall a note **flutters down**: a 2.4 x 1.6 paper card swaying side to side (period
1.4 s), landing face-up 4 studs from the chair, glowing pin, readable at once.

## Handwritten notes (the narrator)
- **In the world:** a NoteCream card (2.4 x 1.6, 0.1 thick) at a random-looking but fixed tilt (-6 to +6 degrees), faint
  ruled lines, a torn top edge (mesh) or plain card (fallback), a heart-shaped pin (CakePink is the goal, so pins
  are **MumLilac Neon**), text in a SurfaceGui. Notes sit on the near wall (z +5) beside the holds, never on them.
- **On screen (when read):** a card bottom-centre, 420 x 150 (phone 340 x 130), rotated -2 degrees, paper texture
  drawn with Frames (ruled lines at 0.85 transparency), shadow below. It never covers the chair (it moves to the top
  if the chair is in the bottom third), never pauses play, fades after the GDD's time or on tap.
- **Hands (fonts):** Mum = `PatrickHand` (her shouty lines "GET UP." in `PermanentMarker`). Kin (ancestors, `Hand = "Kin"` in Content.luau) = `IndieFlower`
  on old paper (Parchment 238, 222, 186). Your previous Spud (rebirth notes) = `PatrickHand` with a small potato
  doodle and the variety's name signed. Text Ink, size 26-30 (phone min 22).

## UI look (phone first, minimal)
| Token | Value |
|-------|-------|
| Fonts | `FredokaOne`: numbers, titles, buttons. `GothamBold`: small labels. Notes as above |
| Panels | NoteCream at 0.04 transparency, corner 14, UIStroke 3 Ink, padding 12, a soft Ink shadow (0.75 transparency, 0, 4) |
| Text | Ink on paper; on the world: white with a 2 px Ink stroke. Min 18 px on phone |
| Height bar | left edge, 14 wide, 60 % of screen height; zone bands in each zone's Wall colour, Ink ticks, Spud head icon (current), a ghost head (best), CakePink cake at the top. Kit ProgressMap |
| Height number | under the bar: FredokaOne 28 "312" + a small "studs"/GDD unit |
| Crumbs chip | top-right, CrumbGold glyph + FredokaOne 26; hidden until the first crumb |
| Menu | one 56 px round button top-right (three lines glyph): Shop, Boards, Settings (mouse sensitivity, invert), Notes collection |
| Touch | HOLD: 128 px circle bottom-left, NoteCream face, Ink stroke 4, a fork-tines glyph made of 4 Frames; pressed = GripHoney fill + scale 0.94. Aim pad: the right 55 % of the screen, invisible; a 72 px faint ring (white, 0.7) shows where the thumb is and a dot for the drag |
| Buttons | min 56 px on touch (above the 44 px rule), FredokaOne 24, NoteCream with Ink stroke; primary actions CakePink only for "eat/rebirth" moments, CrumbGold for buying |
| Nothing else | no always-on quest list, no timers, no ads in the climb. Every always-on element is a HudLayout slot |

## Model list (for the world-builder)
**M1** = core build (prologue, turn, zones 1-2, test rebirth). "Mesh" = our own GLB from `assets/<set>/build.py`
(006's `assets/meshlib.py` shim over 003's meshkit + `scripts/mesh_glb.py`; copy 006's `Models/Mesh.luau` loader
pattern and `MeshIds.luau`). Every mesh has a **part fallback** (budget in the last column) used while moderation is
pending or if LoadAsset fails; the fallback must still pass the stand-out and material rules. Pivot: base centre,
facing -Z (toward the camera). Tri caps: hero 10k, props 3k, no mesh over 20k; textures 1024 (2048 for zone skins).

| Model | Function | M1 | Size (studs) | Mesh nodes / primitives fallback | Tris / fallback parts | Reuse |
|---|---|---|---|---|---|---|
| Spud | `Models.Spud.build(skin)` | core | 3 x 3.6 x 2.6 | mesh: Body, Sprout, ArmL/R, HandL/R, face nodes above, Roots / Ball body, 2 Ball eyes + Ball pupils, Block lids and brows, 4 Block mouths, Cylinder arms, Wedge sprout leaves | 9k / 26 | loader 006 |
| Spud faces | `Models.Spud.setFace(model, expr)` | core | | code only: node visibility and CFrames from `Theme.Spud.Faces` | | new |
| Chair | `Models.Chair.build(skin)` | core | 4.5 x 6 x 3.5 | mesh nodes above / Block seat + back with Wedge bevels, Cylinder lift, 5 Block star legs, 5 Ball casters, 2 Block arms | 6k / 15 | new |
| Fork | `Models.Fork.build(skin)` | core | 9 reach, head 1.6 | mesh / Cylinder shaft, Block head, 4 Cylinder tines with Ball tips, Cylinder handle | 2k / 9 | new |
| Cakes | `Models.Cake.build(kind)` | core | 2 x 1.6 x 2 | mesh kit (6 kinds + Cherry + Candle) / Cylinder or Wedge body, Block frosting, Ball cherry, Neon ring | 2k / 6 | new |
| Note card | `Models.Note.build(text, hand)` | core | 2.4 x 1.6 x 0.1 | Block card + SurfaceGui, Ball pin (Neon) | 1 mesh / 3 | new |
| Play surfaces | `Models.Course.buildZone(n)` | core | polygons | mesh per zone ("skin" GLB from the polygon file: extruded, bevelled, lip teeth / streaks / quilting / drooping, Ink edge band) / per convex polygon: Block + Wedge pairs, a lip Block in the class material, an Ink edge Block | 60k per zone (split into 20k nodes) / 6 per polygon | new |
| Swing root | `Models.Course.root(len)` | M2 | 0.8 x len | mesh / 1 Ball knot + 1 Cylinder per 4 studs, 2 Wedge buds | 1.5k / 8 | new |
| Rot board | `Models.Course.rot(w)` | M2 | w x 1 | mesh with 3 crack stages (nodes) / Block + 2 Block droops + ParticleEmitter motes | 1k / 5 | new |
| Spring pad | `Models.Course.spring(w)` | M2 | w x 1.6 | mesh / Block + Cylinder coils + Ball bulge | 1.5k / 8 | new |
| Kitchen kit | `Models.Kitchen.*` | core | room 120 x 40 | mesh kit: Fridge (14 tall, the turn note), Table, Dishwasher (open), Shelves, Calendar (thousands of crosses, painted), Window with moon, Cellar door, Floor checker / fallback per prop | 3k each / 15 each | new |
| Pantry kit | `Models.Pantry.*` | core | | Jars S/M/L (glass look, painted jam), Cans, Shelf runs, **"Cakes for Spud" jar** (landmark) | 2k each / 10 | new |
| Rebirth sprout | `Models.Spud.seed()` | core | 1 x 1.2 | the Spud mesh scaled 0.35 with lids closed / 1 Ball + 2 Wedge leaves | 0 / 3 | Spud |
| Sleeper | `Models.Spud.sleeper(id)` | M2 | as Spud | Spud mesh + Sleeper texture + `Sleeper` GLB (Nightcap, Blanket, props) / Spud fallback grey + Block blanket | 3k extra / 32 | Spud |
| Mum in bloom | `Models.Mum.build()` | M2 (M1 test summit: a closed flower bud on a pot) | 4 x 7 x 3 | mesh: Body, Face nodes, Stalks, Flowers x5, Vine / Ball body, Cylinder stalks, 5 x (5 Wedge petals + Neon Ball) | 10k / 40 | new |
| Laundry, Stairwell, Attic, Roof kits | `Models.Laundry.*` etc. | M2 | | per pitch table: pipes, socks, washer, tiny clothes; banister, rooted chairs; beams, dust sheets, bulbs, Mum's chair, broken window; slates, chimney, weathervane, moon disc, garden bed | 3k each / 15 each | new |
| House impostor | `Models.Course.impostor()` | core | 140 x 950 | one low-poly mesh of the whole house's silhouette and windows, z +80, Persistent; fallback 12 Blocks | 4k / 12 | 006 idea |
| Golden Crumb | `Models.Crumb.build()` | M2 | 0.8 | Ball, CrumbGold Neon, sparkle | 0 / 1 | new |
REQUEST for gameplay-engineer / game-designer: keep the climb polygons in `src/shared/Course/zone<N>.json` (Rojo
makes `.json` a ModuleScript) with `{ points = {...}, class = "grip"|"slip"|"spring"|"root"|"rot", surface = "wood"|... }`
so `assets/course/build.py` extrudes the exact same shapes.

### Mesh plan (first and in this order; show one finished area early, per the 006 [USER] lesson)
1. Spud + chair + fork (one GLB each; preview at 60 px with every face). 2. Cakes kit. 3. The Kitchen as the quality
sample: kit + Zone 1 skin, preview it against the 10-point checklist below before any other zone. 4. Pantry.
Textures: hand-painted, baked AO (25-35 % darker in creases), edge highlights 8 % lighter, no high-frequency noise,
no PBR maps (TextureID only, phone memory). MeshParts: SmoothPlastic, Color white, CanCollide false (our own 2D
physics needs no Roblox collision), CastShadow on for Spud/chair/hero props, off under 2 studs.
**Checklist:** greyscale material read; play vs backdrop at 64 px; Spud's face reads at 60 px; only one CakePink thing
per screen; nothing scary; shaded sides never black; no texture above 2048; under 250k visible tris; under the parts budget.

## Budgets (phone first)
- **Parts:** 6,000 max in workspace. Plan: prologue 500, each zone 650 (x6 = 3,900), garden 300, Spud set 70 (or
  fallback 50), impostor and sky 40, reserve 1,190. MeshParts count as parts.
- **Streaming by zone (client):** only the camera's zone and its neighbours (and the prologue while below zone 1)
  sit in `workspace.World`; the others are parented out on the client (server builds all; the client hides). The
  impostor stays so the tower always reads when zoomed out. Swap with a 40-stud hysteresis band so nothing pops on
  screen.
- **Frame rate:** under 250k visible triangles, at most 6 PointLights, at most 4 ParticleEmitters active (Rate under
  20), no transparent layers stacked deeper than 2, no SurfaceAppearance, no Blur or DepthOfField in play.

## Layout notes (for the world-builder; y = height, x = across, the GDD's numbers win)
- **Prologue kitchen (GDD 5):** wood-board floor y 0, x -60..70; the cellar door (where the grey creeps) in the left
  wall at x -58, low and soft; the window with the moon behind. Spud's chair starts pinned at the hearth, x -45.
  Glazed pink tiles x -34..-28; table top x -26..-14 at y 7 (legs are backdrop); step stool x -4..4 (steps y 3 and
  6); the open dishwasher pit x 4..16 (metal racks, floor y 1.5); counter x 16..56, top y 6, glossy doors below;
  the fridge x 56..66, 14 tall, glossy with a domed top, the furry cake 5 on top; a 3-stud gap to the wall at x 70.
  Above the fridge the shaft rises; the turn's camera pull shows it.
- **The shaft:** 60 wide inner climb (x 10..70, side walls are slip paint) with backdrop walls at z +12. Zone lines
  at y 0 / 170 / 310 / 470 / 620 / 770 / 900 (Z1 0-170, Z2 170-310, Z3 310-470, Z4 470-620, Z5 620-770, Z6 770-900
  outside wall, Garden 900-930). In Zone 1, **x 48..70 above the fridge stays an open drop**: nothing but the
  kitchen window behind it, so the Fridge Lip fall reads from above. Zone lines get a 6-stud
  transition band of mixed materials and a change of wall colour so the player feels the new zone at once.
- **Landmarks (one per zone, big, on the near wall, visible from the zone below when zoomed out):** Z1 the giant
  calendar; Z2 the "Cakes for Spud" jar lit from behind; Z3 the chute mouth and the sock line; Z4 Grandspud's chair
  with the long root; Z5 Mum's empty chair in the moon beam under the broken window; Z6 the weathervane against the
  moon; top: Mum's garden glow.
- **Colour draws the eye to the goal:** tonight's cake is a CakePink Neon point at the very top that shows through
  gaps whenever the camera is zoomed out (a small always-visible glow billboard), so "up" always has a target. In
  each zone the route's next hold gets the warm accent light; dead ends and Golden Crumb ledges stay in the cooler
  shadow side so the safe line and the risky line read differently.
- **Signature falls** (Fridge Lip, Jam Jar Stack, Sock Line, Grandspud's Swing, Soft Boards, Weathervane) are
  framed so that from the top of each, the player can see far down: no ceiling directly above the drop, open sides.

## Store art (two lines)
- **Icon:** Spud's face huge and straining, cheeks puffed, gripping the fork that's planted in a pink-frosted cake
  edge, on a BlushPink-to-midnight background, with a tiny grey sleeping Spud in the dark top corner. No text.
- **Thumbnail:** Spud dangles from his fork over the bright pink kitchen; above, the stairwell fades dim and blue,
  a grey Spud sleeps, the moon and a pink cake glow at the top; **SPUD GETS UP** in big FredokaOne NoteCream with Ink.

## Images (optional; the game looks complete without them)
`ImageIds.Logo`, `ImageIds.Skin*` (Russet, Sweet, Purple, Golden, HashBrown, Sleeper body textures if not in the
mesh upload). All 0 until approved; fallbacks are the base texture tinted with the skin colour.
