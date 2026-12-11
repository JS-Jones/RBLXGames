# Style guide: Mega Ball Drop

Binding inputs: `design/owner-notes.md` (low-poly arcade, a literal giant machine outside, simple is better) and
the "Final (owner changes)" pitch. Every token below is mirrored in `src/shared/Theme.luau`. Nothing else is allowed.

## Mood words (3)
**Sunny. Toy-chunky. Neon-arcade.** A giant arcade cabinet dropped into a bright low-poly park, like a toy left on a
lawn. Daylight everywhere; the dark cabinet face is the only "night" so the neon pegs and bins pop.

## Palette (8 core tokens)
| Token | RGB | Job |
|-------|-----|-----|
| `Cabinet` | 58, 40, 130 | Machine body, side towers, crown. Deep violet so it silhouettes against the sky. |
| `Backboard` | 22, 20, 54 | Playfield back panel, UI panels. The dark stage every glow sits on. |
| `Peg` | 120, 235, 255 | Pegs at rest (SmoothPlastic). Flash to `Flash` white Neon on hit. |
| `Pink` | 255, 64, 160 | Trim, bin dividers (Neon), the DROP button, Strength. The "arcade" accent. |
| `Gold` | 255, 200, 40 | Golden ring, gold ball, Jackpot Bin, Tickets. **Reserved for value; never decor.** |
| `Stairs` | 255, 150, 50 | Stair treads, Ball Pile ring, arrows, Speed. Orange = "go up this way". |
| `Plaza` | 248, 234, 206 | Plaza tiles (alt tile `PlazaAlt` 236, 214, 180). Warm, light, calm. |
| `MegaBall` | 250, 250, 255 | The default Mega Ball (pearl white); skins and Supersize tiers recolour it. |

Support tokens (scenery, never on gameplay pieces): `Grass` 110, 205, 120; `GrassDark` 80, 170, 105; `Hill` 130, 175,
215 (distant, cool blue); `TreeTrunk` 150, 100, 70; `Cloud` 255, 255, 255; `Metal` 190, 200, 220; `Flash` 255, 255, 255; `Moon` 225, 225, 240; `MoonShade` 180, 180, 205; `Mint` 90, 230, 170
(CLAIM, owned); `Violet` 170, 90, 255 (Abilities); `StairsLanding` 225, 120, 40 (stair landings).
Rule (art-director lesson): scenery stays cool or neutral, so warm/neon colours only mean "gameplay".

### Prize Bin colours (11 bins, edge to centre, symmetric)
Rainbow ramp from cool (low) to hot (high), so value reads by colour from the plaza before the numbers do.
Bins 1/11 `Bin1` 80, 140, 255 (blue) · 2/10 `Bin2` 60, 200, 230 (teal) · 3/9 `Bin3` 90, 220, 120 (green) ·
4/8 `Bin4` 250, 220, 60 (yellow) · 5/7 `Bin5` 255, 140, 40 (orange) · 6 centre `Bin6` 255, 50, 90 (hot red).
The **Jackpot Bin** is not on the ramp: `Gold` body, `Flash` white Neon rim, its own light.
Values are the game-designer's; colours follow tier index, so a rebalance never needs a re-colour.

## Materials
- **SmoothPlastic:** everything by default (low-poly toy look; no textures).
- **Neon:** only for things that *mean something*: bin dividers, bin value strips, the gem rings, floor stripes, the drop line, the
  ×1,000 sign, the Hype Meter fill, a peg *while flashing*. Never more than ~10% of the visible frame at rest.
- **Metal:** the Drop Rail tracks, stair handrails, Ball Pile bowl rim, gym bars.
- **No Glass material anywhere.** Roblox doesn't draw semi-transparent parts (rings, trails, particles) behind a Glass
  part. The front pane and deck guards are **invisible colliders** (SmoothPlastic, Transparency 1); the playfield's
  edge is shown by the solid `Pink` Neon trim frame and a solid Metal guard rail along each deck.
- **Slate:** only the Moon Rock skin. **Foil-like shine** (Disco, Chrome) = SmoothPlastic with Reflectance.

## Lighting and atmosphere (preset `Theme.Lighting.Base`)
ClockTime 14 · Brightness **2.2** (was 2.6; owner 2026-12-11 "slightly too vibrant") · Ambient 110, 110, 135 · OutdoorAmbient 150, 150, 175 · EnvironmentDiffuseScale 0.5 ·
EnvironmentSpecularScale 0.2 · GlobalShadows on · Technology ShadowMap.
Atmosphere: Density 0.22, Offset 0.05, Color 200, 225, 255, Decay 110, 150, 215, Glare 0.15, Haze 0.8. No extra fog
(the Atmosphere softens the hills; the machine must stay crisp from spawn).
ColorCorrection: Saturation **0** (was 0.15), Contrast 0.06, Brightness 0, Tint white. Bloom: Intensity **0.35** (was 0.5),
Size 24, Threshold **1.6** (only Neon blooms, and less of it). SunRays: Intensity 0.03. Sky: built-in default sky, CelestialBodiesShown.
- **Golden Hour event** (`Lighting.GoldenHour`, tween 3 s): ClockTime 17.4, Brightness 1.9, Saturation 0.08, Bloom 0.45, OutdoorAmbient 190, 150,
  120, ColorCorrection Tint 255, 235, 200, Atmosphere Color 255, 210, 160. The event is literally golden light.
- **FEVER** (`Lighting.Fever`, tween 1 s): Saturation 0.22, Tint 255, 230, 245, Bloom Intensity 0.6. Pegs at rest
  shift from `Peg` to `Pink`; the cabinet crown chases pink/gold.

## Shapes and silhouette rules
- Chunky, few, big parts. Minimum visible thickness 1 stud. No detail smaller than 0.5 studs.
- **Low-poly** = flat-shaded primitives: Wedges for slopes and roofs, Blocks, Balls, Cylinders. No meshes.
- Round things are only gameplay (balls, pegs, ring); everything structural is boxy. Players learn "round = play".
- The cabinet reads as one shape from 300 studs: a tall violet box, a pink-trimmed crown, a bright bin row at its feet.

## The giant machine (10 floors, GDD rev 8)
- **Cabinet:** 134 W outer (110 playfield + two 12-wide towers) × **about 263 H** to the top deck, plus the crown (~12)
  × 16 D, front facing the plaza (south). Towers in `Cabinet`, a 3-stud `Pink` Neon trim frame round the playfield, a
  `Backboard` back panel. The **crown** sits on Star Summit: a chunky wedge roof, `TitleSign` "MEGA BALL DROP" (Kit
  NeonSign, Gold text) and 6 chase bulbs (Balls, Neon, cycling Pink/Gold).
- **Two sections, one density:** the bottom board (8 peg rows, Tippy Toes and Treetops enter it), then eight
  24-stud shafts for floors 3-10, each with **3 peg rows at the same density** plus that floor's elements (below).
