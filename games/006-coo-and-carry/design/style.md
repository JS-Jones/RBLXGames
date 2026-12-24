# Style guide: Coo & Carry (v1, Phase 2, 2026-12-24)

Owner: art-director. Mirrored token for token in `src/shared/Theme.luau`. Builds on `pitch.md` + `decisions.md`; the
GDD's numbers (speeds, radii, timings) win over any number here that isn't visual. The rolled "Pure black and white"
is M2 only (inside storm cells); M1 is full colour.

## Mood words (3)
**Sunny, chunky, storybook.** A picture-book countryside on a bright summer afternoon, seen from a pigeon's back:
patchwork fields, five toy towns that each own ONE colour, puffy clouds you can fly over, and a plump postie pigeon
hauling a ridiculous wobbling crate tower. The comedy lives in the pigeon, the tower and the townsfolk's faces.

## The 5 visuals that make the Gate C first impression (build these best, in this order)
1. **The pigeon and its crate tower:** the 004 pigeon mesh with a blue postie cap, a brass leg tube with a red cap
   when it holds a letter, and a tower of tinted crates that sways in turns and pops its top crate on a hit.
2. **The delivery moment:** shutters swing open, the recipient leans out, the speech bubble lands, they react with
   their whole body (pose + face + glyph pop) and gold coins arc from the window to you.
3. **Towns from the air:** every roof in a town is its colour, and one landmark silhouette (clock tower, windmill,
   lighthouse, teapot, cheese mountain) can be named from 1,000 studs, seen below the puffy Cloud Line.
4. **The market read:** big crate piles (cheap) and big throbbing want bubbles (pays), and the compass's two targets
   (red letter diamond, gold buyer coin) so the detour decision is visible.
5. **Danger you can see and beat:** the hawk's shadow, shrinking ring and dive, and a glowing crate falling off a
   tower that you can swoop in and catch.

## Palette
### Core (8 tokens, each with ONE job)
| Token | Hex | RGB | Job |
|-------|-----|-----|-----|
| SealRed | #DC2638 | 220, 38, 56 | **Letters only.** Wax seals, the letter target (compass diamond, window beam), the leg-tube cap while a letter is inside, DELIVERED! stamp. Never on roofs, goods or danger |
| CoinGold | #FFC428 | 255, 196, 40 | **Money only.** Coins, the best-buyer target (compass coin, chute beam), payouts, SELL, Market Flash rims, the Big Order beacon |
| DashCyan | #40D6FF | 64, 214, 255 | **Pigeon moves.** DASH streak and button, DODGE!, tailwind ribbons, the intro rings |
| SproutGreen | #6EDC5A | 110, 220, 90 | **Safety.** Fledgling sprout, SAFE chip inside a town's Safe Roof, Ruffled chip, HOME button, ON THE WAY + chip |
| PostBlue | #3460C8 | 52, 96, 200 | **The post service.** The pigeon's cap, Post Boards' headers, the Post Office, BUY buttons, NPC Postbird caps' brim |
| Cream | #FAF0DA | 250, 240, 218 | walls of every town, paper, envelopes, UI panels. The neutral that makes town colours pop |
| Meadow | #7CC454 | 124, 196, 84 | the ground. Brighter and yellower than tree crowns so props read on it |
| Ink | #2C243C | 44, 36, 60 | outlines, UI strokes, text, pupils, threat glyphs (see "Danger language") |

