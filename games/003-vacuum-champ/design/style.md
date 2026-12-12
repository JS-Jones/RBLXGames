# Style guide: Escape the Vacuum Champ

Built from `pitch.md` (try 2), `owner-notes.md` (the caricature rulings), `gdd.md` (sizes, tells, places) and the owner
reference `inspiration/003/owner-reference-grid.webp`, bottom-left panel. From that panel we took:
- the silhouette: a bald muscle-boxer on all fours, fused with a stick vacuum
- the warm golden-hour den: big windows, a patterned rug, leather chairs, a lamp, framed B&W boxing art
We did not take its purple-and-grey trade dress, logo or name, or any likeness traced from a photo.
Concept renders of an early pass of the spec below (gloves and bin were enlarged afterwards) (crawl, front; reared up, behind): `design/nozzle-concept.png`, `design/nozzle-concept-side.png`.

## Mood words (3)
**Golden-hour, heavyweight, deadpan.** The den is a cosy, sunlit room. The champ is a huge, scowling, dead-serious
brute, and the joke is that he's a vacuum.

## Palette
Eight core colours. Each one has a single job, so players read danger and goals from colour alone.
| Token | RGB | Use |
|-------|-----|-----|
| ChampSkin | 140, 84, 54 | Nozzle's muscle body. SkinShadow (106, 62, 40) for the brow, nose and muscle accents |
| Brass | 214, 160, 70 | his vacuum canister, wheel hubs and the Locker Room collection stand |
| Copper | 190, 104, 56 | canister bands, the bin hatch, lamp and shop trim |
| FightRed | 220, 36, 40 | **a PUNCH is coming.** His gloves, the trigger, haymaker glow, the charge lane, danger UI. Never on scenery |
| SuctionBlue | 70, 150, 255 | **SUCTION is coming.** LED strip tell, suction cone and sweep arc, the binned vignette. Never on scenery |
| ChampGold | 255, 196, 56 | **good for you.** Strike zones, cranks, the latch button, size-gate trims, popcorn butter, belt, trophies, coins |
| DenTeal | 46, 84, 78 | the den walls: the cool backdrop the warm champ pops against |
| RugNavy | 38, 52, 92 | the rug field under the chase, so his brown and brass read |

Support (scenery and details only): HoneyOak floor 196,140,84 · Walnut wainscot, frames and furniture wood 92,56,36 ·
Oxblood leather 110,48,34 · Mustard curtains 196,146,58 · RugBurgundy 128,36,44 · Cream rug border, poster mats and text
246,232,200 · HearthStone 158,112,88 · Ember 255,120,40 · SunPane 255,170,90 · TvGlow 120,170,255 · Chrome 205,210,218 ·
Charcoal 52,48,50 · Ink 32,24,24 · BinClear 220,240,245. Mirrored in `src/shared/Theme.luau` (`Theme.Colors`, `Theme.Den`).

**Rules:**
- No grey default parts anywhere.
- Red and blue appear only on the champ and his tells.
- Gold always means "go here, this helps". The champ's own belt and tooth are gold too: he's the title holder, and the
  trophy gloves you crank are his old gold ones.

## Materials
- Core: SmoothPlastic (characters, props), WoodPlanks (floor, frames, mantel), Fabric (rug, curtains, the lobby mat),
  Metal (canister, bands, belt, chrome wand, trophies).
- Neon accents only: the gold tooth, the LED strip, armed zones, cranks' rings, the latch button, window panes, embers,
  and the tell glows.
- One-use exceptions: **Leather** for the armchairs, sofa and ottoman; **Brick** for the fireplace surround.
- **No Glass anywhere.** Roblox hides semi-transparent parts behind Glass, which would hide the clear bin and binned
  players. Windows are Neon SunPane parts (Transparency 0.35, CastShadow false).

## Lighting and atmosphere (golden hour)
`Theme.Lighting.Base`; set `Lighting.Technology = Future` in `default.project.json`.

