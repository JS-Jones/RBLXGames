# Style guide: Be the Pinball: Ghost Rex

Owner: art-director. Phase 2, 2026-12-07. Sources: `design/pitch.md` (Revisions 2–3, Store art direction, every Producer
note), `design/decisions.md`, `design/idea-rating.md` (try 3) and `design/gdd.md` (sections 0–2, 4, 5.11–5.12, 7, 10–13,
16.2, 17.5, 18, 25). **GDD section 4 is the collision truth**: every solid-looking thing sits on its 2D geometry.
All values here are mirrored in `src/shared/Theme.luau`. If this file and Theme disagree, **Theme wins** and this file is fixed.

---

## Mood words (3)
**Spooky-cute. Moonlit. Glowing.**
A foggy grey-green valley at night where the only bright things are the things that matter: your orb, bone-white
fossils you play on, lime glows you can score on, and a burst of rarity colour when a ghost pops out.

## The one rule behind every other rule: the read order
A kid on a phone must read the table in this order, through fog, in under a second:
1. **The orb** (yours): the brightest object on the floor. Clear glass, a warm light inside on the avatar's face, a white
   sheen, and a white outline (own orb only).
2. **The flippers**: the biggest bone-white shapes in the lower third, with a lime glowing spine.
3. **The Tar Pit**: the black pool with an emerald glow line under the flippers (danger).
4. **Footprints**: flat glowing marks on the darkest floor. Nothing else on the floor is shaped or coloured like them.
5. **Scorables**: everything that scores glows lime (bumper rings, sling bands, lane plates, skull eyes, ramp arrows).
6. **Everything else** (cliffs, trees, rails) is low-contrast grey-green stone and bark that frames, never competes.

Value rule: the floor is dark (Moss), the fossils are light (Bone), the fog is mid (Mist). Bright, saturated colour is
**reserved** for rarity, potions, the crown, footprints, orb skins and the UI. Never spend it on scenery.

---

## Palette
Eight core colours, each with one job. Mirrored in `Theme.Palette` (core) and `Theme.Colors` (core + shades + reserved).

| Token | RGB | Job |
|-------|-----|-----|
| `Mist` | 150, 174, 158 | Fog and Atmosphere colour, sky, far silhouettes, dim UI text |
| `Moss` | 50, 64, 54 | **The playfield floor** (the ghost zone). Dark so the orb, flippers and prints pop |
| `Stone` | 98, 112, 102 | Cliffs, rocks, the stone Rex skull at the ramp, board frames, pads |
| `Bone` | 228, 221, 196 | **Fossils you play on**: flippers, skulls, ribs, the spine, posts, the podium tops; UI text |
| `Bark` | 34, 40, 36 | Deep darks: dead trees, eye sockets, UI panels, outlines |
| `Glow` | 165, 255, 80 | **Neon lime: everything that scores**, the PLAY/FLIP accent in UI |
| `Moonlight` | 214, 230, 234 | The moon, orb sheens, rim lights, LANTERN |
| `TarGlow` | 30, 200, 140 | **Danger only**: the Tar Pit glow line and bubbles (emerald, not lime) |

**Shades** (same hues, for depth; never new hues):

| Token | RGB | Use |
|-------|-----|-----|
| `MossLight` | 64, 82, 68 | Floor of the flipper zone (y 10–100) and the lane strip (y 262–300): frames the flippers and letters |
| `MossDeep` | 40, 52, 44 | The valley ground outside the table, the Overlook |
| `StoneDark` | 72, 84, 76 | Lower cliff strata, plunger lane floor |
| `StoneLight` | 128, 142, 130 | Cliff tops, ledge caps (catch the moonlight) |
| `BoneShade` | 182, 174, 148 | Secondary fossil parts: rails, fences, guides, vertebra ridges |
| `BoneDark` | 130, 124, 104 | Brows, cracks, fossil detail |
| `Tar` | 16, 22, 18 | The Tar Pit surface, holes, tunnel mouths |
| `Fern` | 76, 106, 72 | Ferns and moss tufts on the cliffs (desaturated: never the Moss tier green) |

**Reserved colours** (off-palette; only for the things that matter):

| Token | RGB | Only for |
|-------|-----|----------|
| `FootPlain` | 175, 205, 185 | Plain footprints (Common/Uncommon, and every far print) |
| `FootWarm` | 255, 222, 140 | Warm footprints (Rare+, or the Rex) |
| `Grow` / `GrowGlass` | 255, 60, 80 / 255, 160, 170 | GROW potion, GIANT aura, own-orb outline while GIANT |
| `Shrink` / `ShrinkGlass` | 40, 225, 255 / 175, 240, 255 | SHRINK potion, tiny aura, **the Nest Skull eye tunnels** (cyan says "tiny goes here") |
| `Crown`, `Pillar` | 255, 205, 50 / 255, 215, 80 | Crown, crown light pillar, jackpot digits, Gold medal |
| `Bronze`, `Silver`, `Gold` | 200, 122, 72 / 205, 216, 230 / 255, 205, 50 | Medals, Podium steps, Mastery star rings |
| `RexBody`, `RexEye` | 150, 255, 210 / 255, 60, 60 | The Ghost Rex (spectral aqua-mint, red eyes) |
| `EyeWhite` | 235, 255, 245 | Ghost eyes (all tiers except Shadow) |
| Rarity colours | see the tier table | Ghost looks, companions, nameplates, bursts |
| Mannequin colours | see the model list | The demo kid avatar |
| UI colours | see UI look | HUD and panels |

---

## Materials
Four world materials and one effects material. Nothing else (no Wood, Grass, Foil, Brick, Fabric).

| Material | Theme key | Used for |
|----------|-----------|----------|
| `SmoothPlastic` | `Materials.Bone` | Fossils, table pieces, the floor, ghosts, mannequin. Clean flat colour = the best read on phones |
| `Slate` | `Materials.Stone` | Cliffs, rocks, the stone Rex skull, board frames, the Nest room walls |
| `Neon` | `Materials.Glow` | **Only** scorables, eyes, the Tar glow, potion liquid, the moon, crown jewels, companions' bodies |
| `Glass` | `Materials.Glass` | The orb shell and potion flasks |
| `ForceField` | `Materials.Fx` | Effects only: the crown shield bubble and the Night-Glass prestige rim |

**Neon discipline:** Neon lime appears only on things that score or that you aim at. Scenery never glows. The floor never
glows except footprints, lane plates when lit, and flat arrows that point at a scoring shot.

---

## Lighting and atmosphere
The **environment-artist** applies `Theme.Lighting.Base` in `World.Build()` (so headless renders read it), and a client
`LightingFx` module tweens between `Theme.Lighting.Phases` on the `CyclePhase` event. **Lighting phases are applied per
client**, so game-1 clients skip the Rampage look (GDD change 3) while still getting the Surge fog.

### Base (moonlit night that still reads)
| Property | Value | Why |
|----------|-------|-----|
| `ClockTime` | **0** (midnight) | Moon overhead: the light comes from above, so shadows fall straight down and never hide the ball |
| `GeographicLatitude` | 25 | |
| `Brightness` | **2.6** | A bright moon; night but readable |
| `Ambient` | 78, 92, 84 | Lifts the shadow side of every part so nothing goes black |
| `OutdoorAmbient` | 118, 138, 126 | Grey-green fill |
| `ColorShift_Top` | 170, 200, 190 | Cold moonlight on top faces (the faces the camera sees) |
| `ColorShift_Bottom` | 40, 60, 50 | |
| `EnvironmentDiffuseScale` / `SpecularScale` | 0.35 / 0.25 | |
| `ExposureCompensation` | **0.35** | |
| `GlobalShadows` / `ShadowSoftness` | true / 0.4 | |
| `FogStart` / `FogEnd` / `FogColor` | 0 / 100000 / Mist | **Ignored while an Atmosphere exists.** All fog comes from the Atmosphere |
| `Technology` | **Future** (ShadowMap acceptable) | Set in `default.project.json` (Lighting `$properties`), not from a script. Orb PointLights light the avatar face |
| `Sky` | StarCount 1800, `CelestialBodiesShown = false` | No textures are set. The real moon is hidden because we build our own moon as a landmark |

