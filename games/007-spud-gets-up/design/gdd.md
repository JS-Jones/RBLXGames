# Game design: Spud Gets Up (at most 400 lines; keep design/sheet.md in sync)

Source: `pitch.md` (locked), the binding rules in `owner-notes.md`, the physics and grip rules in `advice.md` (both
sections are binding), `style.md` (looks, material names, faces). **Numbers here win over any non-visual number in
style.md.** Units: studs; 1 stud is shown as **1 m** on the HUD. Axes: x across (right +), y up, play plane z = 0.
The world is side-on 2D. Every collider is a polygon in `src/shared/Course/zone<N>.json` (schema: gameplay engineer);
the coordinates below are polygon corners or centres and may move up to 1 stud if the bot needs it.

## 1. Kit configuration
| Kit part | Use | Settings |
|---|---|---|
| Currency | **Golden Crumbs**, no round payout | granted on pickup (+1), first summit per generation (+5), Goals rewards |
| Shop | chair and fork skins (+ the variety skins you have earned, price 0) | table in section 9 |
| Prestige | the generation count (`KitPrestige`, leaderstat "Gen") | `base` 0, `growth` 0, `bonus` 0 (no multiplier), `busy(h)` = true unless the player is at the summit; `reset(h, data)` = section 8 |
| Boards | Best Height (max), Rebirths (max), Fastest Climb (min sim steps, verified runs only) | section 8 |
| Milestones | the Goals board: 3 tracks (section 9) | rewards in crumbs |
| ProgressMap | the height bar, zone bands, YOU and BEST heads, the cake at 900 | ticks at the zone lines |
| HudLayout, Tooltip, Feed | every HUD element is a slot; one-time hints; personal toasts | |
| **Cut** | Rounds, Lives, Daily, Offers, Stations, Events, Invites, Podium, Lobby (server size 1, a continuous climb) | |
| Robux | **none at launch** (plan.md). Never sell height, skips or checkpoints | post-launch candidates for the owner only: "Moonlight Fork" pass 99 R$ (fork skin), "Gingham Chair" pass 79 R$ (chair skin). Ids stay 0 and the Robux module stays off, so nothing shows "SOON" |

## 2. Difficulty target (QA measures these)
- **Skilled first clear (prologue to summit): 1.5-3 h.** Per zone: Z1 10-20 min, Z2 15-30, Z3 15-30, Z4 15-30, Z5 20-40, Z6 15-30.
- **Expert route: under 10 min** of sim time from the start line to the summit. The scripted expert bot must clear the
  whole house in **at most 8:45** (Z1 60 s, Z2 75, Z3 90, Z4 100, Z5 110, Z6 90).
- **Noisy bot** (expert route with aim noise sigma 0.3 studs and 0.1 s timing jitter): fails each **signature
  obstacle 30-70 %** of attempts, each ordinary obstacle 5-30 %. Outside these bands the obstacle is retuned.
- Margins: no required move needs more than **8.5 studs of reach** (max 9) or more than **85 % of the bot's best
  fling**. The ladder check (advice addendum 5) passes on every zone.

## 3. Loops
- **30 s:** aim the fork, dig into something matte, haul, re-plant higher. Read the material; feel the creak; save a slip.
- **5 min:** clear one obstacle or fall off its signature move, read the note that flutters down, try again.
- **Long:** best height, the next zone's look and notes, the Notebook (found/total), crumbs for skins, the summit,
  rebirth into the next variety, then the speed board.

## 4. Mechanics (the fork; the physics are the engineer's, from advice.md)
**Body:** Spud rooted to an office chair, 4.5 W x 6 H, centre of mass (pivot) 2.9 above the base. **The wheels never
roll: Spud's roots have grown through the casters** (chair friction 0.8). One giant fork, the only tool, reach
**2.5-9 studs** from the pivot, aimed in the world frame.
| Action | Desktop | Phone | Gamepad | Rule |
|---|---|---|---|---|
| Aim | move the mouse (pointer locked; Esc frees it) | drag on the aim pad (right 55 % of the screen) | right stick (deadzone 0.15, curve ^1.8, full tilt 14 studs/s) | relative motion of the fork head, clamped to the 2.5-9 ring |
| Hold (dig) | hold left mouse button (or Space) | hold the HOLD button (128 px, bottom-left) | hold RT | press buffered 0.1 s; digs only on **grip** class within 0.15 studs and under 30 studs/s approach |
| Haul | move while dug in | drag while holding | stick while holding | the dig is a free pivot; the drive moves the chair |
| Pogo | push the head down onto anything | same | same | pushing needs no grip: **pogo works on any surface, pulling needs grip** |
| Fling | release while swinging | lift the thumb off HOLD | release RT | no bonus impulse: you keep the chair's own speed |
**A dig breaks** (advice addendum 3): on release; over the load limit (creak cue at 70 %); when the fork goes taut at
over 20 studs/s (a caught fall rips out); rot after 1.5 s. So small slips can be saved and big falls cannot.