| Setting | Value |
|---|---|
| Lighting | ClockTime 17.5, GeographicLatitude 23, Brightness 2.6, Ambient 92,70,62, OutdoorAmbient 150,112,92, EnvironmentDiffuseScale 0.45, EnvironmentSpecularScale 0.6 (metal gleam), ShadowSoftness 0.2, ExposureCompensation 0.15, FogEnd 100000 |
| Atmosphere | Density 0.26, Color 255,198,146, Decay 176,96,72, Glare 0.5, Haze 1.8 (warm dusty air) |
| ColorCorrection | Contrast 0.12, Saturation 0.12, Tint 255,234,208 |
| Bloom / SunRays | 0.6, Size 28, Threshold 1.25 / 0.12, Spread 0.55 |
| Sky | SunAngularSize 18 (a big low sun in the windows) |

- **Sun through windows:** the den has a solid ceiling (CastShadow on). The low sun enters only through the west
  windows, whose panes don't cast shadows, and throws long warm stripes across the rug. The world-builder checks
  `Lighting:GetSunDirection()` at ClockTime 17.5 and puts the window wall on the side the sun comes from. Each window
  also gets an inward SurfaceLight (`Theme.Lights.WindowSun`).
- **Interior lights** (`Theme.Lights`): floor lamp (warm, shadows), fireplace (orange, flickering ±0.4), TV
  (cool blue SurfaceLight, the only cool light), trophy SpotLights.
- **Bells:** the sun sinks one step per bell (`Bell2` at 17.85, `Bell3` at 18.15), so the escalation shows. Bell 3
  (Championship) goes deep red, and Nozzle gets a red `Highlight` outline (`Theme.Nozzle.Bell3Highlight`).
- **Lights Out modifier:** dusk blue. The lamp, fire and windows go off and the TV stays on. Only his LEDs and gauge,
  the red/blue tells, the gold zones, popcorn glints and name tags glow, and each player carries a small warm
  PointLight.
- **Pulses:**
  - Knockdown: a white flash.
  - Shrink: FOV +10 and an ink vignette.
  - Dust Storm: a brown edge vignette for 4 s.

## Shapes and silhouette rules
- **Chunky over detailed.** Every model reads as 2-3 big masses at 100 studs. Detail is colour blocking, not small
  parts.
- **Furniture is a scale joke.** Players are toy-sized (Normal 5 studs, Small 3, Tiny 1.75), so the armchairs and
  sofa tower over them. Keep furniture simple, boxy and soft-edged (thick cushions, fat arms).
- **Telegraphs are shapes plus colour:**
  - rearing up changes his whole silhouette
  - a glowing glove means a punch; the glowing LED strip with a blue cone means suction
  - zones are square rope rings, so you know them before you see the colour
- **Size gates are arches** (round-top openings) with a gold trim and a size-icon sign. Arches mean "you can go
  through here".

## The villain: K.O. Nozzle (hero, core, 40 parts)
**Read on a phone (silhouette alone):**
- a hump-backed gorilla stance
- a bald dome head low and forward, under a heavy brow
- two big red ball-gloves planted in front
- a tall handle "fin" on the back
- a long low chrome snout to a floor head with a light bar
- two big wheels at the back
Rearing up turns all of that into a tall boxer in a peek-a-boo guard. That change of shape is the tell.

**Frame:** built facing -Z (LookVector), +Y up, at the design numbers below. The origin is the floor point under the
body centre. Then `Model:ScaleTo(Theme.Nozzle.BuildScale = 0.5)`, which gives about 16 L x 9 W x 8.4 H at the
shoulders (11 at the handle top) and about 15 tall reared, matching GDD §5. Heavyweight uses 0.7; the lobby statue
uses 1.0. Character-left = -X.

