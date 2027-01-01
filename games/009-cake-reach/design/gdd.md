# Game design: Cake Too Far (009), game designer, rev 1 (2027-01-01)

> **Since 2027-01-01 the game is the lazy day.** `design/acts.md` (as built), `design/story.md` and `design/lore.md` replace
> section 2 and everything about the old levels below. Section 1 still describes scene 1.

Binding order: `owner-notes.md` (top block), then `decisions.md`, then this file. Single player, server size 1.
Coordinates follow `Config.luau` / `Layout.luau`: floor top y = 0, x toward the chair (+), the play plane at z = 0.2.
Hip x = 9.4; table centre x = -5.8 in level 1 (near rail about x = -4.2); left wall x = -10.5. Every string is in `src/shared/Content.luau`.

## 1. The core (five lines)
1. Mortimer sits in his captain's chair; the cake sits on a table across the cottage, out of reach even with the fork.
2. Pick up the fork (decision 10: about 8.5 studs), stretch and hook the table's low rail or the lip under its top.
3. Drag it in hand over hand: pull, let the fork go, reach out again, catch again. Each grab-pull-release is one **pull**.
4. Drag too hard or too high and the table tips, the plate slides, the china smashes. The cake touching the floor or rug = reset (2 s).
5. The cake reaching his mouth (carried, speared on the tines or flung) wins. All action stays on one flat plane (decision 9).

Input (as the prototype): mouse or finger moves the hand on the plane; Grab = left button / the 96 px Grab
button / gamepad R2; Reset = R / the 64 px button / gamepad Y. Mobile uses relative drag (`TouchGain`).

## 2. Level chain: "A Week of Cake" (same cottage, same plane, same physics)
Each level adds ONE new thing. The room, camera, fork and rig never change. Only the furniture moves.
"Sneaky" = a second solution the level detects and stamps (see section 3). **Build first: levels 1, 2 and 3** (no new
physics: they reuse Rug, Table, Plate, Cake, Teacup, Saucer, Book and one new rigid prop, the cake stand).

| # | Name | New thing | Diff |
|---|---|---|---|
| 1 ★ | Tuesday Tea | nothing: the prototype | 1 |
| 2 ★ | The Good China | teacup towers in the drag path | 2 |
| 3 ★ | Tall Order | a wobbly glass cake stand | 2 |
| 4 ★ | On Castors | the table on brass wheels, bare boards: it rolls on after every pull | 3 |
| 5 ★ | Hanging Basket | no table: the cake in a tray on a rope, push it and catch | 2 |
| 6 ★ | Sunday Best | the nervous stand on the rolling table, a cup tower in the way | 4 |
| 7 ★ | Biscuit | a sleeping cat in front of the rail: poke it and it hops along, still asleep | 3 |
| 8 ★ | The Birthday Express | no table: the cake rides a toy train to and fro | 4 |
| 9 ★ | The Open Window | the rolling table, and gusts that roll it back (the curtains warn first) | 4 |
| 10 ★ | Many Happy Returns | stand, castors, gusts and the cat | 5 |

★ = built (Levels.luau is the truth for their layouts, pars and sneaky rules; the texts below for 4-10 are the older plan
with other numbers). "Top Shelf" was dropped: in the mirror the fork can't get behind a cake that high. "The Plank" became The Open Window.

