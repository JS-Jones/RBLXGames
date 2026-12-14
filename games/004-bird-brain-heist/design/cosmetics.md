# Cosmetics look spec: Don't Shoot the Pigeons! (art-director, rev 1, 2026-12-14)

Shop catalogue and prices: `gdd.md` §14. Colours below are RGB; they are mirrored in `src/shared/Theme.luau`
`Theme.Cosmetics` (same keys as the shop item ids, PascalCase of the names). Every item is **looks only**.

## Global rules (all kinds)
- **Hitbox and size never change.** Every bird uses the pigeon hitbox (r 2.2). Feature parts are `CanCollide false,
  CanQuery false, CanTouch false, Massless`, welded to a mesh node, and may stick out of the 2.6 x 3.0 x 4.4 box by
  **≤ 1.5 studs** (Peacock fan: ≤ 2.5 up/back).
- **Colour jobs survive every skin:** the glide trail and name tag stay **BrainMagenta** (team read); the turret's
  status light + sight lens stay **LaserRed** and nothing on a turret skin is red near them; every shell keeps the
  **LaserRed -> white shot Trail** (threat read). The white puff Ball + "POOF!" stamp + 8 feathers play for every
  poof skin (a hit must read as a hit).
- **No new uploads needed to ship:** birds, hats, trails, poofs and shells are mesh recolours + Parts + Trails/Beams/
  built-in particles (`rbxasset://textures/particles/sparkles_main.dds` only). Turret skins need 5 new PNG textures
  each (our own, from `assets/turret/build.py --skin`); until moderation approves them the skin falls back to the
  default texture + its `Tint` colour on `MeshPart.Color` (still reads as the skin).
- Rarity colours (Theme.Rarity) are the shop tile frames and the preview plinth rims. Nothing else.
- Neon only on the accents named below (wing-tip caps, visor, fireworks); never on a whole bird or hat.

## Birds (kind `bird`): one rig, 14 looks
**Rig (unchanged, owner-approved):** mesh nodes `Body`, `Head`, `WingL`, `WingR`, `Tail` (+ the fallback with the
same names). A bird = **(a)** a texture set, **(b)** a `Color` per node (Wings = WingL + WingR), **(c)** ≤ 10 (Peacock 12)
feature parts welded to named attachments, **(d)** optional Material/Reflectance/emitter.
- **Texture sets (2):** `Classic` = today's baked PNGs (teal/purple neck sheen, dark wing bars + tail band, slate
  beak). `Plain` = rebuilt with `assets/pigeon/build.py --plain`: no neck sheen, wing bars and tail band painted at
  alpha 0.35 in a darker shade (so they darken any Color), beak unchanged. Only 5 extra uploads, shared by 12 birds.
- **Attachments on the nodes (model space, studs; head centre H = (0, 3.5, -1.55)):** `HatAttach` on Head at
  (0, 4.38, -1.47), tilted back 23° about X (hats sit on the crown, brim clear of the eyes; tuft hidden inside the
  hat); `BeakAttach` on Head at (0, 3.2, -2.7) facing -Z; `CheekL/R` on Head at (±0.78, 3.35, -2.0); `CrestAttach`
  on Head at (0, 4.3, -1.3); `TipL/R` on WingL/R at (∓3.55, 2.32, 0.75) (also the trail attachments); `TailAttach`
  on Tail at (0, 2.0, 3.2); `NeckAttach` on Body at (0, 2.75, -1.15).