- **Floor bands (how height reads from the plaza):** every floor has a 1-stud Neon stripe in **its gem colour** across
  both tower fronts at deck height, and a floor sign on each tower face ("4 · CLOUD HOPPER", see Floor signs). From spawn the machine reads as a colour-coded tower: gold at the bottom, rainbow at the top.
- **Pegs:** Cylinders Ø1.6 × **6 long**, axis Z, `Peg` SmoothPlastic, 10 apart, rows 8 apart, on every floor. Hit: Neon `Flash` white for 0.08 s, then tween back over 0.25 s. In a combo of 25+ the flash takes the
  ball's trail colour.
- **Prize Bins:** 11 slots, 10 wide: `BinN` floor slab, Neon `Pink` dividers (6 tall), and a **live value label**
  (`Value` SurfaceGui on the front of each slab, plus a matching tilted label strip on the plinth below the board,
  readable from the plaza): "×2" in FredokaOne 90% height, white with a 3 px `Backboard` stroke. On an upgrade the
  label pops 1.4→1, flashes `Gold` for 0.4 s and a small "▲" rises off it. Landing: the slab pulses Neon for 0.3 s.
- **Gem Rings, one per floor:** the same model as the old Gold Ring: an oval that **faces the camera**, 9 W × ≤ 5 H,
  tube ≤ 0.6, depth 1, in the board plane, CanCollide off. Ring k sits in floor k's section (ring 1 at y 34; shaft rings
  at y = deck − 11, between peg rows). Each ping-pongs at its own speed. At rest: **solid Neon
  (Transparency 0, never less opaque)**, a gem nameplate BillboardGui ("RUBY") under it. Ball passes: the ring flashes white 0.1 s and the ball
  turns Neon `Gold` (threaded ≥ 1 ring) with a Trail in the **last** ring's gem colour. The size upgrade widens rings.
- **Drop line (client):** a 0.3-wide Neon part from the rail point straight down to the bins. White above the first
  ring it crosses; every ring whose span it currently crosses lights (Transparency 0, PointLight in its gem colour) and
  shows a **"×N" tag** (BillboardGui, FredokaOne, gem colour, white stroke) with the running stack count from the top:
  first crossed ×2, second ×3, and so on. Below the first crossed ring the line turns `Gold`. It updates every frame.
- **Jackpot Bin:** a cup with a **7 opening, 9 outer**, walls y 7..11, drifting along the bin row. `Gold` body, white
  Neon rim, a PointLight (Gold, range 14), a bobbing "×1,000" BillboardGui. The crown's "×1,000 JACKPOT" sign blinks.
- **Decks and Drop Rails ×10:** each deck slab is `Cabinet` violet with a Metal track and a Neon front edge in its gem
  colour. Locked decks show the **floor gate** (see Floor signs). 100 studs of rail travel (x −50..50).
- **Hype Meter:** a 60-stud tube on the east tower front at ground level: `Backboard` tube, Neon `Pink`→`Gold` fill.