### Atmosphere, ColorCorrection, Bloom per phase
| Phase | Atmosphere Density / Offset / Haze / Glare | Atmosphere Color / Decay | ColorCorrection (Bright / Contrast / Sat / Tint) | Bloom (Intensity / Size / Threshold) | Moon colour | Tween in |
|-------|------|------|------|------|------|------|
| **Calm** | 0.32 / 0.25 / 1.4 / 0 | 152,176,160 / 62,84,72 | 0.02 / 0.16 / −0.12 / 232,248,236 | 0.85 / 30 / 1.3 | Moonlight | 2.0 s |
| **Ghost Surge** (fog x1.6) | **0.51** / 0.25 / 2.6 / 0 | 138,182,150 / 56,96,70 | 0.03 / 0.20 / −0.05 / 215,255,225 | 1.10 / 34 / 1.2 | 200,255,215 | 1.0 s |
| **Rising** | 0.32 / 0.25 / 1.5 / 0 | 156,170,156 / 74,76,66 | 0.02 / 0.18 / −0.10 / 242,242,230 | 0.85 / 30 / 1.3 | 235,225,205 | 6.0 s (slow dread) |
| **REX RAMPAGE** | **0.24** / 0.3 / 1.0 / 0 | 176,150,140 / 96,50,44 | 0.03 / 0.26 / +0.05 / 255,226,214 | 1.20 / 34 / 1.2 | 255,140,120 | 0.8 s |
| **Podium** | as Calm | as Calm | 0.04 / 0.18 / −0.05 / 240,250,236 | 1.0 / 32 / 1.25 | Moonlight | 2.0 s |

- **Surge** thickens the fog but footprints, Neon and Highlights punch through it (the bloom rises with it). Readability
  floor: if the flipper tips lose contrast at the touch camera, cap Surge density at **0.45** and tell me.
- **Rampage** *thins* the fog (everyone must see the visible Rex chase) and warms everything toward red: alarm, not horror.
  The moon prop turns red-orange from `RampageWarning` (4:25). Lighting Brightness 2.8, Ambient 96,82,78 during Rampage.
- **Rising** slowly drains the green toward a dusty tone over its 130 s (6 s tween, then hold), so the dread builds without UI.
- No SunRays, no DepthOfField, no Blur (phones, readability).

---

## Shapes and silhouette rules
1. **Collision truth.** Every visual surface of a solid element sits within **±0.5 studs** of its collider surface (the
   segment or circle **plus its radius**). Nothing solid-looking may occupy the ball's space (**h 0–24**, the GIANT
   ball's height) where there's no 2D collider. Above h 24, skulls and horns may be bigger than their circles.
2. **Camera fade.** Any part taller than h 12 inside the playfield (skull horns and domes, the spine and the Rex skull)
   gets the CollectionService tag **`CameraFade`**. The camera fades tagged parts to 0.65 transparency while they're
   between the camera and your ball.
3. **Chunky.** Minimum feature thickness: 1 stud on table pieces, 0.6 on ghosts, 0.25 on companions. No hairline parts
   except flat floor marks.
4. **Read from above.** The camera looks down at 42–54°. Put identity on top: eyes on the top-front of heads, frills
   tilted back, horns up, letters on Top faces, glowing spines on flipper tops.
5. **Cute proportions.** Ghost heads are about 1.4x realistic size, eyes are big and glow, the Rex has tiny arms.
6. **Ghost wisp rule.** Ghosts are translucent; legs, feet and tail tips are **+0.2 more transparent** than the body, so
   they fade into the fog from the bottom. Eyes are always Neon and fully opaque.
7. **No grey default.** Every part sets `Color` and `Material` from Theme. `Lib.Build.part` defaults to SmoothPlastic
   but not to a Theme colour. A grey (163,162,165) part is a bug.
8. **Anchored, CanCollide false** for everything visual on the table (the sim owns collisions). `CastShadow = false` on
   Neon, Glass, ghosts and flat floor marks.
9. **Renderer-aware.** `render_map.py` draws Wedges and Cylinders as boxes in the perspective renders, but Balls and
   Blocks correctly. For store-critical silhouettes (orb, mannequin, Rex head and jaws, raptor head, flipper ends)
   prefer **Balls and rotated Blocks** over Wedges and Cylinders.
10. **Highlight budget.** Roblox renders at most 31 Highlights at once. Highlights are used **only** on revealed ghosts,
    the Rex/Echo/Lure/tutorial ghost, and your own orb's outline (worst case ≈ 22). Companions, crowns, others' orbs and
    props never use Highlights.

---

## The 7 rarity tiers (`Theme.Tiers`, order in `Theme.TierOrder`)
They read in the Roblox order **grey, green, blue, purple, orange, gold, then Shadow** (a near-black violet body with a
bright violet rim). **Bone (Rare) is blue, never yellow**, because warm footprints are pale gold and Golden is gold.
Scale is **visual only**: the 2D catch radius never changes.

| Tier | Body RGB / Transparency | Material (Reflectance) | Highlight fill / fill T | Highlight outline / outline T | Eyes | Particles (colour, LightEmission) | PointLight | Scale |
|------|------|------|------|------|------|------|------|------|
| **Fog** (Common) | 205,212,208 / 0.45 | SmoothPlastic | 190,200,196 / 0.72 | 240,245,242 / 0.2 | EyeWhite | 220,228,224, 0.4 | none | 1.00 |
| **Moss** (Uncommon) | 100,230,120 / 0.40 | SmoothPlastic | 70,220,100 / 0.66 | 190,255,195 / 0.1 | EyeWhite | 130,255,150, 0.6 | none | 1.00 |
| **Bone** (Rare) | 155,200,255 / 0.35 | SmoothPlastic | 80,150,255 / 0.60 | 215,235,255 / 0 | EyeWhite | 120,180,255, 0.8 | none | 1.00 |
| **Moon** (Epic) | 170,115,255 / 0.32 | SmoothPlastic | 150,90,255 / 0.58 | 230,200,255 / 0 | EyeWhite | 185,140,255, 0.9 | 170,115,255, r10, b1 | 1.05 |
| **Ember** (Legendary) | 255,130,45 / 0.28 | SmoothPlastic | 255,110,30 / 0.55 | 255,215,150 / 0 | 255,250,220 | 255,150,60, 1 (rising embers) | 255,130,45, r12, b1.5 | 1.10 |
| **Golden** | 255,205,60 / 0.18 | SmoothPlastic (0.35) | 255,200,40 / 0.50 | 255,250,210 / 0 | 255,255,240 | 255,230,120, 1 (sparkles) | 255,205,60, r16, b2 | 1.15 |
| **Shadow** (Mythic) | 45,20,70 / **0.10** | SmoothPlastic | 20,0,35 / 0.35 | **235,140,255 / 0** | **255,120,255** (big) | ink 30,0,50 at LightEmission 0 + sparks 235,140,255 | 200,90,255, r14, b2 | 1.20 |

**Companions** (0.25 scale, no Highlight): body Material **Neon** at transparency 0.25 in the tier body colour (Golden 0.15),
so they read as little glowing spirits. **Shadow companions** are the exception: a SmoothPlastic 45,20,70 body (T 0.1) with
a Neon 235,140,255 eye bar and crest. The Mastery ring under a companion is Bronze, Silver or Gold (Neon, T 0.3).

**Rex presets:**
- `Theme.Rex`: body RexBody 150,255,210 at T 0.35, fill 80,255,170 / 0.6, outline 220,255,235 / 0, **eyes RexEye 255,60,60**,
  teeth Bone, aqua wisps (LightEmission 0.8), PointLight 150,255,210 r18 b1.5, scale 1.0. During Rampage: the same plus
  Bone-coloured stomp dust at each footfall.