| # | Part (Name) | Shape | Size (design studs) | Centre (x, y, z) | Colour / material | Group |
|---|---|---|---|---|---|---|
| 1 | Chest | Block | 12 x 7 x 6 | 0, 11.5, -7.5 | ChampSkin | Body |
| 2 | Canister | Cylinder, axis Z | Ø6.5, L12 | 0, 13, 0 | Brass, Metal | Body |
| 3 | CycloneBand | Cylinder, axis Z | Ø7.2, L1.4 | 0, 13, -3.5 | Copper, Metal | Body |
| 4 | Belt | Cylinder, axis Z | Ø7.4, L2.2 | 0, 13, 2 | ChampGold, Metal | Body |
| 5-6 | BeltPlateL/R | Block | 0.6 x 3.4 x 4.2 | ±3.8, 13, 2 | ChampGold, Metal; SurfaceGui "K.O." in Ink on the outer face | Body |
| 7 | Trunks | Block | 10 x 6 x 6 | 0, 11, 8.5 | Trunks (near-black) | Body |
| 8 | DustBin | Cylinder, axis Z | Ø8.5, L12 | 0, 5.6, 1 | BinClear, T 0.55, SmoothPlastic; ParticleEmitter dust inside | Body |
| 9 | BinHatch | Cylinder, axis Z | Ø9, L0.8 | 0, 5.6, 7.4 | Copper, Metal; **hinged on its left (-X) edge like a door** | Hatch |
| 10 | HandleGrip | Block | 1.6 x 6 x 1.8 | 0, 18.6, 3; tilted back 20° | Charcoal | Body |
| 11 | HandleBar | Block | 1.6 x 1.6 x 6.5 | 0, 21.4, 0.4 | Charcoal; **stamina gauge** = SurfaceGui with 3 segments on both sides (LightInfluence 0) | Body |
| 12 | Trigger | Wedge | 0.8 x 1.5 x 1.4 | 0, 19.2, 0.9 | FightRed | Body |
| 13 | Skull | Ball | Ø6.2 | 0, 13.3, -13.7 | ChampSkin, Reflectance 0.08 (bald sheen) | Head |
| 14 | Jaw | Block | 4.8 x 3 x 3.6 | 0, 11.6, -14.4 | ChampSkin (square, heavy) | Head |
| 15-16 | BrowL/R | Block | 2.6 x 1 x 1.4 | ±1.25, 14.5, -16.3; roll ±14° so the inner ends dip (scowl) | SkinShadow | Head |
| 17-18 | EyeL/R | Block | 1.1 x 0.5 x 0.3 | ±1.2, 13.7, -16.4 | EyeWhite (narrow glare slits) | Head |
| 19 | Nose | Block | 1.6 x 1.2 x 1 | 0, 12.8, -16.6 | SkinShadow (broad, flat) | Head |
| 20 | Mouth | Block | 2.4 x 0.35 x 0.3 | 0, 11.4, -16.25 | Ink (flat scowl line) | Head |
| 21 | GoldTooth | Block | 0.5 x 0.5 x 0.3 | -0.6, 11.55, -16.35 | ChampGold, **Neon** (it glints) | Head |
| 22-23 | FaceMarkA/B | Block | 0.2 x 0.35 x 1.9 and 0.2 x 0.35 x 1.5 | -2.1, 15.1, -15.6 (pitch 35°) and -2.5, 14.2, -15.2 (pitch -30°) | Ink | **FaceCues** |
| 24-25 | DeltoidL/R | Ball | Ø5.6 | ±6, 14, -8.5 | ChampSkin | ArmUpper |
| 26-27 | UpperArmL/R | Block | 4.4 x 6.5 x 4.4 | ±6.2, 10, -9.5; pitch 10° | ChampSkin | ArmUpper |
| 28-29 | ForearmL/R | Block | 4.2 x 5 x 4.2 | ±6.2, 5.5, -10.5 | ChampSkin | ArmLower |
| 30-31 | GloveL/R | Ball | Ø6 | ±6.2, 3, -11.2 | FightRed (SmoothPlastic; Neon while telling) | ArmLower |
| 32 | Wand | Cylinder | Ø1.3, from (0, 5, -4.5) to (0, 1.6, -16) | | Chrome, Metal | Wand |
| 33 | FloorHead | Block | 10 x 2 x 3.6 | 0, 1, -17 | Charcoal | Wand |
| 34 | LedStrip | Block | 8.5 x 0.35 x 0.2 | 0, 0.7, -18.85 | LedIdle, **Neon** | Wand |
| 35-36 | ThighL/R | Block | 4.4 x 7 x 5.5 | ±4.8, 8, 9.5; pitch -15° | ChampSkin | Body |
| 37-38 | TyreL/R | Cylinder, axis X | Ø5.6, W2.4 | ±5.6, 2.8, 11 | Charcoal | WheelL/R |
| 39-40 | HubL/R | Cylinder, axis X | Ø3, W2.8 | ±5.6, 2.8, 11 | Brass, Metal | WheelL/R |