## The immersive climb (GDD rev 8 §4; owner playtest #2). Client-side, by camera height
**Rule:** everything that changes with height is **client-side** (`Client/Environment`, ui-engineer), so each player
sees their own altitude. Static scenery is world (world-builder). Lighting is **interpolated continuously** between the
keyframes below by the camera's Y (linear, smoothed with a 1.5 s critically-damped follow). No snapping.
| Key Y | Beat (floors) | ClockTime | Bright. | Ambient / OutdoorAmbient | Atmosphere Density / Haze / Color / Decay | CC Tint / Sat. | StarCount |
|------:|------|------:|------:|------|------|------|------:|
| 0 | Plaza, Tippy Toes, Treetops | 14 | 2.6 | 110,110,135 / 150,150,175 | 0.22 / 0.8 / 200,225,255 / 110,150,215 | white / 0.15 | 0 |
| 95 | Rooftop Rush | 14 | 2.6 | same | 0.2 / 0.8 / 195,222,255 / 110,150,215 | white / 0.15 | 0 |
| 125 | Cloud Hopper (inside the layer) | 14 | 2.8 | 130,130,150 / 175,175,195 | 0.32 / 2.0 / 230,238,255 / 160,190,235 | 250,252,255 / 0.05 | 0 |
| 150 | Cloud Nine (above it) | 14.5 | 2.8 | 120,120,145 / 165,165,190 | 0.12 / 0.6 / 175,210,255 / 100,150,230 | white / 0.18 | 0 |
| 167 | Jet Stream | 15 | 2.7 | 110,115,145 / 150,160,190 | 0.08 / 0.4 / 150,190,255 / 90,140,230 | 245,250,255 / 0.18 | 0 |
| 191 | Thin Air (darkening starts) | 16.8 | 2.2 | 95,100,140 / 125,135,180 | 0.05 / 0.2 / 110,140,230 / 60,80,180 | 220,230,255 / 0.10 | 500 |
| 215 | Edge of the Sky | 18.3 | 1.5 | 90,90,150 / 105,105,170 | 0.02 / 0 / 70,70,160 / 40,40,110 | 215,215,255 / 0.10 | 2,500 |
| 239 | Moonwalk | 23.5 | 1.0 | 115,115,165 / 130,130,190 | 0 / 0 / 40,40,90 / 20,20,60 | 225,225,255 / 0.15 | 5,000 |
| 263+ | Star Summit | 23.5 | 1.0 | 125,115,160 / 140,130,185 | 0 / 0 / 40,40,90 / 20,20,60 | 255,240,220 / 0.2, Bloom 0.9 | 5,000 |
**Toned down (owner 2026-12-11), `Theme.SkyKeys` is the source of truth:** every key's Brightness ×0.85 (2.2 / 2.2 / 2.38 /
2.38 / 2.29 / 1.87 / 1.27 / 0.85 / 0.85), Saturation −0.12 (0 / 0 / −0.07 / 0.06 / 0.06 / −0.02 / −0.02 / 0.03 / 0.08) and
Bloom −0.15 (0.35 / 0.35 / 0.35 / 0.35 / 0.4 / 0.45 / 0.55 / 0.65 / 0.75). The table above shows the original values.
**Neon tone-down:** `Pink` 255, 64, 160 → **232, 62, 150** (trim frame, dividers, UI primary); `Peg`/`Glow` 120, 235, 255 →
**110, 215, 235**; Bin ramp ~8% softer (85,140,235 · 70,190,215 · 95,205,120 · 240,210,75 · 240,140,55 · 235,60,95);
`Grass` 105, 185, 115, `GrassDark` 75, 150, 95. Gold and the gem rings stay full strength: they're the value signals and
must still pop. Fall FX: Hot Bloom 0.6, Blazing Saturation +0.22. Arcade readability check: rings, bins and pegs must
still read in hero and spawn renders after the change.
ClockTime interpolates upward only (14 → 23.5), so the sun sets as you climb. Ambient stays high enough at night that
the board, rings and balls read at full colour (they're Neon or bright plastic). Events (Golden Hour, FEVER) layer
their tint/saturation on top and never touch ClockTime above y 150. Sky = built-in default (its own stars and moon).
**Beats, and who builds them** (all anchored, CanCollide/CanQuery/CanTouch off, never between the camera and the board):
| Beat | Floors | Built by | Look | Parts |
|------|--------|----------|------|------:|
| Trees whose tops reach Treetops' rail, 3 circling birds (2 Wedges each, orbit 8 s) | 1-2 | trees: world; birds: client | `Grass`/`GrassDark` low-poly trees (Cylinder + 3 stacked Wedge crowns, 40-70 tall) west and east of the plaza | 40 + 6 |
| Low-poly rooftops and water towers ringing the plaza 120-250 out, below Rooftop Rush; 4 balloons drift up and loop | 3 | roofs: world; balloons: client | Blocks + Wedge roofs in `Hill` blue-slate and `PlazaAlt`; water tower = Cylinder + Wedge cone on 4 posts; balloons = Ball + thin Cylinder string in Bin colours | 70 + 8 |
| **Drifting cloud layer** y 110-140: 24 clusters (3-4 white Blocks/Wedges each) sliding sideways 4 studs/s and wrapping, some passing right past the decks (never inside the playfield x −60..60 in front of the board) | 4-5 | client | `Cloud` white SmoothPlastic, solid (no transparency). From Cloud Nine you look down onto them | 90 |
| Wind streaks (thin white Neon Blocks 12 × 0.2 sweeping past, 1 per 2 s), a toy jet (5 Blocks/Wedges, white with a Pink stripe) crossing every ~40 s with a white contrail Trail, 2 flags snapping on the tower | 5-6 | client (flags: world, animated by client) | as described | 15 |
| Horizon curve: a huge `Hill`-blue Cylinder rim 2,000 wide, 600 below the plaza, visible only from y > 180 (client toggles it) | 7-8 | client | gives "the Earth below" | 1 |
| Stars: 80 Neon Balls (Ø1-2.5, white / `Peg` / pale gold) on a dome 300-600 out, faded in by Y (Transparency 1 → 0 from y 200 to 240) | 8-10 | client | twinkle = random colour dips | 80 |
| **The Moon**: Ball Ø70 `Moon` + 5 crater Balls `MoonShade`, 380 north-east at y 300; planets: 2 (Ball + flat ring Cylinder, `Violet`/`Pink`); shooting star every ~12 s (white Neon Block + Trail) | 9-10 | client (shown from y 200) | solid parts | 15 |
| Crown arch over Star Summit and the golden **TOP beacon** (a vertical Neon Gold Cylinder 4 × 60 + Ball cap, slow pulse) | 10 | world (pulse: client) | `Cabinet` arch Blocks, `Gold` Neon | 12 |
Client environment total ≤ 230 parts, pooled and created once.

## The 10 gems (`Theme.Gems[k]`, floor k; GDD rev 8 names)
**All rings are SOLID: Transparency 0 always** (semi-transparent parts behind the front pane don't render in Roblox;
that was the "rings disappeared" bug). Variation comes from colour, never transparency.
| k | Floor | Gem | Ring colour | Material / extra |
|---|-------|-----|-------------|------------------|
| 1 | Tippy Toes | Golden | 255, 200, 40 | Neon |
| 2 | Treetops | Emerald | 40, 220, 110 | Neon |
| 3 | Rooftop Rush | Ruby | 240, 30, 70 | Neon |
| 4 | Cloud Hopper | Obsidian | 30, 20, 45 body + 255, 70, 200 inner edge | SmoothPlastic body, Neon inner rim |
| 5 | Cloud Nine | Diamond | 215, 250, 255 | Neon + white Sparkles |
| 6 | Jet Stream | Sapphire | 40, 110, 255 | Neon |
| 7 | Thin Air | Amethyst | 170, 80, 255 | Neon |
| 8 | Edge of the Sky | Moonstone | 200, 210, 255 | Neon, slow colour pulse to 150, 160, 230 (2 s) |
| 9 | Moonwalk | Stardust | 25, 20, 50 body + 150, 240, 255 inner edge | SmoothPlastic body, Neon cyan inner rim, white/cyan Sparkles |
| 10 | Star Summit | Rainbow | full hue cycle (3 s) | Neon, segments offset in hue |
Lane indicators on the decks (owner likes them) stay as built.

## Floor signs (`buildFloorBand(k)`)
Each floor: a 1-stud Neon stripe in its gem colour across both tower fronts at deck height, and a sign on each tower
face (14 × 4, `Backboard`, gem-colour Neon frame) reading **"1 · TIPPY TOES"** … **"10 · STAR SUMMIT"** in FredokaOne
white with a 3 px `Backboard` stroke and the floor multiplier "×5" in Gold underneath. Signs are solid and face south.
**Floor gate** (locked decks): a solid frame of 3 Neon `Gold` bars across the deck entry with a SurfaceGui
"TREETOPS · 1K TICKETS" (name white, price Gold) and an UNLOCK prompt. Unlock: the bars burst into 12 Gold cubes that
fly outward and fade (client), the sign switches to the gem colour, and the screen banner plays.

## Board elements (GDD rev 8 §8). Same peg density on every floor
- **Density look:** every floor's shaft has 3 rows at the same 10 × 8 grid as the bottom board (offset rows), so the
  whole tower is one continuous field of cyan dots. Elements replace slots; they're bolder, bigger and colour-coded so a
  glance tells you which floor you're on. Each shaft's top edge has its gem-colour stripe across the back panel (solid
  Neon, 0.6 tall) so the floors read as bands. All elements are solid (no transparency), Ø ≤ 5 so clearances hold.
| Element | Floor | Build (parts) | Colour / material | Hit feedback (client) |
|---------|------:|---------------|-------------------|-----------------------|
| Peg | 1 | Cylinder Ø1.6 × 6 | `Peg` cyan SmoothPlastic | white Neon flash 0.08 s |
| **Bumper** | 3 | Cylinder Ø4 × 6 (red) + Cylinder Ø4.8 × 0.8 white Neon ring at the front face + Ø1.6 white cap | 240, 50, 60 SmoothPlastic | scale pop 1.15 (0.1 s), body flashes Neon, "+3" |
| **Spinner** | 4 | Block bar 6 × 1 × 1 on a Ball pin Ø1.4, white Neon tip Blocks (2) | bar 250, 220, 60 yellow; pin `Backboard` | rotates 180°/s (client CFrame); tips flash |
| **Bounce Pad** | 5 | Wedge 4 × 2 × 4 tilted 30° + 2 thin Metal Cylinders (spring) + Neon top strip | 90, 230, 120 green, strip 180, 255, 190 | squash 0.7 → 1 (0.15 s), strip flashes |
| **Gold Peg** | 6 | Cylinder Ø2 × 6 + Sparkles (built-in) | `Gold` Neon | coin burst (4 gold squares), "+5" in Gold |
| **Splitter** | 7 | Block 3 × 3 × 6 rotated 45° (a diamond) + white Neon Y-fork glyph (2 thin Blocks) on its face | 60, 160, 255 Neon | splits: 2 white puffs, "SPLIT!" pop |
| **Portal** | 8 | entry: 12-Block Neon oval Ø5 + `Backboard` disc; exit: same | entry 255, 140, 40 orange; exit 60, 160, 255 blue | disc swirls (client rotation), a white flash at both on use |
| **Comet Peg** | 9 | 4-point star: 2 crossed Blocks 3 × 0.8 × 6 rotated 45° + centre Ball | 255, 255, 235 Neon + cyan particle tail rising (Rate 6) | the ball gets a cyan streak, "×1.5" pop |
| **Vortex** | 10 | Cylinder disc Ø7 × 0.6 facing camera + 3 curved arm Blocks + centre Ball | disc 70, 20, 120; arms 170, 70, 255 Neon; centre white Neon | arms spin 270°/s; captured ball spirals in, "+10" |
Colour rule: elements use hues the gems don't (red-white, yellow, green, gold, mid-blue, orange/blue pair, white,
purple-black) and each also has a unique **shape**, so they're readable even when the colour matches a nearby ring.

