# Style guide: Be the Pinball: Ghost Rex

Owner: art-director. Phase 2, 2026-12-07. Sources: `design/pitch.md` (Revisions 2–3, Store art direction, every Producer
note), `design/decisions.md`, `design/idea-rating.md` (try 3), `design/gdd.md` (sections 0–2, 4, 5.11–5.12, 7, 10–13,
16.2, 17.5, 18, 25), `design/story.md` (character looks, signs, renames) and `design/contract.md` (builder and anchor
names, `Config.Table.Origin`). Player-facing names (shop items, tiers, signs) live in `Content.luau`, not here. **GDD section 4 is the collision truth**: every solid-looking thing sits on its 2D geometry.
All values here are mirrored in `src/shared/Theme.luau`. If this file and Theme disagree, **Theme wins** and this file is fixed.

---

## Mood words (3)
**Spooky-cute. Moonlit. Glowing.**
A foggy blue-slate valley at night around a green glowing table where the only bright things are the things that matter: your orb, bone-white
fossils you play on, lime glows you can score on, and a burst of rarity colour when a ghost pops out.

## The one rule behind every other rule: the read order
A kid on a phone must read the table in this order, through fog, in under a second:
1. **The orb** (yours): the brightest object on the floor. Clear glass, a warm light inside on the avatar's face, a white
   sheen, and a white outline (own orb only).
2. **The flippers**: the biggest bone-white shapes in the lower third, with a lime glowing spine.
3. **The Tar Pit**: the black pool with an emerald glow line under the flippers (danger).
4. **Footprints**: flat glowing marks on the darkest floor. Nothing else on the floor is shaped or coloured like them.
5. **Scorables**: everything that scores glows lime (bumper rings, sling bands, lane plates, skull eyes, ramp arrows).
6. **Everything else** (cliffs, trees, rails) is low-contrast blue-slate stone and inky bark that frames, never competes.

**Hue rule (round 1):** scenery is cool (blue-slate night), the table is green (the ghost zone), fossils are warm bone,
glows are lime/emerald. Green belongs to the table and glows only, so lime never sits on a green-grey world.

Value rule: the floor is dark (Moss), the fossils are light (Bone), the fog is mid (Mist). Bright, saturated colour is
**reserved** for rarity, potions, the crown, footprints, orb skins and the UI. Never spend it on scenery.

---

## Palette
Eight core colours, each with one job. Mirrored in `Theme.Palette` (core) and `Theme.Colors` (core + shades + reserved).

| Token | RGB | Job |
|-------|-----|-----|
| `Mist` | 84, 104, 128 | Night fog and Atmosphere colour, sky, far silhouettes (cool blue, round 1) |
| `Moss` | 50, 64, 54 | **The playfield floor** (the ghost zone). Dark so the orb, flippers and prints pop |
| `Stone` | 68, 78, 98 | Cliffs, rocks, the stone Rex skull at the ramp, board frames, pads |
| `Bone` | 228, 221, 196 | **Fossils you play on**: flippers, skulls, ribs, the spine, posts, the podium tops; UI text |
| `Bark` | 26, 28, 40 | Deep darks: dead trees, eye sockets, UI panels, outlines |
| `Glow` | 165, 255, 80 | **Neon lime: everything that scores**, the PLAY/FLIP accent in UI |
| `Moonlight` | 214, 230, 234 | The moon, orb sheens, rim lights, LANTERN |
| `TarGlow` | 30, 200, 140 | **Danger only**: the Tar Pit glow line and bubbles (emerald, not lime) |

**Shades** (same hues, for depth; never new hues):

| Token | RGB | Use |
|-------|-----|-----|
| `MossLight` | 64, 82, 68 | Floor of the flipper zone (y 10–100) and the lane strip (y 262–300): frames the flippers and letters |
| `MossDeep` | 28, 36, 44 | The valley ground outside the table, the Overlook, the sealed character box |
| `StoneDark` | 48, 56, 74 | Lower cliff strata, plunger lane floor |
| `StoneLight` | 96, 110, 134 | Cliff tops, ledge caps (catch the moonlight) |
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
The **environment-artist** applies `Theme.Lighting.Base` in `World.Build()` (so headless renders read it), with exactly
one `Atmosphere` named `Atmosphere` (contract section 9), and a client `LightingFx` module tweens between `Theme.Lighting.Phases` on the `CyclePhase` event. **Lighting phases are applied per
client**, so game-1 clients skip the Rampage look (GDD change 3) while still getting the Surge fog.

### Base (moonlit night that still reads)
| Property | Value | Why |
|----------|-------|-----|
| `ClockTime` | **0** (midnight) | Moon overhead: the light comes from above, so shadows fall straight down and never hide the ball |
| `GeographicLatitude` | 25 | |
| `Brightness` | **2.6** | A bright moon; night but readable |
| `Ambient` | 70, 80, 98 | Lifts the shadow side of every part so nothing goes black |
| `OutdoorAmbient` | 92, 106, 130 | Cool moonlit fill |
| `ColorShift_Top` | 176, 196, 230 | Cold moonlight on top faces (the faces the camera sees) |
| `ColorShift_Bottom` | 30, 40, 60 | |
| `EnvironmentDiffuseScale` / `SpecularScale` | 0.35 / 0.25 | |
| `ExposureCompensation` | **0.35** | |
| `GlobalShadows` / `ShadowSoftness` | true / 0.4 | |
| `FogStart` / `FogEnd` / `FogColor` | 0 / 100000 / Mist | **Ignored while an Atmosphere exists.** All fog comes from the Atmosphere |
| `Technology` | **Future** (ShadowMap acceptable) | Set in `default.project.json` (Lighting `$properties`), not from a script. Orb PointLights light the avatar face |
| `Sky` | StarCount 1800, `CelestialBodiesShown = false` | No textures are set. The real moon is hidden because we build our own moon as a landmark |

