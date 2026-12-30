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
| Boards | Best Height (max, verified heights only: decision 4), Rebirths (max), Fastest Climb (min sim steps, verified, one session: decision 12) | section 8 |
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

**Server checks:** the server's own simulation is the authority (decision 7); a device that can't match plays in
"casual" mode (decision 8): progress saves with plausibility checks, but its heights and times skip both boards. Crumbs, notes and the summit are claimed on the server
only if the verified pose is within 6 studs of them.

## 5. The cake prologue (3-4 min, midnight kitchen, gen 0 only)
**Pinned or free (the rule):** at the start of every generation Spud's roots go through the chair **into the
floorboards**: the chair is **pinned** (cannot move at all). The first cake eaten is a sugar rush: Spud wiggles,
the roots slurp out of the floor with a soil burst, and from then on the chair is **free** (forever, saved). The
roots stay wound through the seat and the casters, which is why he takes the chair everywhere and why it never rolls.
**Eating** (Tuning: MouthRadius 2.4 from Spud's mouth, 1.0 ahead and 0.5 above the pivot): Spud chomps a cake when
it comes within reach of his mouth (Chomp x3, crumb burst, "+1 CAKE", counter 1-5). **Layout rule: every cake sits
on the edge of the next ledge up, 1-3 studs above the floor you eat it from**, so a cake on your own floor is never
in reach and each cake pulls you one move further. **Cake safety:** a cake that drops 1.5 below its spot (off its
ledge, into the pit) puffs and reappears on its spot after 1 s (Tuning CakeRespawnSteps).

**Coordinates live in `src/shared/Course/prologue.json`** (written by `design/course_gen.py`; this table is the intent).
Kitchen floor y 0 (wood boards), x -62..70; tiles x -30..-24 (glaze, slip); left wall with the cellar door; kitchen
ceiling y 20 left of the shaft.
| # | Where | Layout (studs) | Teaches | Target time |
|---|---|---|---|---|
| 1 | hearth | chair pinned at x -45; coffee table x -43.4..-36, top 2.6; cake 1 on it at x -39 (later gens: the grey cake there) | aim; reach past the cake, pull it in; then climb over the low table | 30 s |
| 2 | under the table | floor haul over the tiles (skid); table top x -20..-8 at y 5.5-7 (wood, underside 1.15 above Spud's head: dig up into it and pull); cake 2 on step 1's left edge (x -2.7, 4.5 up) | **HOLD to dig, pull to haul**; matte grips, shiny slips | 45 s |
| 3 | step stool | step 1 x -4..0 top 4; step 2 x 0..4 top 8 (wood); cake 3 on step 2's left edge, eaten from step 1 | **step-hook**: hook the lip, haul up and over (4-stud ledges) | 45 s |
| 4 | the open dishwasher | **pit x 4..16, 12 wide (decision 3)**, metal racks, floor 1.5; counter x 16..56 top 6: a metal trim x 16..26, then wood; cake 4 on a bread board x 30..36 (top 7.5) at x 30.8 | **fling** from step 2, land on the trim; a miss drops you in the pit (out over step 2, 6.5 up, or a pogo onto the trim) | 60 s |
| 5 | the fridge | fridge x 56..70 (flush to the wall), body 8 tall, metal top sloping up to 15 at the wall (slides you off to the left); the butter shelf x 54..56 at 7.5-9 on its door, cake 5 on it | walk the counter to the fridge; the furry cake is in reach | 20 s |
Intended: from the floor you may hook step 2 directly (cake 3 is then eaten on the way back down); from the pit, a
pogo onto the trim (4.5 up). The pit's first wood is 12.4 from the pivot, so it can't be hooked. The fridge top is
metal and sloped, so it can't be climbed.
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
- **Hop table (B0, decision 16; replaces the old R1-R2).** Success of the correcting noisy player (0.3-stud aim error,
  +-0.1 s timing, 0.2 s reaction, re-plans or repeats its move after a miss), 20 tries a cell (+-10-15 %), from an
  8-wide floating wood ledge with a drop behind. Rise = top to top. "Side" = a solid block beside you; "gap" = air between
  the ledges; "lip" = the next ledge overhangs where you stand.
  | Rise | side | gap 1.5 (alternating shelves) | gap 2 | gap 5 | gap 9 | lip |
  |---|---|---|---|---|---|---|
  | 4-4.5 | **95-100** (a pogo) | **75-95** (40-90 on glossy tops with 1.5 caps) | 70-95 | 65-70 | 25 | - |
  | 6 | 55-75 | - | 15-70 | 75-95 | 0 | - |
  | 8 | 25-30 | - | 30-65 | 40-75 | 0 | 65 |
  | 10 | 25 | - | 10 | 5 | 0 | 55 |
  | 12 | 0 | - | 0 | 0 | 0 | 15 |
  Metal block beside you, by pogo: 4 up 95, 6 up 100, 8 up 0. Flings from an 8-wide ledge: level gap 9 50, 12 5, 14 0;
  3 down 25-35; with a wall behind the landing (the drawer) gap 8.5, 1.5 up: 50. Landing width 3-8 made no clear
  difference. **Why:** the fork's shaft collides, so the tines can't reach the top of a ledge higher than Spud's
  hands (2.9) from beside it: every higher hop is hook a face or lip, vault, then catch the top (2-3 moves, each with
  error). Gaps of 2-5 wedge the chair between the ledges (rule F6). Grip around the landing (a cork face, a wood
  cap) helps; a glossy top with a 1.5 cap and a ceiling under 7.5 above the stand hurt.
- **R1 Ordinary hop (route, 70 %+):** rise 4-4.5, the next ledge 1.5 across or a block beside you; at least 7.5 of
  headroom over the stand (so same-side ledges are 9 apart). The first three hops of a zone are side steps or rise 4.
- **R2 Hard hop (30-50 %):** rise 6-8, a gap of 5, a fling of 9-14 or a lip at 8-10. Only signature obstacles use
  them on the route; anything rarer (rise 10+ without a lip, a gap of 9+ with a rise) is out of reach in practice.
- **R3 Out of reach:** a grip point that must not be hooked from a stand surface is at least **20.5** above it, or
  more than 9 from every pivot position the chair can reach there (pogo included). Holds behind a solid surface
  count as out of reach only if the tip can't get round its edge within 9.
- **R4 Shortcuts:** only the ones listed per zone are intended (expert tech, worth a few seconds). Any other skip the
  bot finds is a course bug and gets fixed in the geometry, not in the fork.
- **Flings (decisions 1-3):** cake 4 crosses a 12 gap; 1-7 a 14 gap to a drawer whose floor is 2.5 and lip 4 above
  the shelf; 2-4 a 9 gap (12 was 98 % of a perfect standing fling).
- **Data:** `src/shared/Course/prologue.json`, `zone1.json`, `zone2.json` hold every polygon, rest (stand surface;
  catchers are designed landings), `next` route, shortcut, fall, note, crumb and bot section. They are generated by
  `design/course_gen.py` (edit the numbers there, re-run, then `design/course_check.py` for a quick look and
  `tools/offline.py tests/20_bot_proofs.luau --set ZONE=zone1` for the real checks). The tables below are the intent;
  **the JSON wins on coordinates.** Every polygon is at least 1.5 thick, so lips, knobs and stoppers are 1.5 blocks. **Zones 1-2 are the first hour:
  ordinary moves are generous; the difficulty comes from the falls and the signature spots.**

### Zone 1: Kitchen Heights (y 0-172). Pink, glossy. New idea: wood grips (and pogo). Expert 60 s.
Layout: the route lives in x 10..48; **x 48..70 above the fridge is an open drop** (the kitchen window behind it)
down to the fridge's sloped metal top, which slides you off to the counter: the Fridge Lip.
| # | Obstacle (y) | Shape | Skill | D | Breaker | A failure lands |
|---|---|---|---|---|---|---|
| 1-1 | Spice Shelves (6-30.5) | 3 glossy oilcloth shelves with wood end caps, tops 14.5, 22.5, 30.5, alternating sides (S1 x 30..40, S2 16..26, S3 30..40); glass jars on S1, S2 | step-hook chain, 8 up each | 2 | slip tops | counter (max 24) |
| 1-2 | Mug Tree (30.5-44) | wooden mug tree on S3 (post to 38.5, glazed mugs); cupboard C1 x 10..30, y 44..56, its wood bottom trim at (30, 44) is 13.5 above S3 | **pogo** off S3, or hook the tree and vault, then hook the trim | 2 | overhang, mugs | S3 |
| 1-3 | Cupboard Corner (44-56) | C1 glossy; wood only at the trim, a side knob (30-31.5, 50) and the top; the top is 25.5 above S3 (no skip) | swing out round the overhang: trim, knob, top | 3 | overhang | S3 (max 50) |
| 1-4 | Utensil Rails (56-96) | metal rails from the left wall and from x 30 with wooden utensil ends, alternating: spoon (top 65), spatula (71), ladle (79.5), tongs (86.5); rolling pin x 10..22.5 (93.5); hood shelf x 24..32 (96) | step-hook side to side | 3 | metal rails | C1 top / U5 (max 40) |
| 1-5 | Pan Rail (96-100) | wooden rail underside x 30..37.5 at 104, two metal pans; clock shelf x 40..48 top 100 (9.5 from the hood shelf: out of reach) | hang and traverse; swing hard and it rips | 3 | overhang | metal plate rack x 31..44 at 72 (catcher, max 28) |
| 1-6 | Calendar Board (100-130) | a cork block x 44..48 standing on the clock shelf up to 130, its left face is the climb; glass frames stick out at 110-113 and 119-122 | haul up a face, reach over the glass | 2 | slip frames | clock shelf (max 30) |
| 1-7 | Drawer Fling (130-132.5) | high shelf x 29.5..38.5 top 130 (5.5 left of the cork top); **14 gap**; drawer x 10..15.5, floor top 132.5, front lip top 134 | **fling** over the lip into the drawer | 3 | gap | rolling pin / hood shelf (max 42) |
| 1-8 | Cookbook Stack (132.5-160) | cloth books B1 x 15.5..20.5 (142), B2 x 24..31 (150, glossy jacket on its left end), B3 x 17..24 (160, glossy right end) | step-hook | 2 | glossy jackets | drawer / B1 / hood shelf |
| 1-9 | **Over-Fridge Knobs** (160-173) | the pantry floor slab: metal underside at 170, x 20..60.5; wooden peg knobs hang from it at x 30, 39, 48, 57 (1.5 wide, 167-170); hatch x 62..70 with a wood lip (60.5-62); the hole x 10..20 is a slip-edged opening above the books | knob to knob, 9 apart, swing gently; the last two and the hatch over the open drop | 4 | ceiling, open drop | knobs 1-2: high shelf or cork top (max 70). **Signature: the Fridge Lip** (from knob 3) to the counter, about **2 min** |
- **Intended shortcuts (R4):** counter to S2 and S1 to S3 by pogo; C1 top to the spatula, U1 to the ladle, U2 to the
  tongs, U3 to the rolling pin by pogo off the metal rails; U4 straight to the hood shelf; a short fling across the
  pans; B1 to B3. From the plate rack (a catcher) a pogo back to the tongs is the recovery.
- **Golden Crumbs:** G1a above the spoon rail by the wall (12, 67); G1b at the clock shelf's edge over the drop
  (47, 102.5); G1c just past the hatch (66, 175). **Notes:** N1-1 under S1, N1-2 by the mug tree, N1-3 the calendar,
  N1-4 the high shelf, N1-5 the hatch. **Rebirth note spot:** the calendar.

### Zone 2: Pantry (y 172-308). Warm jars. New idea: glass and metal slip (pull needs grip, pogo doesn't). Expert 75 s.
Layout: **x 10..20 is the Jam Stack drop column**, open down through the hole in the pantry floor to the Cookbook
Stack (B3 160, B1 142, the drawer) in Zone 1. The pantry floor (top 173) is glaze tiles x 20..32 (slip, so the hole
is never a shortcut from the books) and wood x 32..60.5.
| # | Obstacle (y) | Shape | Skill | D | Breaker | A failure lands |
|---|---|---|---|---|---|---|
| 2-1 | Hatch Lip (170-173) | through the hatch onto the wood floor | haul up through a hole | 1 | overhang | (part of 1-9) |
| 2-2 | Tin Steps (173-189) | metal tins, **4 up each, tops 8-12 wide** (generous: the lesson is "pogo works on slip", not precision): T1 x 48..56 (177), T2 x 40..48 (181), T3 x 32..40 (185), T4 x 20..32 (189). The hatch landing window is x 56..62 | **pogo only** | 2 | all slip | pantry floor / the tin below (max 16) |
| 2-3 | Cork Jars (189-212) | jar shelf x 34..70 top 197 (wood, its lip 8 above T4); glass jars with cork lids: J1 x 44..48 (202), J2 x 53.5..57.5 (207), J3 x 64.5..68.5 (212); 5.5 of shelf between jars | hook the shelf lip from T4 (or pogo from T3 or T2), then lid to lid | 3 | glass sides | jar shelf (max 24) |
| 2-4 | Treacle Gap (212-217) | **9 gap** left from J3 to the long shelf x 33.5..55.5 top 217: a glossy biscuit tin x 49.5..55.5 (top 219) on its right end, a metal underside | fling past the tin | 3 | gap, slip landing | jar shelf (max 22) |
| 2-5 | Bottle Row (217-241) | glass bottles with cork stoppers (1.5 wide, too narrow to sit on) at x 48 (225), 34 (228.5), 41 (232.5); a treacle drip (wet) x 38..41; upper shelf x 22..46 top 241 | hang stopper to stopper | 4 | glass, no rest | long shelf (max 24) |
| 2-6 | **Jam Jar Stack** (241-283) | 6 jam jars stacked and leaning left over the drop column, each lid partly covered by the next jar (3-4 of lid free): tops 248 to 283, every 7; the third is the "Cakes for Spud" jar | perch lid to lid over the drop | 4 | glass jars, open drop | first lids: upper shelf. **Signature** (from lid 3): down the hole to the books in Zone 1 (max 200), about **6 min** with the knobs again |
| 2-7 | Broom and Vent (283-308) | bread bin x 10..17 (291.5); a broom handle (wood) from (22.5, 293.5) to (27, 298.5); the laundry floor slab at 305-308 with the vent hole x 30..40 and a wood lip at x 28.5..30; the M1 test summit on top at x 44..58 | hook the broom, the vent lip, haul in | 2 | ceiling | bread bin (max 20) |
- **Intended shortcuts (R4):** T3 or T2 to the jar shelf by pogo (12 or 16 up), T1 to it (expert, 20 up); T3 or T4 to J1; the shelf to J3; the
  upper shelf to lid 2 or 3; any lid to the lid two (or, perfectly, three) above; the top lids to the bread bin.
  None skips a signature move.
- **Golden Crumbs:** G2a on T4's edge over the hole (21.5, 191); G2b at the upper shelf's left end (32, 243); G2c beside
  the top lid over the drop (11.5, 280). **Notes:** N2-1 by the hatch, N2-2 on T3, N2-3 beside the "Cakes for Spud" jar,
  N2-4 the upper shelf, N2-5 the bread bin. **Rebirth note spot:** the Jam Jar Stack.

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
**Boards (kit Boards):** Best Height (whole metres, max, all time, **verified heights only**; the HUD still shows your real height), Rebirths (generation, max), Fastest Climb (sim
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
kick saves the pose. Server shutdown: BindToClose saves every pose (kit `sessionLock`). Unverified (casual) run: height and
notes still count for you; no Best Height or Fastest Climb entry; a quiet toast, never a punishment. Glitch out of the shaft or inside a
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
| Reach (measured) | hook 11.9; pogo 18.2 wood / 19.1 metal / 19.3 glass; vault 7.3; catch 3; reliable hops: the hop table (section 7) | Tuning.luau; rules R1-R4 |
| Dig: catch radius, max approach speed, buffer | 0.15 studs, 30 studs/s, 0.1 s | advice addendum 2 |
| Dig break: pull, shear, rip-out jerk, creak | 1.6 m*g, 3.2 m*g, 20 studs/s, 70 % | advice addendum 3 |
| Rot: let go, crumble, reset | 1.5 s, 1.0 s, 0.5 s | pitch + advice |
| Spring: max sag, energy return | 1.5 studs, 0.6 | advice 4 |
| Roots: period, amplitude | 3.2-6 s, 25-40 degrees | readable rhythm |
| Wind: cycle, warning, gust, force | 10 s, 2 s, 2 s, 0.5 m*g | tell of at least 1.5 s |
| Mouse / touch / stick | 0.02 studs/px, 0.03 studs/px, 14 studs/s full tilt; x sensitivity | full reach in about 450 px |
| Stick deadzone, curve | 0.15, ^1.8 | advice |
| Camera: rest, hanging, falling height; above chair | 50, 70, 90 studs; 25+ | style + F3 |
| Fling gaps on the route | cake 4: 12, 1-7: 14, 2-4: 9 | decisions 1-3, F4 |
| Ordinary fall cap, worst fall | 60, 320 studs | F5 |
| Fall note threshold, cooldown | 40 studs, 60 s | pitch |
| Pinned note open radius, fade | 8 studs, 7 s | readable in passing |
| Pose save | every 5 s if changed; rest = under 0.5 studs/s for 0.5 s | advice addendum 7 |
| WIGGLE safety | under 1.5 studs moved in 90 s of input | softlock net |
| Cake respawn | 1 s, if 1.5 below its spot | Tuning |
| Crumbs | 18 per generation + 5 per summit | about 8 generations for the whole shop |
| Zone lines (y) | 0, 172, 308, 470, 620, 770, 900 (garden to 930) | 900-stud house |
| Turn length; summit length | 11 s; 12 s | short, skippable turn |