**Material classes (one look each, style.md):**
| Class | Surfaces | Dig | Friction | Extra |
|---|---|---|---|---|
| Grip | wood, cork, paper (books), cardboard, carpet, flat cloth, soil, brick, matte slate | yes | 0.8 | toothed GripHoney lip |
| Slip | glass, glaze (mugs, tiles), metal, paint (shaft walls, glossy doors), wet | never | glass/glaze 0.15, metal/paint 0.25, wet 0.08 | streaks; the shaft side walls are always paint |
| Spring | puffy fabric (towels, pillows, socks) | yes | 0.8 | one spring per patch, sag up to 1.5 studs, returns at most 0.6 of the energy |
| Root | swing roots (Z4) | yes | 0.8 | kinematic pendulum on step count, fixed period and phase |
| Rot | grey boards and holds (Z5; creeps lower per rebirth) | yes, 1.5 s | 0.8 | crumbles from 1.0 s, shakes at 0.5/1.0/1.4 s; resets 0.5 s after you let go |
| Cake | the prologue cakes | never (pushed, dragged or hooked, never speared) | 0.6 | mass 0.25 |

**Feedback (every action answers, with sound):** dig = "thunk" + chips + TipFlash; skid = "squeak" + sparkle;
creak at 70 % load; rip-out = "pop" + bark/chip burst; land = bump, squash, dust ring (stars over 40); new best
height = chime + "NEW BEST 214 m"; crumb = jingle + "+1"; note = paper rustle; zone line = a 3 s banner with the zone
name. Height number on the HUD ticks every metre. Spud's 13 faces follow style.md's table.

**Server checks:** replay of the quantised aim (advice 6); impossible height gains revert; unverified runs still
save height and progress but skip the Fastest Climb board. Crumbs, notes and the summit are claimed on the server
only if the verified pose is within 6 studs of them.

## 5. The cake prologue (3-4 min, midnight kitchen, gen 0 only)
**Pinned or free (the rule):** at the start of every generation Spud's roots go through the chair **into the
floorboards**: the chair is **pinned** (cannot move at all). The first cake eaten is a sugar rush: Spud wiggles,
the roots slurp out of the floor with a soil burst, and from then on the chair is **free** (forever, saved). The
roots stay wound through the seat and the casters, which is why he takes the chair everywhere and why it never rolls.
**Eating:** a cake is eaten when it touches the chair or Spud (Chomp x3, crumb burst, "+1 CAKE", cake counter 1-5).
**Cake safety:** a cake that falls into the dishwasher pit, off the fridge's far side, or 20 studs from its spot puffs
and reappears on its spot after 2 s. Cakes can't be stuck: no cake spot lies within 1 stud of a slip-walled corner.

Kitchen: floor y 0 (wood boards), x -60..70; left wall with the cellar door at x -58; window with the moon behind.
| # | Where | Layout (studs) | Teaches | Target time |
|---|---|---|---|---|
| 1 | hearth, floor | chair pinned at x -45; cake 1 (sponge) on the floor at x -38 | aim; get past the cake, pull it in | 30 s |
| 2 | under the table | glazed pink tiles x -34..-28 (slip); table top x -26..-14 at y 7 (wood, underside 6.5, legs are backdrop); cake 2 on the floor at x -18 | **HOLD to dig, pull to haul**; tiles skid; dig up into the table underside to pull along | 45 s |
| 3 | step stool | step 1 x -4..0 top y 4; step 2 x 0..4 top y 8 (wood; 4-stud ledges, the low end of a ledge haul); cake 3 on step 2 | **step-hook**: hook a lip, haul up and over | 45 s |
| 4 | the open dishwasher | a pit x 4..16 (racks pulled out, metal, floor y 1.5); counter x 16..56, top y 6: a glossy metal trim x 16..26 (slip), then wood; glossy doors below; cake 4 at x 28. The fling gap is **sized from the engineer's measurement** (12 placeholder) | **fling**: dig on step 2, swing, let go, land on the trim; a miss drops you in the pit (climb out left onto step 1, 2.5 up, in 15 s). From the pit the first wood is 12.4 from the pivot (R3) | 60 s |
| 5 | the fridge | fridge x 56..66, 14 tall, glossy with a domed top; cake 5 on top at x 57.5; a 3-stud gap to the wall at x 70 (too narrow for the chair) | hook the cake off the edge from the counter: it drops into your lap | 20 s |
Intended alternative: a pogo out of the pit onto the trim (4.5 up) also works; the hint teaches the fling.
Cake 5: the fridge top is 8 above the counter, beyond a wood pogo (6.3) and domed glossy, so it can't be climbed.
Hints (once each, Tooltip, device-worded): cake 1 aim; cake 2 HOLD and "shiny slips, matte grips" on the first skid;
cake 3 "hook the lip"; cake 4 "let go to fling" after 10 s on the stool; cake 5 none. Mum's note beside each cake.

## 6. The turn (11 s; skippable from the second time it plays, saved `turnSeen`)
1. (0.0 s) Cake 5 lands in Spud's lap. Chomp... he stops. The cake is grey and furry. Face: Slipping, then Flat.
2. (1.0) Music box slows and drops a semitone; the Turn lighting preset (saturation -0.35 over 4 s).
3. (2.0) The fridge note unfolds big on screen (section 13, `Turn.Note`). It stays until tapped or 6 s.
4. (4.0) Grey fuzz creeps from under the cellar door, 20 studs across the floor, and stops (cosmetic; still wood).
5. (5.5) Spud tries to stand: "Hnnngh." The chair lifts with him. He looks at the fork. Determined face.
6. (7.0) The camera pulls up once (4 s): the shaft above the fridge fades into the dark; tonight's cake glows pink
   at the very top. Then it returns to the chair. Title stamp: **SPUD GETS UP**.