- `Theme.RexEcho` (the game-1 tutorial Rex, and the intro swoop): the **same look as the Rex** (it teaches "this is the
  Rex"), body T **0.45**, and on fade-in the outline flickers (outline T 0 ↔ 0.6 at 8 Hz for 0.4 s). Afterimage particles.

**Lantern look** (`Theme.Lantern`, private 5 s x-ray, not a reveal): body T 0.8, Highlight fill T 1, outline in the tier
outline colour, `DepthMode = AlwaysOnTop`. It looks like a sketch, not a reveal.

### Reveal escalation visuals (GDD 10.5; `Theme.Tiers[t].Burst`, `.Screen`, `.Nameplate`)
The **anticipation shimmer** (0.15 s, before the tier is known) is the same for all: 10 Moonlight particles converging
on the ghost plus a faint Mist ring. Then the tier burst plays at the ghost's position.

| Tier | Burst particles / radius | Burst colours | Shock ring | Extras | Screen layer (ui-engineer) | Nameplate |
|------|------|------|------|------|------|------|
| Fog | 12 / 6 | 220,228,224 + Mist | – | small puff | – | small (world, above the ghost) 1.0 s |
| Moss | 20 / 8 | 130,255,150 + 220,255,220 | – | | – | small 1.0 s |
| Bone | 36 / 12 | 120,180,255 + 230,240,255 | Neon ring to r 12 | | – | medium slide-in 1.4 s |
| Moon | 55 / 16 | 185,140,255 + 240,220,255 | ring to r 16 | | – | **slam** 1.6 s |
| Ember | 75 / 20 | 255,150,60 + 255,230,170 | ring to r 20 | rising embers 1 s | **edge glow** 255,140,40, T 0.4 → 1 in 0.4 s | slam 1.6 s |
| Golden | 110 / 26 | 255,215,80 + 255,255,230 | ring to r 26 | **confetti** (Gold, white, Glow, 255,120,190) + a 0.5 s gold light column | **full-screen flash** 255,215,90, T 0.35 → 1 in 0.25 s | slam + centre card 1.2 s |
| Shadow | 130 / 30 | **ink** 20,0,35 (LightEmission 0) + rim sparks 235,140,255 | violet ring to r 30 | particles burst **inward then out** (inverted) | **ink vignette** 20,0,35, edges T 0.15, centre clear, 0.35 s | slam + centre card 1.5 s |

- Ring = a flat Neon Cylinder disc, 0.3 thick, growing from 0 to the radius in 0.3 s while fading T 0.3 → 1.
- Particles: `Emit(count)`, Speed = radius / 0.45 s, Lifetime 0.5–0.7, Size 1.6 → 0, Drag 3. They play at half count
  for the lite (witness) version.
- **Catch:** "+points" float text in the tier `Text` colour; the orb flashes the tier colour (PointLight pulse 0.2 s).

---

## Orb, skins and trails

### The orb (`Models.Orb(radius)` + `Models.ApplyOrbSkin(orb, skinId)`)
| Part | Shape | Size | Material / colour | Notes |
|------|-------|------|-------------------|-------|
| `Shell` | Ball | D = 2r (8 normal, 24 GIANT, 3.2 tiny) | Glass, skin colour, **T ≥ 0.35 always** | PrimaryPart. The avatar must always show through |
| `Sheen` | Ball | 0.22 D | Neon, skin sheen colour, T 0.25 | On the shell surface at the upper-left-front; **spins with the roll** (the rolling cue) |
| `Sheen2` | Ball | 0.10 D | Neon, same, T 0.35 | Opposite side |
| `AccentA`, `AccentB` | per skin | ≤ 0.25 D | per skin | Optional; only some skins use them |
| `Light` | PointLight in Shell | range 12 (x radius/4) | skin light colour | Lights the avatar's face: the "YOU are in here" read |

- **Own orb only:** a Highlight outline (FillTransparency 1, OutlineTransparency 0) in white; red (Grow) while GIANT,
  cyan (Shrink) while tiny; Glow during ball save.
- **Others' orbs:** no Highlight; within 30 studs of your ball they render at 0.6 transparency (GDD 5.1).
- **Name tag:** BillboardGui above the shell (StudsOffset r + 2.5), DisplayName in FredokaOne 20 px, UiText with a 2 px
  UiStroke, MaxDistance 140. The crowned player's tag is Crown gold. AFK: "AFK" in UiTextDim and the orb at T 0.5.
- **Ball save halo:** a flat Neon Glow disc (D + 4 across, 0.2 thick, T 0.6) under the orb.
- **GIANT / tiny aura:** a ParticleEmitter in Grow / Shrink (Rate 10, LightEmission 1), the PointLight tinted the same.
- Part count: 3–5 parts + the avatar. Up to 12 orbs and 36 companions fit easily in the part budget.

### Orb skins (14 orbs; `Theme.OrbSkins`)
**No skin's dominant colour is a single rarity colour.** Each one is a non-rarity hue (teal, pink, cyan, red, navy,
ivory, ice, white) or clearly two-tone or multi-colour.

| id | Name | Shell RGB / T | Sheen | Light | Accent / particles | Dominant read |
|----|------|------|------|------|------|------|
| `orb_classic` | Classic | 225,242,255 / 0.55 | white | 255,236,200 | – | clear glass |
| `orb_ivory` | Ivory | 250,244,228 / 0.40 | pink 255,170,200 | 255,225,215 | – | ivory + pink |
| `orb_swampglass` | Swamp Glass | 40,150,140 / 0.45 | 200,255,120 | 120,255,200 | bubbles 220,255,200 rising inside | teal |
| `orb_lavalamp` | Lava Lamp | 255,80,170 / 0.40 | 255,220,240 | 255,120,200 | 2 Neon cyan blobs (60,230,255) bobbing inside | pink + cyan |
| `orb_firefly` | Firefly | 20,46,64 / 0.38 | 180,255,220 | 220,255,140 | fireflies 230,255,110 (Rate 10, LE 1) | navy + firefly dots |
| `orb_storm` | Storm | 64,74,104 / 0.40 | 180,240,255 | 170,220,255 | 2 Neon bolt blocks 190,245,255 (flicker) + sparks | slate-indigo + white bolt |
| `orb_meteor` | Meteor | 70,52,48 / 0.38 | 255,200,190 | 255,90,70 | 2 Neon crack blocks 255,50,50 + flame 255,60,40 → 255,220,180 | charcoal + red |
| `orb_glacier` | Glacier | 190,250,245 / 0.40 | white | 200,255,250 | 2 Neon frost crystals 225,255,255 + slow snow | ice-mint + white |
| `orb_aurora` | Aurora | 215,240,235 / 0.50 | hue-cycles pink/cyan/lime | cycles | particles 255,110,200 → 80,235,255 → 190,255,120 | multi |
| `orb_magmaheart` | Magma Heart (prestige) | 30,22,24 / 0.40 | 255,120,120 | **255,60,60, b2** (pulses) | 2 Neon magma spots 255,40,60 + embers 255,80,80 → 255,240,220 | obsidian + crimson |
| `orb_nightglass` | Night-Glass (prestige) | 18,24,52 / 0.40 | 160,230,255 | 150,200,255 | **ForceField rim ball** 200,240,255 + star field (white, 120,220,255) locked inside | midnight blue + stars |
| `orb_fern` | Fern (Index 5) | 44,120,96 / 0.45 | 255,150,200 | 170,255,200 | leaves 150,230,110 + blossoms 255,150,200 drifting | jade + pink |
| `orb_wisp` | Wisp (Index 10) | 240,248,255 / 0.55 | 200,240,255 | 210,235,255 | wisps 180,240,255 → 255,190,240 | ghost white |
| `orb_spectral` | Spectral (Index 14) | **hue cycle** (S 0.45, V 1, 4 s) / 0.45 | complementary hue | follows the hue | rainbow particles | rainbow |

### Trails (`Theme.Trails`; one Trail between two Attachments at ±0.6 r above and below the shell centre)
Trails are continuous ribbons at the orb's centre height. **They may never leave marks on the floor, stamped shapes or
anything that looks like a footprint** (that's the twist's cue). FaceCamera on, MinLength 0.2. Width = factor × D.

| id | Name | Colours (start → end) | Transparency | Lifetime | Width factor start → end | LightEmission | Sparkles |
|----|------|------|------|------|------|------|------|
| `trail_none` | – | – | – | – | – | – | – |
| `trail_mist` | Mist | 235,250,255 → 170,230,240 | 0.35 → 1 | 0.5 | 1.0 → 0.3 | 0.2 | – |
| `trail_spark` | Spark | white → 255,110,200 → 80,235,255 | 0.1 → 1 | 0.3 | 0.6 → 0.1 | 1 | 255,240,250, rate 25 |
| `trail_smoke` | Volcano Smoke | 255,70,60 → 70,60,60 → 40,36,36 | 0.2 → 1 | 0.9 | 0.8 → 1.4 | 0.1 | – |
| `trail_starfall` | Starfall | white → 120,220,255 → 255,130,210 | 0 → 1 | 0.7 | 0.8 → 0.1 | 1 | white, rate 20 |
| `trail_comet` | Great Comet (prestige) | white → 140,240,255 → 255,80,180 | 0 → 1 | 1.4 | 1.3 → 0 | 1 | white + 140,240,255, rate 30 |

---

## UI look (`Theme.UI`)
**Fonts:** display and numbers `Enum.Font.FredokaOne` (round, chunky, kid-readable). Small body text
`Enum.Font.GothamBold`. No other fonts.

