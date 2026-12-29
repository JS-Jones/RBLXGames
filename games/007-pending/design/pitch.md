# Pitch: Slurp Relay

## Source
- **Roll:** Get the biggest combo / A noodle shop at midnight / Glider course / Bubblegum pink / Every death makes the enemies stronger / A friends bonus for playing together / Players are the obstacles
- **Queued idea (core):** "I want to build a game similar to La Madriguera": a lazy character who won't leave their seat moves one awkward arm and uses tools to push, pull, hook and drag a treat closer without dropping it. Owner musts: multiplayer from the start, many different tools. Not a grid puzzle; nothing of the reference (bear, armchair room, cake, name, levels).
- **Inspiration used:** none listed. Market check: Roblox arm games are ragdoll fighters (Half Punch), fling sandboxes (Untitled Fling Game) and stretch simulators (+1 Long Arm Toy Escape). No game has seated players passing a fragile treat with tools, so that is our gap. "Steal" games and co-op crews lead the 2026 charts, so we want both rivalry and team play.

## Candidates (they differ in how players share the space)
**A. Snatch Supper: everyone against everyone over one treat.** Six lazy diners sit round a spinning lazy-susan table. One dish drops from the ceiling, and every arm goes for it at once. Whoever drags it to their mouth wins the bite.
Uses: noodle shop, pink, players-as-obstacles (all the arms clash), combo (bites in a row), friends bonus. Drops glider course: a round table has no course. Twist: drops wake the cat. 30 s: dish lands, arms tangle, someone snatches it, a neighbour hooks it back, it falls. **Risk:** six arms on one physics object is our worst network case, and it plays as luck more than skill.

**B. Slurp Relay: team relay, team against team (PICK).** Two teams of lazy customers sit along two mirror-image noodle counters. Each player reaches only their own stretch of counter, so the bowl has to be passed seat to seat to the hungry customer at the end. Both teams get the same order at the same moment. Uses all 7 answers (see the pick). 30 s: catch the bowl, carry it, hand it off with a different tool, glide it over a gap, slurp. **Risk:** it needs people in seats, which the solo fallback below handles.

**C. Alley Cat: lazy diners against one player who is the cat.** One player is the cat and can walk the counters. Everyone else is a seated diner passing bowls. Every bowl the cat knocks down makes the cat bigger. Uses the twist literally, players-as-obstacles, the setting and pink. Drops combo: the cat's side has no chain. Glider course becomes the cat's parkour. 30 s: pass the bowl while the cat stalks and pounces. **Risk:** the cat player never uses the arm or the tools, so the owner's core only reaches 7 of 8 players. The pounce timing could also feel unfair.

## The pick: Slurp Relay
- **Hook:** "You're too lazy to stand up, so the whole noodle bar passes YOUR ramen to you with chopsticks, plungers and spatulas while the other team races you."
- **Core 30 s:** A "MINE!" bubble pops over your seat: your Noodle Tower is ordered. While you wait, two teammates' bowls are already in your stretch. You chopstick one along, then spatula the other across a gap. A teammate opens a paper umbrella on it, and it glides. Between those, you flick a fish cracker to the cat. Then your own bowl wobbles into your stretch, but the cat bats it toward the edge. You plunger it back, *THWOP*, and drag it the last half-metre to your mouth: SLURP, "COMBO x7!" It's funny because the arms are floppy, every tool has a dumb failure, and the disasters happen in front of four friends who are all shouting.
- **Always busy (no idle seat):** each team has **3 bowls in flight**, addressed to different seats. They come out of two kitchen hatches, one at each end, so most bowls cross most stretches. Your stretch also gets **fish crackers** (for the cat) and **toppings**: flick an egg or a dumpling into a passing bowl and it's worth +1. The target is something for your arm at least every 5 s. Test it in 4A with 4 bots.
- **Your own bowl, and the temptation:** each order shows a "MINE!" bubble and a pink line to its owner's seat. Each bowl's owner does the final reach: dragging it into their **mouth zone** (the counter edge in front of them) slurps it for full points plus the team combo. You CAN slurp a teammate's bowl that's in your stretch: **Sneaky Slurp** pays you +50% personal tips, but it resets the team combo to 0 and the owner's seat shows "HEY!". It's always possible and usually costly, which makes it a good moment between friends.
- **The twist as a rule (every drop makes the enemies stronger):** a dropped bowl splats on the floor, and Mochi, the team's shop cat, eats it and **grows one size** (5 sizes). A bigger cat swipes more often, reaches more seats, and at full size sits on the counter as a moving wall. **Comeback:** drag a fish cracker into the cat's dish and Mochi shrinks one size. A Squeaky Hammer bonk scares it away for 3 s. A team that falls behind can work its way back with fish.
- **Dropping:** SPLAT, noodles everywhere, the cat pounces and the team combo goes to 0. The bowl comes back within 1.5 s at the last seat that held it cleanly. It costs time, the combo and a bigger cat. A third drop on one order cancels it: no points, and a new order comes out.