7. (11.0) Control returns on the counter. The climb music starts. HUD shows height. Skip = jump to step 7.
**Later generations:** the chair starts pinned at the hearth in a more decayed kitchen; the **only** cake is the grey
one, on the floor at x -38. Dragging it in pops the roots and plays the turn (skippable); control returns at the
hearth and the floor, stool, pit and counter are simply the foot of Zone 1.
**Start line** (Fastest Climb timer): the first sim step after the turn where the chair's base is above y 6.5 on the
counter. Same line for every generation.

## 7. The climb (6 zones, 900 studs). Shaft: x 10..70, side walls are paint (slip).
**Fairness rules (hard but fair, each one has a test):**
- **F1 Deterministic.** No randomness anywhere. Everything that moves is player-driven (springs) or runs on step
  count (roots, wind, rot) with a tell of at least 1.5 s.
- **F2 Readable materials.** Every collider has exactly one class; play surfaces have the lip, the Ink edge and
  value contrast (style.md); scenery has none and never collides. Greyscale render test per zone.
- **F3 Next hold visible.** From every rest spot on the route, the next route hold is within 22 studs up and 20
  across, so it is on screen at the rest zoom (50 tall, chair at 40 %).
- **F4 No blind jumps.** Every fling's landing is in frame at release: gaps at most 14 studs, and the hanging zoom (70
  tall) shows both sides.
- **F5 Fall caps.** An ordinary fall (from any hold not part of a signature obstacle) loses at most **60 studs**.
  Signature falls land where listed. **No fall loses more than 320** (only Soft Boards exceeds 240). Every fall lands
  on a designed catcher (flat, at least 6 wide, with a lip or a wall end); nothing leaves the shaft.
- **F6 No softlocks.** Every rest spot can be left with the standard fork: no slip-walled pit deeper than 8 without a
  grip lip in reach; every gap is either under 2 studs or over 5 (the chair never wedges); no grip surface sits under
  a ceiling lower than 7 (room to swing). Bot test: from 200 sampled rest poses per zone, the bot climbs 3 studs or
  reaches the route within 20 s.
- **F7 Ladder check.** No chain of grip holds under 9 apart climbs more than 15 studs without a slip section, an
  overhang or something moving (advice addendum 5). Each obstacle below names its "breaker".
- **F8 Same controls everywhere.** Reach, forces and sensitivity never change by zone; wind pushes the world, not the fork.
- **F9 Fair camera.** Never rotates, never cuts in play; it shows 25+ studs above the chair and, while hanging or
  falling, the catcher below.
- **F10 Saves never help or hurt.** You come back exactly where you rested (section 8).
- **Safety net:** if the chair moves less than 1.5 studs in 90 s of active input, a **WIGGLE** button appears. It
  moves the chair to the nearest rest spot at or below its height (never higher) and logs a QA event (a geometry bug).

### Reach rules (measured in M0, `src/shared/Fork/Tuning.luau`; the course validator enforces them)
Measured from the surface the chair stands on (pivot 2.9 up): **hook without a pogo up to 11.9** above it; **with a
perfect pogo up to 18.2 (wood), 19.1 (metal), 19.3 (glass, glaze)**; a perfect dug-in vault gains 7.3; a ledge haul
clears ledges of 4-14; a dig catches falls of up to about 3 studs (longer ones rip or skid); ceiling pull-ups hold,
swings of +-5 studs a second rip.
- **R1 Plain move:** a hold meant to be hooked from standing is at most **11** above the stand surface (92 %).
- **R2 Pogo move:** a hold meant to need a pogo is 13-17 above the stand surface (under 90 % of a perfect pogo).
- **R3 Out of reach:** a grip point that must not be hooked from a stand surface is at least **20.5** above it, or
  more than 9 from every pivot position the chair can reach there (pogo included). Holds behind a solid surface
  count as out of reach only if the tip can't get round its edge within 9.
- **R4 Shortcuts:** only the ones listed per zone are intended (expert tech, worth a few seconds). Any other skip the
  bot finds is a course bug and gets fixed in the geometry, not in the fork.
- **Flings:** the 12-stud flings (prologue cake 4, 1-7, 2-4) are **sized from the engineer's fling measurement** (target
  70-80 % of the bot's best fling); until then, 12 is a placeholder.