### Atmosphere, ColorCorrection, Bloom per phase
| Phase | Atmosphere Density / Offset / Haze / Glare | Atmosphere Color / Decay | ColorCorrection (Bright / Contrast / Sat / Tint) | Bloom (Intensity / Size / Threshold) | Moon colour | Tween in |
|-------|------|------|------|------|------|------|
| **Calm** | 0.32 / 0.25 / 1.4 / 0 | 78,100,128 / 28,36,64 | 0.02 / 0.20 / −0.02 / 228,238,255 | 0.85 / 30 / 1.3 | Moonlight | 2.0 s |
| **Ghost Surge** (fog x1.6) | **0.51** / 0.25 / 2.6 / 0 | 70,132,118 / 24,56,58 | 0.03 / 0.20 / −0.05 / 215,255,225 | 1.10 / 34 / 1.2 | 200,255,215 | 1.0 s |
| **Rising** | 0.32 / 0.25 / 1.5 / 0 | 96,100,112 / 48,44,52 | 0.02 / 0.18 / −0.10 / 242,242,230 | 0.85 / 30 / 1.3 | 235,225,205 | 6.0 s (slow dread) |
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
   Blocks correctly. Eyes, the orb, the flipper ends and the mannequin are Balls and Blocks. The wedge features that
   story.md asks for (the Rex's jaw and teeth, the Raptor's crest and snout, horns) stay Wedges in game; I correct their
   silhouettes in the store art. Judge them in Studio or on the phone, not from `iso.png`.
10. **Highlight budget** (contract 10). Roblox renders at most 31 Highlights at once. Highlights are used **only** on
    revealed ghosts (including the Lure and tutorial ghosts), the Rex or Echo, lantern-lit ghosts, and your own orb's
    outline. Hunt caps live ghost Highlights at **24, nearest first**; a ghost past the cap keeps its tier body colour,
    Neon eyes and particles, so it still reads. Companions, flasks, footprints, skins, crowns, remote orbs and props never
    use Highlights: they use Neon and transparency.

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
  blunt teeth Bone, aqua wisps (LightEmission 0.8), PointLight 150,255,210 r18 b1.5, scale 1.0. During Rampage: the same plus
  Bone-coloured stomp dust at each footfall and the tiny arms waving. On `RexBonk`: 3 EyeWhite Neon star Balls circle its
  head for 1.2 s.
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

### The orb (`Models.Orb(radius)`, `Models.ApplyOrbSkin(orb, id)`, `Models.ApplyTrail(orb, id)`)
| Part | Shape | Size | Material / colour | Notes |
|------|-------|------|-------------------|-------|
| `Shell` | Ball | D 8 (code scales the model with `ScaleTo(r / 4)`: 24 GIANT, 3.2 tiny) | Glass, skin colour, **T ≥ 0.35 always** | PrimaryPart. The avatar must always show through |
| `Sheen` | Ball | 0.22 D | Neon, skin sheen colour, T 0.25 | On the shell surface at the upper-left-front; **spins with the roll** (the rolling cue) |
| `Sheen2` | Ball | 0.10 D | Neon, same, T 0.35 | Opposite side |
| `AccentA`, `AccentB` | per skin | ≤ 0.25 D | per skin | Optional; only some skins use them |
| `Light` | PointLight in `Shell` | range 12 (x r / 4) | skin light colour | Lights the avatar's face: the "YOU are in here" read |

- **Own orb only:** an outline Highlight added by Table/Orbs (FillTransparency 1, OutlineTransparency 0), white; red (Grow) while GIANT, cyan (Shrink) while tiny; Glow
  during ball save.
- **Others' orbs:** no Highlight; within 30 studs of your ball they render at 0.6 transparency (GDD 5.1).
- **Name tag:** BillboardGui above the shell (StudsOffset r + 2.5), DisplayName in FredokaOne 20 px, UiText with a 2 px
  UiStroke, MaxDistance 140. The crowned player's tag is Crown gold. AFK: "AFK" in UiTextDim and the orb at T 0.5.
- **Ball save halo:** a flat Neon Glow disc (D + 4 across, 0.2 thick, T 0.6) under the orb.
- **GIANT / tiny aura:** a ParticleEmitter in Grow / Shrink (Rate 10, LightEmission 1), the PointLight tinted the same.
- Part count: 3–5 parts + the avatar. Up to 12 orbs and 36 companions fit easily in the part budget.

### Orb skins (14 orbs; `Theme.OrbSkins`)
**No skin's dominant colour is a single rarity colour.** Each one is a non-rarity hue (teal, pink, cyan, red, navy,
ivory, ice, white) or clearly two-tone or multi-colour.

| id | Name (from Content) | Shell RGB / T | Sheen | Light | Accent / particles | Dominant read |
|----|------|------|------|------|------|------|
| `orb_classic` | Classic | 225,242,255 / 0.55 | white | 255,236,200 | – | clear glass |
| `orb_ivory` | Pearl | 250,244,228 / 0.40 | pink 255,170,200 | 255,225,215 | – | ivory + pink |
| `orb_swampglass` | Swamp Glass | 40,150,140 / 0.45 | 200,255,120 | 120,255,200 | bubbles 220,255,200 rising inside | teal |
| `orb_lavalamp` | Lava Lamp | 255,80,170 / 0.40 | 255,220,240 | 255,120,200 | 2 Neon cyan blobs (60,230,255) bobbing inside | pink + cyan |
| `orb_firefly` | Firefly | 20,46,64 / 0.38 | 180,255,220 | 220,255,140 | fireflies 230,255,110 (Rate 10, LE 1) | navy + firefly dots |
| `orb_storm` | Storm | 64,74,104 / 0.40 | 180,240,255 | 170,220,255 | 2 Neon bolt blocks 190,245,255 (flicker) + sparks | slate-indigo + white bolt |
| `orb_meteor` | Meteor | 70,52,48 / 0.38 | 255,200,190 | 255,90,70 | 2 Neon crack blocks 255,50,50 + flame 255,60,40 → 255,220,180 | charcoal + red |
| `orb_glacier` | Ice Age | 190,250,245 / 0.40 | white | 200,255,250 | 2 Neon frost crystals 225,255,255 + slow snow | ice-mint + white |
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
| `trail_smoke` | Volcano | 255,70,60 → 70,60,60 → 40,36,36 | 0.2 → 1 | 0.9 | 0.8 → 1.4 | 0.1 | – |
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
- **Fossil Shop panel:** the same card style; a ViewportFrame of the orb skin (or a trail swatch strip); price with the Fossil glyph;
  BUY (Accent) / OWNED (TextDim) / EQUIP (Secondary).

---

## Model list (for the modeler)
All models live in `src/shared/Models` (the modeler owns it). Builder names match **contract.md section 10**:
every builder returns a Model with its PrimaryPart set and **no side effects**, so they
can be required on a headless server (QA and the store-art scene require them). Parts are Anchored, CanCollide, CanQuery
and CanTouch false; code moves models with `PivotTo` / `BulkMoveTo`. Name the parts in *Named parts* so code can animate them. Shapes follow `design/story.md` (the Rex's
wedge jaw and tiny arms, the Raptor's 3-spike crest, the Trike's disc frill; **eyes are always two Neon Balls**).

