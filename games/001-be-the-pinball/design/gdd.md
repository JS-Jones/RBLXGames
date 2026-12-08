# Game design: Be the Pinball: Ghost Rex

Owner: game-designer. Phase 2, 2026-12-07. Built from `design/pitch.md` (Revisions 2 and 3, all Producer reviews),
`design/decisions.md` and the try-3 section of `design/idea-rating.md`. **Rev 2 (Phase 4B design loop, 2026-12-07):**
synced to the Producer's M1 decisions (`design/decisions.md`, `reviews/m1-gate.md`, `reviews/round-2-qa.md`) and added
section 24.3, Tuning targets (4B). Rev-2 edits are marked `(rev 2)`. **Rev 4 (owner playtest redesign, 2026-12-08): section 26 is authoritative and
wins over everything above it; superseded sections are marked `(rev 4: SUPERSEDED → 26.x)`.** **Rev 3 (Phase 6 round 1):** synced to the build v47 and the Producer's 4B
decisions (outlane gate 87/130, T1 values, the ramp as a hard shot, game 1 ending on its first lost ball after the Echo); marked `(rev 3)`. The pitch's hook is unchanged: **you ARE the
pinball, ghost dinos are invisible until you're close, GROW lets you bonk the Ghost Rex.**

**How to read this document**
- Every number is a Config value. Section 24 is the complete `Config.luau` layout, and the text names the key, for example
  `Physics.Gravity`. **If the text and section 24 ever disagree, section 24 wins.**
- Units are studs, seconds, studs/s and studs/s². Angles are degrees in Config.
- All positions are in **table coordinates** (section 4), not world coordinates.
- "Points" are score. "Fossils" are the currency. "Cycle points" are points earned inside the current Haunt Cycle.
- Player-facing text here is **working text**. The narrative-designer writes the final strings; keep the event names.

---

## 0. Changes from the pitch (each with its reason) (rev 4: changes 3, 8, 17, 18 and 20–21 SUPERSEDED → 26.6, 26.11)