| Bird | Rarity | Tex | Body / Head / Wings / Tail | Feature parts (shape, size studs, colour) | Parts |
|---|---|---|---|---|---|
| City Pigeon | free | Classic | PigeonSlate 104,116,150 all | none (the approved pigeon) | 0 |
| Dove | C | Plain | DoveWhite 246,246,240 all | olive twig in the beak: Cylinder 0.15 x 1.2 Bark at BeakAttach + 2 Ball leaves 0.35 x 0.15 x 0.6 LeafGreen | 3 |
| Sparrow | C | Plain | SparrowBrown 158,110,70 / SparrowCap 116,82,56 / 132,92,60 / 116,82,56 | cheek patches 2 flattened Balls 0.75 x 0.6 x 0.2 BeakCream at CheekL/R; black bib flattened Ball 0.8 x 0.5 x 0.3 Coal under the beak | 3 |
| Seagull | C | Plain | GullWhite 244,246,248 / same / GullGrey 172,182,196 / white | wing-tip caps 2 flattened Balls 1.1 x 0.3 x 1.0 Coal at TipL/R; yellow bill Wedge 0.5 x 0.45 x 1.0 GullBill 255,206,60 over the beak + orange dot Ball 0.2 240,120,40 | 4 |
| Duck | R | Plain | DuckBrown 176,160,144 / DuckGreen 40,128,76 / 140,120,100 / Coal 50,52,60 | flat bill flattened Ball 0.9 x 0.3 x 1.1 DuckBill 255,170,40 at BeakAttach; white neck ring Cylinder 1.7 x 0.12 at NeckAttach | 2 |
| Crow | R | Plain | CrowInk 44,46,64 / same / CrowSheen 64,62,96 / 44,46,64 | thick beak Wedge 0.55 x 0.5 x 1.1 Coal (longer than the pigeon's) | 1 |
| Parrot | R | Plain | ParrotGreen 34,168,96 / ParrotYellow 255,220,70 / ParrotBlue 50,110,230 / ParrotBlue | hooked beak: Ball 0.8 BeakCream + Wedge hook 0.4 x 0.5 x 0.4 Coal; white cheek patches 2 flattened Balls 0.6 at CheekL/R | 4 |
| Owl | E | Plain | OwlBrown 150,110,70 / OwlTan 176,132,86 / 128,92,58 / 128,92,58 | 2 ear-tuft Wedges 0.4 x 0.9 x 0.4 (head corners, 15° out); facial disc 2 flattened Balls 0.95 x 0.95 x 0.2 OwlFace 236,214,170 behind the eyes; small hook beak Wedge 0.35 x 0.4 x 0.4 Coal | 5 |
| Flamingo | E | Plain | FlamingoPink 255,140,180 all (clearly paler than BrainMagenta) | bent beak: Cylinder 0.35 x 0.8 BeakCream + Wedge tip 0.35 x 0.35 x 0.5 Coal angled down 40°; wing-tip caps 2 flattened Balls Coal at TipL/R; 3-Wedge head plume (thin, pink) at CrestAttach | 6 |
| Toucan | E | Plain | ToucanInk 40,42,52 all | giant beak: Block 0.9 x 0.9 x 2.0 ToucanOrange 255,150,30 (Wedge top half, 255,214,60 stripe Block 0.92 x 0.15 x 2.0), tip Wedge Coal; white throat bib flattened Ball 1.1 x 0.8 x 0.3 | 5 |
| Golden Pigeon | L | Classic | LoafGold 255,198,40 all, Material Metal, Reflectance 0.15 | none: sparkle emitter on Body (LoafGold, Rate 3, Size 0.4, Lifetime 0.8). The pigeon itself, in gold, is the flex | 0 |
| Phoenix | R$ | Plain | PhoenixOrange 255,128,30 / PhoenixYellow 255,196,60 / 255,150,40 / PhoenixRed 230,80,40 | flame crest 3 Wedges 0.25 x 0.9 x 0.5 PhoenixYellow fanned at CrestAttach; Neon wing-tip flame caps 2 Wedges 0.9 x 0.3 x 1.0 255,220,90; tail plume 3 Wedges 0.3 x 0.2 x 1.4 PhoenixYellow at TailAttach; built-in `Fire` on TailAttach (Size 2, Heat 0, Color 255,150,40, SecondaryColor 255,220,90) + ember emitter (Rate 6) | 8 |
| Robo-Pigeon | R$ | Plain | Chrome 214,222,232 / RoboGrey 150,160,176 / Chrome / RoboGrey; all Material Metal, Reflectance 0.2 | antenna Cylinder 0.12 x 1.0 + Neon Ball 0.35 RoboMint 120,255,170 at CrestAttach (blink 1 Hz); 2 ear bolts Cylinders 0.4 x 0.25 RoboGrey at CheekL/R; Neon RoboMint chest stripe Block 1.2 x 0.15 x 0.1 on Body front; jet nozzle Cylinder 0.6 x 0.6 SteelSlate at TailAttach with a mint spark emitter while dashing | 6 |
| Peacock | R$ | Plain | PeacockBlue 30,96,210 / same / PeacockTeal 40,140,120 / PeacockGreen 60,150,90 | crest: 3 thin Cylinders 0.1 x 0.7 PeacockBlue (tips rounded by a 0.25 Ball look: use Ball-ended spacing, no extra parts) at CrestAttach; tail fan at TailAttach, raised 70°: flattened Ball 5.0 x 3.5 x 0.25 PeacockGreen + 4 eye spots (Cylinder disc Ø0.9 x 0.1 Bronze 200,150,60 + Ball 0.5 PeacockBlue on it). Fan folds flat (pitch 0°) during Dash | 12 |

Fallback birds (no mesh): the 18-part fallback with the same Colors and the same feature parts.

## Hats (kind `hat`): weld at `HatAttach`; every hat fits a crown Ø2.1 and hides the tuft
| Hat | Rarity | Build (shapes, studs, colour) | Parts |
|---|---|---|---|
| Mind Helmet | C | existing `assets/pigeon/out/helmet.glb` (node `Helmet`) + Neon BrainMagenta bulb Ball 0.5 blinking 1 Hz (Theme.Pigeon.HelmetCosmetic). The fun joke back as a hat | 2 |
| Pilot Cap | C | leather cap flattened Ball 2.2 x 1.0 x 2.3 Leather 122,82,52; 2 ear flaps Balls 0.7; goggles on the forehead: 2 Cylinders 0.75 x 0.25 Chrome rims + 2 lens Cylinders 0.55 x 0.27 GoggleAmber 255,190,90 (Transparency 0.25); strap Block 2.0 x 0.2 x 0.1 Leather | 7 |
| Party Hat | C | stepped cone of 4 Cylinders (Ø1.6, 1.2, 0.8, 0.45 x 0.45 each) alternating PartyPink 255,96,170 / PartyYellow 255,220,80, white pompom Ball 0.55; tilted 12° to the right | 5 |
| Chef Hat | R | band Cylinder Ø1.9 x 0.6 white + 3 puff Balls 1.3 white (Smoke-shaded 236,238,242 for the middle one) | 4 |
| Cowboy Hat | R | brim Cylinder Ø3.4 x 0.18 CowboyTan 196,140,80; crown Cylinder Ø1.6 x 1.0 same; crown pinch Wedge on top; band Cylinder Ø1.62 x 0.2 Leather; 2 thin Wedge brim flips (sides up 20°) | 6 |
| Army Beret | R | flattened Ball 2.3 x 0.6 x 2.3 BeretGreen 70,96,50 slouched 15° to the left; Stencil star badge Cylinder 0.5 x 0.08 with a white star SurfaceGui (text "★" fallback) on the front | 2 |
| Top Hat | E | crown Cylinder Ø1.6 x 1.8 Coal; brim Cylinder Ø2.6 x 0.15 Coal; band Cylinder Ø1.62 x 0.3 TopBand 110,60,160; monocle on the right eye: Cylinder 0.8 x 0.06 Chrome rim + Cylinder 0.65 x 0.07 white Transparency 0.6 | 5 |
| Viking Helmet | E | dome Ball 2.2 sunk to half, Chrome Metal; band Cylinder Ø2.2 x 0.35 Bronze 200,150,60; nose guard Block 0.25 x 0.8 x 0.15 Bronze; 2 horns of 2 stepped Cylinders each (Ø0.5 x 0.8 then Ø0.3 x 0.7, bent 35° up) HornCream 240,230,200 | 7 |
| Royal Crown | L | band Cylinder Ø1.9 x 0.7 LoafGold Metal Reflectance 0.15; 5 point Wedges 0.35 x 0.7 x 0.2 around the rim; 3 jewel Balls 0.3 (JewelPurple 150,90,255, JewelGreen 50,200,120, JewelBlue 70,140,255); sparkle emitter (LoafGold, Rate 4) | 9 |
| VIP Gold Beret | VIP pass | flattened Ball 2.3 x 0.6 x 2.3 LoafGold Metal; tassel Ball 0.35 Ink on a 0.4 stalk Cylinder; "VIP" badge Cylinder 0.6 x 0.08 Ink with white FredokaOne "VIP" SurfaceGui | 4 |

## Dash trails (kind `trail`): replace the DASH streak only (the 2 wing-tip Trails at TipL/R; dash + 0.15 s)
The magenta glide trail is untouched. All: `FaceCamera true`, WidthScale 1 -> 0, attachments 0.25 apart.
| Trail | Rarity | Trail (Color sequence, Lifetime, Width, LightEmission) | Extra |
|---|---|---|---|
| Feather Streak | free | KeyCyan -> white, 0.35, 0.8, 0.6 (today's DASH VFX) | 6-feather burst |
| Jet Stream | C | white -> Smoke 222,226,232, 0.6, 1.0, 0 (Transparency 0.1 -> 1) | none: clean contrails |
| Bubbles | C | BubbleAqua 160,230,255 -> white, 0.35, 0.6, 0.3 | 6 ForceField Balls Ø0.5-0.9 BubbleAqua shed behind, rise 3 studs, fade 0.7 s (client parts, pooled) |
| Candy Stripe | R | hard stops CandyPink 255,120,180 / white / CandyPink / white (4 bands), 0.45, 0.9, 0.3 | none |
| Lightning | R | BoltYellow 255,250,160 -> BoltBlue 140,200,255, 0.25, 0.6, 1 | 3 zig-zag Beams (Segments 6, random CurveSize) from each tip to points 4 studs behind, re-rolled at 20 Hz for 0.3 s |
| Rainbow | E | 7 keys 255,96,96 / 255,170,60 / 255,230,80 / 110,220,110 / 80,170,255 / 120,110,255 / 200,110,255, 0.5, 1.0, 0.5 | none |
| Golden Comet | L | LoafGold -> white, 0.55, 1.4, 0.8 | sparkle emitter (sparkles_main, LoafGold, Rate 40) during the dash |

## Poofs (kind `poof`): the hit effect when this bird is poofed
Always: white puff Ball 0 -> 4 (0.3 s) + "POOF!" stamp + 8 feathers. The skin adds debris: client parts, `CanCollide
false`, random up/out velocity 18-32, gravity 0.6x, spin, fade over 1.2 s, ≤ 16 parts, pooled.
| Poof | Rarity | Debris |
|---|---|---|
| Feathers | free | 24 feather particles (PigeonSlate + white), today's FX |
| Confetti | C | 16 Block chips 0.4 x 0.05 x 0.25 in 6 party colours (255,96,170 / 255,220,80 / 110,220,110 / 80,170,255 / 200,110,255 / white), flutter spin |
| Popcorn | R | 14 Balls Ø0.5-0.7 PopcornCream 255,246,220 + 2 butter-yellow 255,214,90, pop scale 0 -> 1 in 0.08 s |
| Fireworks | R | 1 Neon rocket Ball 0.3 with a white Trail rises 8 studs (0.25 s), then 3 radial bursts of 4 Neon Balls 0.3 each (255,110,200 / 120,220,255 / 255,230,120) + sparkles_main burst 30 |
| Rubber Ducks | E | 5 ducks (body Ball 0.9 DuckYellow 255,220,60 + head Ball 0.6 + bill Wedge 0.25 DuckBill), bounce once, squeak (audio) |
| Gold Coins | L | 14 coin Cylinders Ø0.8 x 0.12 LoafGold Metal spinning 720°/s + sparkle burst 20; "KA-CHING" pitch on the poof |

## Turret skins (kind `turret`): texture/colour variants of the approved turret mesh
Same nodes and joints (`Base`, `Ring`, `Head`, `Radar`, `Mount`, `Barrel`; `assets/turret/out/pivots.json`). A skin =
a new base-colour PNG for `Head`, `Ring`, `Mount`, `Barrel`, `Radar` (Base/sandbag deck stays shared), + MeshPart
`Material`/`Reflectance`/`Tint` (fallback). Painted by `assets/turret/build.py --skin <Key>` reusing `camo()` and
`rivet_rows()`. **Always kept:** LaserRed status light + sight lens (code parts), the muzzle face, white Stencil star.
| Skin | Rarity | Texture (base / pattern / lines) | Material, extras | Tint (fallback) |
|---|---|---|---|---|
| Sentry | free | today's olive-drab camo | SmoothPlastic | ArmyOlive |
| Desert Camo | C | Sand 226,204,150 base, blotches 196,160,110 + 150,110,70, OliveDark trim | SmoothPlastic | 214,186,132 |
| Jungle Camo | R | 52,104,56 base, blotches 30,62,36 + 96,140,60 + Coal stripes | SmoothPlastic | 52,104,56 |
| Toy Soldier | R | flat ToyGreen 84,172,70, no camo, a cream mould-seam line, big white star + "TOY" stencil, chunky bolts | SmoothPlastic (toy shine) | 84,172,70 |
| Robo Sentry | E | RoboWhite 236,240,246 panels, SteelSlate panel lines + rivets, RoboMint 120,255,170 stripes (painted, not Neon) | SmoothPlastic; Radar node tinted RoboMint | 236,240,246 |
| Disco Dome | E | mirror-ball tiles: 0.5-stud checker 220,222,236 / 168,174,200 with random pastel tiles (255,140,200 / 140,220,255 / 190,150,255) on Head and Ring | Foil, Reflectance 0.25; sparkle emitter Rate 4 on Head | 200,204,224 |
| Gold Sentry | L | LoafGold 255,198,40 with 180,130,30 panel lines and rivets | Metal, Reflectance 0.1; sparkle emitter Rate 3 | LoafGold |
| Chrome Sentry | R$ | Chrome 214,222,232 with SteelSlate panel lines | Metal, Reflectance 0.35 | Chrome |

## Shell skins (kind `shell`): the shot body; radius, speed and hitbox unchanged
The shell model fits the shot's sphere (scales with Bigger Shells), spins 360°/s unless round, and **keeps the
LaserRed -> white Trail**. A miss leaves a ground splat (flat Cylinder 0.1 thick, Ø 3r, fades 2 s) in the skin's colour.
| Shell | Rarity | Body (shapes, colour) | Parts | Splat / impact |
|---|---|---|---|---|
| Paint Shell | free | SplatWhite Ball + Neon white core Ball (today) | 2 | white |
| Water Balloon | C | Ball BalloonBlue 120,190,255 Transparency 0.15, stretched 1.15 along velocity + knot Ball 0.25 | 2 | 8 droplet Balls + blue ring |
| Tomato | C | Ball TomatoRed 235,70,50 + 2 stem Wedges 60,150,60 | 3 | tomato splat 235,70,50 + 6 seed chips |
| Popcorn Ball | R | Ball PopcornCream + 4 bump Balls 0.4r butter-yellow | 5 | 10 popcorn bits |
| Gumball | R | Ball, one of 5 pastels per shot (255,120,180 / 100,170,255 / 120,220,120 / 255,220,80 / 170,120,255), Reflectance 0.2 | 1 | bounces once, then pops |
| Cream Pie | E | Cylinder dish Ø2r x 0.5r PieCrust 214,160,96 + flattened Ball cream white + cherry Ball 0.3r 200,40,70; flies face-first | 3 | big white cream splat |
| Rubber Chicken | L | stretched Ball body 255,224,80, head Ball, comb Wedge 255,90,90, beak Wedge 255,160,40, 2 leg Cylinders; tumbles end over end | 6 | squeak + 6 yellow feathers |
| Glitter Bomb | R$ | Ball Chrome Foil Reflectance 0.3 + sparkle emitter (pastel rainbow, Rate 60) | 1 | 40-sparkle burst + pink ring 255,140,200 |

## The Hangar Deck lobby and its 5 booths (Kit lobby at (0, 30, 350), facing -Z)
Deck: Tarmac Concrete floor with Stencil runway dashes, ArmyOlive rails, OliveDark trim; the field is the backdrop.
Each booth = Kit `Booth.stand` (width 16, awning `color` / `color2` below) + its dressing (≤ 40 parts) + a **preview
plinth**: Cylinder Ø6 x 1 Tarmac, OliveDark trim Cylinder, Neon rim ring in the shown item's rarity colour; the item
turns at 30°/s and cycles every 6 s through the booth's showcase list with a 0.15 s white flash. Booth sign text in
FredokaOne on the awning front, white with Ink stroke.
| Booth (where) | Awning | Dressing | Preview cycle |
|---|---|---|---|
| **Bird Coop** (front-left, the first view) | BrainMagenta / Stencil | wooden hutch (Bark Block 8 x 6 x 5, 2 Straw roof Wedges, Coal round door Cylinder, chicken-wire front SteelSlate Block T 0.6); 3 Bark perch Cylinders with idle-bobbing birds (Dove, Parrot, Owl); "NEW BIRDS!" BillboardGui bubble (white, Ink stroke) for new players | Sparrow, Duck, Toucan, Golden Pigeon (full bird in Idle pose) |
| **Hat Rack** (front-right) | Straw / Stencil | Bark coat-tree (Cylinder + 4 arm Cylinders) with Pilot Cap, Party Hat, Chef Hat hanging; 2 Head-node busts on Tarmac plinths wearing Cowboy and Top Hat; a mirror (Chrome Block Reflectance 0.4, OliveDark frame) | City Pigeon wearing Viking Helmet, Royal Crown, Army Beret |
| **Trail & Poof Stand** (left) | KeyCyan / Stencil | a test track: hoop Ø10 of 8 ArmyOlive Blocks on 2 posts; a fallback pigeon loops through it (r 8, 20 studs/s) wearing the cycling trail; a target-dummy pigeon on a spring Cylinder poofs every 6 s with the next poof skin and respawns 1 s later | trails on the loop, poofs on the dummy |
| **Turret Armory** (right, by NEXT TURRET) | OliveDark / Sand, Sand-Coal hazard stripe band (never LaserRed, never gold) | sandbag plinth with the turret mesh at Scale 0.4 (status light lit); shell rack (OliveDark shelf Block, 4 cradles) showing Water Balloon, Tomato, Cream Pie, Rubber Chicken; 2 ArmyOlive ammo crates with Stencil stars | turret skins on the mini turret (barrel recoils once per cycle) |
| **Supply Drop (Robux)** (back, by the Ready Pad) | LoafGold / Stencil | ArmyOlive supply crate 6 x 5 x 6 with Stencil star + "SUPPLY" SurfaceGui under a parachute (flattened half-Ball canopy 10 wide, LoafGold with 4 white Block stripes, 4 rope Cylinders), canopy sways ±3°; Phoenix perched on the crate (Exotic Flock); "STARTER PACK" Kit `Booth.sign` | Phoenix, Robo-Pigeon, Peacock, Chrome Sentry (mini) |
Deck entrance: Kit `Booth.sign` "VIP" and "2x CRUMBS" (LoafGold). Ready Pad: Tarmac disc Ø10 with a Neon
BrainMagenta rim, "READY" floor SurfaceGui. Total lobby dressing ≤ 260 parts + kit pieces.

## Shop UI tiles (Kit Shop, per kind tab)
Tile 140 x 170 px (phone 110 x 136): PanelNavy face, 4 px rarity frame (Theme.Rarity), a `ViewportFrame` with the
real model (iso camera, 30°/s turntable, Ambient 200,200,210, LightColor white), name FredokaOne 18, price chip
LoafGold with a crumb glyph (Robux-only items: "R$" chip and the pass name). States: OWNED = white tick chip;
EQUIPPED = BrainMagenta chip "EQUIPPED"; locked can't-afford = price in TextDim. The big preview pane (left, 300 px)
shows the player's whole look: bird + hat + trail (looping dash every 3 s) or turret skin + shell. Products icons:
`store/products/*.png` (uploaded IDs in `ImageIds.luau`; until approved the tile shows the item's 3D preview).