### Zone 1: Kitchen Heights (y 0-172). Pink, glossy. New idea: wood grips (and pogo). Expert 60 s.
Layout: the left and middle (x 10..48) hold the route; **x 48..70 above the fridge is an open drop** (only the
kitchen window behind it) down to the fridge's domed glossy top, which slides you off its lip to the counter or floor.
| # | Obstacle (y) | Polygons | Skill | D | Breaker | A failure lands |
|---|---|---|---|---|---|---|
| 1-1 | Spice Shelves (6-30) | shelves 10 wide, 0.8 thick: S1 x 30..40 top 14, S2 x 16..26 top 22, S3 x 30..40 top 30 (each 8 up: R1); wood front lip 1 tall; tops glossy oilcloth (slip) lined with glass jars | step-hook chain, sideways each time | 2 | slip tops, alternating sides | counter y 6 (max 24) |
| 1-2 | Mug Tree Pogo (30-44) | wooden mug tree on S3 at x 36, post to y 38, 4 glazed mugs; cupboard C1 x 14..30, y 44..56; its bottom-right wood trim (30, 44) is 14 above S3 (R2: pogo on the glossy top) | **pogo** off S3 to get in reach, then hook | 2 | overhang + pogo | S3 |
| 1-3 | Cupboard Corner (44-56) | C1: glossy doors and sides; wood only at the bottom-right trim (30, 44), a hinge knob (30, 50) and the top lip (30, 56); top wood x 14..30. The top lip is 26 above S3 (R3: no pogo skip) | swing out round the overhang, knob, top lip | 3 | overhang, glossy side | S3 or counter (max 50) |
| 1-4 | Cooker Hood (56-96) | metal hood duct x 18..24, y 56..110 (slip); utensils hang either side on fixed hooks: wooden spoon (13, 64), spatula (28, 69), whisk (28, 75, metal decoy), ladle (13, 81), wooden tongs (28, 87), rolling pin bar x 12..18 at y 92; hood shelf x 24..32 top 96 (wood) | step-hook around a slip duct, sideways each move | 3 | slip duct, decoy | C1 top y 56 (max 40) |
| 1-5 | Pan Rail (96-100) | wooden rail underside x 30..40 at y 104 (grip, 8 above the hood shelf), metal pans hanging at x 34 and 38 (slip, static); clock shelf x 40..48 top 100. From the hood shelf the clock shelf lip is 10.3 from the pivot (out of reach) | hang and traverse right under a ceiling: swing hard and it rips | 3 | overhang | plate rack catcher x 30..48 y 72, **metal** (slip; max 28) |
| 1-6 | Calendar Board (100-130) | cork board x 40..48, y 104..130; two glass picture frames across it at y 110..113 and 119..122; high shelf x 30..48 top 130 (30 above the clock shelf: R3) | haul up a face, reach over the glass | 2 | slip frames | clock shelf / plate rack (max 58) |
| 1-7 | Drawer Fling (130-138) | from the high shelf's left end (x 30) fling left over a gap (x 18..30, **size from the engineer's measurement**, 12 placeholder; open above y 110) to an open drawer x 10..18, front lip (18, 138); the lip is 15 across from the shelf pivot | **fling** and land | 3 | gap | hood shelf y 96 or duct top 110 (max 42) |
| 1-8 | Cookbook Stack (138-156) | books on the drawer x 10..24 in 3 steps (tops 144, 150, 156; cloth = grip), the middle one in a glossy dust jacket (slip) | step-hook | 2 | slip book | drawer / hood shelf |
| 1-9 | **Over-Fridge Knobs** (156-172) | ceiling x 24..70 at y 170 (paint, slip); wooden peg knobs 1.2 across under it at (31, 163), (40, 165), (49, 166), (57, 167); pantry hatch x 60..68 through the 2-thick ceiling, wood lip (60, 170)-(60, 172) | hook knob to knob (9 apart: swing gently, re-hook), last two and the hatch over the open drop | 4 | overhang, ceiling, open drop | knobs 1-2: high shelf (max 40). **Signature: the Fridge Lip** (from knob 3 on) to the fridge top, slide off the lip to the counter or floor. Re-climb about **2 min** |
- **Intended shortcuts (R4):** pogo from the counter straight to S2 (16 up, 65 % of a wood pogo) and from S1 to S3;
  pogo from C1's top past the spoon to the spatula; pogo up the calendar past the first frame; pogo from the
  drawer to the top book; a fling across the pans instead of the Pan Rail. From the metal plate rack (catcher) a
  pogo back to the tongs is the intended recovery.
- **Golden Crumbs:** G1a on the whisk's cap (28, 77): drop onto it from the spatula (risk: C1 top). G1b on a 4-stud
  extension of the clock shelf x 48..52 over the drop (risk: Fridge Lip). G1c on a ledge just past the hatch at
  (68, 170): swing past the hatch to it (risk: Fridge Lip).
- **Pinned notes:** N1-1 under S1, N1-2 by the mug tree, N1-3 the calendar (landmark, near wall), N1-4 the high
  shelf, N1-5 the hatch lip. **Rebirth note spot:** the calendar.