| # | Change | Why |
|---|--------|-----|
| 1 | **The cheapest shop item costs exactly 200** (`Shop` list, one source of truth). Game 1 pays 160–180 Fossils (a "First game bonus" line tops it up to 160, and it's capped at 180). Game 2 adds a "Welcome bonus" line so the balance reaches at least 200. | The rater's price fix: game 1 ends "N to go", and game 2 always affords the first item. |
| 2 | **No cosmetic name contains a rarity name** (Fog, Moss, Bone(s), Moon, Ember, Golden/Gold, Shadow), the currency (Fossil), a species (Raptor, Trike, Rex) or "Crown". Renamed: Bone Orb → **Pearl Orb** (rev 1; was Ivory Orb in rev 0); Moss Orb (Index 5) → **Fern Orb**; Moon Orb (Index 10) → **Wisp Orb**; Ember Crown Orb → **Magma Heart Orb**; Shadow-Glass Orb → **Night-Glass Orb**; Comet of Bones → **Great Comet Trail**. **(rev 1)** The narrative-designer's final names also apply: the shop panel is the **Fossil Shop** ("Bone" is the Rare tier), `trail_smoke` is the **Volcano Trail**, `orb_glacier` is the **Ice Age Orb**, and the player-facing word for companions is **squad** (code keeps "companion"). The pitch's example "Amber Orb" is dropped because it sounds like "Ember". | The rater's name-clash fix, extended to every way a kid could think a skin is linked to a ghost. |
| 3 | **Game-1 clients never see, hear or touch the server Rex** for the whole of game 1: no model, no footprints, no rumble, no gulp, no bonk, no jackpot board line, no jackpot or Golden/Shadow banners, and no Rampage music or roar. They see only their private Rex Echo. | The rater's "two Rexes" fix, applied to the whole game rather than only an overlap window, so it can't be mistimed. |
| 4 | **Prestige prices 12,000 / 20,000 / 30,000** (pitch: 20,000 / 35,000 / 50,000). The shop is **15 items = 8 orbs + 4 trails + 3 prestige**. | The pacing model (section 17) puts the full shop at about 14 hours with these prices, inside the pitch's 10–15 h target. The pitch's prices would take about 20 h. The pitch's "9 orbs + 4 trails + 3 prestige" added up to 16. |
| 5 | **Hint-ladder ranges widened:** footprint tint inside **60** studs (pitch 45); Rex rumble inside **50** in Calm and **65** in Rising (pitch 30). The reveal stays at **25**. | At pinball speeds (100–150 studs/s), a 30→25 rumble band lasts 0.05 s, so you couldn't react to it. The new bands give about 0.3 s of rumble warning before a reveal, which is enough for a nudge or a flip to change the outcome. |
| 6 | **The table is 196 × 320**: a symmetric 180-wide playfield plus a 16-wide launch lane outside its right wall. The orb is 8 studs (GIANT 24, SHRINK 3.2), as in the pitch. | A symmetric playfield means every left element mirrors exactly to the right (x → −x), which halves layout and tuning work. |
| 7 | **The Egg Nest is a 3.3 s scripted sequence** inside the Nest Skull, not a second physics arena. | The scope guard (no new physics). Getting in is the skill; the inside is the reward moment. |
| 8 | **Rex Echo points (25,000) don't count toward the best score, the leaderboards, cycle points or Fossils.** They show in the game-1 score only. | Otherwise every new player's "best" is a tutorial score they can't beat for hours, which would make "X from your best" discouraging from game 2. |
| 9 | **PERFECT FLIP pays +250 points.** | It makes the sweet window matter to the score as well as to power. |
| 10 | **Ghost distances are measured from the ball's surface**, not its centre. | A GIANT ball (radius 12) reveals and catches from farther away. That makes GROW better at hunting, which it should be. |
| 11 | **Two bad-luck counters:** an Epic-or-better is guaranteed by catch 12 (only until your first Epic+), and the rater's Legendary-or-better after 150 catches without one. | The rater's target is a first Epic in game 1–2. Pure odds give that only about 65% of the time. |
| 12 | **Bonking the Rex while it holds a gulped ball frees that ball** (`RexRescue`). | A free social hero moment that reuses existing events. |
| 13 | **Medal Fossils are paid the moment you reach each tier**, not at the end of the cycle. | Instant feedback. The cycle-end screen only summarises. |
| 14 | **One FLIP input fires both flippers on every platform.** There are no separate left/right flipper keys. | Fairness across phone, PC and console on shared leaderboards, and one big button on mobile. |
| 15 | **The Haunt Cycle is 308 s:** 300 s of play phases plus an 8 s Podium phase. The podium snapshot is taken at 300 s. Points scored during the Podium phase count toward the next cycle. | It matches the pitch's table ("5:00 Podium, 8 s, then restart") and the audio plan's 5:08 restart. |
| 16 | **(rev 2) Perfect window 0.02 s** (game 1 stays 0.12). | QA-03: contacts land 0-45 ms after a press because of the swing itself, so 0.06 counted nearly every hit. 0.02 gives a human-like Competent bot about 30% Perfects, the original target. |
| 17 | **(rev 2) Game 1 sets no best score and isn't stored in `recentGames`.** Best score and NEW BEST start at game 2. | QA-11: game 1's unlimited saves score 3-10x a normal game, an unbeatable best for hours. It would also inflate the Next Goal averages. |
| 18 | **(rev 2) Game 1 is bounded:** the save-everything rule and the unlimited kickbacks end at the Echo bonk, or by a server fallback (20 s overdue / 240 s into the game) that ends game 1 normally with no Echo jackpot. Kickbacks cap at 6 per launch in game 1. Target game 1 ≤ 5 min. | QA-05/QA-08 and the M1 gate: a game 1 whose tutorial never fires ran 10-12 min, and a kickback could loop forever. |
| 19 | **(rev 2) Any kickback goes unlit after 60 s of play without a scored event**, and relights on the next score or relaunch. | A softlock backstop for every game, not just game 1. |
| 20 | **(rev 2) Outside Rampage the Rex never goes below y = 88** (lunges clamp there) and wanders only waypoints with y ≥ 120; it can't gulp in its first 0.6 s after a reveal (tuning ladder in 24.3). | QA-12: the Rex parked on waypoints 1-3, right over the flippers, gulped every 14-19 s in Calm and wiped R-O-A-R too often. The flipper zone is meant to be safe outside Rampage (10.7). |
| 21 | **(rev 2) A one-way outlane gate on each side rail** (24.3). | QA-04: 74% of drains were outlanes, mainly rail-hugging balls from the left orbit. |

---

## 1. Scope tiers (Must / Should / Could)

The Producer's scope guard applies: **the core feel never ships weak.** If time runs short, cut from the bottom of
Could upward. A Must item may ship lean, but it may not be cut.

| Tier | Feature | Notes |
|------|---------|-------|
| **Must** | 2D table sim, table layout, flippers, launch + skill shot, bumpers, slingshots, lanes + multiplier, drain, ball save, kickback | Milestone M1 (section 2) |
| **Must** | Camera rule, nudge, mobile FLIP button + stick, desktop and gamepad input | |
| **Must** | Orb with the avatar upright inside, others' orbs, trails off by default | |
| **Must** | Ghosts: invisible roaming, footprints, hint ladder (tint + rumble), reveal, flee, fade, catch, **reveal escalation by tier** | The twist and "the best second in the game" |
| **Must** | Ghost Rex (shared): hidden roaming, rumble, gulp, GIANT bonk, Rex Jackpot | |
| **Must** | Potions GROW and SHRINK, the eye tunnels and the Egg Nest (3 eggs) | SHRINK has no purpose without the Nest |
| **Must** | Scripted first game with the private Rex Echo, and staged onboarding (game 1, hubs 1–3) | |
| **Must** | Ghost Dino Index (14 entries), companions (up to 3, % Fossil bonus) | |
| **Must** | Fossils, results hub with count-up lines, Next Goal, PLAY AGAIN, the Fossil Shop (rev 1) (12 standard items) | |
| **Must** | Saved data, best score, live server board, global top-10 board | |
| **Must** | Server validation of every reported event | |
| **Should** | Haunt Cycle (Calm, Surge, Rising, Rampage, Podium) and the cycle bar | |
| **Should** | Cycle Medals, Podium (2+ players), Crown + Crown Steal (2+ players), GIANT shove | |
| **Should** | Friend Boost, Catch Assists, **INVITE button**, Golden/Shadow server banners | |
| **Should** | 7-day streak, 3 daily challenges (pool of 12), "come back tomorrow" line, challenge refresh countdown | |
| **Should** | Graded companion reactions (sparkle / chirp / SQUAD MATCH) | Cheap: counters on catch events |
| **Should** | Bad-luck protection (Epic 12, Legendary 150) and the Rare Lure | |
| **Should** | Spine Ramp + ramp combo | One trigger + one tweened path |
| **Could** | Index Mastery stars (42) and star rings on companions | |
| **Could** | 3 prestige shop items | |
| **Could** | LANTERN charges and button | Keep it scarce |
| **Could** | Lane change (each FLIP press rotates the lit R-O-A-R lanes one step right) | Classic pinball helper |
| **Could** | Auto PLAY AGAIN countdown on the hub | |

---

## 2. Core feel targets and Milestone M1 (table only)

### 2.1 Feel targets (all in Config) (rev 4: SUPERSEDED → 26.1/26.6 for game length, ball life and the Perfect game-1 window)

| Target | Value | Config key |
|--------|-------|------------|
| Simulation | Pure-Luau 2D sim, fixed step **1/240 s**, max 8 steps per frame (excess time is dropped, never spiralled) | `Physics.Step`, `Physics.MaxStepsPerFrame` |
| Downhill acceleration (the table tilt force) | **80 studs/s²** toward −y | `Physics.Gravity` |
| Visual table tilt | **8°** (the top end is 44.5 studs higher than the bottom) | `Table.TiltDeg` |
| Ball top speed | **300 studs/s**, hard clamp | `Physics.MaxSpeed` |
| Typical speeds | Full flipper shot 220 (Perfect 286); fall from the top to the flippers without contacts about 2.6 s, arriving at about 200 | derived |
| Flipper response | **The flipper starts moving on the same rendered frame as the input.** Input handlers set the flipper target directly; the next sim steps in that frame swing it, and the flipper part is CFramed in the same `RenderStepped`. No network round trip. | `Flipper.UpTime` = 0.045 s full swing |
| Flip impulse | Outgoing speed **150 (pivot) → 220 (tip)** along the flipper normal | `Flipper.ImpulseMin/Max` |
| Perfect Flip window | The ball contacts the swinging flipper **≤ 0.02 s after the press** (rev 2; game 1: 0.12 s). **+30%** speed, +250 points | `Flipper.PerfectWindow`, `PerfectWindowGame1`, `PerfectMult` |
| Nudge (aim, not drive) | **24 studs/s² = 30% of gravity**, only while the ball's speed in the stick direction is below 70 studs/s | `Nudge.Accel`, `Nudge.MaxAssistSpeed` |
| Camera | Flippers always on screen while ball y < 100; looks up-table above 140; blend between (section 7) | `Camera.*` |
| Field of view (vertical) | Desktop **60°**, touch devices **70°**. Landscape only on mobile. | `Camera.FovDesktop`, `Camera.FovTouch` |
| Drain → relaunch | Ball back in the plunger **0.9 s** after the drain; launch input accepted at **1.0 s**; a normal skill-shot charge launches by about **1.7 s**. Always **< 2 s**. | `Game.DrainAnimTime`, `Game.RelaunchReady` |
| Ball life (playtest target) | Not flipping: ≤ 12 s average (bot test ≤ 12.5). A competent flipper: 40–120 s; **(rev 3) the Competent bot measures about 85 s, accepted** (the outlane gates trade drain pressure for hunting time). | |
| Game length | **(rev 3) 3–6 min** (3 balls; was 2.5–4 before the outlane gates). **Game 1: median about 285 s, target ≤ 5 min** (Echo bonk by about 1:30; game 1 then ends on its first lost ball; the fallback caps the saved part at 240 s) | `Onboarding.EchoFallbackGameCap` |

### 2.2 Milestone M1: "the table" (the first production milestone, before any other layer)

**Contents:** the 2D sim, the full static layout (section 4), the plunger with the charge meter and skill-shot window,
flippers, bumpers, slingshots, lanes, outlanes and kickback, the ramp channel (the trigger may just log), the drain,
ball save, relaunch, the camera, nudge, and input on all three platforms. The orb is a plain glowing sphere with the
avatar inside. **No ghosts, no potions, no UI** except the FLIP button and the stick on mobile.

**Acceptance criteria (all must pass before M2 starts):**
1. **Same-frame flip:** in Studio with the device emulator, the flipper's CFrame changes in the same `RenderStepped` as
   the `InputBegan` (or touch) event. Verified by a client log during development, removed before ship.
2. **No tunnelling:** a headless test fires 10,000 balls from random positions at random directions at 300 studs/s, in
   all 3 sizes (radius 4, 12, 1.6), and with the flippers swinging. **0 balls** leave the outline or pass through a flipper,
   bumper, slingshot or rail.
3. **Reach:** a tip flip from a ball cradled on the left flipper reaches y ≥ 280; a pivot flip reaches y ≥ 120.
4. **Fall time:** a ball dropped at (0, 300) with no contacts reaches y = 40 in 2.4–2.9 s.
5. **Relaunch:** drain to "ball in plunger" ≤ 1.0 s; drain to the earliest possible launch ≤ 1.1 s.
6. **Camera:** with ball y < 100, both flipper tips and both pivots project inside the viewport with ≥ 5% margin at
   aspect ratios 4:3, 16:9 and 19.5:9 (touch FOV for 19.5:9 and 4:3, desktop FOV for 16:9).
7. **No stuck ball:** 1,000 random drops; no ball has speed < 6 for longer than 3 s outside a held flipper or the plunger.
8. **Skill shot:** for each skill-shot lane, a release at the window centre rolls over that lane in 100% of headless runs.
9. **Cradle:** holding FLIP stops a ball rolling down an up-flipper within 1.5 s.
10. **Performance:** the sim costs ≤ 1 ms per frame on a mid-range phone; 60 fps on the emulated phone.
11. **Sign-off:** the Producer and the game-designer each play 5 games in a phone-sized viewport and agree it "feels good"
    (flips snap, the ball reads, nudging aims). Feel numbers that change go into Config and this GDD (rev R).

### 2.3 Suggested production order
- **M1** table (above).
- **M2 hook:** ghosts, footprints and the reveal ladder, catch, Rex and gulp/bonk, potions, the Egg Nest, the first-game script
  and Rex Echo, scoring, the HUD, server validation.
- **M3 collection:** Index, companions, Fossils, hub, Next Goal, shop, onboarding stages, data, boards.
- **M4 social and daily:** Haunt Cycle, medals, Podium, crown, Friend Boost, assists, INVITE, streak, dailies, pity.
- **M5 Could tier.**

---

## 3. Loops

### 30-second loop (one ball's moment to moment)
Launch (skill shot) → ricochet through the Skull Bumpers (dings, +100s, flashes) → spot footprints in the fog →
read the hint (plain or warm, rumble or not) → nudge and flip toward them, or away → **reveal** (the tier burst) → catch it
(points, Fossils, companions react) or get **GULPED** → a frantic save at the flippers → maybe a potion: GIANT (bonk
things) or tiny (shoot for the skull's eyes) → repeat. **Why it's fun alone:** every flip is a timing test with a
Perfect Flip reward, every pair of footprints is a graded gamble, and every drain is a near-miss that a flip could fix.

### 5-minute arc: the Haunt Cycle (server-wide, 308 s) (rev 4: SUPERSEDED → 26.1)
Calm (2:00) → **Ghost Surge** (20 s: fog, +8 ghosts, x2 points) → Rising (the Rex gets faster, its rumble reaches
farther, "REX RAMPAGE in 1:30") → **REX RAMPAGE** (30 s: the Rex is visible and hunting, 3 GROW potions, double
jackpot) → **Medals + Podium** (8 s). A game (2.5–4 min) and a cycle overlap, so a game always contains at least one
escalation.

### One game's arc (per player) (rev 4: SUPERSEDED → 26.1, 26.2)
Ball 1 (learning the lit lanes, x1) → the multiplier climbs as R-O-A-R completes (x2…x5) → ball 3 is high tension (no more
lives, the multiplier at stake) → GAME OVER → the hub: Fossils count up, "X from your best", the Next Goal → PLAY AGAIN.

### Long loop
Index x/14 → 42 Mastery stars → the shop (first item after game 2, standard shop about 5 hours, prestige to about 14 hours) →
personal best and the global top 10 → a medal every cycle → a 7-day streak and 3 dailies → a staged unlock after each of
the first 3 games.

---

## 4. The table

### 4.1 Coordinate frame
- **Table coordinates (x, y)** in studs. Origin **(0, 0)** = the bottom centre of the playfield (the middle of the Tar Pit's
  bottom edge). **+x** = right as the player looks up-table. **+y** = up-table (toward the top arch).
- **Bounds:** x ∈ [−90, 106], y ∈ [0, 320]. The playfield is x ∈ [−90, 90] and is mirror-symmetric about x = 0. The launch
  lane is x ∈ [90, 106].
- **World mapping:** `world = TableCFrame * Vector3.new(x, h, -y)`, where `TableCFrame` is the World anchor `TableOrigin`
  (placed by World.Build) rotated **+8° about its X axis** so +y climbs. `h` is the height above the playfield surface; a
  ball's centre sits at `h = radius`. The engineer chooses the world position; the art-director dresses around it.
- **Ball sizes:** normal radius **4** (8-stud orb), GIANT radius **12** (3x), SHRINK radius **1.6** (0.4x).
- Every static element is a **segment or capsule** (a segment with a radius), a **circle**, or an **arc** (a circle
  section). Thin rails have radius 1 unless stated.

### 4.2 Map (not to scale)

```
y 320 ┌──(arc)────────────── top rail ─────────────────(arc)──┐
      │       guides x=-48  -24   0   24   48                │ ← one-way gate (106,280)→(90,272)
  294 │        │  R1  │  O  │  A  │  R2 │   (rollover y=280)  │ │
  266 │        │      │     │     │     │                     │ │
  256 │ ramp exit ●→                                          │ │
  252 │   W13   W14  ·  W15        W16                         │L│
  228 │   W17      ( NEST SKULL (0,228) r13 )      W18         │A│
  217 │               eyes at (±8, 217.8)                     │U│
  206 │ ┌──┐ cap                                              │N│
  198 │ │RC│      (BL -34,198 r9)     (BR 34,198 r9)    W12    │C│
  190 │ │  │            W11 (0,190)                           │H│
  160 │ │  │    W8        W9         W10                       │ │
  150 │ │  │                              P2 (44,150)          │L│
  140 │ └──┘ ramp channel x -74..-58                          │A│
  130 │   P1 (-40,130)  W4    W5     W6     W7                 │N│
  112 │ o post                                         post o  │E│
  104 │OL│IL│\ sling L                     sling R /│IL│OL     │ │
   88 │  │  │ \     W1    W2(0,96)   W3            / │  │       │ │
   46 │  │   \ \__FL pivot (-31,46)  (31,46) FR__/ /   │       │ │
   34 │  │    \      tip (-8,34)   tip (8,34)      /    │       │●│ plunger ball (98,14)
    6 │ ───────────── drain line: TAR PIT ─────────────────    │ │
    0 └───────────────────────────────────────────────────────┴─┘
     x=-90                        0                         90 106
```
OL = outlane, IL = inlane, RC = Spine Ramp channel, W = ghost waypoint, P = potion pedestal.

### 4.3 Static layout (left side given; the right side mirrors x → −x unless marked) (rev 4: SUPERSEDED → 26.6 for the flippers, OutlaneGate and BumperC (partly))

| Id | Element | Geometry (table coords) | Behaviour |
|----|---------|-------------------------|-----------|
| `RailL` | Left rail | segment (−90, 0) → (−90, 280) | wall |
| `ArcTL` | Top-left corner | arc, centre (−50, 280), r 40, from (−90, 280) to (−50, 320) | wall (inner face) |
| `RailTop` | Top rail | segment (−50, 320) → (66, 320) | wall |
| `ArcTR` | Top-right corner | arc, centre (66, 280), r 40, from (66, 320) to (106, 280) | wall. **Not mirrored.** |
| `LaneOuter` | Launch lane outer rail | segment (106, 280) → (106, 0) | wall. **Not mirrored.** |
| `RailR` | Playfield right rail = lane inner wall | segment (90, 8) → (90, 272) | wall, both faces. **Not mirrored.** |
| `LaneGate` | One-way gate at the top of the lane | segment (106, 280) → (90, 272) | solid only for a ball moving with vy < 0 (falling back); passable going up. Sloped so a ball resting on it rolls left into the playfield. |
| `Plunger` | Catapult | ball rest position (98, 14); lane floor segment (90, 10) → (106, 10) | launches along +y |
| `Bottom` | Bottom wall | segment (−90, 0) → (106, 0) | wall (rarely reached; the drain fires first) |
| `Drain` | Tar Pit | ball centre y < **6** with x < 90 | Drain event |
| `SepL` / `SepR` | Outlane/inlane separator | capsule polyline r 1.2: (−76, 112) → (−76, 64) → (−35, 44); a rubber post r 2.5 at (−76, 112) | wall; the post has restitution 0.7. The last segment's capsule overlaps the flipper pivot circle, so there's no gap. |
| `OutlaneL` / `R` | Outlane | the corridor x ∈ (−90, −76), y < 112 (12.8 wide inside) | leads straight to the drain. A GIANT ball can't enter. |
| `OutlaneGateL` / `R` | (rev 2) One-way outlane gate | (rev 3, as built) segment r 1 (−90, 130) → (−87, 124); mirror (90, 130) → (87, 124) | solid only for vy < 0 (like `LaneGate`); turns rail-hugging balls into the inlane. Numbers and tuning in 24.3 T2. |
| `KickbackL` / `R` | Outlane kickback | trigger box x ∈ [−90, −77], y ∈ [18, 34], fires on a ball moving down | when armed: set x = −83, velocity (0, **240**). One shot (section 5.8). |
| `InlaneL` / `R` | Inlane | corridor between `SepL` (x −76) and the slingshot side (x −60) | feeds the ball onto the flipper |
| `SlingL` / `SlingR` | Rib slingshot | triangle A (−60, 104), B (−60, 70), C (−40, 58); rubber posts r 2 at A, B, C | **kicking face A→C** (its normal points up and toward the centre, (0.92, 0.40)); faces A→B and B→C are passive walls |
| `FlipperL` / `FlipperR` | Bone flipper | pivot (−31, 46); length 26 (pivot to tip centre); pivot r 3.5, tip r 2 (a tapered capsule); rest angle **−28°** (pointing toward the centre and down), up angle **+32°**. Rest tip ≈ (−8.0, 33.8); up tip ≈ (−9.0, 59.8). The right flipper is the mirror (pivot (31, 46), angles mirrored). | section 5.3. The gap between the resting tips is 12.1 studs: a normal or tiny ball can drain through the middle; a GIANT ball can't. |
| `RampMouth` | Spine Ramp channel | **(rev 4, final)** left wall (−72.5, 140) → (−72.5, 206) with `RampPostL` r 2 at (−72.5, 140), so the left orbit is 15.5 wide (a GIANT doesn't wedge); right wall (−58, 168) → (−58, 206), **`RampPostR` removed**, so the mouth opens on its right side from y 140 to 168; cap (−72.5, 206) → (−58, 206). **Not mirrored** (there's one ramp). | A ball whose centre crosses **y = 178 moving up** (rev 4; was 192, then 180) inside the channel makes the ramp (section 5.9). A GIANT ball doesn't fit. |
| `OrbitL` | Left orbit | the open corridor x ∈ (−90, −74), y ∈ (140, 206) | plain path, no trigger |
| `BumperL` / `BumperR` | Skull Bumper | circle centre (−34, 198), r 9 (mirror (34, 198)) | kick (section 5.5) |
| `NestSkull` | Middle skull: a bumper with eye tunnels | circle centre (0, 228), r 13. **Eye sectors:** centred at 232° and 308° (measured from +x, counter-clockwise), each ±13° wide, so the eye centres are at about (±8.0, 217.8) and each eye is about 5.9 studs wide | kick everywhere, except that a ball with radius ≤ **2.0** (SHRINK only) touching inside an eye sector enters the tunnel (section 9.4) |
| `NestMouth` | Nest exit | point (0, 210) | where a ball leaves the Egg Nest |
| `GuideRoar` | R-O-A-R lane guides | 5 capsules r 1.5 from y 266 to y 294 at x = −48, −24, 0, 24, 48 | walls |
| `LaneR1/O/A/R2` | R-O-A-R rollover lanes | lane centres x = −36, −12, 12, 36; the rollover line is **y = 280**, crossed in either direction with the centre inside the lane's x range | lights the letter (section 5.7) |
| `RampExit` | Ramp exit (the Rex-skull jaws, top-left) | the ball re-enters the sim at (−52, 256) with velocity (95, −20) | toward the Nest Skull and BumperL |

**Clearances that must hold** (the engineer may move any element up to ±4 studs to remove snags; record it in Config and
tell the designer):
- A normal ball fits through every lane, inlane, outlane, the orbit and the ramp channel (inner width ≥ 12).
- No gap between static elements is between 3.4 and 8 studs wide unless it's an intentional tiny-ball gap. Today the
  only intentional tiny-ball openings are the eye sectors.
- A GIANT ball can't enter the outlanes, inlanes, ramp or launch lane; it can always roll out of any spot it can reach.

### 4.4 Potion pedestals, ghost waypoints and the Rex area (rev 4: SUPERSEDED → 26.6 for waypoint 9 (partly))

**Potion pedestals** (triggers, not solid; flask touch radius 3):

| Id | Position | Active |
|----|----------|--------|
| `P1` | (−40, 130) | always |
| `P2` | (44, 150) | always |
| `P3` | (0, 120) | only while ≥ 6 non-AFK players are in the server |
| `RP1`, `RP2`, `RP3` | (−20, 170), (60, 236), (−62, 240) | Rex Rampage only (one GROW each, no respawn) |

**Ghost waypoints** (`Layout.Waypoints`; all ≥ 10 studs clear of solid geometry, and none below y = 88, so the flipper zone is
always ghost-free):

| # | Pos | # | Pos | # | Pos |
|---|-----|---|-----|---|-----|
| 1 | (−24, 88) | 7 | (48, 124) | 13 | (−60, 236) |
| 2 | (0, 96) | 8 | (−36, 158) | 14 | (−18, 252) |
| 3 | (24, 88) | 9 | (0, 160) | 15 | (18, 252) |
| 4 | (−48, 124) | 10 | (36, 158) | 16 | (60, 236) |
| 5 | (−16, 124) | 11 | (0, 190) | 17 | (−40, 224) |
| 6 | (16, 124) | 12 | (66, 186) | 18 | (40, 224) |

**Edges** (two waypoints are linked if they're ≤ 56 apart and the straight line between them stays more than r + 4 from
every bumper): 1–2, 1–3, 1–4, 1–5, 1–6, 2–3, 2–4, 2–5, 2–6, 2–7, 3–5, 3–6, 3–7, 4–5, 4–8, 5–6, 5–8, 5–9, 6–7, 6–9, 6–10,
7–10, 8–9, 8–11, 9–10, 9–11, 10–11, 10–12, 11–17, 11–18, 12–16, 12–18, 13–14, 13–17, 14–15, 14–17, 15–16, 15–18, 16–18.
The graph is connected. Compute it from the rule at startup; the list is the expected result for a test.

**Rex area** (for Rampage straight-line hunting): the box x ∈ [−70, 70], y ∈ [60, 260].

### 4.5 3D notes for the art-director
- The physics is 2D. Everything solid in the 3D world must sit on the 2D geometry above (the skull silhouettes may be
  bigger than their circles above table height, but nothing solid-looking may stick out into the ball's path below a height of 24 studs
  (the GIANT ball's height) where there's no 2D collider).
- Ghosts and the Rex are non-solid. Their 2D body radii: **Raptor 5, Trike 7, Rex 10**, so models should be about
  2× those across (Raptor ~10 long, Trike ~14, Rex ~22 long and ~18 tall).
- The Egg Nest is a separate small 3D room (section 9.4). Put it anywhere the table cameras can't see; inside the cliff
  behind the top rail is suggested.
- The Spine Ramp is visual only: a 3D spine path from the channel cap (−66, 206) up the left cliff to a stone Rex skull
  whose jaws open at the exit (−52, 256).

---

## 5. Physics and the ball (the 2D sim)

### 5.1 Who simulates what
- **Each client simulates only its own ball,** at the fixed step, with the full static layout and its own flippers.
- **Balls never collide with each other.** Other players' orbs are drawn from replicated state with interpolation, 0.1 s
  behind. The only ball-to-ball effects are the GIANT shove and the Crown Steal, both server-relayed impulses (section 12).
- So 12 players never crowd the flippers. To keep your own ball readable, **other orbs within 30 studs of your ball render
  at 60% transparency**, and your orb has a thin white rim.
- The client reports its ball state to the server **15 times a second** (`Net.BallReportHz`): position, velocity, size state,
  sim state (Plunger, Play, Ramp, Tunnel, Nest, Held) and the flags the server needs. The server validates and re-broadcasts it.

### 5.2 Integration and collision (per step)
1. `v += (gravity + nudge) * dt`; `v *= (1 − Physics.Drag * dt)` with Drag **0.08/s**; clamp `|v| ≤ 300`.
2. `p += v * dt`. At 300 studs/s a step moves 1.25 studs, which is less than the smallest radius (1.6), so circles and walls
   can't tunnel. **Flippers move faster** (a tip moves up to 2.5 studs per step), so flipper collision must use extra
   sub-steps or swept testing so that a tip moves ≤ 1 stud between checks.
3. Resolve penetration with every collider along the contact normal, then respond:
   - **Walls and rails:** restitution **0.55**; tangential speed × (1 − **0.04**) per contact (wall friction).
   - **Rubber posts:** restitution **0.7**.
   - **Flipper, not flipping:** restitution **0.35** (a dead bounce off a held or resting flipper).
   - **Bumpers, the kicking face of a slingshot, flipping flippers:** scripted kicks (below). Restitution isn't used.
4. Trigger checks: drain, lanes, ramp, kickback, eye sectors, potions, the one-way gate.

### 5.3 Flippers (rev 4: SUPERSEDED → 26.6 Length 25, 26.11 no game-1 window (partly))
- **Input:** FLIP pressed = both flippers swing up; released = both swing down. Up swing **0.045 s**, down swing **0.08 s**.
- **Active window:** from the press until **0.10 s** after it (`Flipper.ActiveWindow`), any contact with the flipper's upper
  face is a **flip hit**:
  - `t = distance from the pivot / 26`, clamped to 0–1;
  - `S = lerp(150, 220, t)`;
  - outgoing velocity = `n * S + tangent * (v · tangent) * 0.3`, where `n` is the flipper's upper-face normal **at the moment of
    contact**. Aim comes from timing: an early hit leaves the flipper lower, a late one higher, as in real pinball;
  - size factor: SHRINK × 0.9, GIANT × 1.0.
- **After the active window, while held up,** the flipper is a wall (restitution 0.35). That's the cradle.
- **PERFECT FLIP:** a flip hit where
  - (contact time − press time) ≤ **0.02 s** (rev 2; game 1: **0.12 s**), **and**
  - the ball wasn't touching that flipper at the press (so no Perfects from a cradle), **and**
  - `t ≥ 0.35`, **and**
  - the ball was approaching the flipper at ≥ **30 studs/s**.
  
  Effect: S × **1.3**, +**250** points, the PERFECT FLIP burst (event `PerfectFlip`). One per press.
- The FLIP press also launches the ball while it's in the plunger (section 5.6), so mobile needs only one button.

### 5.4 Nudge
- The stick vector `s` (magnitude ≤ 1, deadzone 0.15) adds `24 * s` studs/s², **only while** `v · ŝ < 70` (it can't push the
  ball faster than 70 studs/s in the stick's direction).
- Pushing straight up leaves an effective downhill pull of 56, so the ball can never hover or climb on nudge alone.
- Off in these states: Plunger, Ramp, Tunnel, Nest, Held (gulped). The same strength at every ball size.

### 5.5 Bumpers and slingshots (rev 4: SUPERSEDED → 26.10 for points (partly))
- **Skull Bumper and Nest Skull kick:** the outgoing velocity = tangent component × 0.9 + normal × **170**. Per-bumper cooldown
  **0.12 s** (contacts inside the cooldown use restitution 0.7). +100 points (x2 while GIANT).
- **Slingshot kick:** if the approach speed along the face normal is ≥ **25**: outgoing = tangent × 0.9 + normal × **150**.
  Slower touches bounce with restitution 0.7. +50 points.
- **SHRINK multiplier on kicks:** × **1.3** (tiny balls get knocked around more).

### 5.6 Plunger and the skill shot
- The ball sits at (98, 14) in state **Plunger**. Holding FLIP charges the meter **0 → 1 in 1.0 s**, then it holds at 1.
  Release launches: `speed = 140 + 160 * charge` along +y. A release below charge **0.15** does nothing.
- A weak launch falls back below `LaneGate` into the plunger. That isn't a lost ball; just launch again.
- **Skill shot:** at every new ball (not ball-save relaunches), the server picks the lit lane at random from lanes **1–3**
  (R1, O, A). Lane R2 is expected to be unreachable from the plunger; the M1 sweep confirms which lanes are reachable, and `Plunger.SkillLanes` is set to match.
  - The meter shows a green window for that lane: **R1 0.76–0.84, O 0.62–0.70, A 0.48–0.56** (more power means further left).
  - A release inside the window **snaps the launch speed to that lane's calibrated speed** (`Plunger.SkillSpeed[lane]`, found
    by a headless sweep in M1), so the shot is deterministic.
  - If the ball then rolls over the lit lane within **4.0 s** of the launch, with no bumper, slingshot or flipper contact in
    between, that's **SKILL SHOT: +5,000** and the letter lights.
- **Game 1, first launch:** the lit lane is O, the window is 0.45–0.85 and the charge time is 1.6 s.

### 5.7 R-O-A-R lanes and the multiplier
- Rolling over a lane lights its letter: +500 points (event `LaneLit`). Rolling over an already-lit lane: +100.
- All 4 lit: **ROAR!** +2,000 points, multiplier +1 (x1 → x5 max), the letters reset and the **kickback is armed** (event
  `RoarComplete`).
- The multiplier applies to every point the ball scores, except the Rex Jackpot, the Crown Steal and the Rex Echo.
  It resets to x1 on a drain. A gulp wipes the lit letters but keeps the multiplier.
- *Could:* **lane change**: each FLIP press rotates the lit pattern one lane to the right (R2 wraps to R1).

### 5.8 Ball save, kickback and drain (rev 4: SUPERSEDED → 26.2, 26.11 (game-1 rules cut))
- **Ball save:** a drain within **8 s** of the launch (game 1: **20 s**) is saved once per ball. The ball returns to the plunger
  in 0.5 s and **auto-launches** at charge 0.75 at 0.8 s (no skill shot). Event `BallSave`.
- **Game 1 extra rule:** every drain before the Rex Echo bonk is saved, with no limit, so game 1 can't end before the hook
  has been seen. **(rev 2) Server fallback:** the unlimited save stops if the bonk is **20 s overdue** (20 s after GROW
  should have ended: grow start + 16 s + any GIANT pause) or the game is **240 s** old (`Onboarding.EchoFallbackAfter`,
  `EchoFallbackGameCap`), whichever comes first. **(rev 3) At the Echo bonk or the fallback, game 1 drops to one ball
  (`ballsLeft = 1 + extra balls already earned`, e.g. a Nest "+1 BALL!"); the first unsaved drain after that ends it.**
  It ends normally: **no Echo
  jackpot**, `tutorialEchoDone` stays false, and gamesPlayed still becomes 1 at game over (the hub reaches stage 1). A
  valid late `EchoBonk` is still accepted while the run lasts.
- **Kickback:** armed by `RoarComplete`, for both outlanes, until it fires once or the ball drains. **In game 1 both
  kickbacks are always armed (unlimited) and fire silently** (no toast) **until the Echo bonk (or the fallback above)**;
  after that game 1 uses the normal ROAR-armed rule (rev 2). On firing: velocity (0, 240) up the outlane.
  Event `KickbackFire`.
  - **(rev 2) Game-1 cap:** the unlimited kickbacks fire at most **6 times per launch** (`Onboarding.Game1KickbackCap`;
    a ball-save relaunch is a new launch and relights them). The 7th is unlit (`KickbackArmed(false)`).
  - **(rev 2) No-score backstop (every game):** after **60 s** of play without a scored event (`Validation.NoScoreDrainAfter`),
    the kickbacks go unlit. Any score or a relaunch relights them (if they were lit before).
- **Drain:** the ball sinks into the Tar Pit (0.6 s), the multiplier resets, balls left −1. The next ball appears in the plunger at
  0.9 s, and launch input is accepted at 1.0 s. After the last ball: `GameOver`.

### 5.9 Spine Ramp
- **Make:** the ball crosses y = **178** (rev 4; was 192, then 180) moving up inside the channel. It needs about 98 studs/s at the channel mouth.
- **(rev 3) A learnable left-flipper shot (T4 result):** the right wall and post start at (−58, 155), so the mouth opens on
  its right side, and the make line is y = 178 (rev 4 final geometry: 4.3). From a cradle the left flipper has a **6-step (25 ms) release window** (rev 4; 8 steps at Length 26)
  (v47: 2 steps, 8 ms, luck); the Competent bot makes the ramp on **about 21% of balls**. The left orbit is untouched.
- **Ride:** the state becomes **Ramp** for **1.1 s**. The orb follows the 3D spine path (a tween); there's no 2D sim, no nudge,
  no ghost interaction, and the camera dips and follows. The ball re-enters at (−52, 256) with velocity (95, −20).
- **Points:** +2,500. A second ramp within **8 s** of the previous one is a **RAMP COMBO** worth **5,000** instead.
  Events `RampEnter`, `RampRun` (with a combo flag).

### 5.10 Stuck ball and rescue
- **Stuck:** speed < **6** for **2.5 s**, not touching a flipper, not in the plunger → kick **90 studs/s** toward (0, 160)
  ±20°. Event `StuckKick`.
- **Rescue:** if the ball is ever outside the bounds or inside a solid (which is a bug), it resets to the plunger without
  losing a ball. Event `BallRescue`.

### 5.11 Size changes (rev 4: SUPERSEDED → 26.8 for the GIANT radius (partly))
- Sizes: normal 4, GIANT 12 (GROW 10 s, MEGA GROW 15 s), SHRINK 1.6 (10 s). The size tweens over **0.25 s**.
- **A pending grow is applied on the first step where the bigger circle doesn't overlap any static geometry**, and never in
  the plunger, the ramp channel, an inlane or outlane, a tunnel or the Nest. (Potions sit ≥ 14 studs from any geometry, so
  this normally happens at once.)
- The same rule applies when SHRINK ends: the ball returns to radius 4 when it fits.
- The size timers pause during Ramp, Tunnel, Nest and Held. In the last 2 s the potion timer ring blinks
  (`SizeWarning`), then `SizeEnd`.

### 5.12 The orb and the avatar
- The orb is a glass sphere (diameter 2 × radius) with a rim and a spinning sheen that shows it rolling.
- **The avatar is inside, upright** (never rolling), with its height = **0.7 × the orb diameter** (5.6 studs normally), and
  yaw-only rotation toward the velocity direction (smoothed, 0.15 s). Everyone sees it this way.
- Companions orbit at radius `ballRadius + 3`, one turn every 2.5 s, at 0.25 scale.

---

## 6. Controls

| Action | Desktop | Mobile (landscape only) | Gamepad |
|--------|---------|-------------------------|---------|
| FLIP (both flippers) | Space or left mouse button | a big FLIP button bottom-right (≥ 140 px). A touch anywhere in the right 40% of the screen that isn't on another button also counts as FLIP. | A, R2 or L2 |
| LAUNCH | hold and release FLIP while in the plunger | hold and release FLIP (the button reads "HOLD" while in the plunger) | hold and release A or R2 |
| NUDGE | WASD or arrow keys (digital, full strength) | a dynamic thumbstick: touch anywhere in the left 40% of the screen; radius 60 px; deadzone 15% | left stick (deadzone 15%) |
| LANTERN | L | a round button above FLIP, shown only while you hold charges **and** from onboarding stage 3 (rev 1) | Y |
| Hub and panels | mouse | tap | D-pad and A (GuiService selection) |

- There's no player camera control (the camera is scripted). The mouse cursor is free on desktop.
- UI buttons sink their input, so tapping LANTERN never also flips.
- **Mobile always-on HUD: exactly 5 items** (the pitch's budget): score with the multiplier chip, balls left, the thin
  cycle bar (hidden in game 1), FLIP, and the stick. Everything else slides in only when it changes.

---

## 7. Camera

A scripted camera, updated in `RenderStepped` after the sim.

| Value | Desktop | Touch | Config |
|-------|---------|-------|--------|
| Vertical FOV | 60° | 70° | `Camera.FovDesktop`, `FovTouch` |
| **Low mode** (ball y ≤ 100) | focus (0.25·ballX, **58**), pitch **54°** down from the table plane, framed half-width **82** | focus (0.25·ballX, **54**), pitch 54°, half-width **76** | `Camera.Low.*` |
| **Up mode** (ball y ≥ 140) | focus (0.5·ballX, ballY + lead), pitch **42°**, half-width **72** | the same, half-width **68** | `Camera.Up.*` |
| Lead | `lead = 10 + clamp(vy * 0.08, −20, +15)` (looks ahead when going up, behind when falling) | same | `Camera.Up.Lead*` |
| Blend | between y 100 and 140, `w = smoothstep((ballY − 100) / 40)`, interpolating focus, pitch and half-width | same | `Camera.BlendY0/Y1` |
| Distance | `d = halfWidth / tan(hFov / 2)`, where hFov comes from the vertical FOV and the viewport aspect; clamp 45–160 | same | |
| Smoothing | the focus follows a critically damped spring: x at 5 Hz, y at 4 Hz. If the ball's screen position leaves the inner 80% box, both go to 12 Hz until it's back. | same | `Camera.SpringHzX/Y`, `CatchUpHz` |
| Clamps | focus x ∈ [−40, 40]; focus y ∈ [Low focus y, 270] | same | |

**Worked check** (desktop 16:9, Low): d ≈ 80, height ≈ 65; the screen shows from y ≈ 18 (bottom edge) to y ≈ 156; the
flippers sit at about 34% of the screen height. Touch 19.5:9: the bottom edge is at y ≈ 25, the flipper tips at about 17% height.
M1 test 6 checks this numerically.

**Special cameras:**
- **Plunger:** the Low camera with focus x shifted to +30, so the lane and the table both show.
- **Ramp:** follows the orb along the spine from 30 studs behind and 12 above; blends back over 0.4 s at the exit.
- **Nest:** a fixed shot inside the Nest room for the 3.3 s sequence, then a 0.3 s cut back.
- **Hub:** a slow drift over the table from the cliff, so other players' orbs are visible behind the results UI.
- **Intro swoop:** section 18.2.

**Shake and punch** (shake = random offset amplitude in studs, decaying over the time given; punch = FOV narrowed by N° then eased back):

| Event | Shake | Punch |
|-------|-------|-------|
| Bumper hit | 0.12 / 0.08 s (GIANT 0.3) | – |
| Slingshot | 0.08 / 0.06 s | – |
| Rex rumble | continuous: 0.05 + 0.45·c, where c = 1 − distance / rumble range | – |
| Gulp | 0.6 / 0.4 s | 4° / 0.2 s |
| Rex bonk / Echo bonk | 1.0 / 0.35 s | 8° / 0.3 s |
| Crown Steal (both players) | 0.6 / 0.3 s | 5° / 0.2 s |
| Reveal | per tier (section 10) | per tier |

---

## 8. Per-player game flow

### 8.1 States (rev 4: SUPERSEDED → 26.1, 26.2)
`Hub → Plunger → Play ⇄ (Ramp | Tunnel → Nest | Held) → Draining → Plunger … → GameOver → Hub`

| Step | Timing | Notes |
|------|--------|-------|
| Join (gamesPlayed = 0) | intro swoop 4.0 s (skippable after 3.0 s) → Plunger | straight into game 1, no hub |
| Join (gamesPlayed ≥ 1) | swoop 2.0 s (skippable at once) → Hub (the "Welcome back" state; the streak chest if due) | |
| PLAY / PLAY AGAIN | ball in the plunger within 0.5 s | Ball 1 of 3, x1, new lit lane |
| Launch | on FLIP release | ball save starts |
| Drain | 0.6 s sink; next ball ready at 0.9 s; input at 1.0 s | "BALL 2 OF 3" banner for 1.0 s |
| Ball save | back in the plunger at 0.5 s, auto-launch at 0.8 s | |
| Game over | last drain → 0.6 s → "GAME OVER" + final score for 1.5 s → hub slides in at 2.1 s | `GameOver` |
| Hub | stays until PLAY AGAIN | *Could:* auto PLAY AGAIN after 15 s (section 16.6) |

A game is **3 balls** (`Game.BallsPerGame`), plus at most 1 extra ball per game from an egg.

### 8.2 AFK handling
- **Input** means any FLIP press, nudge past the deadzone, LANTERN, or UI tap.
- **In the plunger:** after **8 s** with no input the FLIP button (which reads "HOLD" in the plunger) pulses, with the hint "HOLD, then let go!" above it (rev 1). At **20 s** the ball auto-launches at
  charge 0.6 (no skill shot), **but only if the player had any input in the last 90 s**.
- **AFK:** no input for **90 s**. The orb dims to 50% transparency with an "AFK" tag. An AFK player:
  - doesn't count toward ghost scaling, pedestal P3, the 2-player crown or Podium rule, or jackpot growth;
  - can't hold the crown or appear on the Podium (medals already earned are kept);
  - isn't auto-launched (their ball waits in the plunger).
- **After 180 s AFK** the current game ends (normal Fossils, **no minimum**), and the player goes to the hub with no
  auto-replay. Any input clears AFK at once. Roblox's own 20-minute idle kick still applies.
- **The 20-Fossil minimum** only applies to a game with ≥ **15 FLIP presses**, so an idle ball can't farm it.

---

## 9. Scoring (rev 4: SUPERSEDED → 26.1 best score, 26.5 KNOCKOUT, 26.10 hits; the Rex Echo row is cut (partly))

| Source | Points | Notes |
|--------|--------|-------|
| Skull Bumper / Nest Skull hit | 100 | x2 while GIANT |
| Slingshot | 50 | |
| R-O-A-R lane lit / already lit | 500 / 100 | |
| ROAR complete | 2,000 | then the multiplier +1 (max x5) |
| Skill shot | 5,000 | |
| Spine Ramp / Ramp combo | 2,500 / 5,000 | combo window 8 s |
| Perfect Flip | 250 | |
| Ghost catch | by tier (section 10.1) | Trike x1.5 |
| Egg | 2,000 each | |
| Rex bonk (server Rex) | the current **Rex Jackpot** | x2 during Rampage; the ROAR multiplier and Surge don't apply |
| Rex Echo bonk (game 1) | 25,000 | game score only (change 8) |
| Crown Steal | 2,500 + the stolen cycle points | no multipliers |

**Multipliers:** `points = base × (GIANT x2, bumpers only) × ROAR multiplier × (Surge x2)`, with the exceptions above.
**The server computes all points** from validated events. The client never sends a point value.

**Personal best and boards:** the best score and the global top 10 use **game score minus Rex Echo points**. "NEW BEST!"
fires the moment a running score passes the best (from game 2; hidden in game 1).

---

## 10. The twist, mechanically: invisible ghost dinos

**The rule:** ghost dinos and the Ghost Rex are **not rendered at all** (only their footprints are) until a ball's surface
comes within **25 studs** of them. Any ball reveals a ghost for everyone. There's no attack input; you deal with
ghosts by rolling into them (a catch) or, for the Rex, by being GIANT (a bonk) or avoiding it.

### 10.1 Rarity and species (rolled by the server at spawn)

| Tier # | Tier | Name | Odds | Points | Fossils | Companion % | Flee x | Warm? |
|---|------|------|------|--------|---------|-------------|--------|-------|
| 1 | Common | Fog | 50% | 1,000 | 2 | 1 | 1.00 | plain |
| 2 | Uncommon | Moss | 25% | 1,500 | 3 | 2 | 1.10 | plain |
| 3 | Rare | Bone | 14% | 2,500 | 5 | 3 | 1.20 | **warm** |
| 4 | Epic | Moon | 7.5% | 5,000 | 10 | 5 | 1.35 | warm |
| 5 | Legendary | Ember | 2.9% | 10,000 | 25 | 7 | 1.50 | warm |
| 6 | Golden | Golden | 0.5% | 25,000 | 50 | 10 | 1.65 | warm |
| 7 | Mythic | Shadow | 0.1% | 50,000 | 150 | 15 | 1.80 | warm |

| Species | Spawn weight | Points | Body radius | Wander speed | Base flee speed |
|---------|--------------|--------|-------------|--------------|-----------------|
| Raptor | 65% | x1.0 | 5 | 16 | 20 |
| Trike | 35% | x1.5 | 7 | 10 | 13 |

Flee speed = base flee × the tier's flee x (a Shadow Raptor flees at 36 studs/s; a Fog Trike at 13).
Index entry ids: `Raptor_Fog`, `Trike_Fog`, …, `Trike_Shadow` (14 in all).
**The server only replicates a ghost's rarity when it's revealed.** Before that, clients get only its position and the
`Warm` flag, so an exploit can't read rarities from far away.

### 10.2 Population and movement (rev 4: SUPERSEDED → 26.7 fade 16 s (partly))
- **Ghosts alive:** `4 + floor(nonAfkPlayers / 2)`, max **10** (Calm, Rising, Rampage). The Surge adds **8** for its 20 s.
- **Spawn:** at a random waypoint ≥ **60** studs from every ball (or the farthest one, if none qualifies). A caught or faded
  ghost is replaced **3 s** later.
- **Wander:** move along graph edges to a random neighbour (not the previous one, unless it's a dead end) at the wander speed,
  pausing **0.4–1.2 s** at each waypoint.
- **Revealed:** the ghost **freezes for 0.5 s** (the shriek, which also covers the reveal's slow-motion), then **flees**: it always
  heads for the neighbouring waypoint farthest from the nearest ball, at its flee speed.
- **Fade:** **8 s** after its first reveal, an uncaught ghost fades out over 0.6 s and is gone (`GhostFade`).
- Ghosts are non-solid and never enter y < 88, so the flipper zone is always ghost-free.

### 10.3 The hint ladder (per viewer, measured from your own ball's surface) (rev 4: SUPERSEDED → 26.7)

| Distance | What you get |
|----------|--------------|
| > 60 | **Faint footprints**, the same for every ghost and the Rex: a trail of the last 6 prints, one every 0.5 s, each fading over 3 s. The same print shape and size for everything. |
| 25–60 | The prints are tinted **plain** (grey-green: Common or Uncommon) or **warm** (pale gold: Rare or better, *or the Rex*). Event `FootprintsNear(warm)` once per ghost. |
| ≤ 50 (Calm) / ≤ 65 (Rising), Rex only | **Rumble:** camera shake and the rumble sound, scaled by closeness. Warm with no rumble = a rare catch. Warm with a rumble = the Rex. |
| ≤ 25 (any ball) | **Reveal** (section 10.5). |

### 10.4 Catch, assist and fade (rev 4: SUPERSEDED → 26.7 ranges (partly))
- **Catch:** ball centre within `ballRadius + bodyRadius` of a revealed ghost (normal ball vs Raptor: 9; GIANT vs Trike: 19;
  tiny vs Raptor: 6.6). Any size can catch. You get the points, Fossils, Index count and the companion reactions.
  Event `GhostCatch`.
- **Assist:** at the moment of a catch, every *other* ball whose surface is within 25 of the ghost gets the Index count, the
  Mastery count, challenge credit, the tier's Fossils and the companion reactions, but **no points**. Event `Assist`.
- **Two catches in the same moment:** the first one the server receives wins; the other ball gets an Assist (it's within range).

### 10.5 The reveal escalation ("the best second in the game")
The juice is graded on every axis. **The full version** plays for the revealers (balls within 25). **A lite version** (the burst
and sound only, at half volume, 3D) plays for balls within 60. Everyone else sees only the world burst.

1. **Anticipation, 0.15 s:** the moment your own ball enters 25, the client plays a generic shimmer plus a rising whoosh
   and sends `RevealRequest`. The server replies with the rarity (round trip about 0.1 s), then step 2 plays. The shimmer
   hides the latency and builds suspense.
2. **The burst, by tier:**

| Tier | Burst (particles / radius) | Camera | Shriek pitch / stinger | Slow motion (own client only) | Nameplate | Full screen |
|------|----------------------------|--------|-------------------------|-------------------------------|-----------|-------------|
| Fog | 12 / 6, a small puff | – | 0.84 / none | – | small, 1.0 s | – |
| Moss | 20 / 8 | shake 0.05 | 0.94 / none | – | small, 1.0 s | – |
| Bone | 36 / 12, a coloured burst | punch 3° / 0.15 s, shake 0.15 | 1.00 / bell layer | – | medium slide-in, 1.4 s | – |
| Moon | 55 / 16 | punch 5° / 0.2 s, shake 0.25 | 1.12 / 2 bells | **0.35x for 0.20 s** | **slams in**, 1.6 s | – |
| Ember | 75 / 20, plus the screen edges glow orange 0.4 s | punch 6° / 0.22 s, shake 0.35 | 1.26 / 3 bells | **0.35x for 0.25 s** | slam, 1.6 s | – |
| Golden | 110 / 26, plus confetti | punch 8° / 0.25 s, shake 0.5 | 1.50 / **Golden sting** | **0.30x for 0.35 s** | slam, plus a centre card for 1.2 s | **full-screen gold flash 0.25 s** |
| Shadow | 130 / 30, inverted ink burst | punch 10° / 0.3 s, shake 0.6 | **0.67 (deep)** / **Shadow sting** + sub growl | **0.25x for 0.45 s** | slam, plus a centre card for 1.5 s | **full-screen violet-black ink vignette 0.35 s** |

- **Slow motion is client-side visual only.** The owning client scales its own sim and camera time. Remote orbs and ghosts
  play their interpolation buffer at the same scale and then catch up at 1.5x over 0.5 s. The server isn't affected.
  It's also why the ghost freezes for 0.5 s first: nobody loses a catch to the slow motion.
- The full-screen layers never cover the ball for more than 0.4 s. The nameplate then moves to the top-centre.
- **On a catch:** the "+points" float in the tier colour, the orb flashes, and the catch chime is pitched by tier. A Golden or
  Shadow **catch** sends the server banner to everyone (except game-1 clients): "NAME caught a GOLDEN RAPTOR!".
- The rarity colours (art-director's palette) must follow the usual Roblox reading order: grey, green, blue, purple,
  orange, gold, then a unique dark violet with a bright rim for Shadow. **Bone (Rare) must not be yellow or gold** (the pitch's
  "gold burst" for the tutorial Bone Raptor is replaced by the Rare colour), because the warm footprint tint is pale gold
  and Golden is gold. Blue-white is suggested; the art-director picks the hues.

### 10.6 The Ghost Rex (one per server, not collectible) (rev 4: SUPERSEDED → 26.6)
- **Hidden** like a ghost (25-stud reveal, warm prints, plus the rumble).
  - Wander speed: **12** (Calm), **16** (Rising).
  - Body radius **10**.
- **When revealed** (Calm and Rising): it **lunges** at the nearest non-GIANT revealing ball at **28 studs/s** for up to **2.5 s**.
  If nothing is gulped, it hides again 3 s after no ball is within 25, and resumes wandering.
- **GULP:** a non-GIANT ball whose centre is within `ballRadius + 10` of the Rex is gulped. **The server decides gulps** from
  the reported positions; the client doesn't report them.
  - The ball is **Held for 1.5 s** inside the jaws.
  - The lit R-O-A-R letters are wiped.
  - Then it's **spat at 160 studs/s** toward (±18, 40), the middle of the nearer flipper, so a good flip saves it. Ball save applies.
  - That player is immune to gulps for **10 s** (rev 3). Events `Gulp`, `GulpSpit`.
- **BONK:** a GIANT ball whose centre is within `12 + 10 + 2` of the Rex.
  - It pays the **Rex Jackpot** (x2 during Rampage) plus **15 Fossils**.
  - The jackpot resets to 25,000.
  - The Rex bursts and respawns **20 s** later (**6 s** during Rampage) at a waypoint ≥ 70 from every ball.
  - If it was holding a gulped ball, that ball is released with a gentle pop upward (`RexRescue`).
  - Event `RexBonk`.
- **Rex Jackpot:** starts at **25,000**, grows **150/s** while at least one non-AFK player has a ball in play, max **250,000**.
- **Game-1 balls are invisible to the server Rex** (no lunge, gulp or bonk). Change 3.
- **(rev 2) Flipper-zone safety outside Rampage:** the Rex never moves below y = **88** outside Rampage, lunges included (`Rex.CalmMinY`; the
  Rampage hunt still uses `Rex.Area`, down to y = 60). The Rex wanders and respawns only at waypoints with y ≥ **120**
  (`Rex.MinWaypointY`, so not waypoints 1-3). After a reveal the Rex roars for **1.0 s** before it can gulp
  (`Rex.GulpArmDelay`; Calm and Rising only, never in Rampage). **(rev 3)** Calm lunges last **1.0 s** (`Rex.LungeTimeCalm`;
  Rising keeps 2.5 s), so in Calm the lunge is a snap that warns rather than bites; Rising's lunge can bite. Target and ladder: section 24.3.

### 10.7 How the twist interacts with every other mechanic (rev 4: SUPERSEDED → 26.6, 26.7, 26.8 where they conflict)

| Mechanic | Interaction |
|----------|-------------|
| Flippers | Ghosts never come below y = 88, so the flip is your aiming tool for catches; the flipper zone is always safe from the Rex except during Rampage (the Rex area goes down to y = 60). (rev 2) Enforced: Rex lunges clamp at y ≥ 88 and it wanders only at y ≥ 120 outside Rampage. |
| Nudge | Tuned so you can steer about 1–2 ball widths toward or away from prints during a fall, but you can't chase a ghost by driving. |
| Bumpers and slingshots | They randomise your path; a bumper can throw you into a ghost or into the Rex. |
| Spine Ramp | While riding you can't reveal, catch or be gulped. The exit (−52, 256) is next to waypoints 13, 14 and 17, so the ramp is a ghost-hunting route (rev 3: a rare one, since the ramp is a hard shot). |
| R-O-A-R lanes | No ghosts up there (none above y = 252). A gulp wipes the letters, which is the Rex's real sting. |
| GROW | Surface distances: a GIANT reveals from 37 studs from its centre and catches easily, can't be gulped, and is the only way to bonk the Rex or the crown. |
| SHRINK | Smaller reach, harder catches, still gulpable, and the only way into the Egg Nest. |
| Egg Nest | Your ball is off the table, so it reveals nothing and can't be gulped. |
| Multiplayer | Any ball reveals for everyone. Rolling together gives assists. Friends race for the same Golden, and both get it if they're close. |
| LANTERN | A private, temporary look: it shows every ghost and the Rex within 60, with their tiers, for 5 s, to you only. It **doesn't** count as a reveal (no freeze, no flee, no fade timer). |
| Ghost Surge | +8 ghosts and x2 points: a catching frenzy. |
| Rex Rampage | The Rex is visible (the only exception to the twist) and hunting. Ghosts are unchanged. |
| Ball save and kickback | Unaffected. A gulp-spit drain is still saved by an active ball save. |
| Game 1 | The server Rex doesn't exist for you; your private Rex Echo does. |

---

## 11. The bonus: size-changing potions and the Egg Nest

### 11.1 Potions (rev 4: SUPERSEDED → 26.8 (partly))
- **Pedestals:** P1 and P2 always; P3 with ≥ 6 non-AFK players. Each holds one flask. **First touch wins** (the server
  decides). A new flask appears **12 s** after one is taken. The type is rolled per spawn: **GROW 55% / SHRINK 45%**.
  Shown to everyone. Touch = the ball centre within `ballRadius + 3` of the flask.
- **GROW (10 s, radius 12):** bumper points x2; you can shove other balls; you can't be gulped; you're the only size that can
  bonk the Rex or the crown; you can't fit the lanes, outlanes, ramp or eyes.
- **SHRINK (10 s, radius 1.6):** kicks x1.3; flipper shots x0.9; you fit the **eye tunnels**; you can still be gulped.
- **MEGA GROW (15 s, radius 12):** an egg reward, otherwise the same as GROW.
- **Drinking while already sized:** the same type refreshes the full duration. The other type replaces it (GIANT ↔ tiny).
- **Client feel:** the touch effect plays at once; the size change applies when the server confirms (about 0.1 s,
  hidden by a 0.25 s "glug" animation). If denied (someone else got it first), the effect fizzles. Event `PotionDenied`.

### 11.2 GIANT shove (Should)
A GIANT ball within `12 + otherRadius + 2` of another ball (that isn't in a game-1 game, the plunger, ramp, Nest or Held)
shoves it: the server sends that client an impulse of **120 studs/s** directed away from the giant, with the direction's y
component clamped to ≥ −0.2 so nobody is shoved straight into the drain. There's a 1.0 s cooldown per pair. Events
`GiantShove` and `Shoved`.

### 11.3 Eye tunnels → Egg Nest (scripted, 3.3 s)
- **Entry:** a SHRINK ball touches the Nest Skull inside an eye sector. Event `EyeEnter`. There's a **Nest cooldown of 8 s**
  per player after leaving, during which the eyes behave like the rest of the bumper.
- **Sequence:**

| t (s) | What happens |
|-------|--------------|
| 0.0 | Tunnel: the orb is pulled into the eye socket (0.5 s); the camera follows. The size timer pauses. |
| 0.5 | Nest: the camera cuts to the Nest room. Three eggs sit in a glowing nest. |
| 0.9, 1.7, 2.5 | The ball rolls into egg 1, 2, then 3. Each **cracks** (`EggCrack`): +2,000 points and its reward pops up. **Tapping FLIP cracks the next egg early** (at least 0.3 s apart). |
| last egg + 0.8 | Exit: the ball comes out of the skull's mouth at (0, 210) with velocity (random −45…45, −100). `NestExit`. |

- **Egg rewards** (rolled by the server when it validates `EyeEnter`; each egg separately):

| Reward | Chance | Rule |
|--------|--------|------|
| +25 Fossils | 50% | credited at once |
| +1 LANTERN charge | 15% | at 3 charges, it becomes +25 Fossils |
| MEGA GROW | 25% | applied after the exit, when the giant circle fits; a second one in the same visit doesn't stack |
| +1 ball | 10% | at most 1 per game; after that, it becomes +25 Fossils |

- **(rev 1) Game 1 and early stages:** in game 1 the +25 Fossils and +1 LANTERN egg rewards are granted silently (no reward
  pop; the egg shows only "CRACK! +2,000"), because Fossil amounts and the LANTERN are hidden in game 1. MEGA GROW and +1 ball
  pop normally. LANTERN charges earned before onboarding stage 3 are saved but the button stays hidden until the hub after
  game 3 introduces it.

---

## 12. Haunt Cycle, medals, Podium and crown (Should)

### 12.1 The cycle (server-wide, 308 s, `Cycle.*`) (rev 4: SUPERSEDED → 26.1)

| t (s) | Phase | What happens |
|-------|-------|--------------|
| 0–120 | **Calm** | Normal ghosts. Rex wander 12, rumble range 50. |
| 120–140 | **Ghost Surge** | Fog density x1.6; **+8 ghosts** spawned over 1 s; **all points x2** (not the jackpot, the crown or the Echo). At 140 the unrevealed surge ghosts fade; revealed ones keep their 8 s timers. |
| 140–270 | **Rising** | Rex wander 16, rumble range 65. The cycle bar reads "REX RAMPAGE in M:SS". At 265 s: `RampageWarning` (rumble for everyone). |
| 270–300 | **REX RAMPAGE** | The Rex is **visible to everyone** (except game-1 clients) and **hunts**: every 2 s it retargets the nearest non-GIANT ball in play (not in game 1, not in the plunger, ramp or Nest, not gulp-immune) and moves straight at it at **30 studs/s** inside the Rex area. **3 GROW flasks** at RP1–3 (no respawn; gone at 300). **Jackpot x2.** |
| 300 | snapshot | Cycle points freeze for the Podium. The medal summary. |
| 300–308 | **Medals + Podium** | 8 s. Podium if ≥ 2 non-AFK players (12.3). Points scored now count toward the next cycle. Then t = 0. |

- **Cycle points:** every point a player earns while the cycle window is open, across games (Rex Echo excluded). A Crown
  Steal moves cycle points from the victim to the thief.
- **The cycle bar** (from game 2): phase name + countdown + next medal ("Silver in 6,200").

### 12.2 Cycle Medals
- **Bronze 15,000 / Silver 40,000 / Gold 80,000** cycle points.
- Each pays **+20 / +40 / +80 Fossils** the moment you reach it (reaching Gold in one cycle pays all three, 140 in total).
  Event `MedalEarned(tier)`.
- Solo and multiplayer alike.
- At 300 s a solo player sees their medal plus "Cycle best: 52,300 (yours)" instead of the Podium.
- **Tuning target:** a median player reaches Bronze; Gold takes skill.

### 12.3 Podium (rev 4: SUPERSEDED → 26.5 (partly))
- At 300 s, if ≥ 2 non-AFK players are in the server: the top 3 by cycle points (at least 1,000 each) get **+100 / +60 / +30
  Fossils**.
- Their avatars (from `Players:CreateHumanoidModelFromUserId`, in a pcall; the fallback is a neutral bone-white figure
  with a name tag) stand on the cliff podium with crowns and a banner.
- **They stay until the next Podium.** Event `Podium`.

### 12.4 Crown and Crown Steal (rev 4: SUPERSEDED → 26.5 eligibility (partly))
- **Exists only while ≥ 2 non-AFK players are in the server.**
- **Holder:** the eligible player with the most cycle points (at least 2,000). **Eligible** = in game 2 or later, not AFK,
  with a ball in play (a leader in the hub temporarily passes the crown to the next eligible player).
- The holder is re-evaluated every 0.5 s. A normal pass needs the current holder to have held it ≥ 3 s (no flicker).
- **The look:** a crown on the orb and a tall gold **light pillar** (Beam, visible from anywhere on the table). While you're
  GIANT, a **HUD edge arrow** points to the crown.
- **CROWN STEAL:** a GIANT ball whose centre is within `12 + victimRadius + 2` of the crowned orb.
  - The thief takes `max(500, floor(10% × the victim's cycle points))`, capped at what the victim has, plus **+2,500 game points**.
  - Both balls are pushed apart at 140.
  - The victim gets a **5 s shield**, and the same thief can't steal from the same victim again for 10 s.
  - **Game scores and bests are never reduced.**
  - Events `CrownSteal`, `CrownShield`, `CrownGain`, `CrownLost`.
- **First appearance for a player in game 2+:** one prompt, "The leader wears the crown. GIANTS can steal it!" (`CrownAppear`).

---

## 13. Ghost Dino Index, companions and Mastery

### 13.1 Index (rev 4: SUPERSEDED → 26.3 for access (partly))
- 14 entries; per-entry count = catches + assists.
- **Index panel** (from the hub): a 2 × 7 grid (Raptor row, Trike row; tiers left to right). Missing entries are silhouettes with
  their odds ("1 in 308"). Owned entries show their count and stars. There's a header "9/14" and "Squad bonus +N% Fossils".
- **Index unlock skins** (free, auto-owned, with a toast): **Fern Orb** at 5 entries, **Wisp Orb** at 10, **Spectral Orb** at 14.

### 13.2 Companions
- **(rev 1) Player-facing word:** players see "squad" ("YOUR SQUAD", "ADD TO SQUAD", "Squad bonus", "Squad earned you +N"). "Companion" stays the code and design term.
- Equip up to **3 different owned entries** (tap a card in the Index). They orbit your orb, and everyone sees them.
- Each adds **its tier's companion %** (1/2/3/5/7/10/15) **+1% per Mastery star** to your Fossils (section 16.1). The sum is the
  "squad bonus", max 3 × 18% = 54%.

### 13.3 Graded companion reactions (on each of your catches and assists)
Each equipped companion checks the caught entry and plays **only its best match**:

| Match | Reaction | Fossils | Event |
|-------|----------|---------|-------|
| Same species, different tier | a **silent sparkle** on that companion | **+1** | `CompanionSparkle(slot)` |
| Same tier, different species | a **spin + chirp** | **+tier #** (Fog 1 … Shadow 7) | `CompanionChirp(slot, tier)` |
| Same entry (species and tier) | a **big spin + "SQUAD MATCH!"** toast (once per event, however many companions match) | **+10** | `SquadMatch(slot)` |

The Fossils go into the game's "Squad earned you +N" line (rev 1). Example: with Fog Raptor, Bone Trike and Moon Raptor
equipped, catching a Bone Raptor gives a sparkle (+1), a chirp (+3) and a sparkle (+1), so +5.

### 13.4 Mastery stars (Could)
- Bronze / silver / gold at **1 / 10 / 50** counts per entry (42 stars in all). They pay **10 / 50 / 200 Fossils** at once.
- Each star adds +1% to that entry's companion bonus.
- The star tier shows on the Index card border and as a ring colour on the companion. Event `MasteryStar`.

### 13.5 Bad-luck protection and Lures (Should)
- **Counters** (saved; they count catches and assists):
  - `pityEpic`: active only until the player's first Epic-or-better ever. At **12**, a Lure (Epic+) spawns.
  - `pityLegendary`: always active. Resets on any Legendary+ credit. At **150**, a Lure (Legendary+) spawns.
- **Lure ghost:**
  - **Private:** only its owner sees it, reveals it or can catch it, and it doesn't count toward the ghost cap.
  - Its tier is rolled from the allowed tiers using their relative odds (Legendary+: Ember 82.9%, Golden 14.3%, Shadow 2.9%).
  - It spawns at a waypoint 40–80 studs from the ball, with warm prints, and flees normally.
  - If it fades, it re-hides and relocates 6 s later. It never expires, and it carries over to the next game (saved as
    `lurePending`).
  - Event `LureSpawn(kind)`.
- **Rare Lure** (streak day 7): the same, rolled over Rare+ (Bone 56%, Moon 30%, Ember 11.6%, Golden 2%, Shadow 0.4%),
  spawning **15 s** after your first launch of the next game.

---

## 14. Social (Should)

- **Friend Boost:** +10% Fossils per Roblox friend in the server, max +30%.
  - The server checks `Player:IsFriendsWith` in a pcall when a player joins and caches the result per pair.
  - A game uses the **highest** friend count present at any moment during it.
  - Slide-in "FRIEND BOOST +20%!" when a friend joins (`FriendBoost`).
- **Catch Assists:** section 10.4.
- **INVITE button** (hub, from the hub after game 2):
  - Shown only while the Friend Boost is below +30% and `SocialService:CanSendGameInviteAsync` returns true.
  - Label: "Invite a friend: +10% Fossils". One tap calls `SocialService:PromptGameInvite(player)`.
  - Also shown on the OTHERS_GAME challenge card (rev 3). Event `InviteOpened`.
- **Server banners:** Golden and Shadow catches, Rex bonks ("NAME bonked the Rex! +61,500"), Crown Steals. All are hidden
  for game-1 clients.
- **Live board** (cliff, plus Roblox leaderstats "Best" and "Cycle"): players by cycle points, with their bests.
- **Global top 10** (cliff): an OrderedDataStore of best scores, refreshed every 120 s. Writes at most once per 60 s per
  player, only when the best improves.

---

## 15. LANTERN (Could)
- **Use:** shows every ghost and the Rex within **60 studs** of your ball, with tier outlines, **for 5 s**, to you only. Event
  `LanternUse`.
- **Charges:** max **3**, with a **10 s** cooldown between uses. An extra charge at 3 becomes +25 Fossils.
- **Sources:** Egg Nest (15% per egg), streak day 4, all 3 daily challenges done, and one free charge at the hub after game 3.
- **Tuning rule** (pitch): if playtests show it used constantly, cut charge sources before anything else.

---

## 16. Economy: Fossils and the Fossil Shop (rev 1: was "Bone Shop")

### 16.1 Fossils per game (one formula, server-side)
```
scoreFossils   = min(floor((gameScore − echoPoints) / 200), 1500)
base           = scoreFossils + Σ catch Fossils + Σ assist Fossils + 15 × serverRexBonks
companionBonus = floor(base × squadPct) + Σ reaction Fossils (13.3)
subtotal       = base + companionBonus
friendBonus    = floor(subtotal × 0.10 × min(3, maxFriendsDuringGame))
gameFossils    = subtotal + friendBonus
if game had ≥ 15 FLIP presses: gameFossils = max(gameFossils, 20)        -- "Minimum reward" line
game 1:  gameFossils = clamp(gameFossils, 160, 180)   -- shortfall shown as "First game bonus +N"
game 2:  gameFossils += max(0, 200 − (balance + gameFossils))  -- "Welcome bonus +N"
```
- **Paid on top** (credited live, and listed on the hub as "also earned this game"): medals, Mastery stars, egg Fossils,
  Podium, challenges and the streak.
- Leaving mid-game pays the formula (no minimum, no onboarding bonus).
- **Hub lines, in order:**
  1. Score → N
  2. Catches (n) → N
  3. Assists (n) → N
  4. Rex bonk → N
  5. "Squad earned you +N" (rev 1)
  6. Friend Boost +X% → N
  7. First game / Welcome bonus
  8. Minimum reward
  9. **Total**
  10. Then: medals, stars, eggs, Podium, challenges
  11. The new balance

  Lines that are 0 are hidden.

### 16.2 The Fossil Shop (rev 1) (15 items, `Shop.Items`; cosmetic only; no Robux) (rev 4: SUPERSEDED → 26.4 adds abilities (partly))

| # | id | Working name | Type | Price |
|---|----|--------------|------|-------|
| 1 | `orb_ivory` | Pearl Orb (rev 1) | orb | **200** |
| 2 | `orb_swampglass` | Swamp Glass Orb | orb | 450 |
| 3 | `trail_mist` | Mist Trail | trail | 600 |
| 4 | `orb_lavalamp` | Lava Lamp Orb | orb | 800 |
| 5 | `orb_firefly` | Firefly Orb | orb | 1,200 |
| 6 | `trail_spark` | Spark Trail | trail | 1,500 |
| 7 | `orb_storm` | Storm Orb | orb | 1,800 |
| 8 | `orb_meteor` | Meteor Orb | orb | 2,600 |
| 9 | `trail_smoke` | Volcano Trail (rev 1) | trail | 3,000 |
| 10 | `orb_glacier` | Ice Age Orb (rev 1) | orb | 3,600 |
| 11 | `orb_aurora` | Aurora Orb | orb | 5,000 |
| 12 | `trail_starfall` | Starfall Trail | trail | 8,000 |
| 13 | `trail_comet` | Great Comet Trail (prestige) | trail | 12,000 |
| 14 | `orb_magmaheart` | Magma Heart Orb (prestige) | orb | 20,000 |
| 15 | `orb_nightglass` | Night-Glass Orb (prestige) | orb | 30,000 |
| – | `orb_fern` / `orb_wisp` / `orb_spectral` | Fern / Wisp / Spectral Orb | orb | Index 5 / 10 / 14 (free) |
| – | `orb_classic` / `trail_none` | Classic Orb / no trail | defaults | owned |

- **Naming rule** (for the narrative-designer, who may rename): no cosmetic name may contain Fog, Moss, Bone(s), Moon, Ember,
  Gold(en), Shadow, Fossil(s), Raptor, Trike, Rex or Crown. Trails may not look like footprints (that's the twist's cue).
  Orb skins may not use a rarity colour as their single dominant colour (art-director).
- **Rules:** the shop opens at the hub after game 2. Buying is validated by the server (item exists, not owned, enough
  Fossils, shop unlocked). There's one orb slot and one trail slot.

### 16.3 Pacing table (solo, no friends; a model to verify against playtest telemetry)
Assumptions: a game takes 2.6 min early and 3.8 min late, plus 0.35 min on the hub. About 5 catches per game. Scores of
about 22k (game 5), 30k (game 10), 45k (game 40) and 65k (game 160). Companion % grows from 0 to about 30%. Dailies are done
once per 45 minutes of play (one "day"). Purchases are made in price order.

| Playtime | ≈ Games played | Fossils per game (formula + medals) | Cumulative Fossils earned |
|----------|----------------|-------------------------------------|---------------------------|
| 5 min | 2 | 160 (game 1), then ~120 + Welcome bonus | ~310 |
| 30 min | 10 | ~165 | ~2,000 |
| 60 min | 20 | ~205 | ~4,500 |
| 120 min | 38 | ~270 | ~9,400 |
| 300 min | 87 | ~360 | ~27,000 |
| 600 min | 163 | ~445 | ~62,000 |
| 900 min | 236 | ~485 | ~99,000 |

**When each item becomes affordable** (buying in order):

| Item | Price | Game | Playtime |
|------|-------|------|----------|
| Pearl Orb (rev 1) | 200 | 2 | 6 min |
| Swamp Glass Orb | 450 | 3 | 9 min |
| Mist Trail | 600 | 6 | 18 min |
| Lava Lamp Orb | 800 | 11 | 33 min |
| Firefly Orb | 1,200 | 15 | 46 min |
| Spark Trail | 1,500 | 22 | 68 min |
| Storm Orb | 1,800 | 29 | 1.5 h |
| Meteor Orb | 2,600 | 38 | 2.0 h |
| Volcano Trail (rev 1) | 3,000 | 46 | 2.5 h |
| Ice Age Orb (rev 1) | 3,600 | 57 | 3.2 h |
| Aurora Orb | 5,000 | 71 | 4.0 h |
| Starfall Trail | 8,000 | 91 | 5.3 h (alone: affordable at about 2.3 h) |
| Great Comet Trail | 12,000 | 119 | 7.1 h |
| Magma Heart Orb | 20,000 | 161 | 9.9 h |
| Night-Glass Orb | 30,000 | 221 | **14.0 h (the whole shop)** |

With 2–3 friends (+20–30%) and assists, everything is about 25–35% sooner.

### 16.4 RNG pacing table (about 5 catches per game, solo; assists make it faster)

| Milestone | Chance per catch | Median catches | ≈ Games (median) | Target | Notes |
|-----------|------------------|----------------|------------------|--------|-------|
| First Rare+ | 25% | scripted | game 1 | game 1 | the tutorial Bone Raptor |
| First Epic+ | 11% | 6 | game 2 | game 1–2 | **guaranteed by catch 12** (Epic pity) |
| First Legendary+ | 3.5% | 19 | game 4 (~13 min) | ≤ 30 min | 90% by catch 65 (~40 min) |
| First Golden+ | 0.6% | 115 | game 23 (~1.3 h) | ~2 h | mean 167 catches (~1.9 h) |
| Golden Raptor / Golden Trike | 1 in 308 / 1 in 571 | – | – | – | |
| First Shadow | 0.1% | 693 | game 139 (~8.5 h) | long chase | |
| Shadow Raptor / Shadow Trike | 1 in 1,538 / 1 in 2,857 | – | – | – | |
| Index 14/14 | – | ~2,600 (mean ~3,400) | ~520 games (~32 h solo) | the long tail | assists in a busy server roughly halve it |
| Legendary guarantee | – | – | – | – | P(150 catches with no Legendary+) ≈ 0.5%, a safety net |

**Tuning rule (from the rater):** if telemetry misses these targets, **change the spawn counts (`Ghost.BaseCount`,
`Ghost.PerTwoPlayers`, `Ghost.RespawnDelay`), never the odds.** The odds are shown to players.

---

## 17. Retention: streak, dailies, Next Goal, the hub

### 17.1 Login streak (7 days)
- **The day** = the UTC day number (`os.time() // 86400`).
- **On join:**
  - if `lastStreakDay == today − 1`: day + 1;
  - if `== today`: nothing;
  - otherwise: day 1.

  After day 7 it loops back to day 1 (the total streak count keeps going: "Streak 12").
- **Rewards:** Day 1 **50**, 2 **75**, 3 **100**, 4 **100 + 1 LANTERN**, 5 **150**, 6 **200**, 7 **300 + Rare Lure**.
- **The chest popup:** shown on the hub when you join with gamesPlayed ≥ 2. For a brand-new player it waits until the hub after game 2.
  Event `StreakClaim(day)`.

### 17.2 Daily challenges (3 a day from 12)
- **Refresh:** 00:00 UTC.
- **Each day's set:** 1 Easy + 1 Medium + 1 Hard, picked by an RNG seeded with `userId + dayNumber` (stable for the day).
- **Rewards:** Easy **50**, Medium **75**, Hard **100**. **All 3 done: +100 Fossils + 1 LANTERN** (`ChallengesAllDone`).
- **Counting starts in game 1** (hidden until the hub after game 3, which shows the progress so far).

| id | Working text | Target | Difficulty | Counts |
|----|--------------|--------|------------|--------|
| `CATCH_5` | Catch 5 ghosts | 5 | Easy | catches + assists |
| `SKILL_SHOT` | Hit a Skill Shot | 1 | Easy | `SkillShot` |
| `POTIONS_4` | Drink 4 potions | 4 | Easy | GROW / SHRINK / MEGA GROW |
| `RAMP_1` | Ride the Spine Ramp | 1 | **Hard** (rev 3; was RAMP_3 Easy, about 15 games at the v47 ramp rate; stays Hard after T4) | `RampRun` |
| `OTHERS_GAME` | Play a game with others | 1 | Easy | (rev 3; was FRIEND_GAME) a finished game with ≥ 2 non-AFK players in the server at its end (the card shows INVITE) |
| `CATCH_RARE` | Catch a Rare or better ghost | 1 | Medium | catches + assists of tier ≥ 3 |
| `PERFECT_3` | Get 3 Perfect Flips in a row | 3 | Medium | consecutive flip hits that are all Perfect (a non-Perfect flip hit resets; misses don't) |
| `GIANT_BUMPERS_15` | Hit 15 bumpers while GIANT | 15 | Medium | |
| `MEDAL_SILVER` | Earn a Silver medal | 1 | Medium | |
| `REX_BONK` | Bonk the Ghost Rex | 1 | Hard | the server Rex only |
| `ROAR_2` | Light R-O-A-R twice in one ball | 2 | Hard | progress = the best in one ball |
| `EGGS_2` | Crack 2 eggs | 2 | Hard | |

During play a counter tick shows a slide-in ("Catch 5 ghosts: 3/5", `ChallengeTick`). The challenges card shows a countdown,
"New challenges in 5h 12m".

### 17.3 Next Goal (always exactly one line, never empty)
- **The candidates** (from systems already unlocked), each scored as **estimated games to reach it**:

| Candidate | Text | Estimated games |
|-----------|------|-----------------|
| **Shop** | "{item}: {n} Fossils to go" (the cheapest unowned item) | gap / average Fossils per game (the last 5 games; default 150) |
| **Index** | "Index {n}/14: find {most likely missing entry}!" (rev 1) | `1 / (Σ odds of missing entries × catches per game)` |
| **Mastery** (Could) | "{entry} {Silver star}: catch {k} more" (rev 1) | `k / (entry odds × catches per game)`; the smallest across entries |
| **Medal** (from game 2) | "{Silver} medal: {pts} more this cycle" | only if ≥ 60 s of the cycle is left and pts ≤ 2 × average game score; pts / average game score |

- **Pick the smallest.** Ties go in the order shop, Index, Mastery, medal. The fallback is "Beat your best: {best}".
- **Overrides:**
  - If you can afford a shop item and the shop is unlocked: "You can buy {item}! Open SHOP" (rev 1).
  - **Hub after game 1: always the shop line** ("Pearl Orb: 40 Fossils to go") (rev 1).
  - Hub after game 2: "You can buy Pearl Orb! Open SHOP" (rev 1).

### 17.4 "Come back tomorrow" (from the hub after game 2)
- One line under the Next Goal: "Tomorrow: Day {d+1} chest: {fossils} Fossils{ + LANTERN}{ + Rare Lure}".
- Once the challenges are unlocked: "New challenges in {h}h {m}m" on the challenges card. When all 3 are done, it moves to
  the hub line.

### 17.5 The results hub, by onboarding stage (rev 4: SUPERSEDED → 26.1 results card, 26.3)

| Stage (games finished) | Shows |
|------------------------|-------|
| 1 | the score; Fossils count-up; **INDEX (glowing)**: "1/14! Add Bone Raptor to your squad!" (rev 1); Next Goal (shop line); PLAY AGAIN |
| 2 | + "X points from your best" / NEW BEST; **FOSSIL SHOP** ("The FOSSIL SHOP is open!", Next Goal "You can buy Pearl Orb! Open SHOP") (rev 1); **streak chest** (day 1); **INVITE**; the "come back tomorrow" line |
| ≥ 3 | + the **challenges card** (with the countdown); a **free LANTERN** with one line explaining it ("Tap the lantern to see nearby ghosts for 5 s") |

### 17.6 Auto PLAY AGAIN (Could) (rev 4: SUPERSEDED → 26.1 (cut))
From the hub after game 3 onward: PLAY AGAIN shows a 15 s ring and starts automatically, unless a panel is open or the player
has had no input in the last 60 s.

---

## 18. Onboarding and the scripted first game (rev 4: SUPERSEDED → 26.11 (entire section))

### 18.1 Stages
- **Game 1:** teaches only launch + skill shot, FLIP, footprints → reveal → catch, GROW, and the Rex Echo bonk. That's one prompt
  each, **exactly 5 prompts** with ids `Launch`, `Flip`, `Footprints`, `Potion`, `Giant` (rev 1), and **no other toasts**.
  Each prompt stays up until its beat completes (or 6 s), then slides out; prompts never stack.
- **Hidden in game 1:** the cycle bar, the crown, banners, daily slide-ins, LANTERN, Index or Fossil popups, the streak chest, the
  jackpot and the server Rex.
- The world still runs (Surge fog, other players and their ghosts).
- Stages 1–3 are as in section 17.5. **Game 2** shows the cycle bar with one prompt at its first launch: "Every 5 min:
  REX RAMPAGE! Earn medals." The crown introduces itself the first time it appears.

### 18.2 The scripted first game (client-driven beats, server-validated once per account)

| Beat | Trigger | What happens | Fallback |
|------|---------|--------------|----------|
| **Swoop** (0–4 s) | join with gamesPlayed = 0 | The camera swoops from the moonlit rim over the foggy table. A client-only demo orb flies off the Spine Ramp, and a client-only Rex (the Echo model) flickers beside it and fades. Title card: "BE THE PINBALL! Ghost Rex". | Skippable by a tap after 3.0 s |
| **1 Launch** | ball in the plunger | Lane O lit; window 0.45–0.85; charge time 1.6 s. Prompt `Launch`: "HOLD... let go in the GREEN!" (rev 1) → SKILL SHOT +5,000 | AFK rules (8 s pulse, 20 s auto-launch) |
| **2 Flip** | first time the ball comes down to y < 95 within 30 of a flipper | The FLIP button pulses. Prompt `Flip`: "TAP to FLIP!" (rev 1). **First-flip assist:** the sim runs at 0.5x until the first flip hit, or for 2.0 s at most. The Perfect window is 0.12 s. | A drain is saved (game-1 rule) |
| **3 Twist** | 1.5 s after the first flip hit, or 18 s after the launch | A **private tutorial ghost** (Bone Raptor) appears as warm footprints at whichever of waypoints 8/9/10 is nearest the ball's x. Prompt `Footprints`: "Footprints = INVISIBLE ghost! Roll in!" (rev 1) It reveals at 30, **doesn't flee**, drifts toward the ball's x at 8 studs/s along the row, has a body radius of 10 and never fades. Catch → the full **Rare** reveal and catch → +2,500, Index credit. | Not caught in 15 s: it moves to waypoint 2 (0, 96), just above the flippers |
| **4 GROW** | 2.0 s after the catch | A **private GROW flask** appears, with prompt `Potion`: "Grab the GROW potion!" (rev 1). It appears 30 studs ahead of the ball along its velocity (clamped to x ∈ [−50, 50], y ∈ [90, 230], ≥ 14 from geometry), with a **magnet**: within 30 studs it pulls the ball at 120 studs/s². GROW lasts **16 s** in this beat. On drink, prompt `Giant`: "GIANT! Now BONK the Ghost Rex!" (rev 1) | Not drunk in 10 s: it re-spawns by the same rule |
| **5 Rex Echo** | 1.0 s after GROW | The rumble ramps up over 1.5 s. The **Echo** fades in (0.4 s, roar) at the waypoint ≥ 50 from the ball (upper half preferred) and charges the ball in a straight line at 26 studs/s; bonk radius 12 + 14. **BONK! REX JACKPOT +25,000**, confetti, flash. | With < 3 s of GROW left: the GROW timer stops at 2 s and the Echo homes in at 60 studs/s until it bonks |
| **6 Free play** | after the bonk | No more prompts. Ball save is 20 s; **(rev 3) this is the last ball (plus any extra ball already earned): the first unsaved drain ends game 1**; the kickbacks follow the normal ROAR-armed rule (rev 2); normal ghosts, potions and the Egg Nest are all live. | Bonk never comes: the server fallback (5.8, 20 s overdue / 240 s) starts free play without the jackpot |
| **End** | game over | Hub stage 1: about 160 Fossils count up; INDEX glows; "Pearl Orb: 40 Fossils to go" (rev 1); PLAY AGAIN. **(rev 2)** No best score, no NEW BEST and no `recentGames` entry from game 1. | |

- **Server validation:** `TutorialCatch` and `EchoBonk` are each accepted once per account (gamesPlayed = 0 and
  `tutorialEchoDone == false`), with the ball within the beat's radius of the reported Echo/ghost position + 10.
  (rev 2) A refused beat (`TutorialAck{ok=false}`) re-arms on the client, so the player can retry it instead of being stuck.
- The private ghost and the Echo are rendered only on the new player's client.
- **Leaving during game 1:** if the Echo was bonked, game 1 counts as played (gamesPlayed = 1). If not, game 1 replays on
  the next join.
- **(rev 2) Length budget:** Swoop 4 s + launch about 5 s + Flip/Twist/catch about 30-45 s + GROW/Echo about 20 s puts the
  bonk at about 1:30. **(rev 3)** After the Echo (or the fallback) game 1 has **one ball left**: it ends on the first lost ball
  (a 20 s ball save still applies; an extra ball earned before the Echo is kept). Measured median about 285 s; 262-318 s with no beats.

---

## 19. Server validation (anti-cheat)

The client owns its ball's motion, so a hacked client could play "perfectly". The server's job is to make scoring
impossible without the ball actually being there, and to cap rates.

**Ball reports (15 Hz):**
- speed ≤ 300 × 1.15;
- the distance moved since the last report ≤ `300 × Δt × 1.3 + 6` (except on allowed jumps: plunger reset, ball save,
  ramp exit, Nest exit, kickback, gulp spit, and impulses the server sent);
- the position inside the table bounds;
- the sim state consistent with the server's state (for example, it can't be in Play while the server has it Held).

Each violation is a strike. **3 strikes in 10 s** → the ball is reset to the plunger and all events in that window are
discarded.

| Event (client → server) | The server accepts it if… | Rate cap |
|--------------------------|---------------------------|----------|
| `Launch(charge)` | state = Plunger; 0.15 ≤ charge ≤ 1 | 1 per plunger visit |
| `Flip(down/up)` | always (used for AFK, the minimum reward and Perfect) | 20/s |
| `BumperHit(id)` | the last reported ball centre is within r_bumper + r_ball + 8 of that bumper | 1 per 0.12 s per bumper; 12/s in total |
| `SlingHit(side)` | the ball within 10 of the kicking face | 1 per 0.15 s per side |
| `LaneRoll(lane)` | the ball within the lane's x range ± 4 and y ∈ [260, 300] | 1 per 0.5 s per lane |
| `SkillShot` | it's the lit lane, ≤ 4.0 s after the server-logged launch, with no other scoring event in between | 1 per ball |
| `PerfectFlip` | a `Flip(down)` ≤ 0.15 s earlier; the ball within 34 of a flipper pivot | 1 per press |
| `RampEnter` | the ball was reported inside the channel box (x ∈ [−74, −58], y ≥ 150) in the last 0.3 s | 1 per 1.1 s |
| `RevealRequest(ghostId)` | the ball's surface within 25 + 8 of the server's ghost position | per ghost, once |
| `GhostCatch(ghostId)` | the ghost exists and is revealed; the distance ≤ r_ball + r_body + 8 (ghost positions are the server's; the 8 covers interpolation) | 3/s |
| `PotionTouch(pedestal)` | a flask is present; the ball within r_ball + 3 + 6 | first one wins |
| `EyeEnter(eye)` | the server-known size is SHRINK; the ball within 6 of that eye's centre; the Nest cooldown is over | 1 per 8 s |
| `EggCrack(i)` | the player is in the Nest (validated `EyeEnter` ≤ 4 s ago); egg i not yet cracked this visit | 3 per visit |
| `NestExit` | ≥ 1.0 s after `EyeEnter` | – |
| `RexBonk` | the server-known size is GIANT; the ball within 24 + 8 of the server Rex; not in game 1 | 1 per Rex life |
| `GiantShove(target)` / `CrownTouch(target)` | GIANT; both balls' last reports within 12 + r_other + 10 | 1 per 1.0 s per pair |
| `KickbackFire(side)` | armed (server-known); the ball in that outlane's box ± 6 | 1 per arming (unlimited in game 1) |
| `Drain` | always accepted; **the server decides ball save** from its own launch time | – |
| `TutorialCatch`, `EchoBonk` | section 18.2 | once per account |
| `LanternUse` | charges > 0; cooldown over | 1 per 10 s |
| Shop, equip, companion, claim | the item, ownership, price and stage checks | 5/s |

**Server-decided (never reported):** gulps, Rex movement, ghost movement and rarity, potions spawned and taken, size
timers, the jackpot, cycle phases, the crown and steals, medals, the Podium, egg rewards, all points and all Fossils.

**Points-rate sanity:** table points (bumpers, slings, lanes) above 6,000 per second (pre-multiplier, averaged over 3 s)
are discarded.

---

## 20. Named gameplay events

The narrative, audio, UI and VFX owners key their text, sounds and effects to these names. **Src:** C = the owning
client's sim (local feedback is instant), S = the server (broadcast to the listed clients). Payload fields are in brackets.

**Table and ball**

| Event | Src | Payload | Who sees or hears it |
|-------|-----|---------|----------------------|
| `IntroSwoop` | C | – | self |
| `BallReady` | S | ballNumber, ballsLeft, litLane | self |
| `ChargeStart` / `ChargeInWindow` | C | charge | self |
| `Launch` | C | charge | self |
| `SkillShot` | S | lane | self |
| `Flip` / `FlipRelease` | C | – | self |
| `PerfectFlip` | C (confirmed by S for points) | streak | self |
| `BumperHit` | C | bumperId (L, R, Nest), giant, tiny | self (others see the flash) |
| `SlingHit` | C | side | self |
| `LaneLit` | S | letterIndex 1–4 | self |
| `RoarComplete` | S | newMultiplier | self |
| `RampEnter` / `RampRun` | C / S | combo | self |
| `KickbackFire` | C | side, silent | self |
| `BallSave` | S | – | self |
| `Drain` | C | ballsLeft | self |
| `ExtraBall` | S | – | self |
| `StuckKick` / `BallRescue` | C | – | self |
| `GameStart` | S | gameNumber | self |
| `GameOver` | S | score, isNewBest | self |
| `NewBest` | S | score | self |

**Ghosts**

| Event | Src | Payload | Who sees or hears it |
|-------|-----|---------|----------------------|
| `FootprintsNear` | C | ghostId, warm | self |
| `RexRumble` | C | c (0–1) | self, continuous |
| `RevealAnticipation` | C | ghostId | self |
| `GhostReveal` | S | ghostId, species, tier, witnessLevel (full/lite/none) | all |
| `GhostFlee` | S | ghostId | all |
| `GhostFade` | S | ghostId | all |
| `GhostCatch` | S | species, tier, points, fossils | catcher (others see the ghost vanish) |
| `Assist` | S | species, tier, fossils | assister |
| `IndexNew` | S | entryId, n/14 | self (queued until the hub in game 1) |
| `CompanionSparkle` / `CompanionChirp` / `SquadMatch` | S | slot, tier, fossils | self (others see the spin) |
| `MasteryStar` | S | entryId, star | self |
| `LureSpawn` | S | kind | self |
| `ServerBanner` | S | kind (Golden, Shadow, RexBonk, CrownSteal), playerName, detail | all except game-1 clients |

**Rex**

| Event | Src | Payload | Who sees or hears it |
|-------|-----|---------|----------------------|
| `RexReveal` / `RexLunge` | S | – | all except game 1 |
| `Gulp` | S | victim | all except game 1 |
| `GulpSpit` | S | victim | all except game 1 |
| `RexBonk` | S | player, jackpot, rampage | all except game 1 |
| `RexRescue` | S | rescuer, rescued | all except game 1 |
| `RexRespawn` | S | – | all except game 1 |
| `RexEchoAppear` / `RexEchoBonk` | C | – | self (game 1) |

**Potions and the Nest**

| Event | Src | Payload | Who sees or hears it |
|-------|-----|---------|----------------------|
| `PotionSpawn` | S | pedestal, type | all |
| `PotionGrow` / `PotionShrink` / `PotionMegaGrow` | S | player, duration | all (self gets the full effect) |
| `PotionDenied` | S | pedestal | self |
| `SizeWarning` / `SizeEnd` | S | – | self |
| `GiantShove` / `Shoved` | S | giant, target | both |
| `EyeEnter` | C | eye | self (others see the orb vanish) |
| `EggCrack` | S | index, reward | self |
| `NestExit` | C | – | self |

**Cycle and social**

| Event | Src | Payload | Who sees or hears it |
|-------|-----|---------|----------------------|
| `CyclePhase` | S | phase (Calm, Surge, Rising, Rampage, Podium), endsAt | all |
| `SurgeStart` / `SurgeEnd` | S | – | all |
| `RampageWarning` | S | – | all except game 1 |
| `RampageStart` / `RampageEnd` | S | – | all except game 1 |
| `MedalEarned` | S | tier, fossils | self |
| `CycleEnd` | S | myPoints, myMedal, cycleBest | all |
| `Podium` | S | top3 | all except game 1 |
| `CrownAppear` / `CrownGain` / `CrownLost` | S | holder | all |
| `CrownSteal` | S | thief, victim, amount | all |
| `CrownShield` | S | victim | all |
| `FriendBoost` | S | pct | self |
| `JackpotUpdate` | S | value (1 Hz) | all except game 1 |

**Hub and meta**

| Event | Src | Payload |
|-------|-----|---------|
| `FossilsEarned` | S | lines, total, balance |
| `ShopUnlocked` | S | – |
| `ShopBuy` | S | itemId |
| `Equip` | S | itemId |
| `CompanionEquip` | S | entryIds |
| `IndexSkinUnlocked` | S | itemId |
| `StreakClaim` | S | day, reward |
| `ChallengeTick` | S | id, progress, target |
| `ChallengeDone` | S | id, fossils |
| `ChallengesAllDone` | S | – |
| `LanternGain` | S | charges |
| `LanternUse` | S | – |
| `OnboardStep` | S | stage |
| `NextGoal` | S | text |
| `InviteOpened` | C | – |
| `AfkOn` / `AfkOff` | S | – |
| `TutorialPrompt` | C | id (Launch, Flip, Footprints, Potion, Giant) (rev 1) |
| `FirstGameBonus` / `WelcomeBonus` | S | amount |

---

## 21. Players (rev 4: SUPERSEDED → 26.12 (partly))

- **Solo:** everything works. The ghosts, Rex, potions, Surge, Rampage, medals, the cycle best, the Index, the shop and the dailies
  are all there. There's no crown or Podium (they need 2+ players), and every daily, including OTHERS_GAME (join a busy server), is finishable solo in one session (rev 3).
- **2–12 players:** a shared table and shared ghosts (racing, assists, reveals for each other), potion races, GIANT shoves, the
  crown and steals, the Podium, banners and Friend Boost. Each player's game is independent: there's no waiting.
- **Scaling with players:** ghosts `4 + floor(n/2)` (max 10); pedestal P3 at 6+; one Rex, one jackpot.
- **Joining mid-cycle:** you're in the current cycle at once (cycle points from 0). Medals are possible for the time left. The
  cycle bar shows from game 2. A game-1 player sees no Rampage.
- **Leaving mid-game:** the best score updates if beaten (Echo excluded); the game's Fossils are paid (no minimum or
  bonuses); challenge progress is kept; your orb and companions vanish; your private Lure is saved as pending; the crown is
  re-evaluated at once; you can't be on that cycle's Podium.

---

## 22. Saved data (`Lib.Data`, store `BeThePinball_v1`) (rev 4: SUPERSEDED → 26.4 equippedAbility, 26.11 lurePending (partly))

| Field | Type | Default | Notes |
|-------|------|---------|-------|
| `gamesPlayed` | number | 0 | drives the onboarding stage |
| `tutorialEchoDone` | boolean | false | the Echo jackpot is paid once |
| `bestScore` | number | 0 | Echo excluded. **(rev 2) Never written by game 1**; the first best comes from game 2 (its GameOver shows NEW BEST). No mid-game NewBest in game 1. |
| `fossils` | number | 0 | the balance |
| `fossilsLifetime` | number | 0 | telemetry and future use |
| `index` | {[entryId]: number} | {} | catches + assists per entry |
| `stars` | {[entryId]: number} | {} | 0–3, the stars already paid |
| `companions` | {entryId} | {} | up to 3 |
| `owned` | {[itemId]: true} | {orb_classic = true, trail_none = true} | |
| `equippedOrb` | string | "orb_classic" | |
| `equippedTrail` | string | "trail_none" | |
| `lanterns` | number | 0 | 0–3 |
| `streakDay` | number | 0 | 1–7 |
| `streakLastDay` | number | 0 | UTC day number |
| `streakTotal` | number | 0 | |
| `challengeDay` | number | 0 | the UTC day of the current set |
| `challenges` | {{id, progress, done}} ×3 | {} | |
| `challengesAllPaid` | boolean | false | |
| `pityEpic` | number | 0 | |
| `pityLegendary` | number | 0 | |
| `everEpic` | boolean | false | |
| `lurePending` | string | "" | "", "Epic", "Legendary" or "Rare" |
| `stats` | table | {catches=0, assists=0, rexBonks=0, medals={0,0,0}, podiums={0,0,0}, crownSteals=0} | the hub, and future badges |
| `recentGames` | {fossils, score, catches} ×5 | {} | for the Next Goal estimates. **(rev 2) Game 1 is skipped** (its saved play would inflate the averages). |

The OrderedDataStore `BeThePinball_Best_v1` holds `userId → bestScore`.

---

## 23. Edge cases (rev 4: SUPERSEDED → 26.12 where they conflict)

| Case | Rule |
|------|------|
| Everyone AFK | Ghosts and the Rex keep roaming; the jackpot growth pauses; the cycle runs; the Podium is skipped (nobody qualifies); no crown. |
| One player AFK in a 2-player server | Only 1 non-AFK player: no crown, and no Podium at cycle end. |
| A ball idle in the plunger | 8 s pulse → 20 s auto-launch (if the player was active in the last 90 s) → otherwise it waits; 180 s AFK ends the game. |
| The crown holder leaves or goes AFK, or the server drops to 1 player | The crown passes at once to the next eligible player, or disappears. |
| A crown holder drinks GROW | They keep the crown and can still be stolen from (by another GIANT). |
| Two balls touch the same ghost or potion at once | The first report received wins; for a ghost, the other gets an Assist. |
| A gulp during ball save | The spit drain is saved normally. |
| The Rex is bonked while holding a ball | `RexRescue`: the held ball pops upward, free. |
| A size potion runs out in the ramp, tunnel or Nest | Deferred until the ball is back in the sim and fits (5.11). |
| GIANT ball resting in the flipper V | Allowed (it can't drain through 12.1 studs); flipping launches it; when GROW ends it fits again. |
| A potion taken in a game-1 player's tutorial | The tutorial potion is private; shared potions work normally. |
| A game-1 player during Rampage | No Rex, no Rampage music, no banners; the world fog still changes. |
| (rev 2) Game 1 never reaches the Echo bonk | Server fallback (5.8): the unlimited save and kickbacks stop at 20 s overdue / 240 s; game 1 ends normally, no jackpot, gamesPlayed = 1, no best score. |
| (rev 2) A ball loops on kickbacks | Game 1: unlit after 6 per launch. Any game: unlit after 60 s without a score. |
| A 3rd LANTERN while holding 3 | +25 Fossils instead. |
| A second extra ball in one game | +25 Fossils instead. |
| Index 14/14 and every star gold | The Next Goal falls back to the shop, then medals, then "Beat your best". |
| Data fails to load | `Lib.Data` plays on defaults and doesn't save. The hub shows "Progress can't be saved right now" (the UI must not hide data loss). |
| Server shutdown mid-game | `BindToClose` pays and saves each in-progress game (like a leave). |
| The ball escapes the table (a bug) | `BallRescue` to the plunger, no ball lost. |
| A hacked client never drains | Bounded by the rate caps and the 180 s AFK rule; accepted as a known limit of client-owned balls. |
| 12 players at the flippers | No collisions; other orbs near yours at 60% transparency; your orb is rimmed. |
| A friend joins mid-game | The Friend Boost for the current game uses the highest friend count during the game. |
| The challenge day rolls over mid-game | The progress made before 00:00 counts toward the old set; the new set starts at the next game. |

---

## 24. Balance table and `Config.luau` mapping

### 24.1 Key numbers and why

| Value | Number | Why |
|-------|--------|-----|
| Gravity | 80 studs/s² | A tip flip (220) reaches the top; a top-to-flipper fall takes about 2.6 s, so a phone player has time to react |
| Max speed | 300 | Fast enough to feel wild; with a 1/240 step it never tunnels through walls |
| Flip impulse | 150 → 220 | The pivot reaches mid-table; the tip reaches the top |
| Perfect window / bonus | 0.02 s (rev 2; game 1 0.12), x1.3, +250 | Roughly 25–35% of flips for an average player; a felt reward. QA-03 bot: 0.300 at jitter 0.05 |
| Nudge | 24 (30% g), assist up to 70 | 1–2 ball widths of steering per fall; can't drive |
| Bumper / sling kick | 170 / 150 | Lively ricochets without leaving the camera frame |
| Ball save | 8 s (game 1: 20) | Covers unlucky center drains straight after a launch |
| Reveal / tint / rumble | 25 / 60 / 50–65 | About 0.3 s of rumble warning at mid-field speeds |
| Ghost count | 4 + n/2, max 10; Surge +8 | Targets about 5 catches per 3-minute game solo |
| Fade after reveal | 8 s | Urgency; races between friends |
| Rex jackpot | 25k base, +150/s, max 250k | It grows into a server-wide prize each cycle |
| Score per Fossil | 200 | Early games pay about 120–170, late games about 450 (16.3) |
| Cheapest item | 200 | Game 1 can't afford it; game 2 always can |
| Medals | 15k / 40k / 80k | Median gets Bronze; Gold takes skill |
| Legendary pity | 150 | A safety net (fires for about 0.5% of runs) |

### 24.2 Config.luau (the complete layout; the gameplay-engineer owns the file and may rename the keys in the contract) (rev 4: SUPERSEDED → 26.x Config lines (partly))

```lua
--!strict
local Config = {}

Config.Table = { TiltDeg = 8, MinX = -90, MaxX = 106, MinY = 0, MaxY = 320, PlayHalfWidth = 90 }

Config.Ball = { Radius = 4, GiantRadius = 12, ShrinkRadius = 1.6, SizeTweenTime = 0.25,
	AvatarHeightFrac = 0.7, AvatarTurnTime = 0.15, OtherOrbFadeRange = 30, OtherOrbTransparency = 0.6 }

Config.Physics = { Step = 1/240, MaxStepsPerFrame = 8, Gravity = 80, MaxSpeed = 300, Drag = 0.08,
	WallRestitution = 0.55, PostRestitution = 0.7, FlipperRestitution = 0.35, WallFriction = 0.04,
	FlipperMaxTipTravelPerCheck = 1.0,
	StuckSpeed = 6, StuckTime = 2.5, StuckKick = 90, StuckTarget = Vector2.new(0, 160), StuckSpreadDeg = 20 }

Config.Flipper = { Length = 26, PivotRadius = 3.5, TipRadius = 2, RestDeg = -28, UpDeg = 32,
	UpTime = 0.045, DownTime = 0.08, ActiveWindow = 0.10,
	ImpulseMin = 150, ImpulseMax = 220, KeepTangent = 0.3, ShrinkMult = 0.9,
	PerfectWindow = 0.02, PerfectWindowGame1 = 0.12, PerfectMult = 1.3, PerfectMinT = 0.35,
	PerfectMinApproach = 30, PerfectPoints = 250 }

Config.Nudge = { Accel = 24, MaxAssistSpeed = 70, Deadzone = 0.15 }

Config.Bumper = { Kick = 170, KeepTangent = 0.9, Cooldown = 0.12, Points = 100, GiantMult = 2 }
Config.Sling = { Kick = 150, KeepTangent = 0.9, MinApproach = 25, Points = 50 }
Config.ShrinkKickMult = 1.3

Config.Plunger = { RestPos = Vector2.new(98, 14), ChargeTime = 1.0, ChargeTimeGame1 = 1.6, MinCharge = 0.15,
	SpeedMin = 140, SpeedMax = 300, SkillLanes = { 1, 2, 3 },
	SkillWindow = { [1] = { 0.76, 0.84 }, [2] = { 0.62, 0.70 }, [3] = { 0.48, 0.56 } },
	SkillWindowGame1 = { 0.45, 0.85 }, SkillLaneGame1 = 2,
	SkillSpeed = { [1] = 0, [2] = 0, [3] = 0 }, -- calibrated by the M1 headless sweep; 0 = not yet calibrated
	SkillShotTime = 4.0, SkillShotPoints = 5000,
	IdlePromptTime = 8, AutoLaunchTime = 20, AutoLaunchCharge = 0.6, AutoLaunchRecentInput = 90 }

Config.Game = { BallsPerGame = 3, MaxExtraBalls = 1, BallSave = 8, BallSaveGame1 = 20,
	BallSaveRelaunchAt = 0.5, BallSaveAutoLaunchAt = 0.8, BallSaveCharge = 0.75,
	DrainY = 6, DrainAnimTime = 0.6, BallReadyAt = 0.9, RelaunchReady = 1.0,
	GameOverDelay = 0.6, GameOverCardTime = 1.5, KickbackSpeed = 240 }

Config.Roar = { LanePoints = 500, RelitPoints = 100, CompletePoints = 2000, MaxMultiplier = 5, LaneChange = false }

Config.Ramp = { MakeY = 178, RideTime = 1.1, ExitPos = Vector2.new(-52, 256), ExitVel = Vector2.new(95, -20),
	Points = 2500, ComboPoints = 5000, ComboWindow = 8 }

Config.Nest = { MaxRadiusToEnter = 2.0, EyeAnglesDeg = { 232, 308 }, EyeHalfWidthDeg = 13,
	TunnelTime = 0.5, EggTimes = { 0.9, 1.7, 2.5 }, EggMinGap = 0.3, ExitAfterLastEgg = 0.8,
	ExitPos = Vector2.new(0, 210), ExitVelX = { -45, 45 }, ExitVelY = -100, Cooldown = 8, EggPoints = 2000,
	Rewards = { { id = "Fossils", weight = 0.50, amount = 25 }, { id = "Lantern", weight = 0.15 },
		{ id = "MegaGrow", weight = 0.25 }, { id = "ExtraBall", weight = 0.10 } } }

Config.Potion = { RespawnTime = 12, FirstSpawnDelay = 2, GrowWeight = 0.55, ShrinkWeight = 0.45,
	TouchRadius = 3, GrowTime = 10, ShrinkTime = 10, MegaGrowTime = 15, WarningTime = 2,
	P3MinPlayers = 6, ShoveSpeed = 120, ShoveCooldown = 1.0, ShoveMinDirY = -0.2 }

Config.Rarity = {
	{ id = "Fog",    tier = "Common",    odds = 0.50,  points = 1000,  fossils = 2,   companionPct = 1,  flee = 1.00, warm = false },
	{ id = "Moss",   tier = "Uncommon",  odds = 0.25,  points = 1500,  fossils = 3,   companionPct = 2,  flee = 1.10, warm = false },
	{ id = "Bone",   tier = "Rare",      odds = 0.14,  points = 2500,  fossils = 5,   companionPct = 3,  flee = 1.20, warm = true },
	{ id = "Moon",   tier = "Epic",      odds = 0.075, points = 5000,  fossils = 10,  companionPct = 5,  flee = 1.35, warm = true },
	{ id = "Ember",  tier = "Legendary", odds = 0.029, points = 10000, fossils = 25,  companionPct = 7,  flee = 1.50, warm = true },
	{ id = "Golden", tier = "Golden",    odds = 0.005, points = 25000, fossils = 50,  companionPct = 10, flee = 1.65, warm = true },
	{ id = "Shadow", tier = "Mythic",    odds = 0.001, points = 50000, fossils = 150, companionPct = 15, flee = 1.80, warm = true },
}
Config.Species = {
	Raptor = { weight = 0.65, pointsMult = 1.0, bodyRadius = 5, wanderSpeed = 16, fleeSpeed = 20 },
	Trike  = { weight = 0.35, pointsMult = 1.5, bodyRadius = 7, wanderSpeed = 10, fleeSpeed = 13 },
}

Config.Ghost = { BaseCount = 4, PerTwoPlayers = 1, MaxCount = 10, SurgeExtra = 8, SpawnMinDist = 60,
	RespawnDelay = 3, PauseMin = 0.4, PauseMax = 1.2, RevealRange = 25, TintRange = 60, WitnessLiteRange = 60,
	RevealFreeze = 0.5, FadeAfterReveal = 8, FadeTime = 0.6, MinWaypointY = 88, WaypointLinkDist = 56,
	PrintInterval = 0.5, PrintCount = 6, PrintFade = 3, AssistRange = 25, RevealAnticipation = 0.15 }

Config.Rex = { BodyRadius = 10, WanderCalm = 12, WanderRising = 16, LungeSpeed = 28, LungeTime = 2.5,
	HideAfter = 3, RumbleCalm = 50, RumbleRising = 65, GulpHold = 1.5, SpitSpeed = 160, SpitTargetX = 18,
	SpitTargetY = 40, GulpImmunity = 10, BonkSlack = 2, BonkFossils = 15, RespawnTime = 20,
	RespawnTimeRampage = 6, RespawnMinDist = 70, RampageSpeed = 30, RampageRetarget = 2,
	Area = { MinX = -70, MaxX = 70, MinY = 60, MaxY = 260 },
	CalmMinY = 88, MinWaypointY = 120, GulpArmDelay = 1.0, LungeTimeCalm = 1.0, -- rev 2/3 (24.3)
	JackpotBase = 25000, JackpotPerSec = 150, JackpotMax = 250000, RampageJackpotMult = 2,
	EchoPoints = 25000 }

Config.Reveal = { -- index = tier
	{ particles = 12,  radius = 6,  punch = 0,  punchTime = 0,    shake = 0,    pitch = 0.84, slowScale = 1,    slowTime = 0,    full = false },
	{ particles = 20,  radius = 8,  punch = 0,  punchTime = 0,    shake = 0.05, pitch = 0.94, slowScale = 1,    slowTime = 0,    full = false },
	{ particles = 36,  radius = 12, punch = 3,  punchTime = 0.15, shake = 0.15, pitch = 1.00, slowScale = 1,    slowTime = 0,    full = false },
	{ particles = 55,  radius = 16, punch = 5,  punchTime = 0.20, shake = 0.25, pitch = 1.12, slowScale = 0.35, slowTime = 0.20, full = false },
	{ particles = 75,  radius = 20, punch = 6,  punchTime = 0.22, shake = 0.35, pitch = 1.26, slowScale = 0.35, slowTime = 0.25, full = false },
	{ particles = 110, radius = 26, punch = 8,  punchTime = 0.25, shake = 0.50, pitch = 1.50, slowScale = 0.30, slowTime = 0.35, full = true },
	{ particles = 130, radius = 30, punch = 10, punchTime = 0.30, shake = 0.60, pitch = 0.67, slowScale = 0.25, slowTime = 0.45, full = true },
}

Config.Cycle = { Length = 308, SurgeStart = 120, SurgeEnd = 140, RampageWarning = 265, RampageStart = 270,
	SnapshotAt = 300, PodiumEnd = 308, SurgePointsMult = 2, SurgeFogMult = 1.6,
	Medals = { { id = "Bronze", points = 15000, fossils = 20 }, { id = "Silver", points = 40000, fossils = 40 },
		{ id = "Gold", points = 80000, fossils = 80 } },
	PodiumMinPlayers = 2, PodiumMinPoints = 1000, PodiumFossils = { 100, 60, 30 } }

Config.Crown = { MinPlayers = 2, MinPoints = 2000, MinGamesPlayed = 1, EvalInterval = 0.5, MinHold = 3,
	StealPct = 0.10, StealMin = 500, StealBonusPoints = 2500, Shield = 5, SameThiefCooldown = 10,
	PushApart = 140, TouchSlack = 2 }

Config.Social = { FriendBoostPer = 0.10, FriendBoostMaxFriends = 3 }

Config.Economy = { ScorePerFossil = 200, ScoreFossilCap = 1500, MinGameFossils = 20, MinFlipsForMinimum = 15,
	FirstGameMin = 160, FirstGameMax = 180, CheapestItemGuarantee = 200, DefaultAvgFossils = 150,
	DefaultCatchesPerGame = 5 }

Config.Index = { StarThresholds = { 1, 10, 50 }, StarFossils = { 10, 50, 200 }, StarCompanionPct = 1,
	MaxCompanions = 3, UnlockSkins = { [5] = "orb_fern", [10] = "orb_wisp", [14] = "orb_spectral" },
	ReactSpeciesFossils = 1, ReactExactFossils = 10 } -- tier match pays the tier number

Config.Pity = { EpicAt = 12, EpicMinTier = 4, LegendaryAt = 150, LegendaryMinTier = 5, RareLureMinTier = 3,
	LureMinDist = 40, LureMaxDist = 80, LureRelocate = 6, RareLureDelay = 15 }

Config.Shop = { Items = {
	{ id = "orb_ivory", kind = "orb", price = 200 }, { id = "orb_swampglass", kind = "orb", price = 450 },
	{ id = "trail_mist", kind = "trail", price = 600 }, { id = "orb_lavalamp", kind = "orb", price = 800 },
	{ id = "orb_firefly", kind = "orb", price = 1200 }, { id = "trail_spark", kind = "trail", price = 1500 },
	{ id = "orb_storm", kind = "orb", price = 1800 }, { id = "orb_meteor", kind = "orb", price = 2600 },
	{ id = "trail_smoke", kind = "trail", price = 3000 }, { id = "orb_glacier", kind = "orb", price = 3600 },
	{ id = "orb_aurora", kind = "orb", price = 5000 }, { id = "trail_starfall", kind = "trail", price = 8000 },
	{ id = "trail_comet", kind = "trail", price = 12000, prestige = true },
	{ id = "orb_magmaheart", kind = "orb", price = 20000, prestige = true },
	{ id = "orb_nightglass", kind = "orb", price = 30000, prestige = true },
}, DefaultOrb = "orb_classic", DefaultTrail = "trail_none" }

Config.Streak = { Rewards = { { fossils = 50 }, { fossils = 75 }, { fossils = 100 }, { fossils = 100, lanterns = 1 },
	{ fossils = 150 }, { fossils = 200 }, { fossils = 300, rareLure = true } } }

Config.Challenges = { ResetHourUtc = 0, Rewards = { Easy = 50, Medium = 75, Hard = 100 },
	AllDoneFossils = 100, AllDoneLanterns = 1,
	Pool = {
		{ id = "CATCH_5", target = 5, diff = "Easy" }, { id = "SKILL_SHOT", target = 1, diff = "Easy" },
		{ id = "POTIONS_4", target = 4, diff = "Easy" }, { id = "RAMP_1", target = 1, diff = "Hard" },
		{ id = "OTHERS_GAME", target = 1, diff = "Easy" }, { id = "CATCH_RARE", target = 1, diff = "Medium" },
		{ id = "PERFECT_3", target = 3, diff = "Medium" }, { id = "GIANT_BUMPERS_15", target = 15, diff = "Medium" },
		{ id = "MEDAL_SILVER", target = 1, diff = "Medium" }, { id = "REX_BONK", target = 1, diff = "Hard" },
		{ id = "ROAR_2", target = 2, diff = "Hard" }, { id = "EGGS_2", target = 2, diff = "Hard" },
	} }

Config.Lantern = { Radius = 60, Duration = 5, MaxCharges = 3, Cooldown = 10, OverflowFossils = 25 }

Config.Camera = { FovDesktop = 60, FovTouch = 70, BlendY0 = 100, BlendY1 = 140, DistMin = 45, DistMax = 160,
	Low = { FocusY = 58, FocusYTouch = 54, FocusXFactor = 0.25, PitchDeg = 54, HalfWidth = 82, HalfWidthTouch = 76 },
	Up = { FocusXFactor = 0.5, PitchDeg = 42, HalfWidth = 72, HalfWidthTouch = 68, LeadBase = 10,
		LeadPerSpeed = 0.08, LeadMin = -20, LeadMax = 15 },
	SpringHzX = 5, SpringHzY = 4, CatchUpHz = 12, SafeBox = 0.8, FocusXClamp = 40, FocusYMax = 270,
	PlungerFocusX = 30, RampFollowBack = 30, RampFollowUp = 12, RampBlendBack = 0.4 }

Config.Onboarding = { IntroTime = 4.0, IntroSkipAfter = 3.0, ReturnSwoopTime = 2.0,
	FirstFlipSlowScale = 0.5, FirstFlipSlowMax = 2.0, FlipPromptY = 95,
	TwistAfterFlip = 1.5, TwistFallbackTime = 18, TutorialGhostReveal = 30, TutorialGhostBody = 10,
	TutorialGhostDrift = 8, TutorialGhostRescueTime = 15, TutorialGhostRescueWaypoint = 2,
	GrowAfterCatch = 2.0, GrowAhead = 30, GrowMagnetRange = 30, GrowMagnetAccel = 120, GrowRespawn = 10, TutorialGrowTime = 16,
	EchoAfterGrow = 1.0, EchoRumbleRamp = 1.5, EchoMinDist = 50, EchoSpeed = 26, EchoBonkBody = 14,
	EchoRescueGrowLeft = 3, EchoHomingSpeed = 60,
	EchoFallbackAfter = 20, EchoFallbackGameCap = 240, Game1KickbackCap = 6, -- rev 2 (all CUT in rev 4, section 26)
	ShopStage = 2, StreakStage = 2, InviteStage = 2, ChallengesStage = 3, LanternStage = 3, CycleBarGame = 2,
	AutoReplayStage = 3, AutoReplayTime = 15 }

Config.Afk = { AfterSeconds = 90, EndGameAfter = 180, OrbTransparency = 0.5 }

Config.Net = { BallReportHz = 15, InterpDelay = 0.1 }

Config.Validation = { PosSlack = 8, SpeedTolerance = 1.15, MoveSlack = 6, MoveTolerance = 1.3,
	StrikesToReset = 3, StrikeWindow = 10, BumperMaxPerSec = 12, TablePointsPerSecMax = 6000,
	NoScoreDrainAfter = 60 } -- rev 2

-- rev 2 (24.3): one-way outlane gates (Layout reads these; the right side mirrors x -> -x)
Config.OutlaneGate = { TopY = 130, TipX = 87, TipY = 124 } -- rev 3 (as built)

return Config
```

### 24.3 Tuning targets (4B) (rev 2) (rev 4: SUPERSEDED → 26.6 (T1, T2, T3 and T4 targets))

Each target names the test that measures it, the Config values to change, and the order to try them. Change one step,
re-measure, stop when the target holds. Report the final numbers to the designer.

**T1. Calm gulp rate (QA-12), owner WP-Server.**
- **Target:** a non-steering bot (Competent flip policy, no nudge) is gulped **at most once per 40 s of Calm play**, and
  **at least once per 120 s** (the Rex must still bite, or the rumble stops meaning anything). Measure Calm phase only
  (cycle 0-120 s), solo, normal games (not game 1), at least 600 s of Calm play over several seeds. Today: one per 14-19 s.
- **Why the clamp alone won't do it:** most gulps are passive. The Rex wanders waypoints 1-3 (y 88-96), and its gulp
  disc (radius 14 for a normal ball) covers y 74-110 across x ±38: the lane every flipped ball crosses. Reveal (25 from
  the surface) comes about 0.2 s before contact at flip speed, so the reveal and the gulp happen on the same pass.
- **Ladder:**

  | Step | Change | Config |
  |------|--------|--------|
  | 0 (done) | Outside Rampage the Rex stays at y ≥ 88, lunges included | `Rex.CalmMinY = 88` (WP-Server, implemented) |
  | 1 (do now) | Wander and respawn only at waypoints with y ≥ 120 (waypoints 4-18; the graph stays connected) | `Rex.MinWaypointY = 120` (new) |
  | 2 | No gulp for 0.6 s after each reveal (the RexReveal roar is the warning; a ball passing at flip speed is through in about 0.2 s) | `Rex.GulpArmDelay = 0.6` (new) |
  | 3 | Longer immunity after a spit | `Rex.GulpImmunity` 6 → **10** |
  | 4 (last) | Slower Calm drift | `Rex.WanderCalm` 12 → **9** |

  Don't change `Rex.BodyRadius` (it sets the bonk and the art). None of these apply in Rampage. If the rate drops under
  one per 120 s, undo the last step.
- **Rising (soft):** at most one per 30 s with the same bot; no extra changes unless it's above that.
- **(rev 3) Result, accepted:** steps 0-3 reached 1 per 25 s; the Producer added Calm-only `LungeTimeCalm = 1.0` and
  `GulpArmDelay = 1.0` (step 4 not used): **Calm 1 per 39 s, Rising 1 per 30 s.**

**T2. Outlane share of drains (QA-04), owner WP-Table.**
- **Target:** outlanes are **40-60% of Competent-bot drains** (today 74%); centre drains are the rest. Below 40% the side
  game feels toothless; above 60% drains feel unfair. Competent meanLife must stay ≥ 40 s and ≤ 70 s; None stays ≤ 12 s.
- **Why a post move won't do it:** most outlane balls hug the side rail (the left orbit's return drops along x ≈ −85).
  A rail-hugging centre sits at x = −85, while the separator post (−76, 112) r 2.5 only reaches x = −82.5 - 4 = −78.5 for a
  ball centre. Moving the post out far enough to catch it closes the outlane (gap < 8) and blocks the kickback path (x = −83).
- **Change:** a **one-way outlane gate** on each side rail, using the `LaneGate` rule (solid only for a ball moving with
  vy < 0, so kickback shots pass up through it):

  | Id | Geometry | Behaviour |
  |----|----------|-----------|
  | `OutlaneGateL` | segment r 1 from the rail (−90, 138) to the tip (−81, 124) | one-way (vy < 0), wall restitution 0.55; deflects a falling rail ball inward so it leaves the tip at about x = −76 moving inward, into the inlane |
  | `OutlaneGateR` | mirror: (90, 138) → (81, 124) | same |

  Config: `OutlaneGate = { TopY = 138, TipX = 81, TipY = 124 }` (TipX is the distance from the centre line).
  Clearances (checked): tip to the separator post gap 9.5, to `RampPostL` gap ≥ 11, outlane mouth below the gate
  (−90, 116)-post gap 11; no gap in the 3.4-8 band. A ball can still enter an outlane moving sideways below y = 124
  (off the sling or the post), which is the fair drain. Ghost waypoints stay clear (W4 is 32 away).
- **Tuning knob:** `OutlaneGate.TipX`. Outlanes too high → 80 (not less: tip-post gap must stay ≥ 8). Too low → 84
  (the deflected ball meets the post's left half and goes out more often). If 84 still keeps them under 40%, lower
  `TopY` to 132 (shorter gate) before anything else.
- **Kickback check:** re-run `13_sim_kickback` (r 4 and r 1.6) after the gate: the shot must still return to play in
  ≥ 9 of 10 trials per side, and a ball whose apex is inside the gate must not stick (handle overlap like `LaneGate`).
- **Ramp (measure only):** QA-04 also saw the Spine Ramp made on 3% of Competent balls. Target ≥ 10% once
  `Checks.rampWindow` (≥ 6 sim steps on one flipper) is in; no layout change proposed until that check reports.

- **(rev 3) Result, accepted:** no gate setting met both the share and the life target. Built at `TipX = 87, TopY = 130`:
  **outlanes 61% of drains, Competent meanLife about 85 s, None 12.0 s.** (rev 3, after T4) **Outlane share about 64%**
  (3-seed figure), accepted. Ramp: see T4.

**T3. Game 1 (measure only, WP-Server/QA):** the seam with a tutorial that never fires must end by about 6 min of sim
time (240 s + 3 normal balls); with the scripted beats the target is ≤ 5 min. Not a Config change.
- **(rev 3) Result:** game 1 now ends on its first lost (unsaved) ball after the Echo or the fallback (`ballsLeft = 1 + extraBalls`);
  median about 285 s. The test is structural (first unsaved drain after the Echo = GameOver); a player who keeps that ball
  alive may go longer, which is fine.

**T4. (rev 3, done in Phase 6 round 1, fix F03) Ramp mouth, owner WP-Table. Result, accepted:** the right channel wall and
`RampPostR` now start at (−58, 155) (was 140), opening the mouth on its right side; `Ramp.MakeY` 192 → 180. The left orbit
is untouched. `Checks.rampWindow` L = **8 steps (33 ms)** (gate ≥ 6); the Competent bot makes the ramp on **about 21% of
balls** (gate 8-25%) with no stuck balls. The earlier funnel-lip proposal was not used.

`Layout.luau` (shared, gameplay-engineer) holds every element from section 4.3 and the waypoints from 4.4 as data, and the
sim, the World builder and the server validator all read it, so geometry has one source of truth too.

---

## 25. Notes for the other roles
- **Art-director:**
  - The layout in section 4 is the collision truth. Model on top of it.
  - Rarity colours must follow the reading order in 10.5 (Bone must not be yellow or gold).
  - Orb skins must avoid single rarity colours.
  - Footprints are one shape for everything.
  - The Egg Nest is a hidden room (4.5).
  - Body radii: Raptor 5, Trike 7, Rex 10.
  - The crown pillar must read from across the table on a phone.
  - Store art per the pitch.
- **Narrative-designer:** every string here is working text. The naming rule in 16.2 is binding. The game-1 prompts are
  exactly 5 and must stay short (≤ 6 words where possible). The tutorial ghost is a "Bone Raptor" (tier Rare).
- **Audio:** your plan's moments map onto section 20. The ranges changed: footprints now tint at 60 (not 45), and the Rex
  rumble starts at 50 (Calm) or 65 (Rising) (not 30). "Another ball reveals within 60" matches `WitnessLiteRange`. The
  cycle timings match yours (Surge 2:00, warning 4:25, Rampage 4:30, Podium 5:00, restart 5:08).
- **UI:** the 5-item HUD budget; the hub stages in 17.5; the INVITE rules in 14; the countdown in 17.4; the reveal layers in 10.5;
  the AFK tag; "Progress can't be saved right now".
- **Gameplay-engineer (contract):** sections 2, 4, 5, 19 and 24 are the contract inputs. M1 first.


---

## 26. Owner playtest redesign (rev 4, 2026-12-08) — AUTHORITATIVE

Source: `feedback/001-be-the-pinball.md` and the creative-director's "Owner playtest redesign" rulings in
`design/decisions.md`. **This section wins over every earlier section.** Earlier text it replaces is marked
`(rev 4: SUPERSEDED → 26.x)` at its heading and is kept only for history. The Glowing variant, the Hunter Level and
the Phase-6 round-2 spec are **cut** (never built).

**Superseded map:**

| Earlier section | Now |
|-----------------|-----|
| 2.1 game length and ball life rows; 3 (5-minute arc, one game's arc); 8.1 states; 12.1 cycle; 17.5 hub stages; 17.6 auto PLAY AGAIN | 26.1 |
| 5.8 ball save and drain; 8.1 "3 balls"; 9 "Rex Echo" row and the personal-best rule; 22 `bestScore` note | 26.2 |
| 13.1 Index panel access; 14 boards (partly) | 26.3 |
| 16.2 shop list (abilities added) | 26.4 |
| 12.3 Podium; 12.4 crown eligibility from game 2 | 26.5 |
| 4.3 flippers, `RampMouth`; 4.4 waypoint 9; 5.3 length; 10.6 Rex; 10.7 Flippers row; 24.3 T1, T2 and T4 targets | 26.6 |
| 10.2 fade; 10.3 hint ladder; 10.4 reveal range; change 5's 25-stud reveal | 26.7 |
| 11.1 respawn; 5.11 GIANT radius; the 23 row "GIANT resting in the flipper V" | 26.8 |
| 5.5 and 9 hit points | 26.10 |
| 0 change 3; 0 change 8; 18 (entire); 17.3 "after game 1" overrides; 23 game-1 rows; 24.3 T3; 5.6 game-1 charge time | 26.11 |

### 26.1 Rounds: the Haunt Cycle is the round

**Timeline (one shared server clock, cycle time `c`):**

| c (s) | Phase | Round time |
|-------|-------|------------|
| 0–20 | **Intermission** (lobby, countdown "NEXT ROUND 0:20") | – |
| 20–140 | Calm | 0–120 |
| 140–160 | Surge | 120–140 |
| 160–290 | Rising (Rampage warning at round time 265) | 140–270 |
| 290–320 | Rampage | 270–300 |
| 320–332 | **Results** (12 s) | – |

- **Config, `Cycle`:**
  - New keys: `Intermission = 20`, `RoundLength = 300`, `ResultsTime = 12`.
  - `Length` goes from 308 to **332**.
  - `SurgeStart = 120`, `SurgeEnd = 140`, `RampageWarning = 265`, `RampageStart = 270` and `SnapshotAt = 300` are now
    **round time** (c − Intermission).
  - `PodiumEnd` is replaced by `ResultsTime`.
- **Round end:** the round ends at round time 300, or **early** when every non-AFK player who entered it is Out or has
  left. In that case Results starts at once and runs 12 s, and the next Intermission follows.
  - AFK players are ignored for the early end; their own AFK rule still applies to them.
- **Round entry:**
  - **At round start:** every player on the terrace who has had input in the last 60 s (`Round.IdleStayInLobby = 60`) is
    dropped into the launch lane: orb in the plunger, Balls = 3.
  - **Late entry:** a player who joins mid-round, or presses the PLAY pad or the HUD PLAY button, enters at once if
    ≥ **90 s** of round time remain (`Round.LateJoinMinRemaining = 90`). Otherwise they see "Next round in M:SS" and wait.
- **Round score = the player's cycle points** for this round, every ball included. The R-O-A-R multiplier still resets
  on each lost ball.
  - **Best score** = best round score; the global top 10 and leaderstats "Best" both use it.
  - "NEW BEST!" fires when the running round score passes the best, from the first round.
  - Medals (12.2) are unchanged: 15k / 40k / 80k a round, paid at once. They're the solo goal.
- **Countdown UI** (replaces the cycle bar):
  - It sits top-centre and shows M:SS, at 2× the score's text size. The phase name goes under it: CALM, GHOST SURGE!,
    RISING, REX RAMPAGE!
  - In the last 10 s it pulses red at 1 Hz and plays a tick each second.
  - During Intermission it shows "NEXT ROUND 0:20".
- **The results card** (12 s, for everyone; an OUT player who presses LOBBY sees it early as a personal card):
  - round score, place, medal, Fossils count-up, best and the Next Goal line;
  - SHOP and SQUAD buttons;
  - no PLAY AGAIN: the next round drops the player in automatically.
  - Afterwards the avatar is back on the terrace.
- **Fossils** are paid at the end of each round entry (Out, round end or leave) with the existing formula (16.1),
  including `MinGameFossils = 20` per round, and saved.

### 26.2 Balls (lives)

- **The server owns it:**
  - `Balls` is a leaderstat IntValue and a player attribute.
  - It's set to **3** (`Round.Balls = 3`) at round entry and is never saved to the DataStore.
- **Decrement:** −1 on every validated **drain** or **Rex loss** (26.6), **unless the server-timed ball save is active**.
  - Ball save is server-timed from the validated launch: `Game.BallSave = 8`, or 12 with Long Save (26.4), or 15 on the
    account's first ball ever (26.11).
  - A saved loss relaunches as now (5.8). It's one save per ball.
- **Extra ball:** the Egg Nest's extra ball still gives +1, capped at **4** (`Round.MaxBalls = 4`). This replaces
  `Game.MaxExtraBalls`; overflow pays +25 Fossils.
- **0 balls = OUT** until the round ends.
  - A banner shows "OUT! Final: N" (`Content.Round.Out`).
  - The camera stays on the table to spectate, follows the round leader, and shows the live board.
  - A **LOBBY** button returns the avatar to the terrace with the personal results card.
- **HUD:** 3 orb icons (4 with an extra ball). When a ball is lost, the icon pops (scale 1.4 for 0.15 s), greys out
  and plays the existing drain sound.
- **Kickback:** only the normal ROAR-armed rule (5.8) and the 60 s no-score unlight. Game-1 kickbacks are cut.
- **Required tests (WP-Server/QA):**
  - On a real headless server: drain 3 times → Balls 3 → 2 → 1 → 0, and the player is Out.
  - A drain inside the ball save leaves Balls unchanged.
  - A second player keeps 3.
  - A Rex loss decrements.
  - On the published server, verify that the HUD count visibly drops (the owner's bug report).

### 26.3 Lobby: the Rim terrace

- **Where:** the terrace already built behind the top rail (`Rim.TERRACE_Y = 104`). It holds the boards, the Podium
  spots and the jackpot board, and it overlooks the table, so lobby players spectate for free.
- **Add (environment-artist builds; WP-Server wires the prompts):**
  - a `SpawnLocation` where avatars walk normally;
  - a **SHOP kiosk** and a **SQUAD kiosk**: Neon-trimmed stalls with ProximityPrompts (`HoldDuration` 0,
    `MaxActivationDistance` 10) that open the existing Shop and Index/Equip panels;
  - a **countdown sign**, "NEXT ROUND 0:20" / "ROUND LIVE 3:12", driven by the server clock;
  - a **PLAY pad**: a glowing pad that triggers late entry when you step on it (26.1).
- **HUD in the lobby and on the results card:** SHOP, SQUAD and PLAY buttons (big touch targets on mobile).
- **Flow:** terrace → (round start, or late entry) orb in the launch lane → (round end, or OUT + LOBBY) results card →
  avatar back on the terrace.
- **The Index/Equip panel (SQUAD):**
  - the existing 2 × 7 grid; tap a card for its detail, its EQUIP/UNEQUIP and its stars;
  - 3 squad slots across the top;
  - reachable from the kiosk, the HUD button and the results card.
  - Every panel is available from the first visit; the staged unlocks (17.5) are cut.

### 26.4 Shop and abilities

- The 15 orbs and trails stay (16.2). Fossils are earned every round (26.1).
- **Abilities:**
  - Bought once, they appear in a new "ABILITIES" tab. **One is equipped at a time**, locked at round entry for that
    round, and changeable only in the lobby.
  - **Never a score multiplier.**

| id | Name | Price | Effect | Config |
|----|------|-------|--------|--------|
| `ab_ghostsense` | Ghost Sense | 1,500 | your print-tint range 60 → **85** (26.7) | `Abilities.GhostSenseTintRange = 85` |
| `ab_ironshell` | Iron Shell | 2,000 | knockback you take from rival bumps × **0.7** | `Abilities.IronShellKnockMult = 0.7` |
| `ab_longsave` | Long Save | 2,500 | your ball save 8 → **12 s** (not the 15 s first ball) | `Abilities.LongSaveBallSave = 12` |

- **Config:** `Shop.Abilities = { { id = "ab_ghostsense", price = 1500 }, { id = "ab_ironshell", price = 2000 }, { id = "ab_longsave", price = 2500 } }`.
- **Saved data (additive):**
  - `owned[abilityId] = true` (the existing table);
  - new `equippedAbility: string = ""`.
- **Server:** read the equipped ability at round entry into the run, and apply it server-side (ball save) or send it to
  the client sim (tint range, knock mult). Bump validation (26.5) accepts the reduced push.
- **Round winners:** +**50 / 30 / 15** Fossils for 1st / 2nd / 3rd, with 2 or more players only
  (`Cycle.PodiumFossils` 100/60/30 → **50/30/15**; `PodiumMinPlayers = 2` and `PodiumMinPoints = 1000` stay).

### 26.5 PvP: collisions, KNOCKOUT and the round board

- **Collisions (client sim, WP-Table):**
  - Each client treats rival orbs as **moving circles** at their interpolated positions (`Net.InterpDelay`) and
    velocities. Only balls in state Play count, never Plunger, Ramp, Tunnel, Nest or Held.
  - On overlap it applies an elastic push **to its own ball only**: restitution **0.9**, masses ∝ radius², and a
    minimum separation speed of **40**.
  - So a GIANT (radius 7.2) weighs 3.24× a normal ball, and a SHRINK ball is knocked around.
  - The rival's own client resolves its side of the same contact.
  - With Iron Shell, the push on your ball is × 0.7.
- **Report:** the client sends `Bump{otherId, t}`.
- **Server validation:**
  - Both are tracked balls in Play.
  - The tracked distance at t is ≤ rA + rB + `Validation.PosSlack`.
  - At most **4** per second per pair, and the event time rules from 19 apply.
  - Accepted bumps call `Track.allowJump` for both balls (0.5 s), and the bump time is recorded on the victim.
- **KNOCKOUT:** a lost ball (drain or Rex loss) **within 3 s of its last validated rival bump** credits that bumper with
  **+5,000** round points.
  - Not multiplied, and not doubled by the Surge.
  - One credit per lost ball.
  - **No credit** if the victim's ball launched less than 3 s before the bump, or if the ball save catches the loss.
  - Both players get a banner: "KNOCKOUT! You bonked {name}" / "{name} knocked you out!" (`Content.Pvp.KnockoutBy` /
    `KnockedOut`). Both also get a bonk sound and a camera shake of 0.3. Event `Knockout(bumper, victim)`.
- **Config:** `Pvp = { Restitution = 0.9, MinSepSpeed = 40, MassExponent = 2, BumpMaxPerSecPair = 4, KnockoutWindow = 3, KnockoutLaunchGrace = 3, KnockoutPoints = 5000 }`.
- **Live round board (HUD, always on, the 6th item):**
  - top 3 plus you (if you're not in the top 3), with name, round points and Balls left (or OUT);
  - a crown icon on #1;
  - updates at 2 Hz from player attributes.
  - The owner's competition ask overrides the 5-item HUD budget.
- **The winner is celebrated:** at round end with 2 or more players:
  - the existing Podium;
  - "WINNER: {name}" to everyone (`Content.Round.Winner`);
  - confetti;
  - the crown Beam pillar on the winner's avatar on the terrace until the next round starts.
  - Solo: "ROUND COMPLETE" with the medal and best (`Content.Round.Complete`).
- **Crown and Crown Steal:** unchanged (12.4), except `Crown.MinGamesPlayed` 1 → **0**.

### 26.6 The harder table and the always-visible Rex

**Table (WP-Table; Layout plus TableTuning):**
- **Flippers:**
  - **(final)** `Flipper.Length` 26 → **25**, pivots unchanged; the gap between the tip centres goes from about 16 to
    about 18 (the owner's wider gap).
- **Outlanes (final):** the one-way gates **stay** at `OutlaneGate = { TopY = 130, TipX = 87, TipY = 124 }` (the Length-24,
  no-gate variant was tried and replaced). No outlane-share target; it's printed only (about 0.44).
- **Ramp mouth (final):** 4.3 `RampMouth` (left wall and post at x −72.5, `RampPostR` removed, right wall from y 168,
  `MakeY` 178).
- **New bumper `BumperC`:** a small fossil skull, circle (0, 165), r **8**, same kick and cooldown as the others.
  - It sits below the bumper triangle and sends balls back down the middle.
  - **Waypoint 9 moves from (0, 160) to (0, 140)** (it was inside the bumper). The edges are recomputed by the 4.4 rule.
  - WP-Table checks:
    - ≥ 10 clearance from waypoints;
    - no 3.4–8 gaps;
    - the flipper up-arcs are clear;
    - the Nest exit (0, 210) falls onto it (intended).
- **Targets (`12_sim_bot`, table only, 3 seeds × 200 balls, asserted):**
  - Competent meanLife **40–55 s** (was 73);
  - None ≤ **13 s** (≤ 10 was unreachable in every configuration);
  - ramp 8–25% of Competent balls; `Checks.rampWindow` L ≥ 6 steps;
  - 0 stuck.
- **Final result (accepted):**
  - table-only Competent meanLife **about 51 s**, None **12.4 s**;
  - ramp **19%** of Competent balls, left window **6 steps** (25 ms).
  - With Rex gulps on top, the expected real ball life is about 30–35 s.
- **Ladder if a retune is ever needed:**
  - above 55 s: `Sling.Kick` 150 → 170;
  - below 40 s: `OutlaneGate.TipX` 87 → 85.
- Print the outlane share and the uncontrollable-loss share, without asserting them.

**The Ghost Rex: always visible, always present (WP-Server, plus the client Hunt render):**
- **No hiding, reveal or footprints:**
  - it's streamed and drawn at all times, for every player;
  - `RexFlagExtraRange`, `HideAfter`, Rex reveal, and Rex prints are cut;
  - the **rumble stays as close-range audio** (`RumbleCalm = 50`, `RumbleRising = 65`).
- **Movement (Calm and Rising):**
  - **Stalk:** it heads for the nearest non-GIANT, non-immune ball in Play within **70** (`Rex.StalkRange = 70`) at the
    wander speed: `WanderCalm` 12 → **18**, `WanderRising` 16 → **22**.
  - With no target, it wanders the waypoints with y ≥ **90** (`MinWaypointY` 120 → 90).
  - Its centre never goes below y = **70** (`CalmMinY` 88 → 70).
  - **Lunge:** when the target's surface is within **25** (`Rex.LungeRange = 25`), the Rex lunges at `LungeSpeed = 28`
    for **2.0 s** in Calm (`LungeTimeCalm` 1.0 → 2.0) or 2.5 s in Rising (`LungeTime`).
  - **Then it stalks for 3 s before it can lunge again** (`Rex.LungeCooldown = 3`).
  - **Rampage:** unchanged (it hunts the nearest at 30 within `Rex.Area`).
- **Gulp:**
  - Any contact by a non-GIANT ball (centre within r + `BodyRadius` 10) gulps it, whatever the Rex is doing
    (`GulpArmDelay` 1.0 → **0**; the visible Rex is its own warning).
  - It holds the ball **1.5 s**. During the hold, a GIANT bonk frees it with the existing `RexRescue`, and the ball
    plays on.
  - **Otherwise the ball is lost:** it's spat into the Tar Pit (event `RexLoss`), and Balls −1 through the same path as
    a drain.
  - **Exception:** if the victim's ball save is active, the old spit to the flipper applies (`GulpSpit`), and that
    counts as the save.
  - Lit letters are wiped as before.
- **Immunity:** gulp immunity of **10 s after every launch or relaunch**, and after a rescue or a saved spit
  (`GulpImmunity = 10`, now also started at launch).
- **Bonk:** unchanged (GIANT, `GiantRadius + BodyRadius + BonkSlack`), the jackpot rules are unchanged, and RespawnTime
  stays 20 s. The respawned Rex appears at once, visibly, with a roar.
- **Target:** about **1 in 3** lost balls is the Rex (band 0.25–0.40), measured in the seam over 3 seeds. Ladder:
  - above 0.40: first `WanderCalm` 18 → 15, then `StalkRange` 70 → 55;
  - below 0.25: first `LungeSpeed` 28 → 32, then `CalmMinY` 70 → 64.
- **Config, `Rex`:** `WanderCalm = 18, WanderRising = 22, LungeTimeCalm = 2.0, CalmMinY = 70, MinWaypointY = 90, GulpArmDelay = 0, StalkRange = 70, LungeRange = 25, LungeCooldown = 3, GulpImmunity = 10` (the rest unchanged).
- **Where the twist lives now:** the ghost dinos stay invisible until close, but their prints are a map of value. Every
  few seconds the choice is "go for the gold prints past the Rex, or play safe".

### 26.7 Ghost readability

- **Prints (per viewer; the server streams the tier only when the rule allows):**
  - **Rare and above (tier ≥ 3):** prints in the tier colour at **any range**.
  - **Common and Uncommon:** plain white prints beyond `Ghost.TintRange` (60, or 85 with Ghost Sense), and the tier
    colour within it.
  - Species is never shown before the reveal.
  - **The stream rule:** a sample's `tier` is set if tier ≥ 3, if the ghost is revealed, if it's inside the viewer's
    tint range (+ `Validation.PosSlack`), or by LANTERN. Otherwise it's 0. The `Warm` flag is cut.
- **Beacon:** an unrevealed Legendary, Golden or Mythic ghost (tier ≥ 5, `Ghost.BeaconMinTier = 5`) carries a
  tier-coloured **Beam pillar**:
  - 40 studs tall, `Width0` 3 to `Width1` 0.5, LightEmission 1, Transparency 0.4;
  - it follows the ghost and goes when the ghost is revealed or fades.
- **Spawn callout:** when a ghost of tier ≥ 5 spawns, every in-round player sees a 2.5 s HUD callout and hears the tier
  sting at 50% volume:
  - `Content.Callout.Legendary` "LEGENDARY nearby!"
  - `Content.Callout.Golden` "GOLDEN ghost!"
  - `Content.Callout.Mythic` "MYTHIC ghost!"
  - A Lure's callout and beacon go to its owner only.
- **Ranges:** `Ghost.RevealRange` 25 → **32**; `Ghost.FadeAfterReveal` 8 → **16**; the ghost count is unchanged.
  `AssistRange` follows the reveal range (25 → 32).
- **Rarity word first:** the reveal nameplate leads with the standard tier word ("LEGENDARY! Ember Raptor").

### 26.8 Potions and GROW

- `Potion.RespawnTime` 12 → **40**.
- At most **2** shared potions on the table at once (`Potion.MaxOnTable = 2`).
  - A pedestal whose respawn is due waits while 2 are out.
  - The Rampage pedestals (RP1–3) don't count toward the cap.
- **GROW:**
  - Orb scale 3× → **1.8×**: `Ball.GiantRadius` 12 → **7.2** (an 8 → 14.4-stud orb).
  - **MegaGrow** (egg) is **2.2×**: new `Ball.MegaGiantRadius = 8.8`.
  - Bonk, catch, reveal and crown touch all scale from the radius as before.
- **Consequences, accepted:**
  - (final, Length 25) The flipper gap is about 14 clear, and a GIANT is 14.4, so a GIANT still can't drain through the
    middle. The 23 row "GIANT resting in the V" stands, but it's marginal: WP-Table confirms it in the sim.
  - **WP-Table checks the ramp channel** (16 wide, walls r 1): a 14.4-stud GIANT may fit. If it does, the make trigger
    must reject a Giant ball, so "a GIANT can't ride the ramp" stays true.
  - The outlanes (12.8) still reject a GIANT.

### 26.9 Neon signs (environment-artist: Neon blocks plus SurfaceGui; WP-Server drives the state attributes)

- **R-O-A-R sign:** above the top lanes, 4 letter panels, each about 8 × 8 studs.
  - A lit lane's letter is full Neon.
  - An unlit letter blinks slowly (0.5 Hz, Transparency 0.2 ↔ 0.7).
  - When all 4 complete, the whole sign flashes at 6 Hz for 1.5 s.
  - It reads the local player's lit lanes (client-side, per viewer).
- **REX JACKPOT sign:** on the Skull Gate, showing the live jackpot value (the `Jackpot` attribute).
  - It pulses gold at 1 Hz while any player in the round is GIANT.
- **RAMP sign:** an arrow over the ramp mouth reading "RAMP 2,500".
  - It flashes at 3 Hz while a ramp combo is lit (8 s after a ramp), then reads "COMBO 5,000".
- These replace the deferred unbuilt round-2 visual items. The round-2 items already built stay.

### 26.10 Every hit scores

| Element (`Layout` kind) | Points | Notes |
|-------------------------|--------|-------|
| Post (every `Post` circle: sling posts, separator posts, ramp posts) | **25** | new |
| Slingshot kick | 50 | as before |
| Bumper (L, R and **BumperC**) | 100 | x2 while GIANT |
| Nest Skull | **250** | was 100 |
| Walls, gates, flippers, flipper guards | 0 | |

- Everything is multiplied by R-O-A-R, and by the Surge x2.
- **Config:** new `Post = { Points = 25, Cooldown = 0.12 }` and `NestSkull = { Points = 250 }` in TableTuning;
  `Bumper.Points` and `Sling.Points` are unchanged.
- **Feedback:**
  - a ding pitched by kind: post 1.3, sling 1.1, bumper 1.0, Nest Skull 0.8;
  - a `Juice.Float` "+25" in white (or in the multiplier colour when it's above x1).
- **Server:** a per-element cooldown on the claim's `t` (with `Validation.EventTimePast` slack; the QA-16 pattern), and
  a combined cap of **15 hits/s** per player (`Validation.HitMaxPerSec = 15`, replacing `BumperMaxPerSec`).

### 26.11 Onboarding (reduced to prompts)

- **Cut:**
  - save-every-drain;
  - game-1 unlimited kickbacks and the kickback cap;
  - the tutorial ghost and the private GROW flask;
  - the private Rex Echo and its 25,000 jackpot;
  - hiding the server Rex from new players (change 3);
  - the game-1 "no best" and "no recentGames" rules;
  - the Echo fallback (`EchoFallbackAfter`, `EchoFallbackGameCap`, `Game1KickbackCap`);
  - the first-flip slow motion;
  - `PerfectWindowGame1`;
  - the hub stages 1–3 and the 4-second intro swoop.
  - New players join on the terrace like everyone else, with the 2.0 s swoop.
- **Kept, on the account's first round only** (`gamesPlayed == 0`):
  - **One-time contextual prompts**, each shown once and then gone after its beat or 6 s:
    - `Launch` "HOLD... let go in the GREEN!"
    - `Flip` "TAP to FLIP!" (device word)
    - `Footprints` "Footprints = a ghost! Roll into it!" (first time prints are within 60)
    - `Giant` "GIANT! Bonk the Rex!" (first GROW)
  - **A 15 s ball save on the first ball only** (`Game.BallSaveFirstBall = 15`, replacing `BallSaveGame1`). Every later
    ball, from ball 2 of the first round on, uses 8 s, or 12 with Long Save.
  - **The wider skill-shot window** on the first launch: `SkillWindowGame1 = 0.45–0.85`, lit lane O, `ChargeTimeGame1 = 1.6`.
  - **First catch Rare+:** new accounts start with `lurePending = "Rare"`. The existing Rare Lure spawns
    `Onboarding.FirstLureDelay = 5` s after the first launch, at a waypoint 40–80 from the ball. It's private, never
    expires, and has coloured prints.
    - The `Footprints` prompt points at the Lure first, so the first catch is Rare or better unless the player catches
      a shared ghost before it.
- **Economy:** the first round's Fossils stay at 160–180 (`FirstGameMin/Max`), and the second round's welcome bonus
  stays, so the 200 item is affordable after round 2.
- **Config, `Onboarding`:** keep `ReturnSwoopTime = 2.0`, `IntroSkipAfter`, `FlipPromptY`, `FlipPromptDist` and
  `AutoReplay*` (unused), and add `FirstLureDelay = 5` and `PromptTime = 6`. `Game.BallSaveFirstBall = 15` lives in Game.
  Delete the tutorial-ghost, GROW, Echo, fallback, first-flip and stage keys.

### 26.12 Edge cases (rev 4)

| Case | Rule |
|------|------|
| Join mid-round with ≥ 90 s left | Enter at once with 3 balls. Otherwise wait on the terrace for "Next round in M:SS". |
| Leave mid-round | Fossils paid as now; removed from the live board. If they were the last non-Out player, the round ends early. |
| Everyone Out | Results at once (12 s), then Intermission. |
| One player AFK in the round | AFK at 90 s (dimmed, not counted for the early end); Out at 180 s AFK (`Afk.EndGameAfter`). On the terrace, idle > 60 s means not dropped into the next round. |
| Solo | Rounds, medals, best, Rex, Rampage and the shop all work. No Podium, crown or KNOCKOUT; "ROUND COMPLETE" at the end. |
| A bump during a ball save, then a drain | The save catches it, so no KNOCKOUT and no ball lost. |
| Two rivals bump the victim | The last validated bump inside 3 s gets the KNOCKOUT. |
| Gulped while the ball save is active | The old spit to the flipper; counts as the save. |
| GIANT bonks the Rex during a gulp hold | `RexRescue`; the held ball plays on and isn't lost. |
| An extra ball at 4 | +25 Fossils instead. |
| Round ends with a ball in the Nest, ramp or hold | Frozen and scored as is; the round score is final at 300 s. |