| Token | Value | Use |
|-------|-------|-----|
| `Text` | 244,240,226 | All primary text (bone-white) |
| `TextDim` | 170,186,176 | Secondary text, odds, hints |
| `Panel` / `PanelTransparency` | 20,28,24 / 0.12 | Cards and panels (dark moss-black) |
| `PanelLight` | 36,48,42 | Rows, slots, empty bars |
| `PanelStroke` | Bone at T 0.55, 2 px | Panel border |
| `TextStroke` | 8,12,10, 2–3 px (UIStroke on text) | **Every HUD text gets a dark stroke** so it reads over the table |
| `Accent` / `AccentText` | Glow 165,255,80 / 16,26,12 | FLIP, PLAY AGAIN, progress fills, the "new" glow |
| `Secondary` / `SecondaryText` | Bone / 24,30,26 | INDEX, SHOP buttons |
| `Danger` | 255,80,80 | GULPED!, drain, AFK warnings |
| `Social` | 255,120,190 | INVITE, Friend Boost, ASSIST |
| `Fossil` | 240,228,196 | The Fossil currency (a bone glyph built from 3 Frames: two circles and a bar) |
| `Lantern` | 200,235,255 | The LANTERN button |
| `Phase` colours | Calm 150,200,170 · Surge Glow · Rising 255,140,110 · Rampage 255,70,70 (pulses) · Podium Gold | Cycle bar fill |

- **Corner radius:** panels 16 px, cards 12 px, buttons 14 px, pills and round buttons fully round (UICorner scale 0.5).
- **Strokes:** buttons 3 px TextStroke colour; panels 2 px PanelStroke; text 2 px (3 px on the score and the slam nameplate).
- **Padding:** 12 px in panels, 8 px between rows, 16 px screen margin (inside the safe area).
- **Touch targets:** every button ≥ **48 px** tall (above the 44 px minimum). Hub buttons 64 px; PLAY AGAIN 76 px.
- **Press feedback:** `HudKit.pop` (scale 0.92 → 1.06 → 1) on every press. FLIP also flashes white for 0.06 s.
- `Theme.UI.HudKit` is the table to pass to `HudKit.SetTheme`.

### The mobile HUD: exactly 5 always-on items (GDD 6, 17.5, 18)
The bottom-centre of the screen stays **empty**: that's where the flippers are (17–34% of the screen height).

| # | Item | Place | Look |
|---|------|-------|------|
| 1 | Score + multiplier chip | top centre, under the Roblox top bar | FredokaOne, height 9% of the screen (30–54 px), Text with a 3 px stroke. Chip: a Glow pill "x3" to the right (dim Panel pill at x1) |
| 2 | Balls left | directly under the score, centred | 3 orb pips, 18 px circles: live = Moonlight fill + white stroke, spent = PanelLight |
| 3 | Cycle bar (from game 2) | under the pips | 36% of the screen width (max 420 px), 20 px tall, round; Panel background, phase-colour fill; GothamBold 14 px "REX RAMPAGE in 1:30 · Silver in 6,200" |
| 4 | **FLIP** | bottom right, 20 px margin | A circle, **diameter = 36% of the screen height, clamped 140–200 px**. Glow fill at T 0.1, AccentText "FLIP" (FredokaOne, 30% of the diameter), 4 px dark stroke. In the plunger it reads **HOLD** and shows a charge ring (a UIStroke arc substitute: a circular Frame filling from the bottom) with the green window. Pulses (scale 1 → 1.08) when a prompt asks for it |
| 5 | Nudge stick | dynamic, left 40% of the screen | Base ring 120 px (radius 60), Moonlight at T 0.7 with a 2 px stroke; knob 52 px Moonlight at T 0.3. Shown only while touched |

- **LANTERN** (contextual): an 84 px circle above FLIP, Lantern colour, a charge count pip (Glow) at its top-right.
- **Slide-ins** (contextual): top right, under the top bar, 280 × 56 px cards, max 2 stacked, 3 s. A Panel card with a
  6 px left bar in the event colour (Social for ASSIST and Friend Boost, Glow for challenge ticks, Crown for the jackpot).
- **Crown arrow** (while GIANT): a 56 px Crown-gold arrow on the screen edge pointing at the crowned orb, with a crown glyph.
- **Potion timer ring**: a world BillboardGui ring around your own orb in Grow / Shrink, blinking for the last 2 s.

### Rarity nameplates
- **Small** (Fog, Moss): a world BillboardGui above the ghost: tier word (`Label`, e.g. "COMMON!") 22 px over the entry
  name 18 px, both in the tier `Text` colour with a 2 px dark stroke. 1.0 s, floats up 3 studs and fades.
- **Medium** (Bone): a screen ribbon that slides down at the top centre (under the HUD cluster): a Panel ribbon 420 × 70 px
  with a 3 px stroke in the tier `Text` colour and a UIGradient of the tier colour fading left → right; "RARE!" 40 px +
  "Bone Raptor" 28 px.
- **Slam** (Moon, Ember, Golden, Shadow): screen centre, UIScale 2.2 → 1.0 in 0.12 s (Back out), rotation −6° → 0;
  tier word 64 px with a 4 px stroke, entry name 36 px. After 0.4 s it shrinks and moves to the top centre (so it never
  covers the ball for > 0.4 s).
  - Golden: the tier word has a UIGradient 255,240,150 → 255,190,30; stroke 90,50,0.
  - Shadow: the panel is 20,0,35; the tier word is 235,140,255 with a 4 px 255,255,255 stroke at T 0.6 (a glowing rim);
    the stroke pulses.
- **Centre card** (Golden 1.2 s, Shadow 1.5 s): a 360 × 300 Panel card with a ViewportFrame of the caught model in its tier
  look, the tier word and the name, and confetti (Golden) or ink drips (Shadow) as small Frames.

### Banners
- **Game banners** ("BALL 2 OF 3", "GAME OVER", "SKILL SHOT +5,000", "NEW BEST!"): a full-width ribbon at 24% from the top,
  76 px tall; Panel at T 0.1 with a UIGradient on transparency (1 → 0 → 0 → 1 left to right); Glow lines 3 px top and
  bottom; FredokaOne 44 px in Text. NEW BEST uses Gold lines and Gold text; GULPED! uses Danger.
- **Server banners** (Golden and Shadow catches, Rex bonks, Crown Steals; hidden in game 1): a slimmer ribbon (56 px) at
  the very top under the top bar, 4 s, coloured by the event (Golden tier text, Shadow tier text, Glow for the Rex,
  Crown for steals), with the player name in Text.

### Results hub card (GDD 17.5)
- Landscape: one card on the **right 42%** of the screen (the hub camera drifts over the table on the left), full height
  minus 16 px margins. Panel at T 0.08, radius 16, 2 px PanelStroke.
- Top: "GAME OVER" 24 px TextDim; the score 64 px Text; "2,300 from your best" or **NEW BEST!** in Gold.
- **Fossils lines** (count up one by one, 0.25 s each): rows 34 px, label GothamBold 18 px TextDim on the left, "+N" with
  the Fossil glyph FredokaOne 24 px Fossil colour on the right. Total row 30 px Fossil colour.
- **Next Goal card:** PanelLight, a 3 px **Glow** stroke, one line FredokaOne 22 px, and a 12 px progress bar (Glow on
  Panel). The "Tomorrow: …" line under it in TextDim 16 px.
- **Buttons:** PLAY AGAIN full width 76 px (Accent); INDEX and SHOP side by side 64 px (Secondary); INVITE 56 px (Social,
  white text). A newly unlocked button glows: a Glow UIStroke pulsing 3 ↔ 6 px.
- **Challenges card** (from hub 3): three rows with 10 px progress bars and the "New challenges in 5h 12m" countdown.
- **Index panel:** a modal 88% × 86%, 2 rows × 7 cards (1 : 1.25), radius 12. Owned: a ViewportFrame of the companion model
  in its tier look, a 3 px tier-colour stroke, the count, and three 14 px medal pips. Missing: a Bark silhouette with "?"
  and the odds ("1 in 308") in TextDim. Header "9/14 · Squad bonus +12% Fossils".
- **Shop panel:** the same card style; a ViewportFrame of the orb skin (or a trail swatch strip); price with the Fossil glyph;
  BUY (Accent) / OWNED (TextDim) / EQUIP (Secondary).

---

## Model list (for the modeler)
All models live in `src/shared/Models` (the modeler owns it) as functions that **return a Model with a PrimaryPart and no
side effects**, so they can be required on a headless server (store-art posing in Phase 7 requires them). Parts are
Anchored, CanCollide false, CanQuery false, CanTouch false. Name the parts listed in *Named parts* so code can animate them.

