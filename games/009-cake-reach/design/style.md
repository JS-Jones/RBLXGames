# Style guide: Walrus Wants Cake (009)

**Mood words:** grumpy, snug, briny. A handmade stop-motion set at dusk, at the bottom of a lighthouse. Mirrored in `src/shared/Theme.luau`.
**Binding:** shared genre = seated reach + physics + broad clay look. Everything below is ours. Never trace or upload reference frames.

## 1. Mortimer, the starter (show the owner first)
- **Who:** Mortimer, a retired lighthouse keeper walrus. Forty years on the job without once leaving his bathtub. Not lazy, he says, *committed*.
- **Silhouette:** one big pear-shaped lump, widest at the belly. No neck: the head grows straight out of the shoulders. Reads in one shape at 50 studs: a dome, two white tusks and a moustache. Head 3.2 wide, body 6.4 wide, 9 studs tall seated (top of the hat). Small head and huge body read as "solid and settled", never as a fat joke.
- **Face:** tiny black bead eyes (0.18 stud) under **heavy drooping lids** with a thick brow fold over them. The left lid always sits a bit lower. A huge two-lobed **moustache pad** with bristle dimples (pressed holes, not hairs). Long ivory **tusks**, the left one chipped short. A little lower lip that pouts out under the moustache. The face stays deadpan: the lids, the brow and a moustache puff carry every mood.
- **Surface:** sculpted **clay**, dusty rose-cinnamon (`Hide`) with a paler muzzle (`HideLight`). Normal map has thumbprint swirls, tool scrapes following the folds, deep neck and belly wrinkles, and a few warts. Base colour varies ±6 % and has baked AO in the creases. Tusks are smoother and satin, with hairline cracks.
- **Signature item:** a **too-small knitted bobble hat** in saffron with one navy stripe. The bobble wobbles on every lean, so it shows every mood.
- **Seat:** a **navy cast-iron clawfoot bathtub** with brass claw feet and taps, cold water to his belly (flat teal surface plus a clay drip ring), and a towel over the back rim. He leans over the rim to reach the floor. The rim squashes his belly, which is the comedy.
- **Flipper grip (readable from the camera):** each fore-flipper has 2 meshes: a paddle (5 nail bumps) and a tip that curls on a hinge. **Grab** turns the palm toward the camera (pale `HideLight` palm against a darker back) and curls the tip 75° over the object at `GripAttachment`. **Fork:** the handle is rope-wound and ends in a big **cork ball**. The curled tip closes around the rope with the cork just behind the paddle. From the camera you read pale curl, cork ball, then the brass shaft. **Round things** (floats, cups) sit cradled palm-up.
- **Expressions and poses** (`Theme.Walrus.Expressions`). Lids, brow and moustache are moving MeshParts, not decals:

| Key | When | Look |
|---|---|---|
| Idle | nothing for 4 s | lids at 60 %, slow blink, taps a nail on the rim |
| Bored | nothing for 15 s | big sigh that puffs the moustache, looks at the camera, drums both flippers |
| Strain | arm at full stretch | lids screwed shut, cheeks puffed, moustache bristles up, tusks forward, hat slips |
| Bend | reaching below the rim | belly squashes on the rim, head tilts, tongue tip out, one eye open |
| Grab | picks something up | brow lifts a little, lids at 40 % (smug) |
| NearMiss | cake within 1 stud, then lost | eyes fully open for 0.3 s, then lids sink slowly, flat stare at the camera |
| Smash | something breaks | flinches with eyes shut and moustache flat, then glares at the shards |
| Tipped | table or trolley falls over | covers his face with one flipper, peeks through the gap |
| Floor | cake on the floor | long look down, then nose up and head turned away: refuses |
| Sulk | 3 fails in a row | flippers folded on his belly, lids almost shut, slaps the water once |
| Win | cake reaches him | eyes close in bliss, moustache lifts, one gulp, small burp, the bobble bounces |