**Local frames.**
- *Table pieces* are built in **table-local space**: origin at the element's 2D pivot on the playfield surface (h 0),
  **+Y = table normal (up)**, **+X = table +x (right)**, **−Z = table +y (up-table)**. World places them with
  `Layout.toWorldCFrame(x, y, 0, yawDeg)`. Exceptions stated per row (the flipper runs along ±X).
- *Dinos and characters:* pivot on the ground under the body centre (the feet), facing **−Z**, +Y up.
- *Scenery, boards, podium:* pivot at the base centre, **world-upright** (not tilted with the table).

Budgets: heroes ≤ 40 parts, props ≤ 15. ★ = store-critical silhouette (see rule 9).

### Ghosts and characters
| Model | Builder | Size (studs) | Description in primitives | Named parts | Budget |
|-------|---------|--------------|---------------------------|-------------|--------|
| Ghost Raptor ★ | `Models.GhostRaptor()` | 10.4 L × 4.2 W × 8 H (2D body r 5) | Slim torso Block 3.6×3.4×5 leaning 12° forward-up at h 4.2; neck Block 1.8×2.6×1.8; **big head** Block 2.8×2.4×3.4 at h 7; **long wedge snout** Wedge 2.4×1.4×2.2 (tip z −5.2); jaw Block 2.2×0.8×3 slightly open; **2 Neon eye Balls 1.0** on the top-front sides of the head; **3-spike crest**: 3 small Wedges 0.5×1.4×1.2 standing in a row on the head (`Crest` the tallest in the middle, `CrestL`, `CrestR`); 2 chunky thighs Blocks 1.4×2.6×2.2; 2 shins Blocks 1×2.4×1 angled back; **2 big wedge feet** 1.4×0.9×2.4, claws forward; 2 tiny arm Blocks 0.6×1.6×0.6; tail: Block 2.4×2.2×3 + 2 tapering Wedges to z +5.2 | `Body` (PrimaryPart), `Head`, `Jaw`, `EyeL`, `EyeR`, `Crest`, `CrestL`, `CrestR`, `FootL`, `FootR`, `Tail1`, `Tail2`, `Tail3` | ≤ 22 |
| Ghost Trike | `Models.GhostTrike()` | 14 L × 7 W × 7.5 H (r 7) | Wide, low body Block 6×4.6×7.5 at h 3.9; head Block 4.4×3.6×3.6; **short wedge beak** 3×2.4×2 down-forward; **big round frill**: a Cylinder disc 7.2 across × 0.9 thick behind the head, tilted back 25° (the read from above); **3 horn Wedges**: 2 long brow horns 0.8×0.8×3.6 angled forward-up (tips at z −7), 1 short nose horn; 4 stumpy leg Blocks 1.6×2.2×1.6; tail Wedge 2.6×2.4×4 to z +7; **2 sleepy Neon eye Balls 1.1** each half-covered by a lid Block in the body colour (half-lidded) | `Body`, `Head`, `Frill`, `EyeL`, `EyeR` | ≤ 18 |
| Ghost Rex ★ | `Models.GhostRex()`, `Models.SetJaw(model, open 0..1)` (0 → 35°) | 22 L × 9 W × 18 H (r 10) | Chunky leaning torso Block 8×8×10 tilted 15° at h 9.5; lighter belly Block 6.6×5×7; neck Block 5×5.5×4; **big box head** (a third of the body) Block 6.4×5.4×8 at h 15; snout Block 5.6×2.6×3.4 (tip z −11); **heavy brow Block** 6.6×1.4×2.4 over the eyes; **2 big Neon RexEye Balls 1.6**; **hinged wedge lower jaw** `Jaw`: a Wedge 5.2×1.6×7 pivoting at its back end (open = 35° down; 0 = closed); **blunt, rounded tooth wedges**: 3 short white (Bone) Wedges along the upper jaw edge (`TeethTop`, fixed) and 3 on the lower jaw (`TeethBottom`, moved with the `Jaw` by `SetJaw`) (cartoon, not sharp); **comically tiny arms**: 2 Blocks 0.9×2.4×0.9 (`ArmL/R`, they wave during Rampage); 2 thick thighs Blocks 3.2×6×5; 2 shins 2.2×5×2.2; 2 feet Blocks 2.8×1.6×4.6; **tail of 3 tapering Wedges** (5.6 → 3.6 → 2 wide) to z +11; 3 bonk stars `Star1..3` (Neon Balls 1.2, EyeWhite, Transparency 1 until a `RexBonk`, then they circle the head for 1.2 s). The Echo is the same model with `ApplyGhostLook(model, Theme.RexEcho)` | `Body`, `Head`, `Jaw` (hinge-pivoted), `EyeL`, `EyeR`, `TeethTop`, `TeethBottom`, `ArmL`, `ArmR`, `Star1..3` | ≤ 34 |
| Companion Raptor / Trike ★ (squad) | `Models.CompanionRaptor()`, `Models.CompanionTrike()` (0.25 scale built in) | Raptor 2.6 L × 1.1 W × 2 H; Trike 3.5 L × 1.8 W × 1.9 H | A **low-part** version, not the ghost at 0.25 scale. Raptor: body Block, head Block, snout Wedge, tail Wedge, one leg Block (both legs), a **3-spike crest as one Wedge**, a Neon eye bar through the head (both eyes in one part), optional Mastery `Ring` (a flat Neon Cylinder 3 across, 0.1 thick, below it). Trike: body, head, frill disc, one horn Wedge, tail Wedge, leg Block, eye bar, optional `Ring` | `Body`, `EyeBar`, `Ring` | **≤ 8** |
| Ghost look | `Models.ApplyGhostLook(model, look, isCompanion?)`; `look` = `Theme.TiersByIndex[tier]` (or `Theme.Tiers[id]`), `Theme.Rex` or `Theme.RexEcho` | – | Sets colours, transparency (+ the wisp rule on feet, legs and tail parts), material, eye colour, a Highlight (never when `isCompanion`), a wisp ParticleEmitter, a PointLight, and the visual scale. Companions use the `Companion*` fields. **`Theme.Lantern` is an overlay, not a look:** apply the tier look, then override body transparency, fill transparency and DepthMode from `Theme.Lantern` | – | – |
| Mannequin ★ | `Models.Mannequin(pose, look)` pose `"Cheer"`/`"Stand"`, look `"Kid"`/`"Statue"` | 5.6 H (0.7 × the 8-stud orb) × 2.8 W | **Head** Block 1.8 cube (big, kid proportions); 2 eye Blocks 0.35×0.5 (Bark); an **open happy mouth** Block 0.7×0.45 (Bark); cap Block 1.9×0.6×1.9 + a forward brim Block 1.9×0.2×1; torso Block 1.8×1.8×1; 2 arm Blocks 0.7×1.6×0.7 (**raised high** in Cheer, down in Stand); 2 leg Blocks 0.8×1.8×0.8 | `Head` (PrimaryPart), `Mouth` | ≤ 12 |