**1. Tuesday Tea.** Setup: Layout.luau as it is (rug x -7.8..4.0; table centre x -5.8 on the rug's far end; cake on a
plate, top about y 3.9; fork on the floor by the chair, grip near x 6.4). Intended: hook the near rail, 3-4 pulls,
lift the cake off. Sneaky: drag the rug with the hand, and the table rides along on it (stamp: the table never touched
by the fork). Funny fail: a hard yank by the lip flips the table towards him and the cake lands face down on the rug.
**2. The Good China.** Setup: level 1, plus two towers of 3 teacups on saucers on the rug at x -1.5 and x 1.5, right in
the path the table must travel. Intended: lift each tower's top cups away first (onto the chair arm at y 3.2, or the
floor behind x 7), then drag. Sneaky: drag the rug slowly, and the towers ride in front of the table without touching
it (stamp: the table reaches x -1 with nothing smashed and no cup grabbed). Funny fail: the table bulldozes both towers
in one grand crash, the cake survives and Mortimer pretends nothing happened.
**3. Tall Order.** Setup: level 1 without the rug's help (the rug is short: x -7.8..-3.0, out of reach). A glass cake stand
(base 1.2 Ø, stem 1.6 tall, dish 2.0 Ø, top y 4.4 above the table, Breakable) holds the cake. Intended: many small,
low pulls on the rail, because any jerk over `SmashSpeed / 2` sets the stand rocking. Sneaky: spear the cake straight
off the stand from full reach and lift it over (stamp: the cake reaches him with the table moved less than 2 studs).
Funny fail: the stand topples in slow motion, the cake lands upright on the floor, perfect, and still counts as lost.
**4. Biscuit.** Setup: level 1, plus a fat ginger cat (boxes and balls: loaf body 2.4 x 1.0, ball head, wedge ears)
asleep on the floor lying along the near low rail, so tines can't reach the near rail. Poked with the fork or the
hand, the cat shifts 0.6 studs away from the poke and keeps sleeping; poked 3 times fast, it rolls over and settles
0.8 studs further on. It never leaves the plane or the room, and it is heavy (it can't be dragged). Intended: hook
the lip under the top instead (higher, so the table tips more easily: pull low and slow). Sneaky: tickle the cat
3 times so it rolls clear of the rail (stamp: the cat rolled). Funny fail: the cat rolls the wrong way, under the table
legs, and the table tilts up over it like a seesaw. Readable: the rail under the cat has a faint glint when it's free.
**5. On Castors.** Setup: the table is replaced by a tea trolley (4 x 3.2 x 2.4, castors, top y 3.2, a brass handle on
its far side) at x -6.5 on bare floorboards (no rug). It rolls with almost no friction, so a pull keeps it coming. Intended: small tugs,
then brake it by holding the fork tines against its front. Sneaky: hook the far handle and pull from behind, which
steers it straight (stamp: the handle was hooked). Funny fail: the trolley runs on, crashes into the chair and fires
the cake over Mortimer's head.
**6. Top Shelf.** Setup: no table. A wooden wall shelf (anchored, 3 x 0.3) on the left wall at x -3.5, y 7.0; the
cake on its plate at the shelf's near end. Below it, the rug. Intended: nudge the plate off the shelf so the cake falls
towards him, and catch it in the hand or on the tines. Sneaky: spear it on the shelf and carry it over the top
(stamp: the cake never fell freely). Funny fail: the plate smashes, the cake bounces off his belly onto the floor.
A catch triggers the Dolores unlock check (section 4).
**7. Hanging Basket.** Setup: a wicker basket (1.8 wide, Drag) on a rope from the beam at x -4.0, hanging with its
bottom at y 3.0, the cake inside. It swings in the plane. Intended: give it a push with the fork and grab the cake at
the nearest point of the swing. Sneaky: hook the basket handle with the tines and reel it in (stamp: the handle was
hooked). Funny fail: a big push swings it back and it bops him on the nose, tipping the cake out.
**8. The Birthday Express.** Setup: level 1's table, on which a wind-up toy train runs along a straight 3-stud track,
back and forth at 1.2 studs/s; the cake rides on the flat wagon. Each end has a buffer; the train winds down after
20 s and stops wherever it is (wound again by pushing the engine). Intended: hook the table when the wagon is at the
far end, so a pull doesn't shove the cake off, then lift the cake as it passes. Sneaky: jam the fork across the track
so the train stops at the near end (stamp: the train stopped at the near buffer). Funny fail: the train hits the
buffer mid-pull and tosses the cake like a catapult.
**9. The Plank.** Setup: two small tables (2.4 wide each) at x -8.0 and x -3.0, a plank (6 x 0.2) lying across them, the
cake on the plank's middle. Intended: drag the two tables in turn, a little each, so the plank stays level. Sneaky:
drag only the near table away so the plank becomes a ramp and the cake slides down to him (stamp: the cake arrived
while the far table never moved). Funny fail: the near table leaves too fast, the plank see-saws and throws the cake
at the window.
**10. Many Happy Returns.** Setup: level 3's cake stand on level 5's trolley on level 1's rug, with Biscuit asleep by the
trolley. New: the window is open. Every 7 s a draught (a curtain flap 1 s before it, then 1.5 s of a push of 6
studs/s² towards the left wall) nudges everything light: the trolley rolls away, the stand rocks. Intended: pull
between gusts, brace during them. Sneaky: park a book in front of the trolley's castors as a chock (stamp: a book
touched a castor during a gust). Funny fail: a gust carries the trolley back to the wall, the cat wakes up, yawns and
rides it.

Hidden or timed things are always readable: the curtain lifts before every gust; the train's key turns slower as it
winds down; the stand's dish rings when it starts to rock.