## Fall visual effects (client only; stages follow the pitch's fall)
| Stage | Trigger | Vignette (ImageLabel-free: 4 edge Frames with UIGradient) | Screen / world |
|-------|---------|------------------------------------|----------------|
| Pour | DROP held | `Peg` cyan, 0.85 transparent | FOV 70→78 pull-back; balls get the trail colour |
| Fall | combo 1-24 | cyan 0.8 | peg flash white + 4-spark burst (default sparkle, trail colour→white, 0.25 s) |
| Hot | combo 25-49 | `Pink` 0.7, pulses per ladder step | flashes take the trail colour; Bloom 0.5→0.8; shake 0.15 |
| Blazing | combo 50+ | `Gold` 0.6, pulses | Saturation +0.2; spark bursts 6; shake 0.3 |
| Ring pass | a ball threads ring k | — | 0.1 s edge flash in that gem's colour (0.8 transparent), pop "RUBY ×3" near the ring, combo ladder +1 step |
| Last rows | lowest ball in last 3 rows | tightens 0.5 | 0.4 s dolly in, Contrast +0.1 |
| Bin reveal | each landing | none | a 0.12 s edge flash in that bin's `BinN` colour (0.75 transparent) |
| Total slam | last ball lands | clears | 0.15 s `Flash` white→`Gold` full-screen flash at 0.6, shake 0.5, ticket burst |
| Jackpot | gold ball in Jackpot Bin | `Gold` 0.4 | **freeze 0.6 s**: Saturation −0.7 (world goes grey) with a Gold Highlight on the gold ball, then a full white flash (0 → 1 over 0.25 s), "JACKPOT ×1,000", confetti and a ticket fountain from the crown (server-wide) |
Combo ladder colours follow the same ramp: ×10 cyan, ×25 pink, ×50 gold, ×100 white-gold with stroke glow.
Particles: one pooled emitter set per client (move it, then `:Emit(n)`), never one emitter per peg. Ticket burst and
fountain: `Gold` and `MegaBall` squares, Squash 0.5, spin. Confetti: Bin1-Bin6 colours. Cap: 300 live particles.
Other players' storms get the peg flash only (no screen effects, no sparks) so your own fall always reads loudest.

## The Mega Ball and the carry stack
- **Scale:** the base Mega Ball is **5 studs** across: about the height of a default R15 avatar, so it reads as GIANT
  in every clip. It's held overhead with both arms raised (pose: upper arms up, hands touching the ball's lower
  sides); the ball's bottom sits 0.3 studs above the head.
- **Stack (Strength):** each extra ball sits on the one below at **0.9× the size** (5, 4.5, 4.05, 3.65, 3.3, 2.95):
  a wobbling cone-shaped totem up to 6 visible balls, about 23 studs tall. The wobble is a client-side sway
  (±6° at the top, 1.2 s period), bigger the taller the stack.
- **Beyond 6:** the top ball wears a BillboardGui badge "×N" (FredokaOne, Gold, white stroke) and the arms and balls get
  a soft PointLight in the trail colour that grows with N (Brightness 0.5 + 0.1 per 10 balls, max 2).
- **Supersize tiers:** the carried ball grows 0.4 studs per level (cap 7 studs) and changes colour tier:
  0 `MegaBall` white → 1 `Bin3` green → 2 `Bin2` teal → 3 `Bin1` blue → 4 violet 170, 90, 255 → 5+ `Gold` with a Neon band.
- **Dropped balls** are always 5 studs (physics stay fixed) and wear the player's **skin and trail**, visible to everyone.

## Ball skins and trails (GDD §11; client builds them on the pooled ball parts, everyone sees them)
- **Parts:** the base Ball + at most 2 welded extra parts (bands/craters), all solid. LOD: other players' balls further
  than 150 studs from the camera show the base Ball only. Particles: own balls full rate, others' at half rate.
- Skins colour the carried stack too. Gold (ring-threaded) balls turn Neon `Gold` but keep their skin's extra parts and
  trail; the gold sparkle goes on top.
| Skin | Base Ball | Extra parts / particles |
|------|-----------|-------------------------|
| Classic Red | 230, 40, 50 SmoothPlastic, Reflectance 0.1 | — |
| Sky Blue | 130, 200, 255 SmoothPlastic | — |
| Beach Ball | 250, 250, 255 SmoothPlastic | 2 Cylinder bands (Ø × 1.01, 1 thick) crossing at 90°: red 230, 40, 50 and blue 40, 110, 255 |
| Lime Glow | 120, 255, 80 Neon | — |
| Watermelon | 60, 170, 70 SmoothPlastic | 1 equator band 255, 90, 120 Neon |
| Lava | 255, 110, 30 Neon | 2 diagonal "crack" bands 60, 20, 10; ember emitter (orange, Rate 6, Lifetime 0.4, rises) |
| Disco | 210, 210, 230 SmoothPlastic, Reflectance 0.5 | sparkle emitter (white, Rate 8, Lifetime 0.3) |
| Galaxy | 90, 30, 160 Neon | star emitter LockedToPart (white tiny, Rate 8, Lifetime 0.5, Speed 0) |
| Chrome | 200, 205, 215 SmoothPlastic, Reflectance 0.7 | — |
| Neon Prism | Neon, client tween 90, 230, 255 ↔ 255, 60, 200 (2 s) | — |
| Moon Rock | 150, 150, 160 **Slate** | 2 crater Balls (Ø 1.6, 110, 110, 120) half-sunk |
| Black Hole | 10, 8, 15 SmoothPlastic | 1 equator band 170, 70, 255 Neon + PointLight 170, 70, 255 (Range 6, own balls only) |
| **Sunburst** (Starter Bundle only, rev 10) | 255, 165, 35 **Neon**, slow pulse 255,150,30 ↔ 255,200,60 (2.5 s) | 1 equator band 255, 225, 110 Neon; sun-ray spark emitter (255, 215, 60, Rate 10, Lifetime 0.3); PointLight (own balls only) |
Trails (a Trail between 2 attachments ±1.2 on the ball; Lifetime 0.35, Width 1.5 → 0, LightEmission 0.6; others' trails
at 50% opacity; they only render because there is no Glass in front, see Materials):
| Trail | Look |
|-------|------|
| Sparkle | emitter only: white sparkles, Rate 20, Lifetime 0.35, Size 0.6 → 0 |
| Cloud Puff | emitter: white soft puffs, Size 1.2 → 2.2, Transparency 0.2 → 1, Rate 12, Lifetime 0.5, Speed 0 |
| Comet | Trail 90, 170, 255 → white, fading |
| Rainbow | Trail with a 7-stop hue ColorSequence |
| Lightning | Trail 255, 230, 60, LightEmission 1; client jitters one attachment ±0.6 every 0.05 s (zig-zag) |
| Starfall | emitter: white and pale-gold stars, Rate 25, Lifetime 0.5, Acceleration (0, −10, 0), spin |
| Rocket Flame | Trail 255, 140, 30 → 60, 120, 255, Width 2 → 0, LightEmission 1 + ember emitter (Rate 8) |
Shop cards show a rotating 3D preview of the skin (ViewportFrame), or the trail behind a moving ball.