Mannequin colours (`Theme.Mannequin`), look `"Kid"`: skin 236,188,140; shirt 255,100,120 (coral); pants 44,58,112 (navy);
cap 245,245,250 with a coral brim; eyes and mouth 24,24,30. Look `"Statue"`: every part Bone, eyes and mouth BoneDark.
The Kid mannequin sells "YOU are the pinball" in the intro swoop (the client-only demo orb) and the store art; it's also
the in-orb fallback (`"Stand", "Kid"`). The Statue is the Podium fallback (`"Cheer", "Statue"`, GDD 12.3).

### The orb, potions, eggs, footprints
| Model | Builder | Size | Description | Named parts | Budget |
|-------|---------|------|-------------|-------------|--------|
| Orb ★ | `Models.Orb(radius)`, `Models.ApplyOrbSkin(orb, id)`, `Models.ApplyTrail(orb, id)` | D 8 (code scales with `ScaleTo(r / 4)`) | See "The orb" above | `Shell` (PrimaryPart), `Sheen`, `Sheen2`, `AccentA`, `AccentB`, `Light` (PointLight) | ≤ 6 |
| Demo orb ★ | `Models.DemoOrb(skinId?)` | D 8 | An Orb (Classic) with a Kid Cheer Mannequin inside, upright, 0.7 D tall. For the intro swoop and the store poses | – | ≤ 18 |
| Potion pad | `Models.PotionPad()` | **10 across, flush** (h 0–0.3) | A Stone Cylinder disc 10 × 0.3 + a Neon `Ring` (a Cylinder disc 10.4 × 0.1 just under it, so only the rim shows) recoloured to the current flask's colour (Mist while empty). **Not a raised pedestal:** it's a trigger and the ball rolls over it | `Ring` | ≤ 3 |
| GROW flask ★ | `Models.Flask("Grow")` | 5 W × 8 H; pivot at the pad surface; the flask floats at h 3–11, bobs ±0.6, spins 45°/s | Glass bulb Ball 5 (GrowGlass, T 0.4); Neon liquid Ball 3.8 (Grow) inside; neck Cylinder 1.6 × 1.8; cork Block (Bark); 2 Neon Grow chevrons **pointing up** floating either side; PointLight Grow r 10 | `Bulb`, `Liquid` | ≤ 8 |
| SHRINK flask | `Models.Flask("Shrink")` | 3 W × 8 H, same float | A **slim vial**: Glass Cylinder 2.6 × 5 tall (ShrinkGlass); Neon liquid Cylinder 2 × 3.6 (Shrink); cork; 2 Neon Shrink chevrons **pointing down**; PointLight Shrink r 10 | `Bulb`, `Liquid` | ≤ 8 |
| Flask tag | added by the Hunt/Flasks code (contract 10) | | BillboardGui with `Content.Signs.PotionGrow/PotionShrink`: font `Theme.UI.Font`, size `Theme.UI.TextSize.FlaskTag` (20 px), colour `Theme.Potions.Grow/Shrink.Liquid`, a `Theme.UI.Stroke.Text` px stroke in `Theme.UI.Colors.TextStroke`, MaxDistance 160, just above the bulb | | – |
| Egg | `Models.Egg()` | 4.5 W × 5.5 H | Bottom Ball 4.5 + a Cylinder band 4.5 × 1.2 (`Bottom`), top Ball 3.8 (`Top`, flies off when cracked), all Bone; 2 Neon Glow speckle Balls on the top | `Top`, `Bottom` | ≤ 6 |
| Footprint | `Models.Footprint()` (code sets FootPlain / FootWarm) | **4.6 L × 4.2 W** × 0.15 | **One shape for everything** (ghosts and the Rex): a three-toed print. Heel pad Cylinder disc 2.4 across; 3 toe Blocks 0.9 × 2.2 (middle straight, sides ±28°), all **Neon, 0.15 thick, at h 0.06**, flush. FootPlain or FootWarm; transparency far 0.65, mid 0.25, fading to 1 over 3 s. Pooled on the client | – | 4 |