**Local frames.**
- *Table pieces* are built in **table-local space**: origin at the element's 2D centre on the playfield surface (h 0),
  **+Y = table normal (up)**, **+X = table +x (right)**, **−Z = table +y (up-table)**. World places them with
  `TableCFrame * CFrame.new(x, 0, -y)`. A table angle θ (from +x, counter-clockwise toward +y) is `CFrame.Angles(0, rad(θ), 0)`.
- *Dinos and characters:* origin on the ground under the body centre, facing **−Z** (LookVector), +Y up.
- *Scenery, boards, podium:* origin at the base centre, world-upright (not tilted with the table).

Budgets: heroes ≤ 40 parts, props ≤ 15. ★ = store-critical silhouette (Balls and rotated Blocks, see rule 9).

### Ghosts and characters
| Model | Function | Size (studs) | Description in primitives | Named parts | Budget |
|-------|----------|--------------|---------------------------|-------------|--------|
| Ghost Raptor ★ | `Models.GhostRaptor()` | 10.4 L × 4.2 W × 8 H (2D body r 5) | Torso Block 3.6×3.4×5 tilted 12° nose-up at h 4.2; neck Block 1.8×2.6×1.8 leaning forward; **big head** Block 2.8×2.4×3.4 at h 7; snout rotated Block 2.4×1.4×2 angled down to the tip at z −5.2; jaw Block 2.2×0.8×3 (slightly open); 2 Neon eye Blocks 0.7×0.7×0.5 on the top-front sides of the head; feather crest rotated Block 0.6×1.6×2.4 on the head; 2 thighs Blocks 1.4×2.6×2.2; 2 shins Blocks 1×2.4×1 angled back; 2 feet Blocks 1.2×0.8×2.2 with claws forward; 2 tiny arms Blocks 0.6×1.6×0.6; tail Block 2.4×2.2×3 then a tapering Block 1.6×1.6×2.6 to z +5.2 | `Body` (PrimaryPart), `Head`, `Jaw`, `EyeL`, `EyeR`, `Crest`, `Tail2`, feet `FootL/R` | ≤ 20 |
| Ghost Trike | `Models.GhostTrike()` | 14 L × 7 W × 7.5 H (r 7) | Body Block 6×4.6×7.5 at h 3.9; head Block 4.4×3.6×3.6; beak rotated Block 3×2.4×2 down-forward; **frill** Block 7×5.2×0.9 tilted back 25° behind the head (the read from above); 3 frill-edge spikes (small Blocks); 2 brow horns Blocks 0.7×0.7×3.6 angled forward-up (tips at z −7); nose horn small Block; 4 stumpy legs Blocks 1.6×2.2×1.6; tail rotated Block 2.6×2.4×4 tapering to z +7; 2 Neon eyes | `Body`, `Head`, `Frill`, `EyeL`, `EyeR` | ≤ 18 |
| Ghost Rex ★ | `Models.GhostRex()` | 22 L × 9 W × 18 H (r 10) | Torso Block 8×8×10 tilted 15° at h 9.5; lighter belly Block 6.6×5×7; neck Block 5×5.5×4; **big skull** Block 6.4×5×8 at h 15; snout rotated Block 5.6×2.4×3.4 (tip z −11); upper jaw Block 5.8×1.6×7; **lower jaw** Block 5.2×1.4×7 hinged at its back end (opens 35° for gulp and roar); upper and lower teeth rows (Bone Blocks 5.4×0.8×6.4, zigzag by 2 offset Blocks each if budget allows); 2 Neon RexEye Blocks 1.2×1.2×0.6; 2 angry-cute brow Blocks; **2 tiny arms** Blocks 0.9×2.6×0.9; 2 big thighs Blocks 3.2×6×5; 2 shins 2.2×5×2.2; 2 feet 2.8×1.6×4.6; tail Block 5.6×5×6 + tapering Block to z +11; 3 back-spine Blocks (darker aqua) | `Body`, `Head`, `Jaw` (hinge-pivoted), `EyeL`, `EyeR`, `TeethTop`, `TeethBottom` | ≤ 34 |
| Rex Echo | preset only | as the Rex | `Models.GhostRex()` + `ApplyGhostLook(model, Theme.RexEcho)` | | – |
| Companion Raptor | `Models.CompanionRaptor()` | 2.6 L × 1.1 W × 2 H | Body Block; head Block; snout rotated Block; tail rotated Block; one leg Block (both legs); **one Neon eye bar** through the head (shows both eyes); optional Mastery ring (flat Neon Cylinder 3 across, 0.1 thick, below) | `Body`, `EyeBar`, `Ring` | **≤ 8** (7 with ring) |
| Companion Trike | `Models.CompanionTrike()` | 3.5 L × 1.8 W × 1.9 H | Body Block; head Block; frill Block tilted back; one horn Block (forward); tail Block; leg Block; Neon eye bar; optional Ring | `Body`, `EyeBar`, `Ring` | **≤ 8** |
| Apply a look | `Models.ApplyGhostLook(model, look, isCompanion?)` | – | Sets colours, transparency (+ the wisp rule on `Foot*`, `Tail*`, legs), material, eyes, a Highlight (ghosts only), wisp ParticleEmitter, PointLight, and the visual scale | – | – |
| Mannequin ★ | `Models.Mannequin(pose, look)` pose `"Cheer"` / `"Stand"`, look `"Kid"` / `"Statue"` | 5.6 H (0.7 × the 8-stud orb) × 2.8 W | **Head** Block 1.8 cube (big, kid proportions); 2 eye Blocks (Bark, 0.35×0.5) with a white glint each built into the face? no: 2 eye Blocks only; **open happy mouth** Block 0.7×0.45 (Bark); cap Block 1.9×0.6×1.9 + brim Block 1.9×0.2×1 (forward); torso Block 1.8×1.8×1; 2 arms Blocks 0.7×1.6×0.7 (**raised high** in Cheer, down in Stand); 2 legs Blocks 0.8×1.8×0.8 | `Head` (PrimaryPart), `Mouth` | ≤ 12 |

Mannequin colours, `look = "Kid"`: Skin 236,188,140; Shirt 255,100,120 (coral); Pants 44,58,112 (navy); Cap 245,245,250 with
a coral brim; eyes and mouth 24,24,30. `look = "Statue"`: every part Bone, eyes and mouth BoneDark (the Podium fallback figure,
GDD 12.3). The mannequin is what sells "YOU are the pinball" in the intro swoop and the store art, and it's the podium
fallback. It's never placed in the live world on its own.

### The orb, potions, eggs, footprints
| Model | Function | Size | Description | Named parts | Budget |
|-------|----------|------|-------------|-------------|--------|
| Orb ★ | `Models.Orb(radius)`, `Models.ApplyOrbSkin(orb, id)`, `Models.ApplyTrail(orb, id)` | D = 2r | See "The orb" above | `Shell`, `Sheen`, `Sheen2`, `AccentA/B`, `Light` | ≤ 6 |
| Demo orb ★ | `Models.DemoOrb(skinId?)` | D 8 | Orb (Classic) + Mannequin "Kid" "Cheer" inside, scaled to 0.7 D, upright | – | ≤ 18 |
| Potion pad | `Models.PotionPad()` | 10 across, **flush** (h 0–0.3) | Stone Cylinder disc 10 × 0.3 + a Neon ring (a Cylinder disc 10.4 × 0.1 just under it, so only its rim shows) in the potion colour. **Not a pedestal:** the pad is a trigger and the ball rolls over it | `Ring` | ≤ 3 |
| GROW flask ★ | `Models.Flask("Grow")` | 5 W × 8 H, floats at h 3–11, bobs ±0.6, spins 45°/s | Glass bulb Ball 5 (GrowGlass, T 0.4); Neon liquid Ball 3.8 (Grow) inside; neck Cylinder 1.6 × 1.8; cork Block (Bark); 2 Neon Grow chevrons **pointing up** floating either side; PointLight Grow r 10 | `Bulb`, `Liquid` | ≤ 8 |
| SHRINK flask | `Models.Flask("Shrink")` | 3 W × 8 H, same float | **Slim vial**: Glass Cylinder 2.6 × 5 tall (ShrinkGlass); Neon liquid Cylinder 2 × 3.6 (Shrink); cork; 2 Neon Shrink chevrons **pointing down**; PointLight Shrink r 10 | `Bulb`, `Liquid` | ≤ 8 |
| Flask label | (ui-engineer) | | BillboardGui "GROW" / "SHRINK" in FredokaOne 20 px, potion colour, 2 px stroke, MaxDistance 160 | | – |
| Egg | `Models.Egg()` | 4.5 W × 6 H | Bottom Ball 4.5 at h 2.25 + Cylinder 4.5 × 1.4 + top Ball 3.8 (`Top`, flies off when cracked) in Bone; 2 Neon Glow speckles on the top | `Top`, `Bottom` | ≤ 6 |
| Footprint | `Models.Footprint()` | 4.6 L × 4.2 W × 0.15 | **One shape for everything** (ghosts and the Rex): a three-toed print. Heel pad Cylinder disc 2.4 across; 3 toe Blocks 0.9 × 2.2 (middle straight, sides ±28°), all **Neon, 0.15 thick, at h 0.06**, flush. Colour FootPlain or FootWarm; transparency far 0.65, mid 0.25, fading to 1 over 3 s. Pooled on the client | – | 4 |