## UI look (chunky arcade, mobile first)
- Fonts: `Enum.Font.FredokaOne` for every number and title; `Enum.Font.GothamBold` for small body text.
- Panels `Backboard` at 0.08 transparency, UICorner 14 px, UIStroke 3 px `Cabinet`; buttons `Pink` (primary), `Gold`
  (buy/value), `Peg` (secondary), UIStroke 3 px white at 0.4, text white with a 2 px `Backboard` stroke.
- Sizes: touch buttons ≥ 56 px tall (never under 44); the **DROP** button is a 132 px circle bottom-right, `Pink` with a
  `Gold` ring that fills while held. Text: Slam 110, Tally 64, Big 40, Body 24, Small 18 (scale with UITextSizeConstraint).
- HUD: Tickets top-centre (gold ticket shape: a Gold frame with notched ends via two small circles); Hype Meter as a
  thin bar under it; event countdown top-right. During the fall: the tally centre-top, the combo ladder on the left edge.
- Numbers always abbreviated (1.2K, 3.4M) and pop-scale 1.25→1 on change.
- **Stat colours** (bars, level-up pops, station glow): Strength `Pink`, Speed `Stairs` orange. (Jump is removed.)
- **Floor-unlock banner (screen):** a full-width ribbon across the top third in the floor's gem colour, 0.15 s slide-in,
  "FLOOR 4 UNLOCKED" (Big) over "CLOUD HOPPER" (Slam), a white edge flash, holds 2.5 s. The world sign lights at once.
- **Abilities tab** in the shop: `Violet` header and cards; each card has a big glyph frame, the price in a Gold ticket
  pill, and an active-time ring that drains on the HUD ability button (56 px circles stacked above DROP). The final
  ability card gets a Rainbow (hue-cycling) stroke so its "millions" price reads as the ultimate goal.
- **Passes / Ticket packs panel (owner-managed; ids 0 show "Soon"):** a Shop tab "PASSES" with a `Gold` header; each card shows its 512 icon
  (`ImageIds`, falling back to a coloured tile with the label text until moderation), the Robux price in a green
  `Good` pill with the Robux text glyph, and an "OWNED ✓" `Mint` ribbon once bought. Tools also get a HUD toggle button (56 px).
- **Teleport to the Pile:** a 0.15 s `Backboard` fade out/in and a white ring burst on arrival at the Pile.

## Height map HUD (ui-engineer; GDD §9)
- A slim bar on the **right edge**, vertically centred, 60% of screen height (desktop 52%), 72 px wide, never over DROP
  or the ability buttons (it sits above them on mobile).
- Track: `Backboard` panel at 0.1, UICorner 14, UIStroke 3 `Cabinet`, with a **sky gradient** inside (UIGradient
  bottom → top: 120, 190, 255 → 110, 140, 230 at 70% → 20, 18, 50 at 92% → 8, 6, 20), mirroring the climb.
- 10 ticks: a 16 × 4 bar in the gem colour plus the short name (Small 14, white, stroke) on the left of the track.
  Locked: the tick is grey 90, 90, 120 with a small lock glyph and the cost in Gold ("1K"). The next affordable floor's
  tick pulses Gold. Your highest owned floor has a white outline. Each tick has a 44 px tap target → tooltip.
- **YOU:** a 24 px circle in your skin colour, 3 px white stroke, a "YOU" tag (Small, Gold) to its left; it eases to
  your height (0.2 s). **Others:** 12 px dots in their skin colour with initials (11 px), up to 24; dots on a deck snap
  to that tick. The top has a Gold crown glyph and "TOP".

## Goals board: Quests and Milestones (ui-engineer panel; world-builder plaza board; GDD §13)
- **HUD GOALS button:** 56 px, `Gold` with a ticket glyph and "GOALS"; a 26 px `Pink` badge with the claimable count.
- **Panel:** modal 88% × 86% (mobile) / 760 × 560 (desktop), `Backboard` 0.04, UICorner 18, UIStroke 4 `Gold`.
  Header "GOALS" (Big, Gold). Tabs **DAILY** / **MILESTONES**: active tab `Pink` with white text, inactive `Cabinet`.
  A × close button 56 px top-right.
- **Streak strip** (Daily tab top): 7 chips 64 × 72: claimed `Mint` with ✓, today `Gold` pulsing, future `Cabinet`
  dim with the reward in Small text.
- **Rows** (72 px tall, 8 px gap, `Cabinet` 0.2 background, UICorner 12): a 48 px category icon tile on the left in
  its colour (drops `Peg`, pegs cyan, rings `Gold`, jackpots `Pink`, floors gem colour, Strength `Pink`, Speed
  orange, Supersize `Violet`); title (Body, white) and what-to-do (Small, TextDim); a progress bar (12 px, `Backboard`
  track, fill in the category colour, "37 / 50" right-aligned); a reward pill on the right (`Gold` ticket pill with the
  amount). Done: the row border turns `Mint` and a **CLAIM** button (`Mint`, 56 px, pulsing) replaces the pill;
  claim = coin burst + the number flying to Tickets. Claimed rows grey out and slide to the bottom.
- **Plaza GOALS board** (world-builder, `buildGoalsBoard`): a 30 × 18 billboard on 2 `Cabinet` posts on the west plaza
  facing spawn, `Backboard` face with a SurfaceGui showing the same rows (read-only, top 6), a NeonSign "GOALS" in Gold
  on top, and a prompt "Open GOALS".
- **Tooltip card** (every (i), ability, event, floor tick, element): `Backboard` 0.04, UICorner 14, a 6 px top bar
  in the item's colour, name (Big), 1-2 lines (Body), a numbers row (Small, Gold: cost, duration, cooldown), a 44 px ×.
  It **stays** until tapped elsewhere or ×. Max width 360 px; it points at its source with a small triangle.