### Zone 2: Pantry (y 172-308). Warm jars. New idea: glass and metal slip (pull needs grip, pogo doesn't). Expert 75 s.
Layout: **x 10..26 is the Jam Stack drop column**, open from y 292 down through a broken floorboard hole (x 10..24
in the pantry floor, top y 172) to the Cookbook Stack top (y 156) in Zone 1. The route lives in x 26..70.
**The hole is not a shortcut (R3):** its lip is only 16 above the top book, so the hole's edges, the pantry floor
x 24..34 around it (glazed tiles) and the ceiling under it are all slip. The nearest grip, the floor at (34, 172),
is 14 from the best pivot over the books (x 21.75, y 165.2 after a perfect wood pogo). The bot checks it.
| # | Obstacle (y) | Polygons | Skill | D | Breaker | A failure lands |
|---|---|---|---|---|---|---|
| 2-1 | Hatch Lip (170-172) | pantry floor top 172: wood x 34..60 and x 68..70, glazed tiles x 24..34 | haul up through a hole | 1 | overhang | (part of 1-9) |
| 2-2 | Tin Steps (172-191) | metal tins (slip): T1 x 50..58 top 176 (4 up: 63 % of a wood pogo, a gentle first pogo-only step), T2 x 42..50 top 181, T3 x 34..42 top 186 (5 up each: 69 % of a metal pogo), T4 x 34..38 top 191 on T3 | **pogo only**: no grip on any of it | 3 | all slip | pantry floor (max 19) |
| 2-3 | Cork Jars (191-215) | jar shelf x 40..64 top 200, wood lip (40, 200) hooked from T4 (9 up), standing room x 40..44; glass jars with cork lids 4 wide: J1 x 44..48 top 205, J2 x 52..56 top 210, J3 x 60..64 top 215; shelf underside 13 above T3 | hook a lid, perch on it, next lid | 3 | glass sides | jar shelf / tins (max 24) |
| 2-4 | Treacle Gap (215-218) | from J3 fling left over a gap (x 48..60, **size from the engineer's measurement**, 12 placeholder) to the long shelf x 26..48 top 218; its right end x 42..48 is a glossy biscuit tin (slip top too), its underside is paint | fling past the tin | 3 | gap, slip landing | jar shelf (max 22) |
| 2-5 | Bottle Row (218-242) | glass bottles stand on the long shelf, cork stoppers 1.5 wide (too narrow to sit on) at (40, 226), (32, 232), (39, 238); a treacle drip (wet) on the shelf x 30..36; upper shelf x 26..46 top 242 (24 above the long shelf: R3) | hang from stopper to stopper, never resting | 4 | glass, no rest | long shelf (max 24) |
| 2-6 | **Jam Jar Stack** (242-288) | 7 jam jars (glass) on a bracket x 22..28 at y 242, leaning left over the drop column; cork lids 3 wide at (25, 248), (20, 254), (24, 260), (18, 266), (22, 272), (16, 278), (20, 284); bread bin ledge x 10..20 top 288 (wood). One jar is the "Cakes for Spud" jar (landmark, lit from behind) | hook, perch on a 3-wide lid, zig-zag up over the drop | 4 | glass jars, open drop | first two lids: upper shelf. **Signature** (from lid 3 on): down the hole to the Cookbook Stack (y 156) in Zone 1, then the Over-Fridge Knobs again. Re-climb about **6 min** |
| 2-7 | Broom and Vent (288-308) | a broom hangs on 2 pegs, handle (wood) from (22, 290) to (27, 300); pantry ceiling y 302 (paint); vent hole x 30..40 with a wooden frame lip (30, 302)-(30, 308); laundry floor at y 308 beyond. From the bread bin the frame is 13 from the best pivot (R3: the broom is needed) | hook the broom, then the vent frame, haul in | 2 | ceiling | bread bin ledge (max 20) |
- **Intended shortcuts (R4):** a near-perfect pogo from T2 to the jar shelf lip (19 up, 99 % of a metal pogo:
  expert only); pogo from the jar shelf to J3; pogo from the upper shelf to lid 3, and from any lid to the lid two
  above (12 up). None of them skips a signature move.
- **Golden Crumbs:** G2a on a small glossy tin x 54..58 top 180 stacked on T1 (risk: slide off right into the hatch:
  the Fridge Lip). G2b on the upper shelf's right end x 46..50 past a treacle patch (risk: long shelf). G2c on a lip
  (13, 284) beside the top lid, over the drop (risk: the Jam Stack fall).
- **Pinned notes:** N2-1 the pantry floor by the hatch, N2-2 on T3, N2-3 beside the "Cakes for Spud" jar (near
  wall), N2-4 the upper shelf, N2-5 the bread bin. **Rebirth note spot:** the Jam Jar Stack bracket.

### Zones 3-6 (M2; same table format to be filled before M2, shorter for now)
| Zone (y) | New idea, rules | Route in order (surface, skill, D) | Signature fall | Crumbs / notes |
|---|---|---|---|---|
| 3 Laundry Chute (308-470), pastel, groaning pipes. Expert 90 s | **Spring:** puffy fabric sags up to 1.5 and springs back (max 0.6 of the energy): land or pogo on it to gain height; dig into it and it sags under you | 3-1 Towel Rail (wood rail + towels, spring, haul, 2); 3-2 Pillow Bounce (3 pillows, pogo-bounce to gain 6, 3); 3-3 Pipe Gap (metal pipes, wooden clamps, step-hook between slip, 3); 3-4 Tiny Clothes Line (cloth on a sagging line, overhead traverse, 3, lore); 3-5 **Sock Line** (8 pegged socks over the chute mouth, each sags more, 4); 3-6 Lint Trap (cardboard box exit, 2) | **Sock Line:** down the chute to the Pantry's long shelf (y 218), about **12 min** | crumbs: on a pipe elbow, on top of the washer, on the last sock's peg. Notes at 3-1, 3-3, 3-4 (tiny clothes), 3-5, 3-6; rebirth spot 3-5 |
| 4 Stairwell of Chairs (470-620), dim, grey Spuds asleep in rooted chairs, warm nightlights. Expert 100 s | **Roots swing** on a fixed cycle (period 3.2-6 s, amplitude 25-40 degrees, creak at each end): dig in, ride, let go at the far end | 4-1 Banister (wood rail, glossy spindles, haul up a slope, 2); 4-2 Uncle Mash's Root (first swing, catcher just below, 3); 4-3 Stair Treads (carpet treads, polished-wood runners on every other one, step-hook, 3); 4-4 Root Curtain (3 roots, offset phases, 4); 4-5 **Grandspud's Swing** (one 24-stud root, period 6 s, over the stairwell well, 5); 4-6 Landing Door (wood frame, 2) | **Grandspud's Swing:** to the stairwell's bottom landing (y 480), about **20 min** | crumbs: on a sleeper's nightlight shelf, at the end of a root's swing arc, above the door. Notes at 4-1, 4-2 (Uncle Mash), 4-3, 4-5, 4-6; rebirth spot 4-5 |
| 5 Damp Attic (620-770), mould, fog, slow bulbs. Expert 110 s | **Rot lets go** 1.5 s after you dig in (shakes at 0.5, 1.0, 1.4 s; crumbles from 1.0): keep moving; wet boards slip | 5-1 Joists (wood with wet patches, 2); 5-2 Rot Rafters (5 rot holds in a row, swing-hook without stopping, 4); 5-3 Box Mountain (cardboard grip, damp boxes wet, 3); 5-4 Mum's Chair (rest spot under the broken window, lore, 1); 5-5 **Soft Boards** (6 rot boards across a 30-wide hole in the attic floor, 5); 5-6 Window Frame (wood frame, out to the roof, 3) | **Soft Boards:** through the hole and down the stairwell well into the top of Zone 3 (y 440), the worst, about **35 min** (max 320 studs) | crumbs: on a beam over the hole, in a hatbox, on the window latch. Notes at 5-1, 5-2, 5-4 (Mum's chair), 5-5, 5-6 |
| 6 Moonlit Roof (770-900), blue slates, huge moon. Expert 90 s | **Wind** on a fixed 10 s cycle: 6 s calm, 2 s warning (leaves stream, windsock fills, whoosh rises), 2 s gust pushing the chair 0.5 m*g toward the roof's open side. Matte slates grip, wet slates slip | 6-1 Gutter (metal gutter, wooden brackets, 2); 6-2 Slate Field (35-degree pitch, matte and wet slates mixed, 3); 6-3 Chimney Stack (brick grip, gusts on the open side, 4); 6-4 Aerial (metal, wooden mast cap, 3); 6-5 **Weathervane** (wooden rooster tail and arrow on a metal pole, hook in the calm, 5); 6-6 Ridge to the garden (slates, 2) | **Weathervane:** down the outside wall to the Stairwell's roof ledge (y 590), about **25 min** | crumbs: on the chimney pot rim, on the aerial's tip, on the moon-side ridge tile. Notes at 6-1, 6-2, 6-3, 6-4, 6-6 |
| **Garden (900-930)**, rose-gold | the summit: a soil bed; touching it ends the climb | Mum in bloom, her vine holding tonight's cake; plants of everyone who got up (section 11) | none | Mum's tag |