### Table pieces (built on GDD 4.3; left side given, right mirrored)
| Model | Builder | Size | Description in primitives | Named parts | Budget |
|-------|---------|------|---------------------------|-------------|--------|
| Bone Flipper ★ | `Models.Flipper("L" or "R")` | Tapered capsule: pivot r 3.5, tip r 2, length 26; **top face ≤ h 6** | **Pivot = the flipper axis on the playfield surface**, the bone running along local **+X for "L"** (−X for "R"). Pivot knuckle **Ball 7** centred at h 2.5 (top at **h 6**, the lower part sunk into the floor); tip knob **Ball 4** at (26, h 2); shaft Block 26 × 5 × 4 (h 0–5); **two taper Blocks** 26 × 5 × 1.5 rotated 3.3° so their outer faces run from the pivot circle's tangent (z ±3.5) to the tip circle's tangent (z ±2), ends hidden inside the Balls; **Neon spine strip** `Spine` Block 22 × 0.4 × 1.1 along the top centre (FlipGlow; Glow on a press, white on PERFECT); 3 BoneShade vertebra ridge Blocks across the top (6.2 / 5.4 / 4.6 wide × 0.8 × 1.2 at x 5, 12, 19, top **h 5.8**); a Neon Glow pivot cap Cylinder disc 3 × 0.2 on the knuckle. **Symmetric about its length axis**, so the mirrored right flipper looks right too, at every angle. Every part is offset from `Pivot` and moves with `PivotTo` | `Pivot`, `Spine` | ≤ 12 |
| Skull Bumper | `Models.SkullBumper()` | r 9 below h 24; 18 H | Neon Glow kick ring `KickRing` Cylinder 18 × 1.6 (h 0–1.6); cranium Cylinder 17 × 8 (h 1.6–9.6); **dome Ball 15** at h 9.6; snout Block 7 × 5 × 6 with its front at z +8 (corners inside r 9) + a sloped top Wedge; 2 Tar eye-socket Blocks 3 × 3 × 1.6 on the dome front; 2 Neon Glow eye Balls 1.6 in them; 2 BoneDark brow Blocks angled up-back (top h 18); a row of 3 blunt Bone tooth Wedges under the snout. **Faces local +Z** (down-table, at the camera). Ring and eyes flash white for 0.08 s on a hit | `KickRing`, `EyeL`, `EyeR` | ≤ 14 |
| Nest Skull ★ (landmark) | `Models.NestSkull()` | r 13 below h 24; dome top h 16, horns to h 32 | A giant Rex skull **buried snout-down, peeking out of the valley floor**, facing local +Z. Cranium Cylinder 26 × 9 (h 0–9); dome Ball 26 sunk so its top is **h 16** (low, so balls behind it stay visible); Neon Glow kick ring `KickRing` Cylinder 26.4 × 1 at h 7 (above the eyes); **eye tunnels at the floor** on the circle at 232° and 308° (centres ≈ (±8.0, 217.8)): each a **Neon Shrink frame** Block 7 × 6 × 1 (`EyeL`/`EyeR`) with a **Tar hole** Block 5.9 × 4.8 × 1.2 in front of it (bottom at h 0), facing radially out, plus a Shrink PointLight r 12; a mouth slot at 270° (Tar Block 7 × 3 × 1, the Nest exit) with 2 blunt Bone tooth Wedges either side; 2 big BoneDark brow Blocks over the eyes (h 6–10, inside r 13) carrying the `Content.Signs.NestSkull` carving ("Tiny visitors only.", a SurfaceGui in BoneDark on Bone); **2 swept horns** (rotated Blocks 3 × 3 × 14) rising from the dome sides to h 32 and flaring to x ±19, every point outside r 13 above h 24; a crest Block along the dome. The eye frames pulse brighter while **your** ball is tiny | `KickRing`, `EyeL`, `EyeR`, `HornL`, `HornR` | ≤ 18 |
| Rib Slingshot | `Models.RibSlingshot("L" or "R")` (built in table coordinates; "R" mirrors x) | A (−60,104), B (−60,70), C (−40,58); h 7 | 3 Bone posts Cylinder 4 × 7 at A, B, C (rubber r 2); **Neon Glow kick band** `Band` Block along A→C (50.2 × 5 × 1, centred on the segment); BoneShade spine Block along A→B and base Block along B→C (2 × 5); 4 Bone ribs (Blocks 1.5 thick × 4 high) inside the triangle, parallel to A→C, shortening toward B (a ribcage). The band flashes white on a kick | `Band` | ≤ 11 |
| Rail fence | `Models.Fence(a, b, radius, height?)` | segment a → b, thickness 2 × radius, h 6 | BoneShade Block along the segment + a Bone Cylinder joint at each end. For SepL/R, the ramp channel walls and cap, RailR and the lane gate | – | 3 / segment |
| Rubber post | `Models.Post(radius)` | r 2–2.5, h 7 | Bone Cylinder + a slightly wider Tar "rubber" ring Cylinder at h 3–4.5 | – | 2 |
| Lane guide | `Models.LaneGuide()` | capsule r 1.5, y 266–294 | BoneShade Block 3 × 5 × 28 + 2 Bone Cylinder caps 3 × 5 (a row of fossil spikes) | – | 3 |
| Lane plate | `Models.LanePlate(letter)` | 12 × 12, flush (h 0–0.3), centred on (lane x, 280) | A flat Block `Plate` with a SurfaceGui on Top: the letter (FredokaOne, 85% of the plate, upright when read up-table). **Unlit:** plate Tar, letter BoneShade. **Lit:** plate **Neon Glow**, letter Tar. **Skill-shot lane:** blinks Glow ↔ white every 0.25 s. Plus a flat Neon rollover arrow (Block 4 × 0.1 × 2, rotated) at y 270 pointing up | `Plate`, `Arrow` | 2 |
| Tar Pit | `Models.TarPit()` | x −89..89, y 0..10 | Tar pool Block 178 × 1 × 10 (top h −0.3, Reflectance 0.15); **TarGlow Neon edge line** Block 178 × 0.3 × 0.8 along y 10; 2 Stone side lips; 2 BoneShade ribs half-sunk at y ≤ 4, ≤ 3 high (past the drain line); a TarGlow bubble ParticleEmitter (Rate 8, rise 2 studs, LightEmission 1). The `TarPit` sign goes on the left rail's inner face at y 8–20, never on or between the flippers | `Glow` (the edge line) | ≤ 8 |
| Bone catapult (plunger) | `Models.Catapult()` | pivot = the ball rest point (98, 14); lane x 90–106 | `Paddle`: a Bone paddle Block 12 × 7 × 1.5 (its face 4 studs behind the pivot, where the ball touches) with a Bone handle Cylinder and knob Ball running back past the bottom wall; it **pulls back along local +Z by up to 6** while charging, and the springs compress. Fixed: a StoneDark base Block 14 × 2 × 8, 3 BoneShade vertebra discs `Spring1..3` (Cylinders 6 across, 2 thick) as the spring behind the paddle; 3 flat Neon Glow chevrons on the lane floor at y 60, 120, 180 that chase upward on launch. The `Catapult` sign beside the lane (on the right cliff skirting) | `Paddle`, `Spring1..3`, `Chevron1..3` | ≤ 10 |
| Kickback | `Models.Kickback()` | **flush**, x −90..−77, y 18–34 | A flat Neon plate (10 × 0.15 × 14) with a flat Neon up-arrow. Glow when armed, Tar when not; game 1 Tar (silent). **Nothing raised**: it's in the outlane's ball path | `Plate`, `Arrow` | 2 |
| Ramp arrow | `Models.RampArrow()` | flush, inside the channel at y 150–175 | 3 flat Neon Glow chevrons pointing into the channel; they chase while a Ramp Combo window is open. The `SpineRamp` sign stands outside the channel mouth on the left rail skirting | – | 3 |
| Spine Ramp ★ | `Models.SpineRamp(points)` with `Layout.rampPath` | about 190 studs of path | A vertebra every **6.5 studs** along the path, 4 studs under the orb path: a Bone centrum Block 5 × 3 × 3 oriented along the path, plus a BoneShade dorsal spike Wedge on every second one; 2 Stone support pillars from the cliff at the 5th and 7th points. Nothing between the jaws point and the exit. Tag `CameraFade` | `Vertebra1..n` | ≤ 40 |
| Stone Rex skull (ramp exit) ★ | `Models.RexSkullGate()` | x −94..−50, y 245..268, h 26..52 | A big **stone** (Slate, StoneLight) Rex skull jutting out of the left cliff, **facing table +x**, jaws wide open: cranium Block 22 × 14 × 18; snout Block 12 × 8 × 14 ending at x −50; brow Blocks; blunt Bone tooth Wedges top and bottom (3 + 3); a **lower jaw** Wedge 18 × 3 × 14 opened 30° down with its lowest point at **h ≥ 26** (GIANT clearance); 2 Neon Glow eye Balls 2.5 (a scoring shot: they flash on `RampRun`); a Tar mouth-interior Block. The orb pops out of the jaws at the last `rampPath` point above the floor. Tag `CameraFade` | `JawLower`, `EyeL`, `EyeR` | ≤ 20 |