## Thumbnail concept
Low camera from the plaza, looking up: a player bottom-left holding a 3-ball totem overhead, the giant violet tower
rising out of frame through its rainbow floor stripes, a storm of coloured balls threading two lit gem rings (gold and
emerald "×2", "×3" tags), and one Neon gold ball dropping into the glowing Jackpot Bin. Big "MEGA BALL DROP" top-left,
"×1,000!" in Gold over the bin. The sky shades from blue (bottom) to a starry top-right corner with the Moon: the 10 floors in one picture.

## Model list (for the world-builder; **core** = the existing M1 builds, kept; **4B** = new for the full game)
| Model | Function name | Size (studs) | Description | Parts budget |
|-------|---------------|--------------|-------------|--------------|
| **core** Cabinet (grown) | `buildCabinet` | 134 W × ~275 H (crown incl.) × 16 D | towers in ~4 stacked Blocks each, back panel per section, Neon trim frame, plinth, Wedge crown roof, 6 chase bulbs; front pane = invisible collider (no Glass) | 60 |
| **core** Peg field | `buildPegs` | 110 × board + shafts | 8-row bottom board + 3 rows per shaft (×8) at the same density, 1 Cylinder per peg; element slots left for `buildElement` | ~330 |
| **core** Prize Bins + live labels | `buildBins` | 11 × (10 × 6 × 6) | floor Block + Neon divider + `Value` SurfaceGui; plinth label strip (1 Block, 11 labels) | 40 |
| **core** Jackpot Bin | `buildJackpotBin` | 9 outer (7 opening) × 4 × 6 | Gold cup + white Neon rim + light + billboard | 10 |
| **core** Gem Ring ×10 | `buildGemRing(k)` (was `buildGoldRing`) | 9 W × 5 H, tube 0.6 | 12 Neon Blocks oval in `Theme.Gems[k]`; Obsidian and Stardust add a 12-Block inner Neon rim; nameplate billboard | 13 (Obsidian, Stardust 25) → 154 |
| **core** Decks + Drop Rails ×10 | `buildDropRail(deck)` | 110 × 2 × 8 each | violet slab, Metal track ×2, gem-colour Neon front edge, 2 Pink end stops | 6 each → 60 |
| **core** Stairs ×2 (mirrored) | `buildStairs(side)` | 20 W (two 10-wide lanes), west x −87..−67 and east x 67..87, to ~263 | see "Stair form" below: the straight Low run, then one stacked two-flight module per floor; orange Block treads, `StairsLanding` landings, one Metal rail per flight | 240 each → 480 |
| **core** Ball Pile | `buildBallPile` | 16 Ø × 6 | Orange Cylinder ring + Metal rim + 8 white Balls | 12 |
| **core** Mega Ball / stack | `buildMegaBall(tier)`, `buildCarryStack(n, tier)` | 5 Ø | client-only, see above | 2 / 13 |
| **core** Plaza | Kit `Lobby.Build` | 160 × 120 | **Reuse Kit.World.Lobby** (Collection/Podium/EntryPad off) | Kit (~200) |
| **4B** Floor stripes + signs | `buildFloorBand(k)` | 134 × 1 + 2 signs 14 × 4 | Neon gem stripe across both towers, 2 `Backboard` sign Blocks with SurfaceGui | 3 each → 30 |
| **4B** Floor gate + sign | `buildFloorGate(k)` | 14 × 6 at each deck entry (both stair sides) | 3 Neon Gold bars + `Backboard` sign Block with SurfaceGui "NAME · COST", UNLOCK prompt; client bursts it on unlock | 5 each ×2 sides → 100 |
| **4B** Treadmill (Speed) | `buildTreadmill` | 6 × 3 × 10 | `Backboard` deck, orange rails, Neon speed strip, `TrainPrompt` | 8 ×4 → 32 |
| **4B** Gym station (Strength) | `buildGymStation` | 8 × 6 × 5 | bench Blocks, Metal Cylinder bar, 2 Pink Ball weights, `TrainPrompt` | 10 ×4 → 40 |
| **4B** Abilities stand | `buildAbilityStand` | 14 × 9 × 8 | Kit `ShopStand` shape in `Violet`: counter, awning Wedges, 5 pedestal Cylinders each with a gem-coloured Ball, NeonSign "ABILITIES" | 18 |
| **4B** Upgrade booth / Shop | Kit stands | Kit | **Reuse** (Gold / Pink) | Kit |
| **4B** Hype Meter | `buildHypeMeter` | 4 × 60 × 4 | `Backboard` tube, Neon fill, label | 6 |
| **4B** Climb environment | `Client/Environment` (ui-engineer) | see "The immersive climb" | drifting clouds, birds, balloons, wind, jet, horizon, stars, moon, planets, shooting stars; client, pooled | ≤ 230 (client) |
| **4B** Crown halo | `buildHalo` | 40 Ø | 16 Neon Gold Blocks | 16 |
| **4B** Crown arch + TOP beacon | `buildSummit` (world) | 40 W arch, beacon 4 × 60 | `Cabinet` arch Blocks over Star Summit, Neon Gold beacon Cylinder + Ball cap (pulse: client) | 12 |
| **4B** Rooftops ring | `buildRooftops(seed)` (world) | 120-250 out | 12 low-poly buildings + 4 water towers in `Hill`/`PlazaAlt`, under Rooftop Rush | 70 |
| **4B** Board elements | `buildElement(kind, slot)` | ≤ 5 Ø, 6 deep | Bumper, Spinner, Bounce Pad, Gold Peg, Splitter, Portal pair, Comet Peg, Vortex (see Board elements) | 2-14 each, ~150 total |
| **4B** Goals board | `buildGoalsBoard` (world) | 30 × 18 on 2 posts | `Backboard` face + SurfaceGui rows, NeonSign "GOALS", prompt | 8 |
| Ticket fountain | `buildTicketFountain` | on the crown | 1 part + emitters | 2 |
| Scenery | `buildTree`, `buildHill`, `buildCloud`, `buildLamp` | as before | trees ×20 (tall ones reach Treetops), hills ×6, low clouds ×6, lamps ×10 | 80 + 36 + 24 + 30 |
| **4B** Slide (restored, owner note 2026-12-09) | `buildSlide` | 12 W trough, top deck → ground, ends by the Pile | east side, **outside** the east stairs' lanes (x 89..101) so it never crosses a flight: straight Pink Block chute segments with low Wedge lips, a short level entry spur at every deck's east end, and the ground run-out to an orange catch pad ~12 studs from the Pile. Same "no crossing" render check as the stairs | ~120 |
| (owner-managed) Robux pass stand | `buildPassStand` (world-builder) | 16 × 10 × 8 | lobby, beside the Shop: `Cabinet` counter, `Gold` Neon top trim, Wedge awning in alternating `Pink`/`Gold`, 3 display pedestals (Speed Coil, Jump Coil, a mini carpet built by the same builders at 0.5 scale) and a NeonSign "PASSES" with a Gold ticket glyph. Prompt `KitAction = "Passes"` opens the ui-engineer's pass panel | 30 |
| (owner-managed) Speed Coil (held tool) | `buildSpeedCoil` (world-builder model, tool wiring by the gameplay-engineer) | 1.2 × 2.6 × 1.2 | Handle: `Cabinet` Cylinder grip; the coil = 6 stacked thin Neon Cylinder rings (Ø1.2 × 0.18) in `Stairs` orange with 0.25 gaps, a `Gold` Ball cap. Equipped: orange Trail on the feet. Iconic silhouette = the stacked rings | 9 |
| (owner-managed) Jump Coil, a plain higher jump | `buildJumpCoil` | 1.2 × 2.6 × 1.2 | the same model in `Mint` with a `Flash` white Ball cap; on jump a Mint ring puff (one emitter burst) | 9 |
| (owner-managed) Flying Carpet (rideable) | `buildCarpet` (world-builder model, ride logic by the gameplay-engineer) | 6 W × 0.4 × 9 L | low-poly: a `Pink` Block body, a `Violet` inner Block, a `Gold` centre Block, a 0.3-stud `Gold` Neon trim edge (4 Blocks), 4 Gold Ball tassels on the corners, a gentle bob (±0.3, 1.5 s) and a short white sparkle Trail at the back | 14 |
| Product icons (ui-engineer shows them) | `store/products/<id>.png` | 512 × 512 | passes `pass_x2tickets`, `pass_x2balls`, `pass_speedcoil`, `pass_jumpcoil`, `pass_carpet`, `pass_autopour`, `pass_vip`; products `dp_handful`, `dp_bucket`, `dp_crate`, `dp_vault`, `dp_serverfever` (GDD rev 7 §16): one style (dark `Backboard` tile, sunburst in the item colour, thick colour frame, white-stroke caps) | — |