**Rot creep per rebirth (harder, never easier):** generation 1 turns 3 Zone 4 holds to rot (the 3rd stair tread, the
banister cap, the landing door's top lip); generation 2 adds 3 in Zone 3 (the towel rail's right end, the 2nd pipe
clamp, the lint box lip). It stops there (cap: Zone 3). Every rot hold is one you pass in under 1.5 s on the route.

## 8. Rebirth, saving and boards
**The summit (12 s, never skippable the first time):** the chair touches the soil bed; the timer stops; Mum opens her
eyes and sways; her vine offers tonight's cake; Chomp; her tag reads (section 13). Then two buttons: **PLANT ME**
(rebirth) and **STAY A WHILE** (roam the garden; PLANT ME stays on screen and in the menu).
**Plant me:** Spud's roots go into the soil and he blooms into a flower in his variety's colour (his plant joins the
garden for good); a seed potato rolls down the roof and the chimney; the camera follows it to the kitchen chair,
where it sprouts as the next variety and roots into the floor (pinned). Then the one-cake prologue and the turn.
| Generation | Variety (skin) | Kitchen | New in the climb | Rebirth notes (signed by your previous Spud) |
|---|---|---|---|---|
| 0 | Classic Spud | bright, pink | | none |
| 1 | Russet | decay 1: dust, one cobweb, pink 8 % greyer | rot in Zone 4 (3 holds) | 5, signed "Spud" |
| 2 | Sweet | decay 2: cracked tiles, fuzz along the floor edge | rot in Zone 3 (3 holds) | 5, signed "Russet" |
| 3 | Purple | decay 3: the kitchen bulb dims slowly | | 5, signed "Sweet" |
| 4 | Golden | decay 4: grey reaches the stool | | 5, signed "Purple" |
| 5 | Hash Brown | decay 5 (max) | | 5, signed "Golden": the story of the first Spud who sat down to wait |
| 6+ | the 5 varieties again with a CrumbGold rim and a numeral ("Russet II") | decay 5 | | none new; all old notes stay in the Notebook |
- **Resets:** position (to the hearth, pinned), the run timer, this generation's Golden Crumb pickups (they respawn).
- **Keeps:** crumbs, skins, Best Height, best time, notes found, the garden, settings, `turnSeen`.
- **Perk: cosmetic only** (the variety skin, one more flower on the chair back, up to 5). Rebirth notes sit at the
  rebirth spots (hearth, calendar, Jam Stack bracket, Sock Line, Grandspud's Swing); only this generation's are pinned.
**Saving the position:** the server saves the last **resting pose** (verified, touching terrain, under 0.5 studs/s for
0.5 s, not digging) every 5 s if it changed, and on leave. **Leaving while dug in** saves the last resting pose.
**Leaving while airborne** (no contact for 0.3 s, or falling faster than 8 studs/s) saves the **highest catcher rest
spot directly below the chair** (from the course data), so quitting never undoes a fall. Rejoin: the chair appears
in that pose with the fork at rest, a 1 s "settle" with no input, and a toast "Back where you left off: 214 m".
**Reset climb** (Settings, double confirm): back to the kitchen hearth floor, free (no prologue); keeps the
generation and everything else; the run timer restarts.
**Boards (kit Boards):** Best Height (whole metres, max, all time), Rebirths (generation, max), Fastest Climb (sim
steps at 240 Hz from the start line to the summit, verified runs only, lowest wins; shown m:ss.ss). The run timer
counts sim steps only, so it pauses while you're away and adds up across sessions.

## 9. Bonus systems: Golden Crumbs, shop, Goals, Notebook
- **Golden Crumbs:** 3 per zone (18 per generation) on risky off-route spots, collected when the chair touches one
  (claim radius 6 from the verified pose). They respawn each generation. +5 for each generation's first summit.
- **Shop (kit Shop; equip any time from the menu):**
| Chair skin | Price | Fork skin | Price |
|---|---|---|---|
| Plum Office (default) | 0 | Kitchen Steel (default) | 0 |
| Gingham | 6 | Wooden | 5 |
| Biscuit Tin | 10 | Candy Stripe | 8 |
| Teacup | 16 | Rose Gold | 14 |
| Bubblegum | 24 | Jam Drizzle | 22 |
| Moonbeam | 40 | Starlight | 36 |
Variety skins (Spud tab): earned by reaching each generation, price 0. Total shop cost 181 crumbs (about 8 generations).
- **Goals (kit Milestones), one next step per track:** Height: 50, 100, 170, 310, 470, 620, 770, 900 m (reward 2, 2,
  3, 3, 4, 4, 5, 8). Notes: 5, 10, 20, 40, 60, 80, all (2, 2, 3, 4, 5, 6, 10). Rebirths: 1-5 then every 5 (5 each).
- **Notebook (menu):** every note found, by zone, with "?" cards for the unfound ones (count shown per zone). Notes
  are re-readable. Fall notes and rebirth notes have their own pages.

## 10. Notes (the narrator: handwritten one-liners, no voice). Text in Content.luau.
- **Count: 96** (plus Mum's summit tag and the garden labels). Prologue 5 (Mum's cake notes and the turn note), pinned 30 (5 per zone), fall notes 36 (6 per zone),
  rebirth notes 25 (5 per generation 1-5). Fewer, better.
- **Pinned:** a card on the near wall beside a hold, MumLilac Neon pin; it opens when the chair is within 8 studs
  (once per generation it slides open; later a tap opens it). It never pauses play, fades after 7 s or on tap.
- **Fall notes:** after a fall of **40+ studs** (last rest height minus landing rest height), one flutters down and
  lands face-up 4 studs from the chair. It comes from the pool of the zone the fall **started** in, in order, no
  repeats ever (saved index per zone), at most one per 60 s. A spent pool sends a falling leaf instead. They speak
  about the family, never about failing.
- **Tone ladder:** prologue and Zone 1 cute and funny (Mum nags with love); Zone 2 warm with a first odd note (the
  jar); Zone 3 quiet and strange (tiny clothes, older sisters); Zone 4 hushed, tender, unsettling (the sleepers, the
  notes they left before they slept); Zone 5 the dimmest and most mysterious (Mum was going grey, her chair);
  Zone 6 and the top tender and warm (she's blooming; the cakes were a trail).
- **Hands:** Mum (PatrickHand; shouty lines in PermanentMarker), ancestors (IndieFlower on parchment), previous Spuds
  (PatrickHand + potato doodle + the variety's name).

## 11. Story and lore
**The truth (team only, revealed in pieces):** Spuds root wherever they sit. One who waits too long goes grey and
falls into a long, peaceful sleep: the Rot. It is not an illness anyone suffers; it is what waiting looks like. The
only cure is to climb up to where the moon can see you and bloom. Every Spud who got up is a flower in the roof
garden: Dad, Spud's big sisters Pip and Hashie, great-aunts and uncles. Mum stayed downstairs longest, for Spud, until
she felt her own edges going grey; then she climbed so she could keep caring for him from the top. Every midnight her
vine sets out the night's cakes along the kitchen, one step further each time, and writes another note: the prologue
is Mum teaching him to climb. Cake 5 is the very first cake she left, the night she went up; he never looked on the
fridge. The sleepers in the stairwell are relatives who said "tomorrow"; her vine tucks them in every night, and
their roots lean a little further up each time someone climbs past. Nobody is hurt, nobody is gone: they are asleep
or blooming. The nagging was love and fear, and it worked.
**Reveal order:** Start a funny lazy potato. Turn: the cake was old and Mum is "gone up". Z1 the calendar (4,017
crossed-off days, "still baking"). Z2 the jar "CAKES FOR SPUD - for after I've gone up". Z3 tiny clothes: older
sisters climbed first. Z4 the sleepers waited ("Uncle Mash said tomorrow"). Z5 Mum's empty, uprooted chair under the
broken window: she got up too. Top: Mum blooming, the garden of everyone who got up, her tag.
**Characters (style.md builds them):** Spud (lumpy potato, sprout, mitten hands, 13 faces); Mum in bloom (a bigger
Spud in a soil bed, open eyes, 5 star-shaped lilac potato flowers, swaying); sleepers (grey Spuds with nightcaps,
blankets, a smile, breathing, one prop each: Uncle Mash a crossword, Grandspud knitting, Grandad Tuber a newspaper);
the garden plants (potato plants with labels: Dad, Pip, Hashie, Great-Aunt Wedge, and every variety you planted).
**Never:** death words, injury, crying in pain, Mum leaving him unloved, mocking the player. Sleepers always breathe.

## 12. Players, onboarding and edge cases
**Solo only** (server size 1). No PvP, no co-op; the social layer is the three global boards and the generation tag.
**First 60 seconds (desktop and phone):**
- 0-3 s: fade in on the midnight kitchen, music box. Spud dozes (Bored); a cake glows on the floor; he perks up
  (Seeing cake). Small title "SPUD GETS UP".
- 3-12 s: the intro card, 3 lines (section 13). Tap or click to skip. Pointer locks on desktop.
- 12-20 s: hint "Move the mouse to aim the fork" / "Drag the right side to aim". On phones a faint ring shows under
  the thumb and a ghost thumb draws one drag. The fork head glows on its first movement.
- 20-45 s: cake 1 (pinned): reach past it, pull it in. Chomp, crumbs, "+1 CAKE". Sugar wiggle, roots pop: "ROOTS
  OUT!" Mum's note P1 is already open beside the cake.
- 45-60 s: cake 2 lights up under the table. The HOLD button pulses on phones ("Hold to dig in, drag to haul");
  desktop "Hold click to dig in, move to haul". First haul: the chair drags with a squeak, Determined face. On the
  first skid on the tiles: "Shiny slips. Matte grips."
- Phone: HOLD bottom-left (128 px), aim pad right 55 %, menu top-right, height bar left; nothing else on screen.
**Edge cases:** Leave mid-fall / mid-dig / mid-turn (turn not seen yet: it plays again next time; mid-summit: the
summit plays again on rejoin, the run already counted). AFK: nothing happens (no timers, no chasers); Roblox's idle
kick saves the pose. Server shutdown: BindToClose saves every pose (kit `sessionLock`). Unverified run: height and
notes still count; no Fastest Climb entry; a quiet toast, never a punishment. Glitch out of the shaft or inside a
polygon: back to the last resting pose. A dig into a rot hold that was already crumbling still gets its full 1.5 s
after a 0.5 s rest. Fling into a ceiling: no dig forms above 30 studs/s, the chair bounces. Settings changes apply
live. Phone rotation: landscape only.
**Settings (menu):** mouse sensitivity 0.2-3.0 (step 0.1, default 1.0), touch sensitivity 0.2-3.0 (1.0), stick speed
0.2-3.0 (1.0), invert vertical aim (off), music 0-100 (60), sounds 0-100 (80), note pop-ups (show / Notebook only),
camera (normal / wider +15 %), skip the turn (shown once seen), reset climb, plant me (at the summit).

## 13. Writing rules (Content.luau)
All player text is in `src/shared/Content.luau`; placeholders are `string.format` (%d, %s), documented there.
Announcements and toasts at most 40 characters, signs at most 3 lines, notes at most 90 characters, buttons at most
12. Family friendly: "bonk", "plop", "fall", "sleep", "bloom"; never "kill", "die", "dead", "hurt".

## 14. Saved data (beyond the kit's currency, owned, equipped, bests, prestige)
`pose` {x, y, angle, verifiedStep} | `free` (roots out this generation) | `turnSeen` | `runSteps`, `runStarted` |
`bestHeight` | `bestSteps` | `notesFound` (set of ids) | `fallNoteIx` {z1..z6} | `crumbsThisGen` (set) |
`summitThisGen` | `gardenPlants` (list of variety ids) | `settings` {mouseSens, touchSens, stickSens, invertY,
music, sfx, notePopups, cameraWide} | `hintsSeen` (set).

## 15. Balance table (Config; feel numbers are tunable live)
| Value | Number | Why |
|---|---|---|
| Fork reach | 2.5-9 studs | advice 6 |
| Chair | 4.5 W x 6 H, pivot 2.9 up, friction 0.8, wheels never roll | style + Tuning.luau |
| Reach (measured) | hook 11.9; pogo 18.2 wood / 19.1 metal / 19.3 glass; vault 7.3; ledge haul 4-14; catch 3 | Tuning.luau; rules R1-R4 |
| Dig: catch radius, max approach speed, buffer | 0.15 studs, 30 studs/s, 0.1 s | advice addendum 2 |
| Dig break: pull, shear, rip-out jerk, creak | 1.6 m*g, 3.2 m*g, 20 studs/s, 70 % | advice addendum 3 |
| Rot: let go, crumble, reset | 1.5 s, 1.0 s, 0.5 s | pitch + advice |
| Spring: max sag, energy return | 1.5 studs, 0.6 | advice 4 |
| Roots: period, amplitude | 3.2-6 s, 25-40 degrees | readable rhythm |
| Wind: cycle, warning, gust, force | 10 s, 2 s, 2 s, 0.5 m*g | tell of at least 1.5 s |
| Mouse / touch / stick | 0.02 studs/px, 0.03 studs/px, 14 studs/s full tilt; x sensitivity | full reach in about 450 px |
| Stick deadzone, curve | 0.15, ^1.8 | advice |
| Camera: rest, hanging, falling height; above chair | 50, 70, 90 studs; 25+ | style + F3 |
| Max fling gap on the route | 14 studs | F4 |
| Ordinary fall cap, worst fall | 60, 320 studs | F5 |
| Fall note threshold, cooldown | 40 studs, 60 s | pitch |
| Pinned note open radius, fade | 8 studs, 7 s | readable in passing |
| Pose save | every 5 s if changed; rest = under 0.5 studs/s for 0.5 s | advice addendum 7 |
| WIGGLE safety | under 1.5 studs moved in 90 s of input | softlock net |
| Cake respawn | 2 s, if 20 studs off its spot or in the pit | prologue can't break |
| Crumbs | 18 per generation + 5 per summit | about 8 generations for the whole shop |
| Zone lines (y) | 0, 172, 308, 470, 620, 770, 900 (garden to 930) | 900-stud house |
| Turn length; summit length | 11 s; 12 s | short, skippable turn |