Extras, not counted in the 40:
- **Root:** an invisible Block 12 x 14 x 30 at (0, 8, -3). It's the PrimaryPart.
- **BinLatch** (3 parts, below).
- **FaceCues:**
  - It's a separate Model under Head, holding parts 22-23. If moderation forces a change, delete it or swap it for
    a 2.2 x 2.6 plate with the `ImageIds.FaceMark` decal. The face still reads without it: the brow, scowl, tooth
    and dome carry the caricature.
  - The marks are our own two-stroke drawing (a hooked arc over the left brow and a short counter-stroke at the
    temple). Not traced.
- **Binned players:** show them inside the bin at `Theme.Nozzle.BinnedDisplayScale = 0.3`, tumbling. At build scale
  the bin is about 4.25 Ø x 6 studs, which fits 4-6 at that scale. This is the money shot.

**Joints** (Motor6D or CFrame setters in the style of 001 `Models/Ghosts`; pivots in design studs):
| Joint | Part0 → Part1 | Pivot |
|---|---|---|
| Axle (pitch: rear-up and flop) | Root → Body | 0, 2.8, 11 (the wheel axle) |
| Neck | Body → Head | 0, 12.5, -11 |
| ShoulderL/R | Body → ArmUpper | ±6, 14, -8.5 |
| ElbowL/R | ArmUpper → ArmLower | ±6.2, 7.5, -10 |
| Inlet | Body → Wand | 0, 5, -4.5 |
| Hatch (hinge on Y) | Body → BinHatch | -4.5, 5.6, 7.4 |
| SpinL/R | Body → Wheel | ±5.6, 2.8, 11 |

Because the rear-up pivots on the axle, the wheels stay planted with no leg IK. Wheel spin is speed / 2.8 rad/s.

**Poses** (degrees; pitch + = nose up; ease-out unless noted):
| Pose | Body (Axle) | Head (Neck) | Arms (Shoulder / Elbow) | Wand | FX |
|---|---|---|---|---|---|
| CRAWL / PATROL | 0, bob ±0.4 y | -5 (chin down, glaring) | walk: shoulders alternate ±18 at 1.6 Hz (knuckle-walk); elbows 0 | 0 | LED idle; wheels roll |
| GALLOP (hunt, charge) | ±5 pitch rock at 2.5 Hz | -10 | both arms in phase ±30 | +5 (lifted) | dust puffs from the gloves |
| REAR-UP (the tell) | +60 over the tell time | -55 (face stays on you) | guard: shoulder +100, elbow -120, yaw 15 inward: gloves cover the jaw | -60 (floor head stays down) | bob-and-weave: roll ±8 at 2 Hz plus head sway ±1.5; glove Neon in the tell colour + `GloveTell` light |
| JAB | +40 | -40 | lead arm: shoulder +70, elbow 0, 0.12 s snap; lunge 3 studs | | white flash |
| HAYMAKER | +60 → +5 slam | -20 | rear arm sweeps an overhead arc to the floor 6 studs ahead | | red glow; dust ring at impact |
| UPPERCUT (bell 3) | +20 → +70 | +10 | from elbow -90 low to shoulder +160 | | orange glow |
| SUCTION / SWEEP | -8 (low) | -15 | splayed ±15 roll | wand +4 studs forward; sweep = body yaw 180 over 1.2 s | LED and cone SuctionBlue; dust streaks pulled into the floor head |
| SNIFF (anti-camp) | -10 | -20, sideways nuzzle ±10 | elbows -20 | floor head jammed into the gap | LED blue flicker; "sniff" puffs |
| GASSED (3 s) | -6, body y -1.5, heave ±0.3 at 1.2 Hz | -25 (hanging) | shoulders roll out ±15, elbows -25 (buckled) | -5 | steam from the CycloneBand; gauge empty and blinking red; LED T 0.6; eyes squint to 0.25 tall |
| KNOCKED DOWN (5 s) | **roll 95° onto his right side** in 0.4 s (overshoot 105 → 95 bounce); bin faces the camera | roll +20, limp | arms flop out: shoulder +30, elbows 0 | limp | wheels spin free, decaying; Hatch swings +100 at 0.5 s and players spill out; eyes rotate 45° (X-eyes); 3 gold Neon stars circle the head |
| BELL / FLEX | +70 | +10 (chin up) | double biceps: shoulder +170, elbow -100 | -60 | tooth glint; belt plates flash |
| VICTORY (bin-out) | FLEX held, slow turn on the wheels | | | | confetti from the TV |