## 2. The room: the Keeper's Bath, bottom of a lighthouse
- **Story:** Mortimer moved his bath into the lighthouse's ground-floor store room so he would never have to climb down to it. Someone left him a birthday cake on the tea trolley. Right across the room, of course.
- **Layout mood:** a **curved** whitewashed stone wall (the tower's inside) closes the back. The lower third is glazed **teal tiles**, each set slightly crooked. An iron **spiral stair** climbs out of frame on the far right and is a landmark. A round **porthole window** at centre-back shows a dusk sea, and its cold blue light falls on the cake area. Shelves of **glass fishing floats** in rope nets hang on the wall. A ship's lantern hangs left. The floor is hexagonal **terracotta tiles**, and a coiled rope mat sits under the tub.
- **Composition (side-on camera):** tub and Mortimer on the left third. Cake on the right third, at Mortimer's eye height or a little above. The porthole and the lantern pool frame the cake, so the brightest value and the only pink on screen are there. Everything else is mid to dark teal, navy, terracotta and rope.
- **Banned (reference):** yellow damask wallpaper, honey pots, a dark cupboard, a red armchair, a checked rug, a plain square wooden table, a brown bear.

## 3. Palette (one job each)
| Token | RGB | Job |
|---|---|---|
| CakePink / CakeCream / Cherry | 255,104,140 / 255,246,232 / 230,30,64 | **THE GOAL only.** The brightest and only pink on screen |
| Hide / HideLight / HideDark | 168,110,98 / 214,170,150 / 104,62,58 | Mortimer (palm and muzzle light) |
| TileTeal / Plaster | 34,86,90 / 126,132,122 | Room shell: cool, recedes |
| Terracotta | 142,78,56 | Floor: warm ground for long shadows |
| Navy / Brass | 40,52,78 / 190,140,64 | Furniture and tools (tub, trolley, fork, lantern) |
| GlassGreen / GlassAmber | 70,150,110 / 214,130,40 | Breakables (floats, bottles). Translucent-looking, with a bright rim |
| Ink / Paper | 28,26,32 / 244,234,212 | Lettering and UI |

## 4. Materials and light (handmade in Roblox)
- **Meshes, not blocks:** every visible model is our own textured MeshPart, built with `scripts/mesh_glb.py`. Use the SDF/clay sculpt pipeline from 007 (`games/007-spud-gets-up/assets/common.py`) for Mortimer and the soft props, and `games/008-fork-duel/assets/hs.py` (lathe and loft) for the tub, floats, bottles, cups and fork. Each mesh gets base colour + `normal_png` + `mr_png` (SurfaceAppearance).
- **Hand marks:** thumbprint swirl stamps (concentric ellipse ridges, 3–8 per surface), directional tool scrapes along the form, 1–2 % noise wobble on vertices, **no perfectly straight edges or rows**. Legs lean 1–3°, tiles turn ±2°, shelves sag. Fat bevels everywhere (≥ 0.08 stud). Wood gets carved grain and the clay gets fingerprints, but both feel modelled by hand.
- **Roughness:** clay 0.75, felt and knit 0.95, glazed tile and tub enamel 0.35, brass 0.4 (metal 1), glass 0.1. Do not use Roblox Neon except the porthole's sea glow and the lantern flame.
- **Texture sizes (fast on phones):** Mortimer 1024² colour + 512² normal and MR for the body, 512² for the head detail sheet. Furniture 512², props 256², tiling wall and floor sheets 512² repeated by UV. Total unique texture memory ≤ 16 MB. If the uploads aren't approved yet, swap in Parts in the same colours with Fabric, Slate or Metal material, never grey defaults.
- **Light:** the key light is the **low sun** coming from camera-left (rotate the set to suit, not the sun): ClockTime 17.4, Brightness 2.2, warm (`Lamp`). Shadows run long to the right across the floor and up the curved wall. Fill is cool dusk Ambient. The lantern has a warm PointLight (range 14). Above the cake goes a soft warm PointLight (range 7, brightness 1.2) so the cake always glows a little. Values are in `Theme.Lighting`. ShadowMap is fine, because the sun casts the shadows.

## 5. Shared chubby body plan (every character plays alike)
- **Fixed (`Theme.Rig`):** seat cushion height 3.0, hip pivot (0,3.2,0), shoulders at (±1.6,6.4,0), upper arm 2.2 + forearm 2.0 + hand 0.9 = grip point, lean limits (forward 55°, side 40°, down to the floor). Same collision capsule (6.4 × 8), head pivot height, `GripAttachment` and arm joint names. Belly width ≥ 1.4 × shoulder width, so every character is round.
- **May vary:** head shape, belly shape inside the capsule, surface and material, clothing and signature item, the seat's look (same top height and footprint 8 × 5), expression set (the same 11 keys), voice lines and win gulp.
- **Must not vary:** reach, grip point, arm speed, physics mass, seat height, camera framing.

| Character | Look | Unlock |
|---|---|---|
| **Mortimer** (walrus) | Clay pear with tusks and moustache, bobble hat, navy clawfoot tub. Deadpan, put-upon. | Starter |
| **Prudence** (hedgehog) | A perfect felt ball of quills with cat-eye glasses on a chain, a teacup-shaped chair. Prim and fussy. | Win 3 levels |
| **Pip** (penguin chick) | A grey fluffy felt egg shape with a too-big scarf, an egg-cup seat. Impatient, stamps both feet. | Break 50 things in total |
| **Bartleby** (toad) | A wide, flat, warty, glossy clay dome with a bottle-cap crown, a mushroom pouffe. Pompous. | Find the hidden bottle cap in the room |
| **Yuzu** (capybara) | A long low loaf of fuzzy felt with a citrus on his head, a hot-water-bottle beanbag. Unbothered. | Drop the cake 25 times (comfort prize) |
| **Dolores** (hippo) | A tall pear with a huge muzzle in glazed lilac clay, a feather boa, a velvet opera box seat. Dramatic. | Win a level by catching a thrown cake |

## 6. Props (rules plus a first list; the engineer sets the positions)
- **Rules:** chunky and readable at 40 studs. Every breakable is glass or ceramic and reads as fragile, and none is a pot or jar. Breakables break into 4–6 big curved shards that stay on the floor. The cake holder is always physical, can tip, and stands at or above Mortimer's eye height. Props ≤ 15 MeshParts, heroes ≤ 40, the room shell ≤ 30.
- **First list** (`Models.*`, core = ★):
  - ★Walrus (40)
  - ★Bathtub 8×4×3 (10)
  - ★Cake 1.4 wedge: pink sponge with cream layers, a cherry and a drip (4)
  - ★Plate 2 Ø, cream with a navy rim (1)
  - ★TeaTrolley 4×3.2×2.4: navy two-tier, brass rail, 4 castors, rolls and tips (10)
  - ★ToastingFork 12 long: brass, three tines (one crooked), rope grip, cork ball (4)
  - ★GlassFloat 1.2 Ø: green or amber, rope net (2)
  - ★MilkBottle 0.6×1.6: tall, topples (1)
  - TeacupStack: 3–5 cups, wobbles (1 each)
  - RubberDuck: bouncy, never breaks (1)
  - LobsterPot stool: wicker cage 2.4 (3)
  - RopeMat (1)
  - Lantern + PointLight (3)
  - FloatShelf (4)
  - SpiralStair (8)
  - Porthole (3)
  - RoomShell (30)

## 7. On screen
- **Subtitles:** `PatrickHand` in Ink on a **torn paper strip** (Paper) pinned bottom-left by a brass tack and tilted -1.5°. A small `SpecialElite` "MORTIMER:" tag comes before the line. Short and dry, one line at a time, 3 s each. Never centred white text between dashes.
- **HUD (minimal):** a logbook tag top-left ("Log 12" plus tally marks, `SpecialElite`) and a level name on a hanging luggage tag. Round brass buttons: Reset 64 px, mobile Grab 96 px (all ≥ 44 px). Corner radius 10, stroke 2 in Ink. Nothing else on screen.
- **Title:** "WALRUS WANTS CAKE" in `PermanentMarker` cream on a navy ship's nameboard with brass screws, the cake wedge as the apostrophe slot. The icon shows Mortimer's strained face, fork out, the cake glowing at the edge.
- **Name candidates** (Roblox search, 2026-12-31, no matches): **Walrus Wants Cake** (lead), **Don't Make Me Get Up**, **Mortimer Wants Cake**.

## 8. Reviewer checklist: nobody can mistake this for the reference
1. The character is a pink-brown clay walrus with tusks and a moustache. No fur, and no bear anywhere.
2. The seat is a navy clawfoot bathtub with water. No armchair, and no red seat on screen.
3. The back wall is curved stone with teal tiles. No wallpaper pattern, and no yellow-cream wall.
4. The breakables are glass floats, bottles and teacups. No pots or jars.
5. The cake sits on a wheeled navy tea trolley. No plain square wooden table.
6. The long tool is a brass toasting fork with a rope grip and a cork ball.
7. Landmarks are visible: the spiral stair, the porthole sea, the lantern. No cupboard.
8. The overall hue is cool teal and navy with one warm sun pool. The pink cake is the brightest thing on screen.
9. Subtitles sit on a torn paper strip with a speaker tag, bottom-left.
10. No reference frame, colour pick, line, sound or traced shape is in the repo (`git log` and asset folders checked).