### The Egg Nest room (hidden)
| Model | Builder | Size | Description | Budget |
|-------|---------|------|-------------|--------|
| Egg Nest room | `Models.NestRoom()` | 44 × 26 × 44 inside, fully enclosed | Floor Block (MossDeep), 4 Slate walls (StoneDark) and a roof; a **round entry tunnel** at `NestEntry`: a Tar hole Block with a **Shrink Neon frame** (it matches the skull's eyes, so the room reads as "inside the skull"); a bowl nest: Bark Cylinder disc 16 × 1.5 + 8 BoneShade stick Blocks in a crossed ring; 3 egg Attachments (`NestEgg1..3` sit on them) in the nest; a `CameraAnchor` Attachment (front-high corner, looking at the eggs); 3 Neon Glow crystal clusters (2 rotated Blocks each) in the corners with Glow PointLights r 16; an exit arch (2 Bone tooth Blocks + a Tar opening); the `EggNest` sign over the nest and the `EggNestLore` sign on a side wall (Bark planks, Bone text) | ≤ 36 + 3 eggs |

### The crown, the Podium, the cliff boards and signs
| Model | Builder | Size | Description | Named parts | Budget |
|-------|---------|------|-------------|-------------|--------|
| Crown | `Models.Crown({scale?})` | 0.6 D wide; sits on the orb top or an avatar's head | Crown-gold band Cylinder (4.8 across × 1.6 tall at scale 1, Reflectance 0.25); 5 point Blocks (rotated 45° diamonds) around the rim with Neon jewel Balls on 3 of them (255,90,160 / 60,230,255 / white) | `Band` | ≤ 10 |
| Crown pillar | Beam (code) | 180 studs tall | A Beam from the crown to an Attachment 180 studs above it (world up). Width0 4, Width1 7, colour Pillar, LightEmission 1, Transparency 0.15 → 0.85, FaceCamera on, no texture; a slow pulse (width ±10%, 1.2 s). It reads from across the table on a phone | – | 0 |
| Crown shield | effect | D + 3 | A ForceField-material Ball in Moonlight for 5 s | – | 1 |
| Podium | `Models.Podium()` | 54 W × 16 H × 18 D | 3 Stone step Blocks 16 wide (1st centre 14 tall, 2nd left 10, 3rd right 7) with Bone top slabs and avatar `Anchor1..3` Attachments (World puts `PodiumSpot1..3` on them); a Neon front strip on each in Gold / Silver / Bronze with a SurfaceGui number; a Bone arch (2 posts + a crossbar with the `Podium.Title` SurfaceGui, "HAUNT CYCLE CHAMPS"); 2 Neon Glow brazier flames on Bark posts; 3 Gold SpotLights (30°) aimed at the spots. Avatars stand at **3x scale** so they read from the table | `Step1..3`, `Anchor1..3` | ≤ 22 |
| Cliff board | `Models.Board(kind, width, height)` kind `"Live"`, `"Top"`, `"Jackpot"`, `"Cycle"` | Live/Top 40 × 30; Jackpot 70 × 22; Cycle 70 × 9 | Stone frame Block (w + 4) × (h + 4) × 2; a Bark `Face` Block inset (the UI's SurfaceGui screen; the `Board*` anchors sit on it); Bone top cap; 2 Neon trim strips (Glow; **Crown gold** for the Jackpot); 2 small Bone skull knobs on the top corners. Faces down-table, tilted back 12° toward the camera. Jackpot digits ≥ 10 studs tall | `Face` | ≤ 8 |
| Sign | `Models.Sign(width, height, style)` style `"Ranger"` / `"Stone"` / `"Marquee"` | per sign | **Ranger** (Pip's signs, Catapult, TarPit, SpineRamp, EggNest): 2 Bark plank Blocks on 2 Bark posts, text in Bone (FredokaOne), the "- Ranger Pip" line in BoneShade. **Stone** (ValleyArch): a Slate slab with Bone text. **Marquee** (`Content.Signs.Marquee`, above the cliff boards): a Bark board 90 × 18 with Glow text (SurfaceGui, LightInfluence 0) and a Bone frame. All SurfaceGuis: LightInfluence 0, text stroke Bark | – | ≤ 6 |

### Scenery kit
| Model | Builder | Size | Description | Budget |
|-------|---------|------|-------------|--------|
| Cliff chunk | `Models.CliffChunk(size, seed)` | 20–60 wide, 10–40 tall | 2–4 stacked Slate Blocks in strata, each stepped back 2–6 studs and turned a few degrees: StoneDark at the bottom, Stone in the middle, a StoneLight cap; 1–2 Fern tufts optional | ≤ 6 |
| Dead tree | `Models.DeadTree(height, seed)` | 20–40 H | A Bark trunk Block (2.5 → 1.6 wide, leaning 5°), 3–4 branch Blocks angled up 30–60°, 2 twig Blocks, 1 hanging moss strip (Mist Block 0.3 × 4 × 0.3). Gnarly, leafless silhouettes against the fog | ≤ 8 |
| Fern | `Models.Fern(size)` | 4–10 across | 4–5 Fern-coloured fronds (rotated Blocks 0.3 × 0.6 × L) fanned from one point, arching out | ≤ 5 |
| Fossil arch | `Models.FossilArch(span)` | 30–60 span, 20–40 H | A giant ribcage/spine fragment: 4–6 Bone rib Blocks arching, meeting at a BoneShade spine Block on top, half-buried in a cliff top | ≤ 8 |
| Rock | `Models.Rock(size)` | 3–12 | 2 rotated Slate Blocks (Stone / StoneDark) | ≤ 2 |
| Moon | `Models.Moon()` | a **Ball** sized for ≈ 7° from the table centre | A Neon Moonlight Ball + a halo Ball 1.4x at T 0.88 (Neon). Balls look round from every camera | 2 |
| Spawn pad | `Models.SpawnPad()` | 18 × 1 × 18 | A `SpawnLocation` (Bone, Neutral, Duration 0) + a flat Neon Glow ring + 4 BoneShade standing stones around it | ≤ 7 |

---

## Environment layout notes (for the environment-artist)

### Where the table sits
- **`Config.Table.Origin` = CFrame.new(0, 30, 160)**, tilted +8° about X by `Layout.tableCFrame()`. Table +y runs toward
  world −Z and climbs: the top rail is about 44.5 studs higher than the Tar Pit. For any table point:
  `world ≈ (x, 30 + 0.990 h + 0.139 y, 160 + 0.139 h − 0.990 y)`. Use `Layout.toWorld` in code; these numbers are for planning.
- **Table bed:** a MossDeep Block 200 × 6 × 330 under the playfield (top at h 0), plus a Stone support down to the
  valley floor (world y 0) so no gap shows under the raised table.
- **Floor zones** (flush Blocks, the top exactly at h 0):
  - Tar Pit y 0–10.
  - **Flipper zone** y 10–100: **MossLight**. It frames the flippers and the inlanes.
  - **Ghost zone** y 100–262: **Moss** (the darkest playable floor, so the footprints pop). **No floor decoration here,**
    except flush stone seams within ±10% of the floor value. Nothing shaped like a print, anywhere.
  - **Lane strip** y 262–300: MossLight, with the 4 lane letters.
  - Top arch y 300–320: Moss.
- **Rails:** each rail's visual face sits on its collider surface (segment ± radius): the left rail face at x −89, the
  top rail face at y 319, the launch-lane outer face at x 105, RailR spanning x 89–91. Use `Models.Fence` (BoneShade) for
  the inner rails; the outer rails are the **cliff skirting**: StoneDark Blocks h 0–10 on the table frame, hugging the
  rail line. Arcs: **8 chord Blocks per corner**, inner faces on r 39 (sag < 0.2).

### Cliffs, backdrop and the landmark
- **Side canyon walls** (world-upright cliff chunks behind the skirting, reaching below the bed so no gaps show):
  - Left: stepped strata, the first step back at x −96, the next at −108. **Keep h ≤ 26 for y < 100** (the low camera
    frames the flippers without walls looming), rising to h 55 for y 100–320. **A saddle at y 215–270 with h ≤ 34**,
    where the Spine Ramp crosses; the stone Rex skull juts out of the cliff here, its back merging into the rock.
  - Right: beyond the launch lane (x > 107). **Keep h ≤ 18 for y < 120** (the plunger camera looks across it), rising to h 50.
  - 6–8 dead trees per side and ferns on the ledges; 2 fossil arches on the cliff tops. Trees lean outward, never over the table.
- **The Rim (back cliff)** behind the top rail: a sheer Stone face from y 321, then a **level terrace at h ≈ 26**
  (world y ≈ 104) from y 330 to 372 holding:
  - the **Podium** at table (0, 345), facing down-table (`PodiumSpot1..3` on its steps);
  - `BoardCycle` at (0, 372), h 50–58; `BoardJackpot` above it at h 62–84 (it must clear the 3x podium avatars from
    both cameras); the **Marquee** sign ("BE THE PINBALL! Ghost Rex") on top of the jackpot frame;
  - `BoardLive` at (−70, 350) and `BoardGlobal` at (70, 350);
  - Pip's signs: `PipFeed` at the left end of the Rim, `PipPrints` at the right end, `PipPotions` on the left cliff ledge
    above P1 (the potion side);
  - behind them the cliff rises to h ≈ 90, with dead trees and **2 fossil arches framing the Podium**, and the
    **ValleyArch** sign ("RUMBLETOOTH VALLEY") as a stone arch on the rim's left shoulder, seen in the intro swoop.
- **Far valley:** 3 layers of huge cliff chunks at 250 / 400 / 550 studs behind the Rim and to the sides. The Atmosphere
  makes each layer paler; that's the depth.
- **The moon:** behind the Rim, up and to the left (start at world ≈ (−420, 260, −640); pull it closer if the
  Atmosphere swallows it; keep ≈ 7° of angular size). It sits in the upper-left third of the HeroCamera shot, partly
  behind a fossil arch.
- **The landmark from the play camera** is the **Nest Skull** in the centre (the biggest bone-white shape, with a lime
  ring, cyan eyes and swept horns), backed by the **stone Rex skull** jaws at the top-left and the Rim with its Podium
  and gold jackpot digits at the top of the screen. The moon is the landmark for the swoop, the hub camera and the thumbnails.

### Spine Ramp path (`Layout.rampPath`, orb-centre points, table coords x, y, h; the contract's single source of truth)
**(−66, 194, 2) → (−66, 204, 22) → (−69, 211, 31) → (−84, 226, 42) → (−104, 240, 48) → (−108, 256, 50) → (−92, 263, 44)
→ (−60, 257, 32) (inside the jaws) → (−52, 256, 4)** (the exit on the floor).
It climbs steeply inside the channel (the only place it's below h 24, where no GIANT can go), so the orb never passes
through the channel cap at y 206, and it stays **above h 26 over the open playfield**. The vertebrae sit 4 studs under the
orb path (h − 4) up to the jaws point; nothing between the jaws and the exit (the orb drops out).

### Sightlines and how colour pulls the eye
- **Bottom of the screen (always visible in Low mode):** bone flippers with lime spines on the MossLight zone, the lime
  sling bands, the inlane arrows, and the black Tar Pit with its emerald line. Nothing else bright down there.
- **The middle:** the darkest floor, where the footprints and the pedestal rings (red/cyan) are the only colour. The
  pedestals P1 (−40,130), P2 (44,150), P3 (0,120) and RP1–3 are **flush rings**, never raised.
- **The top:** the skull row's lime kick rings form a bright triangle (BumperL, BumperR, Nest Skull) that pulls the eye
  up-table; the lit lane letters above them; the ramp chevrons point into the channel at the left.
- **Tag `CameraFade`** on the Nest Skull horns and dome, the bumper brows, every spine segment over the playfield, the
  stone Rex skull, and any cliff part that overhangs the rails.

### Lobby and spawn (you join and play at once)
- **Spawn:** `Models.SpawnPad()` on the **Overlook**, a small Stone ledge just south of the Tar Pit, centred at table
  **(0, −45, h −6)** (`Layout.toWorld(0, -45, -6)`, a step below the playfield plane), **behind and below every play
  camera**, so it's never seen in play. The character stands there for a moment only; the server then pivots and anchors
  it at `CharacterPark`, a **sealed** box inside the Rim cliff next to the Nest room (contract 7.2, 9). Dress the inside of
  that box in MossDeep and StoneDark anyway, so a glitched camera never sees grey. The avatar in your orb is the game's own
  clone (GDD 5.12).
- The Overlook is dressed (2 dead trees, ferns, a fossil arch, the view up the table) because a returning player might
  glimpse it. It holds no gameplay.
- **Hub camera** (`HubCamera` anchor): a slow drift from the Rim, eye at table (−50, 360, h 70) → (50, 360, h 70) over
  30 s, ping-pong, looking at (0, 150, 0). The results card covers the right 42%, so the drift keeps the Nest Skull and
  the live orbs on the left half.
- **Intro swoop** (`IntroPath` Cam1..Cam4, 4 s): Cam1 eye (−60, 430, h 120) looking at (0, 200, 0) with the moon and the
  ValleyArch behind → Cam2 (−30, 300, h 70) looking at the stone Rex skull as the demo orb pops out of its jaws → Cam3
  (20, 150, h 45) looking at the Nest Skull while the Echo flickers beside the orb → Cam4 = the Low play camera.
- **Nest room** (`NestRoom`): at table (0, 380, h −120) (inside and under the Rim, world y ≈ −36); fully enclosed; only
  the Nest camera ever sees it.

### HeroCamera (`workspace.World:SetAttribute("HeroCamera", CFrame.lookAt(eye, target))`)
- **Eye** table (75, −45, h 60) ≈ world (75, 83, 213); **target** table (−5, 175, h 0) ≈ world (−5, 54, −13).
- Composition: both bone flippers and the Tar Pit glow in the lower third, the skull row and the Nest Skull in the
  centre, the stone Rex skull upper-left, the Rim with the Podium, the boards and the Marquee along the top edge, and
  the moon upper-left. This is `hero.png`, the base for thumbnail 1.

---

## Store art direction (Phase 7, from the pitch)
Ghosts, orbs and avatars are client-rendered, so a plain world dump shows none of them. The store and review renders use
a **showcase scene**: `store/scene.luau`, written by the **environment-artist** and run by
`python3 scripts/render_map.py games/001-be-the-pinball --setup games/001-be-the-pinball/store/scene.luau` after
`World.Build()`. Nothing in it ships in the game: it only runs inside the render job.

### What `store/scene.luau` builds
It requires `ReplicatedStorage.Shared.Models`, `Theme` and `Layout`, and places posed copies in a Folder
`workspace.Showcase` (table coordinates below, placed with `Layout.toWorldCFrame`). Highlights don't render, so every
ghost in the scene gets its look with `ApplyGhostLook` and **body transparency capped at 0.25** for the render. Store
poses may scale models up to 1.5x for drama; they never change a model's look.

| Group | Pose (table coords x, y, h) | Used by |
|-------|-----------------------------|---------|
| **Launch** | `FlipperL` turned to its up angle (+32°); `DemoOrb()` (Classic) mid-air off its tip at (−6, 66, h 10), trail pieces behind it (3 Moonlight Neon Blocks, T 0.5 → 0.8, along the arc back to the flipper); `GhostRex` x1.4 at (−5, 125) facing the camera, `SetJaw(1)`, its legs inside a fog bank of 4 Mist Blocks (T 0.6–0.8) | Thumb 1, hero |
| **Mythic** | `GhostRaptor` with `Theme.Tiers.Shadow` x1.3 at (20, 165) facing the camera; 16 burst shards around it (8 dark 20,0,35 Blocks, 8 Neon 235,140,255 Balls) at radius 6–14; 6 `Footprint`s from (−20, 120) toward it, the first 3 FootPlain, the last 3 FootWarm; `DemoOrb` at (−12, 140) | Thumb 2 |
| **Crown** | 3 `Mannequin("Cheer", "Kid")` at 3x on the Podium spots, shirts from `Theme.Mannequin.StoreShirts`, each with a `Crown(3)`; on the table a GIANT `DemoOrb` (scaled 3x, plus a Grow Neon Ball halo at T 0.8) touching a crowned `DemoOrb` at (0, 280) with a `Crown`, and a **pillar** for the render: a Pillar-gold Neon Block 4 × 120 × 4 rising from it at T 0.4; 8 white Neon impact shards at the contact point | Thumb 3 |
| **Icon** | far from the table (table (0, −200, h 40), out of every other shot): `DemoOrb()` with the Kid Cheer mannequin; `GhostRex` with `SetJaw(1)` directly behind it, head at the orb's height, so the upper teeth sit above the orb and the lower teeth below; a MossDeep backdrop Block behind the Rex | Icon |
| **Gallery** (review only) | one of each ghost in all 7 tiers in a row at table (−140 … 140, −120), plus the Rex, the Echo, both companions in 2 tiers, all 14 orb skins and the Statue mannequin | Phase 6 model review |

The scene also sets `workspace.World:SetAttribute("HeroCamera", ...)` to the Thumb 1 shot.

### The shots (`--shot name:eye:target:WxH`, world coordinates from `Layout.toWorld` of the table points below)
| Image | Hook in 2 s | Eye → target (table coords) | PIL finish |
|-------|-------------|-----------------------------|------------|
| **Icon** 512 (`icon:…:1024x1024`) | The face in the orb, plus the Rex's jaws, nothing else | 13 studs in front of the icon orb and 2 above it → the orb centre | Boost the Rex glow and add the outline the renderer can't draw; a dark vignette; brighten the face. **No text.** Test at 64 px |
| **Thumb 1** "BE THE PINBALL" | You're the ball, launching, and a Rex is coming | (30, 5, h 26) → (−8, 95, h 8) | Huge "BE THE PINBALL!" top-left (heavy round type, Bone fill, a 10 px Bark stroke, a Glow outer glow); a small "GHOST REX" tag in RexBody |
| **Thumb 2** "MYTHIC! Shadow Raptor" | The rarity gamble's biggest win | (−40, 95, h 32) → (18, 168, h 6) | The slam nameplate "MYTHIC!" (235,140,255 with a white glow) over "Shadow Raptor" (Text), a violet-black ink vignette at the edges |
| **Thumb 3** "STEAL THE CROWN!" | The social chase | (0, 200, h 40) → (0, 330, h 30) | "STEAL THE CROWN!" in Crown gold with a Bark stroke, an impact burst at the contact point |
| Gallery (review) | – | (0, −60, h 30) → (0, −120, h 6), 1920 × 1080 | – |

Store rules: at most 3 thumbnails at 1920 × 1080; every image shows the orb with a face inside; text is ≤ 4 words; no UI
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