### BinLatch (core, 3 parts; welded to BinHatch)
GDD §6.2 puts the latch "on his back handle". At build scale the handle bar sits about 10.7 studs up, out of the
7-stud reach for Small and Tiny players. **The latch goes on the rear bin hatch instead (about 2.8 studs up), still
"on his back end", reachable at every size.**
- Button: Cylinder Ø3 x 0.6 (design), ChampGold Neon.
- Ring: Cylinder Ø4.4 x 0.2, ChampGold, Transparency 0.5 at rest. It goes Neon and pulses when someone is binned.
- Arrow: a Wedge in Ink, pointing at the button.
- A BillboardGui "EJECT!" shows over it while anyone is binned.

This is a DESIGN ISSUE for the game-designer; see my finish note.

## UI look: fight-night poster / ring card
- **Fonts:**
  - `Bangers`: stamps, titles, big numbers
  - `Oswald` (UPPERCASE): ring-card labels and timers
  - `GothamBold`: body text
- **Shapes:** radius 6 (cards 4), 3 px strokes.
- **Panels (kit Shop, Results, Collection):** near-black 28,22,24, a 3 px gold stroke, and a **red ribbon header** in
  cream Bangers. Inner item cards are cream with Ink text.
- **Ring cards (game HUD):** cream cards with Ink Oswald text and a red ribbon:
  - top centre: "ROUND 2 · 1:43" (the bell number is the round)
  - "KNOCKDOWNS ●●○" shown as 3 glove icons (gold when scored, Ink outline when not)
  - the lobby's modifier card, as a fight poster: "TONIGHT: POPCORN PARTY!"
- **Stamps:**
  - Bangers 96-120, tilted -6°, pop from 1.3x to 1x.
  - Bad news ("BINNED!", "YOU SHRINK!"): a red slab with cream text.
  - Good news ("SLIPPED!", "KNOCKDOWN!", "CLUTCH RESCUE!", "NEW CHAMPION!"): a gold slab with Ink text.
  - All with a 3 px Ink stroke.
- **Buttons** (≥ 44 px; standard height 56):
  - Primary: red with cream text.
  - Buy: gold with Ink text.
  - Team (CRANK / RESCUE / EAT): gold with Ink text.
  - All with a 3 px Ink stroke.
- **Mobile:** ACTION is a 112 px round button (its label changes); SHOVE is 84 px; the bin's < > buttons are 96 px
  each.
- **Vignettes:** a red edge while he hunts YOU; a blue edge while binned.
- **Size badge:** next to lives: NORMAL, SMALL or TINY (`Theme.Sizes`).

## Model list (for the world-builder; ★ = core M1)
Builders go in `src/shared/Models/` and follow the 001 `Models` conventions:
- the pivot is the base centre at y = 0, facing -Z
- each builder is a pure function returning a Model
- every part gets a `Role` attribute