### Town colours (one strong identity each; roofs, awnings, flags, bunting, the town's half of UI)
| Town | Token | Hex | Dark trim | Landmark (silhouette) |
|------|-------|-----|-----------|-----------------------|
| Crumbsby (home) | Toast | #F58C2C | #B85A1C | **Clock Tower**: a tall square tower with a pointed roof and 4 white clock faces |
| Millwhistle | Lavender | #9670E2 | #6446AA | **Windmill**: a fat tower with a giant turning X of sails |
| Gullhaven | SeaTeal | #18B8B2 | #0E7E7A | **Lighthouse**: teal and white bands on a cliff, a glowing lamp room |
| Saucerton | Rose | #F66EAA | #BC3E78 | **Grand Teapot**: a giant pink teapot house with a spout and handle |
| Rindleford | Cheese | #FFCE3C | #D69A1C | **Cheese Mountain**: a giant yellow cheese wedge with holes, poking through the Cloud Line |
No two towns share a hue family; colour-blind players get the silhouette (it's the real cue, colour is the second).
Cheese yellow is matte (SmoothPlastic); CoinGold only ever appears as Neon, coins or UI, so the two never meet as equals.

### Goods (crate tint, icon colours, UI glyph)
| Good | Crate tint | Icon (primitives) | Colours |
|------|-----------|-------------------|---------|
| Crusts | #E8A85C | loaf: squashed Ball + darker top Ball | crust #C87A34, crumb #F4D296 |
| Seeds | #C8B07C | sack: squashed Ball + tie Cylinder + 2 sprout Wedges | sack #D8C08C, sprout #6EBE46 |
| Fish | #6EA8DC | stretched Ball + tail Wedge pair + eye Ball | scale #8CB8E0, belly #E6F0FA |
| Teacups | #F4A0C4 | cup Cylinder + band + saucer Cylinder + handle | china #FFFFFF, band #F66EAA |
| Cheese | #FFD250 | Wedge + 2 darker hole Cylinders | cheese #FFD250, hole #E0A82C |
Crates are 1 part each: WoodPlanks tinted the crate colour, with the goods glyph drawn on 2 faces (SurfaceGui
Frames, no images). Teacup crates add a white "fragile" crack glyph.

### Support (scenery and details only)
Bark #6C4C34 / Leaf #3C9C48 (tree crowns, darker than Meadow) / Hedge #2E8040 / Straw #DCB46E / Sand #ECD6A0
(roads, beaches) / Sea #34A0E2 / SeaDeep #2478C0 / Foam #F4FAFF / Rock #807A8E (cool purple-grey, Slate) /
RockDark #5A5468 / Cloud #FFFFFF / CloudShade #E4ECF8 / Brass #D2A23C (Metal) / Leather #96603A / Smoke #E8EAEE /
Skin tones (5): #FFDCC0, #F0BE96, #D29A6E, #A06E4A, #6E4A32 / Hawk: HawkBrown #7A4E30, HawkCream #ECD6AA,
HawkBeak #FFB428.

**Hue balance:** blue sky + Meadow ground + Cream walls + one town colour per town + tiny saturated accents.
Red, gold and cyan appear only for their jobs, so the eye snaps to them.

## Materials (4 + brass Metal + Neon)
| Material | Use |
|----------|-----|
| SmoothPlastic | default: walls, roofs, characters, clouds, goods icons, sea, cheese |
| WoodPlanks | crates, Post Boards, market stalls, docks, boats, roosts, fences, the cart and basket |
| Grass | the big ground slabs and hills only |
| Slate | cliffs, Hawk Crag, rock ledges, the cheese mountain's rock base |
| Metal (brass only) | leg tube, Post Chute, town bells, the clock hands, weathervanes. Brass colour only |
| **Neon (accents only)** | target beams' cores, lighthouse lamp, Big Order beacon, intro rings, Market Flash rim. < 2 % of world volume; never a wall or a roof |
No Glass (it hides semi-transparent parts behind it); windows are Ink-blue SmoothPlastic insets. No ForceField.

## Lighting and atmosphere (`Theme.Lighting.Base`, sunny afternoon; towns must read at 1,000 studs)
| Setting | Value |
|---------|-------|
| Lighting | Technology Future, ClockTime 14, GeographicLatitude 35, Brightness 3.2, Ambient 132, 126, 120, OutdoorAmbient 162, 156, 148, EnvironmentDiffuseScale 0.8, EnvironmentSpecularScale 0.3, GlobalShadows true, ShadowSoftness 0.3, FogEnd 100000 (no fog: Atmosphere does distance) |
| Atmosphere | Density 0.2, Offset 0.05, Color 200, 226, 255, Decay 120, 160, 214, Glare 0.25, Haze 0.9. Far towns go soft blue but keep their colour; check from 1,000 studs and lower Density before shrinking landmarks |
| ColorCorrection | Brightness 0.02, Contrast 0.08, Saturation 0.25, TintColor 255, 250, 240 (storybook warm) |
| Bloom | Intensity 0.6, Size 24, Threshold 1.4 (only Neon and the sun bloom) |
| SunRays | Intensity 0.1, Spread 0.6 |
| Clouds | Terrain.Clouds Cover 0.45, Density 0.55, Color white (the far sky; the Cloud Line is parts, below) |
Layers over Base (client, partial, `Tween` seconds):
- **HighSky** (above the Cloud Line): Saturation 0.32, Contrast 0.12, Tint 240, 248, 255 (crisper, cooler), Atmosphere Density 0.15. Tween 0.6 s each way, with a cloud-wisp burst as you cross; **LowSky** restores the Base values.
- **Delivery**: Bloom Intensity 0.8 for 1 s (a warm glow on the window), no blur, no camera lock.
- **BigOrder** (the last 30 s of a Big Order): Tint pulses 255, 240, 210 at 1 Hz.
- **Home** (flying HOME to end a session): Saturation 0.15, Brightness 0.05 over 1.5 s under the iris-out.

## The sky: Cloud Line, tailwinds, thermals
- **Cloud Line** at y 180 (`Theme.Sky.CloudLineY`; the GDD's height wins). Shown 4 ways:
  1. **Cloud banks**: 50 flat-bottomed puffs (1 squashed base Ball + 3-4 Balls, Cloud with CloudShade bottoms) between y 170 and 195, Ø 60-140, about 15 % sky cover, strung along the town-to-town routes so every trip passes some. Never within 200 studs of a town centre (towns stay visible from above).
  2. **Crossing**: a client burst of 20 white wisp particles round the camera, a soft whoosh, the HighSky tween.
  3. **Altimeter**: a thin right-edge HUD bar with a cloud tick at the line, a hawk glyph above it, your bird dot.
  4. **High-sky air**: faint white wind-streak particles round the camera above the line (client, 12 streaks).
- **Tailwind ribbons** (x1.6): curved chains of Attachments with Beams, 10 studs wide, white at the edges to DashCyan
  in the middle, Transparency 0.5, with our own chevron texture scrolling along the flow (`ImageIds.WindChevron`;
  fallback: no texture, transparency pulsing 0.45-0.7 down the ribbon at 1.5 Hz). Wind streak particles along it.
  Between y 200 and 280, visible from below as moving streaks. Entering one: speed lines + a cyan wind ring burst.
- **Thermals**: columns Ø 40 that rise from warm spots (a sunflower patch, chimney clusters, a cliff) to y 280: a
  ParticleEmitter of spinning leaves, petals and sparkles (ThermalCream 255, 236, 180) drifting up, and one faint
  warm spiral Beam. The base spot is always marked by a sunflower patch, so players learn where to find them.

## Shapes and silhouette rules
1. **Chunky and soft.** Minimum detail 0.6 studs; roofs are 2 Wedges with a 0.6-stud overhang; houses are fat
   (16-30 studs), never thin. Round things (trees, clouds, bubbles, hills) are squashed Balls.
2. **One landmark per town owns the skyline,** 80-130 studs tall, in the town colour plus Cream, with a big town
   banner (town colour, Cream emblem glyph). Nothing else in a town is taller than half the landmark.
3. **Every roof in a town is the town colour,** so a town reads as one colour mass from the air. Walls are Cream,
   trim is the town's dark shade, doors are Bark.
4. **Danger is the only spiky, dark shape:** Hawk Crag is a jagged Rock spire, and hawks have sharp wedge wings.
   Everything friendly is round.
5. **The pigeon's tower is always readable:** crates are bright tints with dark wood edges, and the top crate (the
   one you'd lose) gets a white glint every 2 s while you're in the high sky.
6. **Persistent impostors** (StreamingEnabled): each town's 10-part impostor is its landmark silhouette in the town
   colour + a ground disc in the town colour, so the 1,000-stud read works before the town streams in.

## Characters
### The pigeon (player; mesh, reused)
- `MeshIds.Pigeon` from game 004 (owner-approved; nodes Body, Head, WingL, WingR, Tail; 6,150 tris) with its
  part fallback. Default skin Classic slate. Code poses from 004 (Glide, Flap, Dash, Dive, Idle), plus **Perch**
  (wings folded, head bob) and **Strain** (flap rate +20 % per 25 % load).
- **Postie cap** (3 parts welded to Head): PostBlue crown Ball (flattened), PostBlue brim Wedge, CoinGold badge Ball.
- **Satchel** (2 parts): Leather Block on the back + strap Block. The tower stands on it.
- **Leg tube** (2 parts): a Brass Metal Cylinder Ø 0.35 x 1.0 on the right leg; its cap Ball is SealRed when a
  letter is inside, Brass when empty. Satchel III adds the left-leg tube.
- **Fledgling**: a SproutGreen sprout (stem Cylinder + 2 leaf Wedges) on the head until Fledgling ends; the overhead
  tag shows the green shield. **Ruffled**: Body scale 1.1 (puffed), drifting white feather particles, green chip.
  **Dizzy**: 3 small Cheese-yellow stars orbiting the head (BillboardGui glyphs) for the Dizzy time.

### The crate tower
- One visible crate per 3 weight units (`Theme.Tower.WeightPerCrate`), max 15 crates; each crate 1.6 x 1.2 x 1.6,
  stacked in buy order (the top crate = the last bought = the one that pops). Mixed goods mix tints.
- Wobble (client, every crate): sway = sin(t x 2.2 + i x 0.45) x (0.04 + |turn rate| x 0.12) x i^1.3 studs, plus a lag
  spring on turns (stiffness 40, damping 6). Tops lean outwards in turns. CanCollide/CanQuery false (visual only).
- The camera pulls back by 0.6 x tower height, so the whole tower stays in view.
- A hit or snatch: the top crate springs up 3 studs and spins off (it becomes a loose item, below).

### NPC Postbirds (3)
The pigeon mesh in 004's Plain looks (Dove, Sparrow, Crow) with a Cream cap with a PostBlue brim and an overhead
"Postbird" tag (PostBlue). They carry towers like players, so you can see what to snatch.

### Hawks (mesh, new) and the hawk telegraph
- **Why a mesh:** the hawk is the main threat and is seen up close in the first minute. Part-built birds read as
  boxes; the threat needs a clean silhouette (broad pointed wings, hooked beak). The pigeon mesh recoloured reads
  as a brown pigeon, not a hawk.
- **Hawk mesh** `MeshIds.Hawk`: body 4 W x 3.4 H x 7 L, wingspan 16 (2.2 x pigeon), ≤ 6,000 tris, the SAME 5 nodes and
  pivot scheme as the pigeon (Body, Head, WingL, WingR, Tail), so 004's poses and Flight drive it. HawkBrown back
  and wings with Ink-dark tips, HawkCream barred chest, a big hooked HawkBeak beak, a heavy Ink brow, yellow eyes
  with big black pupils (cheeky-fierce, never scary). Generator `assets/hawk/build.py` reusing 004's
  `assets/meshlib.py` and `scripts/mesh_glb.py`. Part fallback `Models.Hawk.fallback()` ≤ 18 parts.
- **Telegraph (1.5 s, the GDD's time wins):** (1) the hawk's screech and its shadow (an Ink disc, 0.5 transparency)
  sliding onto your bird; (2) a ring round YOUR bird that shrinks from Ø 14 to Ø 5, white with an Ink outline,
  flashing faster as it closes; (3) a white "!" edge arrow pointing at the hawk if it's off screen. Dash in time:
  DODGE! (DashCyan stamp) and a feather puff from the hawk. A hit: feather poof + crates pop.
- **Danger language (decided):** red already means "your letter" (decisions 2), so threats are told by **white
  flash + Ink outline + motion**, never red: the shrinking ring (hawk), the glint (snatch), the edge arrow (both).
  "White flash with a black edge = something is coming, DASH now." This replaces the pitch's "red ring".

### The Snatch, loose items
- **Snatch glint (0.4 s, the victim's window):** a white 4-point star flash (BillboardGui, 6 studs, scale-pop) on the
  snatcher's beak, a sharp "ting", and the white/Ink edge arrow on the victim's screen pointing at the snatcher.
  Everyone else sees only the cyan dash streak. A counter: DODGE! for the victim, Dizzy stars on the snatcher and
  their top crate pops.
- **Loose crate:** spins, a white Highlight outline (Occluded), a warm PointLight and sparkles; a BillboardGui ring
  around it empties over the 4 s catch window. The victim sees a DashCyan "yours" chevron over it during the 1 s head
  start. Lands: a puff and it's gone. **Teacups** shatter: a burst of white and pink shard particles + a crash sound.
- **Loose letter:** a Cream envelope with a SealRed seal that flutters down slowly in a zigzag with a white Trail.
- Catch: CAUGHT! (white with an Ink stroke) and the crate snaps onto the catcher's tower. SNATCH! (CoinGold) for the snatcher.

### The 12 recipients (part-built toy figures)
- **Recipe** (≤ 14 parts; window recipients show from the waist up): head Ball 2.6 (skin), nose Ball, 2 eye Balls
  (white) + 2 pupils (Ink), a transparent **face card** with a SurfaceGui drawing mouth, brows and cheeks (it swaps
  expressions instantly), hair or hat (2-3 parts, the main identity), torso Block or Cylinder (outfit), 2 arms
  (Cylinders with Ball hands = 4), 1 signature prop. Full-body recipients (boat, field) add a legs Block.
- **Each recipient owns 1 outfit colour + 1 signature silhouette (hat/hair) + 1 prop,** never the town colour as the
  outfit (they'd vanish against their walls).
- **Their spot** (≤ 4 parts): a sill Block, 2 shutters (town colour, hinged; they swing open on arrival) and a
  flower box. Boat and field spots use that scenery instead.
| Id (pitch names; Content's ids win) | Town / spot | Look |
|---|---|---|
| GrannyPip | Crumbsby, clock tower window | white bun (2 Balls), round brass glasses, Lavender shawl, knitting needles |
| BakerCrumble | Crumbsby, bakery window | tall white chef hat, white apron over PostBlue, rolling pin (Crust Feud baker 1) |
| PostmasterGus | Roost Row, Post Office counter | PostBlue peaked cap, walrus moustache (Cream), satchel, the intro cart driver |
| Barnaby | Millwhistle, mill window | Pip's grandson: Toast cap worn backwards, freckles, a tin whistle |
| FarmerOats | Millwhistle, turnip field (full body) | wide straw hat, PostBlue overalls, a giant turnip |
| BakerDough | Millwhistle, mill bakery window | squat Toast chef hat, flour-white apron over Rose, wooden spoon (Crust Feud baker 2) |
| CaptainFlounder | Gullhaven, moored boat (full body) | navy captain's hat, huge Cream beard, Toast raincoat, a telescope |
| KeeperWick | Gullhaven, lighthouse balcony | Cheese-yellow sou'wester and raincoat, a lantern (farmer's pen pal) |
| Bess | Saucerton, teashop window | Toast hair in 2 bunches, SeaTeal dress, a teapot |
| MadameBrew | Saucerton, teapot balcony | enormous SeaTeal hat with a flower, pearls, a teacup |
| MayorBrie | Rindleford, town hall window | tall Ink top hat, CoinGold sash, a magnifying glass (Big Wheel whodunnit) |
| ShepherdFennel | Rindleford, chalet balcony | Lavender bobble hat, Leaf scarf, a crook |

### How reactions read without text (pose + face + glyph pop + sound; never only the bubble)
| Reaction | Pose (part tweens) | Face card | Glyph pop (BillboardGui, drawn with Frames) |
|---|---|---|---|
| Cheer | arms up, 2 hops | big open smile, brows up | confetti burst in the town colour + star |
| Gasp | lean back 15°, hands to cheeks | "O" mouth, brows high | white "!" |
| Stomp | 3 squash-stretch stomps, fists down | frown, brows down, pink cheeks | 2 steam puffs from the head |
| Faint | tilt back 70° in 0.4 s, arms out | pupils hide, "x x" eyes, wavy mouth | 3 spiral stars |
| Laugh | shake side to side at 6 Hz | "^ ^" eyes, open smile | bouncing music-note shapes |
| HappyCry | hands clasped, slow sway | wobbly smile | blue tear drops (particles) |
| Deadpan | dead still 1 s, then a slow head shake | flat brows, flat mouth, slow blink | "..." dots (Pip's punchline) |
| Sniff | lean in, nose up, head tilt | one brow up, side-eye | white "?" (a snatched letter's sniff test) |
The punchline's reaction always starts as the bubble's last line appears; Deadpan holds 1 s before the shake.

## The delivery moment (visual sequence; it never locks the player)
Arrive within the GDD's radius of the spot: shutters swing open (0.3 s), the recipient leans out 1.5 studs, a Cream
speech bubble (Ink stroke 3, tail to the mouth, FredokaOne, ≤ 2 lines of ≤ 28 characters) types out at 40 chars/s,
the reaction plays on the punchline, then 6-12 gold coins arc from the window to the bird with a "+18" stamp, and a
reply envelope (if any) flips into the tube with a click and a SealRed flash. Fly off mid-sentence and you still get
paid; the bubble finishes for anyone nearby. Arc finales add a whole-town cheer: confetti from every chimney.

## Towns, market, Post Board
- **Town kit** (per town, ≤ 480 parts): 18-24 houses (Cream body Block, 2 roof Wedges in the town colour, Bark door,
  2 Ink-blue windows, chimney: 6-7 parts), the landmark (≤ 70), the market (below), the Post Board, the bell frame,
  a cobble-coloured plaza slab, 2-3 washing lines, trees, the Safe Roof ring, the impostor.
- **Safe Roof ring**: 12 tall Bark poles at the safe radius with town-colour and Cream bunting between them (Beams,
  not parts). Inside, the HUD shows the green SAFE chip.
- **Market stall + perch rail**: a WoodPlanks stall with a striped awning (town colour / Cream, 4 stripes), and a
  long perch rail (town colour) along its roof edge: perch there and the trade panel opens.
- **Goods pile** (the town's own good, ≤ 12 parts): a pyramid of crates topped by a 2x goods icon and a little price
  flag. The whole model scales with stock (`Model:ScaleTo` from 0.5 empty to 1.6 full; huge = cheap). Readable from 300 studs.
- **Want bubbles** (2 per town, ≤ 6 parts each): a Cream thought bubble (squashed Ball 12 x 9 x 4 + 2 small tail
  Balls) 40 studs above the market, with the wanted good's icon inside and a BillboardGui multiplier ("x2.1",
  CoinGold, Ink stroke). It throbs (scale 1 + 0.08 x (mult - 1) at 1.2 Hz); the bigger it beats, the more it pays.
  **Market Flash**: the bubble's rim goes Neon CoinGold, it shakes, the town bell swings and a CoinGold Highlight
  outlines it for the Flash time.
- **Post Chute** (≤ 8 parts): a brass hopper and a slanted brass pipe into a coin cart. On sale, crates slide down
  it one by one, each with a "+14" CoinGold pop and a ka-ching; the chute rim glows Neon CoinGold while paying.
- **Post Board** (≤ 10 parts): a WoodPlanks board on 2 posts under a little town-colour roof, a PostBlue header
  plank, 3 pinned envelopes (Cream Block + SealRed seal Ball) drawn per player on the client. **Each envelope has a
  stripe in its destination town's colour + that town's glyph**, so "where" reads without text.
- **Bell frame** (≤ 6): 2 Bark posts, a crossbeam, a brass bell. Big Order: a CoinGold Neon beacon Beam rises from
  the bell town to y 600 (seen from anywhere), its bunting turns gold, the tally board SurfaceGui shows the race.

## Markers and the two targets (colour-blind safe)
| | Letter target (your letter's window) | Best buyer (for your load) |
|---|---|---|
| Colour | SealRed (dark, L≈48) | CoinGold (bright, L≈83): different even in greyscale |
| Shape | **diamond** 40 px | **circle** (coin) 40 px |
| Glyph | white envelope | Ink crate |
| Motion | blinks at 2 Hz | steady, its rim spins slowly |
| In world | a pulsing SealRed beam over the window, a floating envelope (2 parts) bobbing above it | a steady CoinGold beam over the Post Chute with a coin Billboard |
| Label | recipient name + distance ("Pip 640") | multiplier + distance ("x2.1 980") |
Both on the compass strip; off-strip they become edge arrows that keep their shape. Within 25° of each other the
SproutGreen chip **ON THE WAY +** appears between them. Never rely on hue alone anywhere in the game.

## World props
- **Giant Scarecrow** (centre, ≤ 70 parts, 130 tall): Bark post and crossbar, Straw tufts at sleeves and collar,
  a patchwork coat with one patch in each town's colour, a big pocket with a brass button (the M2 fence), a burlap
  sack head (Sand Ball) with an Ink stitched smile (SurfaceGui) and button eyes, a floppy wide hat. Perch spots on
  its arms. The map's compass point: every town sees it.
- **Hawk Crag** (≤ 70): a jagged Rock spire 220 tall (stacked rotated Slate Blocks and Wedges, RockDark bands),
  poking above the Cloud Line, a twig nest on top. The only dark spiky thing: it says "hawk country".
- **Cheese Mountain** (part of Rindleford's budget): huge Cheese Wedges with darker hole discs, a Rock base on the
  foothills, the town on a plateau at y ≈ 230 (above the Cloud Line). The Big Wheel's empty round plinth with a
  chalk outline sits on top (the whodunnit).
- **Windy Hill + Gus's cart** (≤ 40): a round grassy hill, the cart (WoodPlanks, 4 wheels) and the wicker basket whose
  lid pops; 3 DashCyan Neon intro rings (12 thin Blocks each) lead to the clock tower.
- **Roost Row**: a terraced lane east of Crumbsby with the Post Office (PostBlue facade, CoinGold sign, Gus's
  counter with 3 Kit booths: Satchel, Wings, Roost) and 12 plots (24 x 24), each with a name post and its tier:
  Twig (3) -> Nest (8) -> Loft (20) -> Dovecote (36: Cream round tower, stacked Cylinder roof, 6 Ink pigeon holes,
  brass weathervane, a flag). Visible to all.
- **Low-sky course** (below the Cloud Line, near towns): washing lines (a Beam rope + 4-6 laundry Blocks in the town
  colour and Cream), chimney smoke puffs (Smoke particles over an invisible sap zone), crumb trails (Crusts-coloured
  0.6 Balls with a sparkle, not gold).
- **Ground** (≤ 260): big Grass slabs (≤ 2,048 each), a patchwork of field strips (Meadow, Lavender-tinted, wheat
  Straw, cabbage Leaf) that look like a storybook quilt from the high sky, Sand roads linking the towns (guide lines
  from above), a river from Cheese Mountain to the sea with 4 bridges, the Sea (SmoothPlastic, Reflectance 0.05)
  east of Gullhaven with Foam strips at the shore, a ring of tall rounded edge hills.
- **Scenery**: puffy trees (trunk + 2-3 Leaf Balls), hedgerows, fences, 12 sheep (4 white puff Balls), sunflower
  patches at thermals, boats in Gullhaven.

## UI look (phone first)
| Token | Value |
|-------|-------|
| Fonts | FredokaOne: titles, numbers, stamps, speech bubbles. GothamBold: body and buttons. PatrickHand: the letter card's address and text only (≥ 24 px) |
| Panels | Paper Cream at 0.04 transparency, corner 16, UIStroke 3 Ink, padding 12, a soft drop shadow (Ink frame 0.75 transparency, offset 0, 4). Header ribbon in the context colour (the town colour when perched) |
| Text | Ink on paper; on the world: white with a 2 px Ink stroke. Min 18 px on phone |
| Buttons | Min 56 px on touch (≥ 44 rule). Flight cluster bottom-right: FLAP 120 px circle (white face, Ink stroke 4, wing glyph), DASH 96 px (white, DashCyan stroke 5, feather-arrow glyph, Ink radial cooldown wipe), HOME 64 px (white, SproutGreen stroke, house glyph; desaturated with a lock while carrying anything). Default thumbstick left |
| Trade panel | Only while perched: a bottom sheet (phone 46 % height, desktop 420 px right card). One row per good: glyph, name, price (CoinGold), trend arrow, owned. BUY 1 / BUY MAX = PostBlue with white text; SELL / SELL ALL = CoinGold with Ink text. Rows 64 px |
| HUD | Top-left: coins (coin glyph + FredokaOne 32) and the tube slots below (envelope glyphs with the destination town stripe). Top-centre: the compass strip 360 x 56 (phone 300 x 52) and status chips under it (SAFE, Fledgling, Ruffled). Top-right: load chip "12 / 22" with a mini tower glyph and a fill bar. Right edge: the altimeter. All HudLayout slots |
| Letter card | Paper 340 x 220, a SealRed wax-seal glyph, "To: Granny Pip" (PatrickHand 30), "Clock tower window, Crumbsby" with the town stripe and glyph, the reward "8 + tip". Pops in with a flap |
| Stamps | FredokaOne 72-96, rotate -6°, pop 0.6 -> 1.15 -> 1 in 0.25 s, hold 0.8 s: DELIVERED! (SealRed, white stroke), SOLD +120 (CoinGold, Ink), DODGE! (DashCyan, Ink), SNATCH! (CoinGold, Ink), CAUGHT! (white, Ink) |
| Town glyphs | One UI family (drawn with Frames, no images): Crumbsby clock face, Millwhistle windmill X, Gullhaven lighthouse, Saucerton teapot, Rindleford cheese wedge. Used on envelopes, the map and the compass |

## Model list (for the world-builder)
Pivot: base centre (y 0), facing -Z, unless noted. **M1** = core build (Gate C). Budgets are hard caps.
| Model | Function | M1/4B | Build | Size (studs) | Primitives / notes | Budget | Reuse |
|---|---|---|---|---|---|---|---|
| Pigeon | `Models.Pigeon.build(skin?)` | M1 | mesh | wingspan 7.2 | 004 mesh + cap (3), satchel (2), leg tube (2), sprout (3, Fledglings) | 6.2k tris + 10 | 004 MeshIds.Pigeon, Models/Pigeon, Hats attach |
| Pigeon fallback | `Models.Pigeon.fallback(skin?)` | M1 | parts | same | 004 fallback | ≤ 18 | 004 |
| Crate (tower + loose) | `Models.Goods.crate(good)` | M1 | parts | 1.6 x 1.2 x 1.6 | WoodPlanks Block tinted, SurfaceGui glyph on 2 faces | 1 | new |
| Goods icons | `Models.Goods.icon(good, scale)` | M1 | parts | 2-4 | see Goods table | ≤ 5 | new |
| Loose letter | `Models.Mail.loose()` | M1 | parts | 1.4 x 0.2 x 1 | Cream envelope Block + SealRed seal Ball, white Trail | 2 | new |
| Hawk | `Models.Hawk.build()` | M1 | **mesh** | wingspan 16 | 5 nodes as the pigeon; see Hawks | ≤ 6k tris | new (004 meshlib) |
| Hawk fallback | `Models.Hawk.fallback()` | M1 | parts | same | body Ball, chest Ball, head Ball, beak Wedge + CornerWedge, brow Wedge, eyes 2 + pupils 2, 2 wing Wedge pairs, tail Wedge, feet 2 | ≤ 18 | new |
| NPC Postbird | `Models.Pigeon.build("Dove")` + cap | M1 | mesh | as pigeon | 004 Plain looks + Cream/PostBlue cap | +3 | 004 Looks |
| Recipient | `Models.Townsfolk.build(id)` | M1 | parts | 3-5 tall | recipe above, 12 looks | ≤ 14 | new (001 primitive style) |
| Recipient spot | `Models.Townsfolk.spot(kind)` | M1 | parts | sill 6 wide | sill, 2 hinged shutters, flower box | ≤ 4 | new |
| House | `Models.Town.house(town, seed)` | M1 | parts | 16-30 | body Block, 2 roof Wedges, door, 2 windows, chimney | ≤ 7 | new |
| Clock Tower (Crumbsby) | `Models.Landmark.clockTower()` | M1 | parts | 26 x 110 x 26 | tower Blocks, 4 clock face Cylinders + brass hands, pointed roof Wedges, banner, Pip's window | ≤ 60 | new |
| Windmill (Millwhistle) | `Models.Landmark.windmill()` | M1 | parts | 30 x 90, sails Ø 70 | Cylinder tower, cap, 4 sails (Block + stripe), turning 6°/s | ≤ 50 | new |
| Lighthouse (Gullhaven) | `Models.Landmark.lighthouse()` | M1 | parts | 22 x 100 | banded Cylinders, gallery, Neon lamp, cliff Slate Blocks | ≤ 50 | new |
| Grand Teapot (Saucerton) | `Models.Landmark.teapot()` | M1 | parts | 60 x 70 | Ball body, lid Cylinders, spout Cylinders, handle Blocks, door, balcony | ≤ 50 | new |
| Cheese Mountain (Rindleford) | `Models.Landmark.cheeseMountain()` | M1 | parts | 420 x 300 | big Wedges, hole Cylinders, Rock base, plateau, Big Wheel plinth | ≤ 70 | new |
| Market stall + perch rail | `Models.Market.stall(town)` | M1 | parts | 24 x 14 | stall, 4 awning stripes, rail | ≤ 12 | new |
| Goods pile | `Models.Market.pile(good)` | M1 | parts | 12 (x scale) | crate pyramid + 2x icon + flag; ScaleTo by stock | ≤ 12 | new |
| Want bubble | `Models.Market.bubble(good)` | M1 | parts | 12 x 9 | Ball + 2 tail Balls + icon + Billboard | ≤ 6 + icon | new |
| Post Chute | `Models.Market.chute()` | M1 | parts | 6 x 14 | brass hopper, pipe, coin cart | ≤ 8 | new |
| Post Board | `Models.Mail.board(town)` | M1 | parts | 10 x 12 | board, posts, roof, header, 3 envelopes | ≤ 10 | new |
| Bell frame + beacon | `Models.Town.bell()` | M1 | parts | 8 x 14 | posts, beam, brass bell; beacon Beam | ≤ 6 | new |
| Safe Roof ring | `Models.Town.safeRing(town, r)` | M1 | parts | radius per GDD | 12 poles + Beam bunting | 12 | new |
| Town impostor | `Models.Town.impostor(town)` | M1 | parts | landmark | silhouette + ground disc, Persistent | ≤ 10 | new |
| Giant Scarecrow | `Models.Landmark.scarecrow()` | M1 | parts | 90 x 130 | see World props | ≤ 70 | new |
| Hawk Crag | `Models.Landmark.crag()` | M1 | parts | 80 x 220 | Slate spire + nest | ≤ 70 | new |
| Windy Hill, cart, basket, rings | `Models.Intro.build()` | M1 | parts | hill Ø 120 | hill, cart, basket + lid, 3 rings | ≤ 40 + 36 | new |
| Cloud bank | `Models.Sky.cloud(seed)` | M1 | parts | Ø 60-140 | base + 3-4 Balls | ≤ 5 | adapt 002 Backdrop clouds |
| Tailwind ribbon | `Fx.tailwind(points)` | M1 | Beams | 10 wide | Attachments + Beams + streaks | 0-1 | new |
| Thermal | `Fx.thermal(pos)` | M1 | particles | Ø 40 | emitter + spiral Beam + sunflower patch (4) | ≤ 5 | new |
| Ground | `Models.Ground.build()` | M1 | parts | 2,800 x 2,800 | slabs, fields, roads, river, sea, edge hills | ≤ 260 | new |
| Tree / hedge / fence | `Models.Scenery.*` | M1 | parts | 8-20 | trunk + Leaf Balls; hedge Block; fence 3 | ≤ 4 | adapt 002/004 Scenery |
| Roost Row + Post Office | `Models.Roost.row()` | M1 | parts | 360 x 120 | lane, Post Office, 3 Kit booths, 12 plots | ≤ 120 | Kit.World.Booth |
| Roost tiers | `Models.Roost.tier(n)` | M1 | parts | 24 x 24 | Twig 3, Nest 8, Loft 20, Dovecote 36 | ≤ 36 | new |
| Washing line | `Models.Sky.washing(town)` | M1 | parts | 30 long | 2 poles + Beam rope + 4-6 laundry | ≤ 8 | new |
| Crumb trail | `Models.Sky.crumbs(n)` | M1 | parts | 0.6 each | Balls with sparkles | ≤ 12 per trail | new |
| Fx: poof, dash, coins, stamps | `Fx.*` | M1 | particles/UI | | 004 poof + dash streak (DashCyan), coin arcs | ≤ 1 | 004 Fx |
| Sheep, boats, sunflowers | `Models.Scenery.*` | 4B | parts | | 4 / 8 / 3 parts | ≤ 8 | new |
| Leaderboard wall, shop skins, trails | Kit `BoardWall`, `Shop` | 4B | kit | | at Roost Row | kit | Kit |
| Remaining recipients (to 16) | `Models.Townsfolk.build(id)` | 4B | parts | | same recipe | ≤ 14 | above |

**World part total (M1 cap 6,000):** towns 5 x 480 = 2,400 (incl. landmarks) / recipients 12 x 18 = 216 / Scarecrow
+ Crag + intro = 216 / Roost Row 120 + 12 x 36 = 552 / ground 260 / clouds 50 x 5 = 250 / low-sky course 260 /
scenery 700 / live towers, loose items, NPC caps ≈ 250 = **≈ 5,100**, about 900 in reserve. Meshes: 2 (1 reused, 1 new).

## Layout notes (for the world-builder; +Z = south, ground y 0)
| Place | Centre | Why there |
|---|---|---|
| Giant Scarecrow | (0, 0, 0) | the middle; every town sees it |
| Crumbsby (home) | (0, 0, 850) | south; Pip's clock tower faces Windy Hill |
| Roost Row | (320, 10, 1050) | the terraced lane SE of Crumbsby |
| Windy Hill (intro) | (-100, 50, 1350) | ≈ 520 studs from the clock tower, 3 rings on the way |
| Gullhaven | (1000, 0, 250) | east coast; the Sea from x 1,150 |
| Saucerton | (600, 0, -850) | north-east |
| Rindleford / Cheese Mountain | (-650, 230, -800) | north-west, the plateau above the Cloud Line |
| Millwhistle | (-1000, 0, 250) | west, among the patchwork fields |
| Hawk Crag | (400, 0, -300) | north-east of centre: the Saucerton and Gullhaven routes pass it (hawk country) |
Neighbouring towns are 1,100-1,250 studs apart (pitch: 800-1,400). The GDD's radii and speeds win; keep the shape.
- **Sightlines:** from any town you see the Scarecrow and at least 2 other landmarks. Nothing between towns is
  taller than 40 studs except the Scarecrow, the Crag and Cheese Mountain.
- **Colour leads the eye:** town colour masses mark destinations; SealRed and CoinGold beams mark this trip's two
  targets; Sand roads draw the routes from above; the dark Crag marks danger.
- **Spawn view** (the basket lid pops on Windy Hill): the clock tower dead ahead, the Scarecrow beyond it, Cheese
  Mountain on the left horizon above the clouds, the Crag on the right. The first frame shows home, the world and danger.
- **World edge:** the Sea and a ring of tall rounded hills, with the GDD's soft wind push. No invisible walls on routes.

## Hero camera shot and store art
- **Hero render** (after the build; the world-builder may nudge): `--shot hero:-90,140,1260:40,60,300:1920x1080` (from
  above Windy Hill across Crumbsby to the Scarecrow and Cheese Mountain). `icon:-40,110,960:0,70,900:1024x1024` is
  the clock tower close-up for the icon background.
- **Icon (512):** the pigeon's head and chest big in 3/4 view (60 % of the frame), postie cap, a SealRed-sealed
  envelope in its beak, 4 wobbly crates peeking over its back, a radial burst of Toast to Cheese behind, a thick Ink
  outline round the bird. No text. Readable at 50 px.
- **Thumbnail 1 "Stack it high!":** a pigeon with a 12-crate tower in a turn over Saucerton's teapot and the
  windmill, blue sky, the COO & CARRY logo (Cream FredokaOne-style letters, Ink stroke, a SealRed seal as the "&").
- **Thumbnail 2 "Special delivery!":** Granny Pip at the clock tower window mid-Deadpan with her bubble
  "...He has NOT.", the pigeon on the sill, gold coins bursting.
- **Thumbnail 3 "Snatch & catch!":** one pigeon dash-bumping another, the top crate flying off glowing, a hawk diving
  from the top corner, the Cloud Line below.
- Every image is at least half saturated colour (sky, town colours, goods), with characters big and one short caption.
  Compose with PIL over renders (`store_art.py --accent` = CoinGold).

## Images (optional uploads; the game looks complete without them)
`ImageIds.WindChevron` (tailwind texture), `ImageIds.Logo` (store and loading screen). Both 0 until approved;
fallbacks are described above.