### Stair form (owner note: "broken up" above the first floor; render `reviews/renders/stairs.png`)
One continuous, readable form, identical and mirrored on both sides (east = west with x negated):
- **Floor 1 stays as it is:** the single straight run from the plaza to the Tippy Toes deck, in the **outer lane**, running
  north toward the machine. It's the owner's favourite: never change its angle or width.
- **Above Low, one module per floor gap, stacked:** flight A rises half the gap in the **inner lane** (x −77..−67), running
  south from the deck landing to a **turn landing**; flight B rises the other half in the **outer lane** (x −87..−77),
  running north to the next **deck landing**. Every module has the same footprint, so floor k+1's flights sit directly
  above floor k's, ≥ 12 studs higher. Flights never cross, never overlap a landing, and never change direction mid-flight.
- Same tread everywhere: 1.5 rise × 3 run, 10 wide. A flight's step count = its rise / 1.5 (round; the top step absorbs
  the remainder). No winders, no spirals, no diagonal flights.
- **Deck landing** (20 W × 12 D, at deck height, against the tower, a 7-stud bridge to the deck end at x ±60): colour
  `StairsLanding`, a 1-stud Neon edge in the floor's gem colour, the floor-unlock banner on its tower side. **Turn
  landing** (20 W × 10 D at the south end of the module): plain `StairsLanding`.
- Supports: one violet `Cabinet` post under each turn landing's outer corners only, nothing under the flights.
- Side view (from the west) reads as one clean zig-zag ribbon climbing the tower, with a wide, flat step-off at every floor.
- **Render check (world-builder, then the art-director):** after each build, render
  `--shot stairsW:-260,140,-40:-77,140,-40:1600x900` (side) and `--shot stairsSW:-200,60,60:-77,100,-50:1600x900`
  (3/4 from the plaza). Pass = every flight one unbroken diagonal, no two flights overlapping except where they meet a
  landing, every deck landing level with its deck, and the east side matches (mirror the shots).

**Part budget (static world, rev 8):** about **2,100**: machine and pegs ~600 (pegs ~330, elements ~150), stairs 480,
rings/decks/bands/gates ~350, plaza Kit ~200, stations, stands and goals board ~110, slide ~120, rooftops, summit and
scenery ~250. Jump pads are removed; stars, moon and clouds are client-side (≤ 230 client parts). That leaves > 4,000 under the 6,000 cap.
Dynamic parts are **client-only and pooled**: rendered falling balls capped at 300 per client (the rest are skipped
visually, never in payout), carry stacks ≤ 7 parts per player. Only the stairs are big; if a cut is ever needed, merge each
flight's treads into one Wedge ramp + 3 stripe Blocks (≈ 120 per side).
**Reuse:** Kit `World.Lobby`, `NeonSign`, `Util`; from 001 `World/Sky.luau`, `UI/LightingFx.luau` (now the height-band
tweener), `Models/Scenery`.

## Plaza purchase signs (GDD rev 10 §18.5). World-builder builds; existing UI is not restyled
Rule: every purchase opens **only from a ProximityPrompt tap** (never by walking past). Same arcade kit: `Cabinet`
bodies, `Backboard` sign faces with SurfaceGuis (FredokaOne, white with a `Backboard` stroke), one Neon frame each,
the Robux price in a green `Theme.Offers.Robux` pill (same as the STORE panel). Colours in `Theme.Offers`.
| Piece | Function name | Size (studs) | Look | Parts |
|-------|---------------|--------------|------|------:|
| Pass signs | `buildPassSign(passKey)` | 6 W × 8 H on a post | a `Backboard` board on a `Cabinet` post, Neon frame in the pass accent (`Offers.PassAccent`); a SurfaceGui with the pass icon art (falls back to a coloured glyph tile), the name, one-line perk and the price pill; a 3D model on a small pedestal in front (coil, carpet, gold ball) slowly turning; prompt "Buy". Owned → a `Mint` "OWNED ✓" ribbon, prompt hidden | 8 |
| Ticket Booth | `buildTicketBooth` | 16 W × 11 H × 8 D | beside the Upgrade Booth: `Cabinet` counter, Wedge awning in Gold/cream stripes, Gold Neon roof trim, a 4-slot menu board (Handful, Bucket, Crate, Vault) with live amounts and price pills; the Daily Deal slot carries a tilted `Pink` "DEAL +50%" ribbon that pulses (1.2 s) and a countdown; a pile of 3 gold ticket Blocks on the counter | 22 |
| Daily Deal board | `buildDealBoard` | 10 W × 6 H, on the booth's side | `Backboard` face, `Pink` Neon frame, "DAILY DEAL" header, today's pack icon, "+50%" in Gold, "Ends in 05:12:33", prompt "Get deal" | 6 |
| Starter kiosk | `buildStarterKiosk` | 5 W × 9 H | near spawn, visible only during the 24 h window: a round `Cabinet` Cylinder plinth, a 3-Ball Sunburst ball on top (orange Neon + band) with 6 Gold ray Wedges around it, a sign "STARTER BUNDLE · EARLY BIRD" with the live "Ends in" timer and price pill; prompt "Open". Bought/expired → removed | 14 |
| Carpet sign | `buildCarpetSign` | 7 W × 5 H at the stair foot | a `Pink` framed board "SKIP THE STAIRS!" with a hovering half-scale carpet model bobbing above it; prompt "Buy Flying Carpet" | 18 |
| VIP rope | `buildVipRope` | 10 W | 3 Gold Cylinder posts with Ball caps and 2 `VipRope` red rope Blocks around a small gold-carpet patch by the Booth, a Gold Neon "VIP" sign | 10 |
Total ≈ 6 pass signs × 8 + 22 + 6 + 14 + 18 + 10 ≈ **120 parts**. Placement: Pass signs in a short row beside the
existing Pass Stand (east plaza), never in the spawn → machine sightline; the booth and Deal board by the Upgrade Booth;
the kiosk 12 studs east of spawn facing it. Neon is limited to the frames (toned-down palette), so the signs invite
without out-glowing the machine.