| Model | Function name | Size (studs) | Description (primitives) | Parts budget |
|---|---|---|---|---|
| ★ K.O. Nozzle | `Models.Nozzle(opts)` + pose setters `SetPose(model, pose, t)` | 16 x 9 x 8.4 (×0.5 of the table) | the table above | 40 (+Root, +Latch) |
| ★ Bin latch | `Models.BinLatch(hatch)` | Ø2.2 | Cylinder button + Cylinder ring + Wedge arrow | 3 |
| ★ Spring Glove (×3; M1 = 1) | `Models.SpringGlove()` + `SetArmed(m, bool)` / `Fire(m, t)` / `SetDented(m)` | 8 x 8 x 10 | a Walnut base Block 6x3x6; 3 Chrome Cylinder coils; a Brass arm Block; a **gold** Ball glove Ø6 + a cuff Cylinder + a Ball thumb Ø2.4; it fires 8 studs into the zone | 9 |
| ★ Strike zone | `Models.StrikeZone()` + `SetState(m, state)` | 12 x 2.5 x 12 | Block pad 12x0.2x12; 4 Brass Cylinder corner posts 0.8x2.5; 4 thin rope Blocks 0.3 tall at 2 studs (`Theme.Zone`) | 9 |
| ★ Crank | `Models.Crank(height)` (height fits the gate: 4 / 2.8 / 1.6) | 2.5 x h x 2.5 | a Brass Cylinder post; a Cylinder wheel; a red Block handle; a gold Neon progress ring Cylinder; a gold base disc | 5 |
| ★ Popcorn pile | `Models.PopcornPile()` | 4 x 2 x 4 | 5 Balls (`Theme.Popcorn.KernelSize`), cream, one butter-gold | 5 |
| ★ Tipped popcorn bucket | `Models.PopcornBucket()` | 6 x 5 x 8 (on its side) | a Cylinder bucket in Cream + 2 ChampGold stripe Cylinders + 3 spilled kernel Balls | 6 |
| ★ Den shell | `World.Den` (assembly) | 150 x 60 x 110 | HoneyOak WoodPlanks floor; DenTeal walls with a Walnut wainscot (height 14) and baseboard (2); Ceiling at 60; doorway to the hall | ≤ 40 |
| ★ Window (×3) | `Models.Window()` | 22 x 34 x 3 | a SunPane Neon pane (T 0.35, CastShadow off), a Cream frame (4 Blocks) + a cross mullion (2), 2 Mustard Fabric curtain Blocks | 9 |
| ★ Rug | `Models.Rug()` | 96 x 0.3 x 64 | a Cream border Block; a RugNavy field; a RugBurgundy diamond medallion (Block, 45° yaw); a gold inner diamond; 4 burgundy corner squares; 2 long burgundy stripe bands | 10 |
| ★ Armchair (×2) | `Models.Armchair()` | 16 x 15 x 15 | Oxblood Leather: a seat Block on 4 stubby Walnut legs, 2 fat arm Blocks, a back Block, a seat cushion, a front **skirt** Block whose bottom edge is **3.6 above the floor** (the Small gap) with a gold arch trim; under it a 13 x 3.6 x 12 crawlspace | 11 |
| ★ Sofa | `Models.Sofa()` | 36 x 14 x 15 | an Armchair stretched: base, back, 2 arms, 3 seat cushions, 2 back cushions, skirt at **3.6** clearance, 4 legs | 15 |
| ★ Fireplace (landmark) | `Models.Fireplace()` | 36 x 28 x 6 | a Brick HearthStone surround (3 Blocks around the opening), an Ink firebox, an Ember Neon log pile (3 Cylinders), a Brass fire-screen Block (solid: no hiding in the fire), a Walnut mantel 40x2x7 at y 28, a hearth slab 44x1x10, 2 gold trophies on the mantel | 15 |
| ★ TV cabinet (spawn) | `Models.TvCabinet()` | 30 x 26 x 8 | a Walnut cabinet Block with 2 door Blocks; an Ink TV body; a TvGlow screen Block with SurfaceGui (a cartoon boxing-match replay from UI Frames: two blob boxers trading jabs) and a SurfaceLight | 6 |
| ★ Ottoman | `Models.Ottoman()` | 12 x 6 x 12 | a solid Oxblood Leather Block + a cushion + 4 Walnut feet (no gap: not a hiding spot) | 6 |
| ★ Floor lamp | `Models.FloorLamp()` | Ø10 x 32 | a Brass base Cylinder, a pole Cylinder, a Cream shade Cylinder (T 0.1) + PointLight `FloorLamp` | 4 |
| ★ Gap sign | `Models.GapSign(size)` | 3 x 3 x 0.4 | a Cream plaque on a post with a SurfaceGui size icon (a stick figure + "SMALL" / "TINY") | 2 |
| ★ Locker Room | `Kit.World.Lobby` themed with `Theme` (Floor = navy mat, Wall = DenTeal, Trim/Play = gold) | 120 x 90 | the kit lobby + the pieces below | kit ≈230 |
| ★ Ring ropes around EntryPad | `Models.RingRopes(w)` | 20 x 6 x 20 | 4 Brass corner posts (Cylinders) + 2 Cream rope Blocks on 3 sides (the front is open) + 4 corner pads (2 FightRed, 2 SuctionBlue; this is the only scenery use of red/blue, as boxing-corner colours) | 14 |
| ★ Champ statue | `Models.Nozzle({ scale = 1 })` posed **FLEX**, anchored, on a plinth | 30 tall | the Nozzle builder (reuse) + a Walnut plinth Block + a gold plate; a Kit NeonSign "KNOCK OUT THE CHAMP" above | 40 + 2 |
| ★ Locker bank (×2) | `Models.LockerBank(n)` | 4n x 14 x 4 | one DenTealDark Block per locker with a SurfaceGui vent/number + a Walnut bench Block | n + 1 |
| Memorabilia wall | `Models.PosterFrame(w, h, art)` ×8 | 8-14 wide | an Ink frame Block, a Cream mat Block, an art plate with a SurfaceGui-drawn **generic** B&W boxer silhouette (our own; never a real fighter or photo) or `ImageIds.Posters[i]` | 3 each |
| Trophy shelf + trophies | `Models.Trophy(kind)` cup / figure / belt | 2-5 tall | a gold Cylinder cup + 2 Ball handles + a Walnut base; the figure kind is a Ball-and-Block boxer on a base | 5 each |
| Mounted vintage gloves | `Models.MountedGloves()` | 6 x 5 | 2 Oxblood Balls (dark, not FightRed) + cuffs + a Walnut hook plaque | 5 |
| Hall + Trophy Room shell | `World.TrophyRoom` | hall 40 x 24; room 24 x 20 | DenTealDark walls; the room has a hatch window that glove 3 fires through, trophy SpotLights | ≤ 25 |
| Hatch door + pet flap | `Models.HatchDoor()` | 10 x 18 | a Walnut door Block, a Brass knob Ball, a pet flap (2.4 x 2.2 opening, Cream flap Block hinged on top) with a gold arch trim | 6 |
| Mouse hole | `Models.MouseHole()` | 2.4 x 2.2 | a round-top arch in the baseboard: an Ink opening + gold trim (2 Blocks + a Cylinder top) + a tiny "TINY" sign | 4 |
| Trophy case / belt display | `Models.TrophyCase()` | 14 x 12 x 5 | a Walnut frame, 3 shelves, open front (no Glass) | 8 |
| Dust Bunny | `Models.DustBunny()` | Ø1.6 | a fluffy Ball (T 0.15) + 2 Ink eye Blocks + 2 ear Balls + a Fabric puff | 6 |
| Golden kernel | `Models.GoldenKernel()` | Ø1.4 | a Neon gold Ball + 2 Balls + a Beam (`Theme.Popcorn.GoldenBeam`) + Sparkles | 3 |
| Side table, bookshelf, plant | `Models.SideTable/Bookshelf/Plant` | | simple Walnut Blocks; books as 3-4 colour-blocked Blocks | ≤ 8 each |
| Avatar skins (8) | `Models.Skin(id)` | avatar | robes, headgear and so on: welded Blocks/Balls on R15 parts (GDD §12.2) | ≤ 8 each |