## 3. Medals (three per level; never counted against tries)
- **Served** (cake plate): win the level.
- **Tidy** (teacup): win with nothing smashed and the table never tipped past 45°.
- **Steady Hand** (fork): win in at most the level's par pulls (par = 4, 5, 4, 5, 5, 4, 3, 5, 6, 7).
- Each medal is kept the first time it's earned, in any attempt; you never need all three at once.
- Resets, drops and tries are never shown as a penalty. The logbook counts tries only as a joke tally ("Log 12").
- **Sneaky stamps** (the detectable second way in section 2): 10 to find. Level N+1 opens when N is Served.

## 4. Characters (shared rig: same reach, grip, speed, mass and seat height; all chubby, all clothed, all with legs)
The seat changes its look only (same top height and footprint as the captain's chair). Style.md's bathtub is
replaced by the captain's chair (decision 3). Each character has a speaker tag and their own lines.

| Character | Look (clothing + legs) | Unlock | Check |
|---|---|---|---|
| Mortimer (walrus) | navy fisherman's jumper, corduroys, slippers, bobble hat; captain's chair | starter | - |
| Prudence (hedgehog) | quilted cardigan, cat-eye glasses on a chain; teacup-shaped chair | 3 levels Served | reachable in ~15 min: a fast first reward |
| Pip (penguin chick) | knitted romper, a too-big scarf, stamping feet; egg-cup seat | 50 things smashed (lifetime) | rewards messy play, the opposite of Tidy. Fair |
| Yuzu (capybara) | striped dressing gown, a citrus on the head; beanbag | 25 cakes dropped (lifetime) | a comfort prize for players who are stuck |
| Bartleby (toad) | waistcoat, bottle-cap crown; mushroom pouffe | find the bottle cap: in level 6 it lies behind the shelf's bracket, glinting every 8 s; poke it down and pick it up | a secret, with a visible cue |
| Dolores (hippo) | velvet gown, feather boa; opera box seat | win by a catch: the cake was in free flight (touching nothing) for at least 0.4 s right before reaching the mouth | taught by level 6, possible anywhere |

Fun check: two unlocks come from skill (levels, catch), two from failure (smash, drop), one from curiosity (cap), so
every play style earns one. Characters are lovable, never the joke, and no line mentions size or weight.

## 5. Saved, board, return
- **Saved** (kit `Data`, `saveOptions` session lock): per level `{ served, tidy, steady, sneaky, bestPulls }`; unlocked
  characters; the equipped character; lifetime `wins, drops, smashes, catches, tries`; `capFound`; `lastDay`, `streak`.
- **One leaderboard: Fewest Pulls.** The sum of the best pull counts across all 10 levels; only players who have Served
  all 10 appear. Lower is better (store `10000 - sum` for the kit's top-10 `Boards`). Shown on a framed board by the door.
  It rewards mastery, not grinding, and everyone can improve it in any level.
- **Tomorrow: Cake of the Day.** One served level, picked by the UTC date, with 1-2 extra objects from the pool
  (a cup tower, Biscuit, a book, the draught) placed by a date seed, same for every player. Win it for the day's
  stamp; a 7-day streak shows as a row of stamps in the logbook. Plus the medals and stamps still missing in the chain.
  Returning players get a "returning" line on the first reset of a session after a day away.
- **No Robux** (owner rule): no passes or products planned.

## 6. The first 60 seconds without reading
- 0-6 s: the room fades in, the nameboard slides away (no tutorial card). Then Mortimer tries it himself: a scripted lean, the empty flipper stretches at the cake, falls 6 studs short,
  he sighs and glances down at the fork. Teaches: the cake is the goal and the arm alone can't reach it.
- The hand follows the cursor or finger at once. Anything grabbable under the hand gets a soft warm outline and the
  flipper opens; the fork's cork ball glints every 3 s until it's first picked up.
- After the fork is held, the table's near rail glints every 4 s until the first catch. A catch makes a wooden
  clack and the table wobbles, so the player feels "it's on".
- The first pull that moves the table gives a scrape sound and a tally mark in the logbook: a clear sign of progress.
- If nothing is grabbed for 15 s, the ghost flipper (a faint outline) mimes "reach, close, pull back" over the fork.

## 7. Edge cases
Leaving mid-level: progress is already saved at each medal. Rejoin opens the last level played. AFK: after 60 s idle
the idle lines stop; nothing times out. Resetting within 1 s of a reset 3 times triggers a reset-spam line (no
penalty). The cake leaving the room counts as a drop. Pulls only count while the fork is caught on something.

## 8. Difficulty target (for QA)
Level 1: median win in 2-4 min on the first try session; levels 1-3: 70 % of testers win each within 10 tries;
level 10: under 25 % win in their first 10 tries. A lost cake within 45 s of the first catch in most failed tries
shows the danger is real.