### Table pieces (built on GDD 4.3; left side given, right mirrored)
| Model | Function | Size | Description in primitives | Named parts | Budget |
|-------|----------|------|---------------------------|-------------|--------|
| Bone Flipper ★ | `Models.Flipper("L" or "R")` | Tapered capsule: pivot r 3.5, tip r 2, length 26 (pivot → tip centre); height 5 (6.4 with ridges) | **Origin = the pivot**, length along local **+X for "L"** (−X for "R"). Pivot knuckle **Ball 7** at h 3 (sunk 0.5); tip knob **Ball 4** at (26, h 2.4); shaft Block 26 × 5 × 4 (h 0–5); **two taper Blocks** 26 × 5 × 1.5 rotated 3.3° so their outer faces run from the pivot circle tangent (z ±3.5) to the tip circle tangent (z ±2) (their ends hide inside the Balls); **Neon spine strip** Block 22 × 0.4 × 1.1 along the top centre (FlipGlow 190,255,220; Glow on press, white on PERFECT); 3 BoneShade vertebra ridges Blocks across the top (6.2, 5.4, 4.6 wide × 1.4 × 1.2, at x 5, 12, 19, top h 6.4); Neon Glow pivot cap Cylinder disc 3 × 0.4 on the knuckle top. **Symmetric about its length axis**, so it looks right at every angle and mirrored. All parts welded to the PrimaryPart `Pivot` and moved with `PivotTo` each RenderStepped | `Pivot`, `Spine` | ≤ 12 |
| Skull Bumper | `Models.SkullBumper()` | r 9 below h 24; 18 H | Neon Glow kick ring Cylinder 18 × 1.6 (h 0–1.6); cranium Cylinder 17 × 8 (h 1.6–9.6); **dome Ball 15** at h 9.6; snout Block 7 × 5 × 6 with its front at z +8 (corners inside r 9) + a sloped top Block; 2 Tar eye-socket Blocks 3 × 3 × 1.6 on the dome front; 2 Neon Glow eye Balls 1.6 in them; 2 BoneDark brow Blocks angled up-back (top h 18); a Bone teeth Block at the snout bottom. **Face toward local +Z** (down-table, at the camera). Flash ring + eyes white for 0.08 s on a hit | `KickRing`, `EyeL`, `EyeR` | ≤ 13 |
| Nest Skull ★ (landmark) | `Models.NestSkull()` | r 13 below h 24; dome top h 16, horns to h 32 | A giant Rex skull **buried snout-down, peeking out of the valley floor**, facing local +Z. Cranium Cylinder 26 × 9 (h 0–9); dome Ball 26 sunk so its top is **h 16** (low, so balls behind it stay visible); Neon Glow kick ring Cylinder 26.4 × 1 at h 7 (above the eyes); **eye tunnels at the floor** on the circle at 232° and 308° (table angles; centres ≈ (±8.0, 217.8)): each a **Neon Shrink frame** Block 7 × 6 × 1 with a **Tar hole** Block 5.9 × 4.8 × 1.2 in front of it (bottom at h 0), facing radially out, plus a Shrink PointLight r 12. Mouth slot at 270° (Tar Block 7 × 3 × 1, the NestExit) with 2 Bone teeth Blocks either side; 2 big BoneDark brow Blocks over the eyes (h 6–10, inside r 13); **2 swept horns** (rotated Blocks, 3 × 3 × 14) rising from the dome sides to h 32 and flaring to x ±19 — any point outside r 13 is above h 24; a crest Block along the dome. Eye frames pulse brighter while **your** ball is tiny | `KickRing`, `EyeL`, `EyeR`, `HornL`, `HornR` | ≤ 18 |
| Rib Slingshot | `Models.RibSlingshot("L" or "R")` (built in table coordinates) | Triangle A (−60,104), B (−60,70), C (−40,58); h 7 | 3 Bone posts Cylinder 4 × 7 at A, B, C (rubber r 2); **Neon Glow kick band** Block along A→C (50.2 × 5 × 1, centred on the segment); BoneShade spine Block along A→B and base Block along B→C (2 × 5); 4 Bone ribs (Blocks 1.5 thick × 4 high) inside the triangle, parallel to A→C, shortening toward B (a ribcage). Band flashes white on a kick | `Band` | ≤ 11 |
| Rail fence | `Models.Fence(a, b, radius, height)` | segment a → b, thickness 2 × radius, h 6 (posts h 7) | BoneShade Block along the segment + a Bone Cylinder joint at each end (diameter 2 × radius). Used for SepL/R, ramp channel walls and cap, RailR, the lane gate | – | 3 per segment |
| Rubber post | `Models.Post(radius)` | r 2–2.5, h 7 | Bone Cylinder + a Tar "rubber" ring Cylinder (h 3–4.5) slightly wider (+0.2) | – | 2 |
| Lane guide | `Models.LaneGuide()` | capsule r 1.5, y 266–294 | BoneShade Block 3 × 5 × 28 + 2 Bone Cylinder caps 3 × 5 at the ends (a fossil spike row) | – | 3 |
| Lane plate | `Models.LanePlate(letter)` | 12 × 12, flush (h 0–0.3), centred on (lane x, 280) | A flat Block with a SurfaceGui on Top: the letter (FredokaOne, 85% of the plate, upright when read up-table). **Unlit:** plate Tar, letter BoneShade. **Lit:** plate **Neon Glow**, letter Tar. **Skill-shot lit lane:** blinks Glow ↔ white every 0.25 s. A flat Neon rollover arrow (rotated Block, 4 × 0.1 × 2) at y 270 pointing up | `Plate`, `Arrow` | 2 |
| Tar Pit | `Models.TarPit()` | x −89..89, y 0..10 | Tar pool Block 178 × 1 × 10 (top h −0.3, Reflectance 0.15); **TarGlow Neon edge line** Block 178 × 0.3 × 0.8 along y 10; 2 Stone side lips; 2 BoneShade ribs half-sunk at y ≤ 4, ≤ 3 high (cute, past the drain line); a ParticleEmitter of TarGlow bubbles (Rate 8, rise 2 studs, LightEmission 1) | `Glow` | ≤ 8 |
| Bone catapult (plunger) | `Models.Catapult()` | lane x 90–106, y 0–14 | StoneDark base Block 14 × 2 × 8 (y 0–8); **Bone paddle** Block 12 × 7 × 1.5 with its face at y 10 (the ball rests against it at (98, 14)); 3 BoneShade vertebra discs (Cylinders 6 across, 2 thick, axis along y) stacked under it as the spring (they compress while charging); a Bone handle Cylinder + knob Ball behind the bottom wall (y < 0); 3 flat Neon Glow chevrons on the lane floor at y 60, 120, 180 that chase upward on launch | `Paddle`, `Spring1..3`, `Chevron1..3` | ≤ 10 |
| Kickback | `Models.Kickback()` | **flush**, x −90..−77, y 18–34 | A flat Neon plate (Block 10 × 0.15 × 14) + a flat Neon up-arrow. Glow when armed, Tar when not. Game 1: Tar (silent). **Nothing raised**: it's in the outlane's ball path | `Plate`, `Arrow` | 2 |
| Ramp arrow | `Models.RampArrow()` | flush, in the channel at y 150–175 | 3 flat Neon Glow chevrons pointing into the channel; they chase while a Ramp Combo window is open | – | 3 |
| Spine Ramp ★ | `Models.SpineRamp(points)` | about 190 studs of path | Path (table coords x, y, h): **P0 (−66,194,2) → P1 (−66,204,22) → P2 (−69,211,31) → P3 (−84,226,42) → P4 (−104,240,48) → P5 (−108,256,50) → P6 (−92,263,44) → P7 (−60,257,32)** (inside the skull's mouth), then the orb drops to the exit (−52,256, h 4). It's steep inside the channel (y 194–204, the only place it's below h 24, where no GIANT can go) and **above h 26 everywhere over the open playfield**. Vertebrae: a Bone Block 5 × 3 × 3 every 6.5 studs along the path, oriented along it; a BoneShade dorsal spike Block on every second one; 2 Stone support pillars from the cliff at P4 and P6. The orb tween follows the same points. Tag `CameraFade` | `Vertebra1..n` | ≤ 40 |
| Stone Rex skull (ramp exit) ★ | `Models.RexSkullGate()` | x −94..−50, y 245..268, h 26..52 | A big **stone** (Slate, StoneLight) Rex skull jutting out of the left cliff, **facing +x** (into the table), jaws wide open: cranium Block 22 × 14 × 18; snout Block 12 × 8 × 14 ending at x −50; brow Blocks; upper teeth row and lower teeth row (Bone Blocks); the **lower jaw** Block 18 × 3 × 14 opened 30° down, its lowest point at **h ≥ 26** (GIANT clearance); 2 Neon Glow eye Balls 2.5 (it's a scoring shot: they flash on RampRun); a Tar mouth-interior Block. The ball pops out of the jaws at P7. Tag `CameraFade` | `JawLower`, `EyeL`, `EyeR` | ≤ 20 |

### The Egg Nest room (hidden)
| Model | Function | Size | Description | Budget |
|-------|----------|------|-------------|--------|
| Egg Nest room | `Models.NestRoom()` | 44 × 26 × 44 inside, fully enclosed | Floor Block (MossDeep), 4 Slate wall Blocks (StoneDark) and a roof; a **round entry tunnel** on the back wall: a Tar Block hole with a **Shrink Neon frame** (it matches the skull's eyes, so the room reads as "inside the skull"); a bowl nest: Bark Cylinder disc 16 × 1.5 + 8 BoneShade stick Blocks in a ring, crossed; 3 Egg anchors (Attachments) in a row in the nest; 3 Neon Glow crystal clusters (2 rotated Blocks each) in the corners with Glow PointLights r 16; an exit arch (2 Bone tooth Blocks + Tar opening) at the front; a fixed camera anchor Attachment `CameraAnchor` (front-high corner, looking at the eggs) | ≤ 34 + 3 eggs |

### The crown, the Podium and the cliff boards
| Model | Function | Size | Description | Named parts | Budget |
|-------|----------|------|-------------|-------------|--------|
| Crown | `Models.Crown(scale)` | 0.6 D wide; sits on the shell top | Crown-gold band Cylinder (scale × 4.8 across, 1.6 tall, Reflectance 0.25); 5 point Blocks (rotated 45° diamonds) around the rim with Neon jewel Balls on 3 of them (255,90,160 / 60,230,255 / white). Scales with the orb (GIANT, tiny, Podium x3) | `Band` | ≤ 10 |
| Crown pillar | Beam (ui/gameplay code) | 180 studs tall | A Beam from the crown to an Attachment 180 studs above it (world up). Width0 4, Width1 7, colour Pillar, LightEmission 1, Transparency 0.15 → 0.85, FaceCamera on, no texture; a slow pulse (Width ±10%, 1.2 s). Readable from across the table on a phone | – | 0 parts |
| Crown shield | effect | D + 3 | A ForceField-material Ball in Moonlight for 5 s | – | 1 |
| Podium | `Models.Podium()` | 54 W × 16 H × 18 D | 3 Stone step Blocks 16 wide (1st centre 14 tall, 2nd left 10, 3rd right 7) with Bone top slabs; a Neon front strip on each in Gold / Silver / Bronze with a SurfaceGui number; a Bone arch (2 posts + a crossbar with a SurfaceGui banner); 2 Neon Glow brazier flames on Bark posts; 3 SpotLights (Gold, 30°) aimed at the figures; avatar anchors (Attachments) on each step for 3x-scaled avatars or Statue mannequins, plus crown anchors above them | `Step1..3`, `Anchor1..3` | ≤ 22 |
| Cliff board | `Models.Board(kind, width, height)` kind `"Live"`, `"Top"`, `"Jackpot"`, `"Cycle"` | Live/Top 40 × 30; Jackpot 70 × 22; Cycle 70 × 9 | Stone frame Block (w + 4) × (h + 4) × 2; a Bark face Block inset with the SurfaceGui (ui-engineer fills it); Bone top cap Block; 2 Neon trim strips (Glow; **Crown gold** for Jackpot); 2 small Bone skull knobs on the top corners. Faces down-table, tilted back 12° toward the camera. Jackpot digits ≥ 10 studs tall | `Face` | ≤ 8 |

### Scenery kit
| Model | Function | Size | Description | Budget |
|-------|----------|------|-------------|--------|
| Cliff chunk | `Models.CliffChunk(size, seed)` | 20–60 wide, 10–40 tall | 2–4 stacked Slate Blocks in strata, each stepped back 2–6 studs and rotated a few degrees: StoneDark at the bottom, Stone in the middle, a StoneLight cap; 1–2 Fern tufts optional | ≤ 6 |
| Dead tree | `Models.DeadTree(height, seed)` | 20–40 H | Bark trunk Block (2.5 → 1.6 wide, leaning 5°), 3–4 branch Blocks angled up 30–60°, 2 twig Blocks; 1 hanging moss strip (Mist Block 0.3 × 4 × 0.3). Gnarly, leafless silhouettes against the fog | ≤ 8 |
| Fern | `Models.Fern(size)` | 4–10 across | 4–5 Fern-coloured fronds (rotated Blocks 0.3 × 0.6 × L) fanned from one point, arching out | ≤ 5 |
| Fossil arch | `Models.FossilArch(span)` | 30–60 span, 20–40 H | A giant ribcage/spine fragment: 4–6 Bone rib Blocks arching (rotated, meeting at a BoneShade spine Block on top), half-buried in a cliff top | ≤ 8 |
| Rock | `Models.Rock(size)` | 3–12 | 2 rotated Slate Blocks (Stone / StoneDark) | ≤ 2 |
| Moon | `Models.Moon()` | **Ball** sized for ≈ 7° angular size from the table centre | A Neon Ball in Moonlight + a halo Ball 1.4x at T 0.88 (Neon). Balls look round from every camera | 2 |
| Spawn pad | `Models.SpawnPad()` | 18 × 1 × 18 | A `SpawnLocation` (Bone, Neutral, Duration 0) + a flat Neon Glow ring + 4 BoneShade standing stones around it | ≤ 7 |

---

## Environment layout notes (for the environment-artist)

### Where the table sits
- **TableOrigin = world (0, 10, 0)**, rotated +8° about X (GDD 4.1). Table +y runs toward world −Z and climbs: the top
  rail is about 44.5 studs higher than the Tar Pit. For any table point: `world ≈ (x, 10 + 0.990 h + 0.139 y, 0.139 h − 0.990 y)`.
- **Table bed:** a MossDeep Block 200 × 6 × 330 under the playfield (top at h 0), plus a Stone wedge-shaped support down to
  the valley floor (world y 0) so no gap shows under the raised top end.
- **Floor zones** (flush Blocks, 0.2 thick, h 0 → the top flush with the bed):
  - Tar Pit y 0–10 (the model).
  - **Flipper zone** y 10–100: **MossLight**. It frames the flippers and the inlanes.
  - **Ghost zone** y 100–262: **Moss** (the darkest playable floor, so the footprints pop). **No floor decoration here
    at all**, except flush stone seams within ±10% of the floor value. Nothing shaped like a print, anywhere.
  - **Lane strip** y 262–300: MossLight, with the 4 lane plates.
  - Top arch y 300–320: Moss.
- **Rails:** each rail's visual face sits on its collider surface (segment ± radius): the left rail face at x −89, the top
  rail face at y 319, the launch-lane outer face at x 105, RailR (x 89–91, both faces). Use `Models.Fence` (BoneShade) for
  all inner rails; the outer rails are the **cliff skirting**: StoneDark Blocks h 0–10 on the TableCFrame, hugging the
  rail line. Arcs: **8 chord Blocks per corner arc**, inner faces on r 39 (sag < 0.2).

### Cliffs, backdrop and the landmark
- **Side canyon walls** (world-upright cliff chunks behind the skirting, extending below the bed so no gaps show):
  - Left: stepped strata, the first step back at x −96, the next at −108. **Keep h ≤ 26 for y < 100** (the low camera
    frames the flippers without walls looming), rising to h 55 for y 100–320. **Saddle at y 215–270: h ≤ 34**, where
    the Spine Ramp crosses over; the stone Rex skull juts out of the cliff here (its back merges into the rock).
  - Right: beyond the launch lane (x > 107). **Keep h ≤ 18 for y < 120** (the plunger camera looks across it), rising to h 50.
  - Dead trees (6–8 per side) and ferns on the ledges, 2 fossil arches on the cliff tops. Trees lean outward, never over the table.
- **The Rim (back cliff)** behind the top rail: a sheer Stone face from y 321, then a **level terrace at h ≈ 26** (world
  ≈ 84) from y 330 to 372 holding:
  - the **Podium** at table (0, 345), facing down-table;
  - the **Cycle board** at (0, 372), h 50–58, and the **Jackpot board** above it at h 62–84 (it must clear the 3x
    podium avatars from both cameras);
  - the **Live board** at (−70, 350) and the **Top 10 board** at (70, 350).
  - Behind them the cliff rises to h ≈ 90, with dead trees and **2 fossil arches framing the Podium** as silhouettes
    against the sky.
- **Far valley:** 3 layers of huge Stone cliff chunks at 250 / 400 / 550 studs behind the Rim and to the sides. Atmosphere
  makes each layer paler; that's the depth.
- **The moon:** behind the Rim, up and to the left (start at world ≈ (−420, 240, −800) and pull it closer if the Atmosphere
  swallows it; keep ≈ 7° of angular size). It sits in the upper-left third of the HeroCamera shot, partly behind a fossil arch.
- **The landmark from the play camera** is the **Nest Skull** in the centre (the biggest bone-white shape with lime ring,
  cyan eyes and swept horns), backed by the **stone Rex skull** jaws over the top-left and the Rim with its Podium and
  gold jackpot digits at the top of the screen. The moon is the landmark for the swoop, the hub camera and the thumbnails.

### Sightlines and how colour pulls the eye
- **Bottom of the screen (always visible in Low mode):** bone flippers with lime spines on the MossLight zone, the lime
  sling bands, the inlane arrows, and the black Tar Pit with its emerald line. Nothing else bright down there.
- **The middle:** the darkest floor (Moss), where the footprints and the potion pads (red/cyan rings) are the only
  colour. Potion pads P1 (−40,130), P2 (44,150), P3 (0,120) and RP1–3 are **flush rings**: never raised.
- **The top:** the skull row's lime kick rings form a bright triangle (BumperL, BumperR, Nest Skull) that pulls the eye
  up-table; the lit lane plates above them; the ramp's lime chevrons point into the channel at the left.
- **Tag `CameraFade`** on: the Nest Skull horns and dome, the bumper brows, every Spine Ramp vertebra over the playfield,
  the stone Rex skull, and any cliff part that overhangs the rails.

### Lobby and spawn (you join and play at once)
- **Spawn:** a `Models.SpawnPad` on the **Overlook**, a small Stone ledge south of the Tar Pit at world ≈ (0, 6, 60),
  **behind and below every play camera**, so it's never seen in play. The character spawns there for a moment; the
  game code then puts the avatar in the orb (GDD 5.12). Spawn `Duration = 0` (no force-field bubble).
- The Overlook is dressed (2 dead trees, ferns, a fossil arch, a view down the table) because the intro swoop ends near
  it and a returning player might glimpse it. It holds no gameplay.
- **Hub camera** (GDD 7): a slow drift from the Rim, eye at table (−50, 360, h 70) → (50, 360, h 70) over 30 s,
  ping-pong, looking at (0, 150, 0). The results card covers the right 42%, so the drift keeps the Nest Skull and the
  live orbs on the left half.
- **Intro swoop** (GDD 18.2, 4 s): S0 eye (−60, 430, h 120) looking at (0, 200, 0) with the moon behind → S1 (−30, 300,
  h 70) looking at the stone Rex skull as the demo orb pops out of its jaws → S2 (20, 150, h 45) looking at the Nest
  Skull while the Echo flickers beside the orb → the plunger camera.
- **Nest room:** at table (0, 380, h −120) (inside/under the Rim, world y ≈ −56); fully enclosed; no camera but the Nest
  camera ever sees it.

### HeroCamera (`World:SetAttribute("HeroCamera", CFrame.lookAt(eye, target))`)
- **Eye** table (75, −45, h 60) ≈ world (75, 63, 53); **target** table (−5, 175, h 0) ≈ world (−5, 34, −173).
- Composition: both bone flippers and the Tar Pit glow in the lower third, the skull row and the Nest Skull in the
  centre, the stone Rex skull upper-left, the Rim with the Podium and the jackpot board along the top edge, and the moon
  upper-left. This is `hero.png`, the base for thumbnail 1.

---

## Store art direction (Phase 7, from the pitch)
The headless dump has no ghosts and no players, so in Phase 7 I **pose each shot myself**: a Luau snippet (run through
`scripts/roblox_api.run_luau`, like `render_map.py`'s dump) builds the world, requires `Models`, places posed copies,
and dumps the parts. Then I render offline with `--from-json` and finish in PIL. Store poses may scale models up to 1.5x
for drama; they never change a model's look. Nothing from these poses ships in the game.

| Image | Hook in 2 s | The pose (table coordinates) | Shot | PIL finish |
|-------|-------------|------------------------------|------|------------|
| **Icon** 512 | The face in the orb, plus the Rex's jaws, nothing else | `DemoOrb` (Classic, Kid, Cheer) at (0, 150, h 6); `GhostRex` (Rex look, jaw open 35°) directly behind it, head at the orb's height, upper teeth above the orb and lower teeth below | eye 13 studs in front of the orb and 2 above, looking at the orb centre; `icon:...:1024x1024` | Boost the Rex glow and the Highlight-like outline (the renderer has no Highlights), add a dark vignette, oversaturate the face lighting. **No text.** Test at 64 px |
| **Thumb 1** "BE THE PINBALL" | You're the ball, launching, and a Rex is coming | Left flipper up (+32°); `DemoOrb` mid-air just off its tip at (−6, 66, h 10) with a trail; `GhostRex` x1.4 at (−5, 125) facing the camera, jaw open, rising out of a Mist fog bank (translucent Mist slabs); bumpers lit | Close behind the right flipper: eye (30, 5, h 26), target (−8, 95, h 8) | Huge "BE THE PINBALL!" top-left (FredokaOne-style heavy type, Bone fill, 10 px Bark stroke, Glow outer glow); small "GHOST REX" tag in RexBody |
| **Thumb 2** "MYTHIC! Shadow Raptor" | The rarity gamble's biggest win | `GhostRaptor` in the **Shadow** look x1.3 at (20, 165), mid-burst: ink shards (dark Blocks) and violet Neon sparks flying out; a trail of 6 footprints from the lower left, FootPlain → FootWarm as they approach; `DemoOrb` rolling in from the left at (−15, 140) | eye (−40, 95, h 32), target (18, 168, h 6) | The slam nameplate "MYTHIC!" (235,140,255 with a white glow) over "Shadow Raptor" (Text), a violet-black ink vignette at the edges |
| **Thumb 3** "STEAL THE CROWN!" | The social chase | The Rim Podium with 3 `Mannequin`s (Kid looks with different shirt colours) at 3x, each with a Crown; below on the table, a **GIANT** `DemoOrb` (D 24, red Grow aura) slamming into a crowned orb with its gold **pillar** (a tall Pillar-gold Neon Block for the render) at (0, 280) | eye (0, 200, h 40), target (0, 330, h 30) | "STEAL THE CROWN!" in Crown gold with a Bark stroke, an impact burst at the contact point |

Store rules: max 3 thumbnails at 1920 × 1080; every image shows the orb with a face inside; text is ≤ 4 words; no UI
screenshots; no real players' avatars; original type and shapes only.

---

## Checklist for production (what I'll review in Phase 6)
- Palette discipline: no colour outside Theme; lime only on scorables; nothing grey by default.
- The read order holds on a phone-sized viewport, in Calm **and** Surge fog.
- Flippers look right at rest, up and mid-swing, mirrored.
- No floating parts, no clipping into the ball's space (h 0–24) without a collider, the ±0.5 stud rule on rails.
- Ghost tiers read grey → green → blue → purple → orange → gold → Shadow at a glance; Bone is blue.
- The Nest Skull is the landmark; the stone Rex skull and the Rim read at the top of the screen.
- The UI uses only Theme tokens, every text has a stroke, buttons ≥ 48 px, and the HUD has exactly 5 always-on items.