| Roll | How it's used (all 7 used) |
|---|---|
| Biggest combo | Each clean hand-off adds +1 to the team combo. Using a different tool than the last hand-off adds +2. A glide that lands upright adds +3. A slurp scores the bowl value times the combo. The best combo goes on the server board and the all-time board. |
| Noodle shop at midnight | The setting: neon noodle bar, rain on the windows, a cook who shouts orders, and treats that are ramen, dumplings and pudding. |
| Glider course | Each counter is a course: gaps, ramps, steam vents that lift and a fan that drifts. Bowls fly across the gaps, and the Paper Umbrella turns one into a glider. |
| Bubblegum pink | The art: a glossy pink and mint bar, a pink cat, pink neon against a midnight-blue street. |
| Death makes enemies stronger | Each drop grows the cat; fish crackers shrink it (above). |
| Friends bonus | Kit `Social`: +10% tips per friend in the server, up to +30%. Friends join the same team automatically. |
| Players are the obstacles | Teammates' arms cross yours in every shared stretch. In the middle **Spice Rack** section, the rival team's arms can push or fan your bowls (no gripping). |

**Controls (every tool uses the same three inputs: aim, hold, swap; a flick is a hold released while moving fast):** mouse: the tip follows the cursor, left button holds, Q swaps. Touch, two thumbs: drag on the left like a trackpad, USE button on the right, small swap button. Touch, one thumb: drag to aim, then hold still 0.2 s to use. Gamepad: left stick, RT, Y. The camera is a fixed three-quarter view of your stretch plus the hand-off zones. You hold two tools: the **seat tool**, set by the level (which forces variety), and your **pocket tool**, your pick from the ones you've unlocked.

| Tool | Feel | Best at | Backfire |
|---|---|---|---|
| Long Chopsticks | Precise pinch, slow | Careful carries | Hold longer than 3 s and they slip, shooting the bowl away |
| Soup Ladle | Scoop-and-lift | Lifting over lips and spills | Yank it and the bowl flips |
| Spatula | Flat, springy flip | Launching across gaps | Overshoots, sometimes onto the other counter |
| Noodle Lasso | Floppy whip, 1.5x reach | Hooking a far bowl back | Wraps a teammate's arm |
| Plunger | Suction, THWOP | Strong pulls, mid-air saves | Sticks to the counter: arm stuck 1 s, then it pops off with recoil |
| Back Scratcher | Long claw | Dragging from the edge of reach | Snags on other arms |
| Paper Umbrella | Clips onto the bowl | Gliding over gaps and vents | The fan or a rival's Hand Fan blows it off course |
| Squeaky Hammer | Bonk impulse | Long shoves, scaring the cat | Overkill: the bowl hops |
| Extendo Fork | Telescopes to 2x while held | Reach | Wobbles at full length and tips the bowl |
| Hand Fan | Pushes with a puff of air, no contact | Steering gliders, the Spice Rack | Fans your own bowl off the edge |

**Aim lag, interference and griefers:** **your own client draws your own arm immediately** (local prediction), so aiming never feels late. **The server decides** grips, hits and every bowl's motion. It accepts a grip if your tip was within a generous radius at your own timestamp (rewind up to 150 ms) and snaps the grip on. Other players see your arm smoothed. This isn't fully hidden: above about 150 ms, a precise pinch or flick can land a beat late or slightly off. The generous grip radius and the floppy look soften that; it doesn't vanish. Your lag never warps anyone else's bowl. You can grip only your team's bowls, and only inside your stretch and the hand-off overlaps. A stretch that drops twice in one order, or a seat idle 8 s holding a bowl, gets skipped: the **lazy waiter** carries the bowl past on a tray. Rivals can only push or fan, only in the Spice Rack, with a 10 s cooldown, so they can delay you but never ruin a run.