## Plaza surround (owner 2026-12-11: "a little bit better, still simple, but more filled in")
Same low-poly kit (Blocks, Wedges, Balls, Cylinders), muted pastels from `Theme.Surround`, Neon only on a few shop signs.
**No plain boxes:** every building has a roof (2 Wedges), inset windows with a light frame, a door, a base trim strip, and
shops add a striped awning and a sign. Nothing tall may enter the spawn → machine sightline (x −70..70 in front of the board).
| Model | Function name | Size (studs) | Description | Parts | Count | Total |
|-------|---------------|--------------|-------------|------:|------:|------:|
| Plaza shop | `buildShop(seed, kind)` | 14 W × 10 H × 12 D | `Surround.Walls` body, Wedge roof pair in `Roofs`, 2 windows (`Window` Block + `WindowFrame` strip), `Door`, base trim, a 4-Wedge striped awning (`Awnings` pair), a sign Block with SurfaceGui ("SNACKS", "TOYS", "PRIZES", "ICE CREAM", "ARCADE", "BALLOONS") and 1 small Neon sign edge | 20 | 10 | 200 |
| Townhouse | `buildHouse(seed)` | 10 W × 16 H × 10 D | 2 storeys: body, Wedge roof pair, chimney, 4 windows with frames, door, step, trim | 14 | 12 | 168 |
| Tree (round) | `buildTree(seed)` | 8 × 12-20 | existing builder; varied heights | 4 | +30 | 120 |
| Pine | `buildPine(seed)` | 6 × 14 | Cylinder trunk + 3 stacked shrinking Blocks rotated 45° in `Pine` | 4 | 20 | 80 |
| Bush | `buildBush(seed)` | 3-5 | 2-3 Balls in `Bush` greens | 3 | 40 | 120 |
| Hedge + fence ring | `buildHedgeRing` | ring at the plaza edge, 2.5 H | hedge Block segments in `Hedge`, a white picket cap strip, 3 gaps (spawn south, gym west, shops east) with a 5-part arch each | — | 1 | 70 |
| Paths | `buildPaths` | 6 W | `Path` strips with `Curb` edges: spawn → Pile, spawn → shops row, spawn → GOALS/gym, a ring path inside the hedge | — | 1 | 40 |
| Park bench | `buildBench` | 5 × 2.5 × 2 | `Bench` wood seat + back slats (2), `BenchFrame` legs (2) | 5 | 16 | 80 |
| Lamp post | `buildLamp` | 2 × 14 | existing (Cylinder + Neon Ball, now `Glow` 110, 215, 235) along every path | 3 | +24 | 72 |
| Flower bed | `buildFlowerBed(seed)` | 8 × 1 × 4 | `Soil` Block, `Trim` border, 6 flower Balls in `Flowers` | 9 | 12 | 108 |
| Fountain | `buildFountain` | 14 Ø | 2 tiered stone Cylinders, a column, `FountainWater` disc and a top Ball (solid; no transparency) south of spawn | 8 | 1 | 8 |
| Picnic table | `buildPicnic` | 6 × 3 × 6 | table top, 2 benches, 2 legs | 5 | 6 | 30 |
| Snack / balloon cart | `buildCart(kind)` | 4 × 6 × 3 | box, 2 wheels (Cylinders), striped umbrella (Cylinder + Ball) or 3 balloons | 8 | 3 | 24 |
| Trash bin | `buildBin` | 1.5 × 3 | Cylinder + lid | 2 | 10 | 20 |
| City skyline | `buildSkyline(seed)` | 300-500 out, 30-90 H | tall Blocks in `City` blues with 2 `CityWindows` window bands each, behind the hills (north-west, north-east, south) | 3 | 30 | 90 |
| More hills | `buildHill` | 60-200 | existing | 6 | +6 | 36 |
**New parts ≈ 1,270 → world ≈ 3,400** (under the ~3,600 ceiling and far under 6,000).
**Placement:** a ring of 10 shops facing the plaza along the south and east edges (outside the Kit lobby floor, 10-14 apart,
alternating wall colours); townhouses in a second ring 150-220 out between tree clusters; benches, lamps and flower beds
along the paths; bushes at the hedge and around buildings; the skyline and hills beyond. Run a `spawnWide` and `hero`
render after building: the machine must still be the brightest, most saturated thing in frame.

## Layout notes (for the world-builder)
- **Machine at the north**, playfield facing south (board plane z −60, playfield x −55..55). **Spawn at about
  (0, 3, 70)** facing it: the bottom board, bins and the first floor stripes fill the opening view; tilt up to see the tower.
- **The loop:** Ball Pile front-left at (−40, 0, −35) → **either stairs** (west x −87..−67 or east x 67..87, mirrored,
  orange treads, the stair form above) → a deck landing and bridge onto any unlocked deck → ride the Drop Rail and pour → **teleport back to the Pile** after the
  drop (or take the restored east **slide** down; it runs outside the east stairs and never crosses them). Nothing
  blocks the stairs; each deck's banner faces the stairs at its entry.
- Colour leads the eye: orange = the way up, gem colours = which floor and which ring, gold = value. Gold is only ever on value.
- **Gym zone (west plaza, around (−70, 0, −10)):** 4 treadmills and 4 gym stations in two short rows, colour-coded
  orange / pink (no jump pads), with a NeonSign "GYM" facing spawn. Spaced 8 apart so AFK players
  never overlap. Upgrade booth, Shop, **Abilities stand** and the **Robux pass stand** on the east-front plaza in a row facing south-west.
- **Backdrop:** trees (the tall ones reach Treetops) and lamps ring the plaza; rooftops and water towers 120-250 out;
  blue hills beyond; clouds, moon, planets and stars are client-side (see The immersive climb) (keep the strip in front of the board, x −70..70, clear of backdrop so the Fall Cam never hits them).
- Keep a clear strip from z −38 to 0 in front of the bins (apart from the Pile): it's the viewing area.
- **Goals board** on the west plaza facing spawn, beside the gym; the **stairs never have invisible walls** at corners
  (owner): guard rails are visible Metal, and nothing invisible blocks a tread or landing.