**Catalog reuse:**
- `Kit.World.Lobby`, `Kit.World.NeonSign` and `Kit.World.Util` (part helpers), as-is with this Theme.
- 002 `World/Sky.luau` (applies the Theme lighting presets by name), adapted to `Base`, `Bell2`, `Bell3` and
  `LightsOut`.
- 001 `Models/Ghosts.luau`: the pattern for an anchored creature with `Role` attributes and CFrame pose setters
  (`SetRexArms`, `SetRexStars`). Adapt it for the Nozzle joints and the knockdown stars.
- 001 `Models/Pickups.luau`: the pickup pivot pattern, for popcorn and the golden kernel.
- 001 `Models/Orb.Mannequin`: Part-built avatars for the store scene (the avatars in the bin).

Approximate part total: den ≈ 450, Locker Room ≈ 330, Nozzle ≈ 45. Well under 6,000.

## Layout notes (for the world-builder)
**Scale:**
- 150 x 110 den (GDD), walls 60 tall. The origin is the den floor centre; north = -Z.
- Every lane Nozzle must use is **≥ 14 studs** clear (he's 9 wide and turns). Every gap he must not use is
  **≤ 8 wide** or under 3.6 clearance.
- Furniture never makes a Normal-size hiding spot (the ottoman is solid).

| Place | Where | Notes |
|---|---|---|
| West window wall | x = -75; windows centred at z = -35, 0, 35; sill at y 8 | The sun comes from here; long light stripes run across the rug. |
| Sofa | centre (-40, 0, 5), long axis on Z, faces east | Small gap under it. **Nozzle starts behind it** at (-60, 0, 5), backlit by the windows: the first thing players see is his silhouette rising against the sunset. |
| Rug | 96 x 64 centred (0, 0, 0) | The chase floor. The medallion is the visual centre. |
| Ottoman | (8, 0, -2) | A tipped popcorn bucket on top; a loop to juke around. |
| Fireplace (landmark, glove 1) | centred (-10, 0, 52) on the south wall | **Zone 1** centred (-10, 0, 27), on the rug's south edge. The glove is mounted at the hearth front (-10, 0, 37), firing north. **Crank 1** in the open at (14, 0, 46). |
| Memorabilia wall (glove 2) | north wall, z = -55 | A salon grid of 8 posters between y 16 and 44, a trophy shelf at y 13 and mounted gloves. **Zone 2** at (22, 0, -42) on the wood floor, with the glove at the wall base (22, 0, -52), firing south. |
| Armchairs A / B | A (-40, 0, -42), B (-16, 0, -42), facing south | **The gap between them is 8**: players squeeze through, he goes round. **Crank 2** under A (height 2.8). Floor lamp at (-60, 0, -46). |
| TV cabinet (spawn) | x = 71, centred z = -10, screen faces west | Players spawn in front at (60, 0, -10), facing west. They see the sunset windows, Nozzle rising behind the sofa, and the gold zone 1 glowing to their left, with the HUD arrow to crank 1. |
| Hall | doorway in the east wall at z 25-43 (18 wide); hall interior x 77-117, z 22-46 | A dead end: a trap at bells 1-2; only Tiny players escape through the pet flap. |
| Trophy Room | interior x 87-111, z 0-20 (24 x 20), north of the hall | Glove 3 fires out through the **hatch** window into **zone 3** at (99, 0, 32) on the hall floor. The **pet flap** is in the hatch door; **crank 3** is at (99, 0, 6). |
| Mouse hole | den east wall baseboard at z = -40 | A 12-stud Tiny tunnel straight into the Trophy Room's west side: a second Tiny route. |

**Sightlines and colour:**
- From the spawn you see all three landmarks: the windows (west), the fireplace (south-left) and the memorabilia wall
  (north-right). Keep the centre of the rug clear of tall props.
- Gold draws the eye to the goals: armed zones glow gold Neon, cranks have gold rings, the gap arches have gold
  trims, and popcorn glints gold. Nothing else in the den is bright gold except trophies, which sit high on
  shelves, above eye level.
- Red and blue appear only on him, so the brightest saturated things in any frame are the goal (gold) and the
  threat (red/blue).
- The den is warm wood and teal and the hall is darker teal, so the hall reads as "deeper, riskier".
- **Popcorn spots** (10; GDD §10.4):
  - ottoman top (8, 6, -2)
  - tipped buckets at (25, 0, -15), (-20, 0, 25) and (40, 0, 30)
  - window nook (-68, 0, -30)
  - by the lamp (-58, 0, -38)
  - fireplace side (25, 0, 45)
  - under the sofa (-40, 0, 5) [Small]
  - under armchair B (-16, 0, -42) [Small]
  - Trophy Room (104, 0, 14) [Tiny]

## Store art concept (Phase 7)
The scene for this is set up by a store `scene.luau` using `Mannequin` avatars.
- **Icon (512):**
  - a **Tiny avatar** in the bottom third, looking up and flailing
  - above it, the **giant red glove** mid-haymaker, glowing, filling the top-left half
  - behind it, Nozzle's scowl, dome and gold tooth, backlit by the sunset window (warm orange rim, teal wall)
  - no text, or "K.O.!" at most
  - test it at 64 px: it must read as "red glove + tiny guy + angry bald face".
- **Thumb 1, the hook:**
  - Nozzle reared up in the sunset den, gloves in guard
  - **3 avatars tumbling in his clear bin**, and one Tiny avatar sprinting in the foreground
  - title in Bangers "ESCAPE THE VACUUM CHAMP" on a red ribbon
- **Thumb 2, the team win:**
  - a gold Spring Glove going BOING into his side, him flopping
  - avatars cheering on the gold rope ring
  - stamp "KNOCK HIM OUT!" and a 3-glove meter
- **Thumb 3, the shrink:**
  - the same avatar at 3 sizes (Normal, Small, Tiny) in front of the towering armchair, its gold skirt arch glowing
  - stamp "YOU SHRINK EVERY ROUND!"
- **Accent for `store_art.py --accent`:** FightRed `#DC2428` (secondary: ChampGold `#FFC438`).