**Round, win, levels:** Kit `Rounds`: lobby, then a 4-minute **Midnight Shift** on one layout, then results with a podium. There are always 3 orders per team, and the most slurp points wins. Each player gets an MVP line: their slurps, best combo, saves and fish fed. **6 layouts at launch:** Straight Bar, Zig-Zag Counter, Conveyor Loop, Rooftop Stall (gaps), Steam Kitchen (vents), Rainy Window (fan). Each sets its own seat tools, hazards, hatches and Spice Rack. Bowl types: Ramen x1, Noodle Tower x2 (tippy), Jiggle Pudding x2 (bouncy), and a rare **Golden Midnight Special** x5 (1 in 8, announced to both teams).

**Solo / empty-server fallback:** with fewer players, each player owns several stretches, and the arm and camera hop to whichever of your stretches needs you most: your own bowl first, then a bowl near the edge. All orders are yours to slurp, still 2-3 in flight. With no rival, you race a **ghost team**: the server's best shift replayed as translucent bowls on the other counter (bowl positions recorded at 10 Hz).

**Biggest technical risk:** up to 8 arms and 6 bowls interacting through Roblox physics (ownership, jitter, tunnelling). **Design that lowers it:** the server owns all bowls and authoritative tool tips (`SetNetworkOwner(nil)`). Clients send aim points at 20 Hz (Kit `Net` rate limit) and draw their own arms locally. Grips are server constraints, and only stretch owners can attach, so at most 2 arms touch one bowl. **Simpler fallback:** a server-side 2D "puck" sim. Bowls become kinematic, with our own velocity and per-surface friction, arcs over gaps and slow arcs while gliding. Tools apply rule-based impulses. It's deterministic and testable headless, like 002's path replay. Kill test in 4A: 8 bot arms and 6 bowls. If they jitter or tunnel, switch.

**First 60 s:** spawn in the pink lobby, go through the entry pad, and the friends bonus toast shows. You get a seat with a 10 s tutorial: a ghost hand shows aim, hold and flick on a dumpling. Your first "MINE!" bowl comes out, and you pass a teammate's bowl while yours travels. You do your own final reach and SLURP, and the combo pops. Your first drop: SPLAT, the cat gets bigger. You feed it a fish and it shrinks: a laugh and a lesson. A Golden bowl comes out. Results at 4 minutes: tips, "Next: unlock the Plunger".

**Kit usage:** Rounds (4-minute shift), Score (slurp points, best-combo board), Currency (Tips), Shop (stool skins, arm sleeves, tool skins, slurp effects), Collection (pocket tools as unlockable cards, 1 equip slot), Social, Podium, Daily, NextGoal, Milestones. No lives (drops cost time, the combo and cat size). Nothing new long-term.

**Why it's popular:** a thumbnail with stretchy arms, a flying bowl and a giant pink cat reads instantly. Team against team, plus Sneaky Slurps between friends, is clip-and-shout content.
**Why it's addictive:** your own bowl is always on its way, and the final reach-and-slurp pays out every 30-60 s with a combo on the line. Golden bowls, new tools and the ghost team bring you back for one more shift.

**Roblox description:** Too lazy to stand up? Same. Your whole team is glued to their stools in a midnight noodle bar, and the only way to eat is to pass the ramen down the counter with stretchy arms and silly tools: chopsticks, plungers, spatulas, paper umbrellas and more! Get your own bowl to your mouth, fling teammates' bowls across gaps, and chain hand-offs into huge COMBOS while you race the other counter. Drop a bowl and Mochi the cat eats it... and gets BIGGER (feed it fish to shrink it!). Sneak a slurp of a friend's bowl if you dare. Play with friends for bonus tips, unlock new tools, and chase the Golden Midnight Special!

## Producer review
- **Approved as the pick** after one revision. The first draft had one bowl per team (three of four players idle) and only the last seat ate. Now 3 bowls are in flight and every order belongs to a seat, so everyone both passes and drags their own food in.
- **Drops:** none in the pick, so nothing to challenge there. A's drop of the glider course and C's drop of the combo are fair.
- **Watch:** the busy-every-5-seconds target, how readable 3 bowls are on a phone, and arm feel under lag. All three are checked in the core build (4A).
- **Length:** the pick is over 1 page; accepted, because `plan.md` is the owner's version.
