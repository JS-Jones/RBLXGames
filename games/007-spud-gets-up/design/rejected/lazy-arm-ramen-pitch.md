# Pitch: Lazy Arm Ramen

## Source
- **Roll:** Get the biggest combo / A noodle shop at midnight / Glider course / Bubblegum pink / Every death makes the enemies stronger / A friends bonus for playing together / Players are the obstacles
- **Queued idea (core):** "I want to build a game similar to La Madriguera": a lazy character who won't leave their seat moves one awkward arm and uses tools to push, pull, hook and drag a treat closer without dropping it. Owner musts: multiplayer from the start, many different tools. Not a grid puzzle; nothing of the reference (bear, armchair room, cake, name, levels).
- **Inspiration used:** none listed. Market check: Roblox arm games are ragdoll fighters (Half Punch), fling sandboxes (Untitled Fling Game) and stretch simulators (+1 Long Arm Toy Escape). No game has seated players passing a fragile treat with tools, so that is our gap. "Steal" games and co-op crews lead the 2026 charts, so we want both rivalry and team play.

## Candidates (they differ in how players share the space)
**A. Snatch Supper: everyone against everyone over one treat.** Six lazy diners sit round a spinning lazy-susan table. One dish drops from the ceiling, and every arm goes for it at once. Whoever drags it to their mouth wins the bite.
Uses: noodle shop, pink, players-as-obstacles (all the arms clash), combo (bites in a row), friends bonus. Drops glider course: a round table has no course. Twist: drops wake the cat. 30 s: dish lands, arms tangle, someone snatches it, a neighbour hooks it back, it falls. **Risk:** six arms on one physics object is our worst network case, and it plays as luck more than skill.

**B. Slurp Relay: team relay, team against team (PICK; reworked in try 2 as Lazy Arm Ramen below).** Two teams of lazy customers sit along two mirror-image noodle counters. Each player reaches only their own stretch of counter, so the bowl has to be passed seat to seat to the hungry customer at the end. Both teams get the same order at the same moment. Uses all 7 answers (see the pick). 30 s: catch the bowl, carry it, hand it off with a different tool, glide it over a gap, slurp. **Risk:** it needs people in seats, which the solo fallback below handles.

**C. Alley Cat: lazy diners against one player who is the cat.** One player is the cat and can walk the counters. Everyone else is a seated diner passing bowls. Every bowl the cat knocks down makes the cat bigger. Uses the twist literally, players-as-obstacles, the setting and pink. Drops combo: the cat's side has no chain. Glider course becomes the cat's parkour. 30 s: pass the bowl while the cat stalks and pounces. **Risk:** the cat player never uses the arm or the tools, so the owner's core only reaches 7 of 8 players. The pounce timing could also feel unfair.

## The pick: Lazy Arm Ramen (concept try 2)
- **Hook:** "You're too lazy to leave your stool, so you stretch one floppy arm across the noodle bar for your ramen, and a giant cat eats whatever you drop."
- **Thumbnail:** a huge stretched pink arm with a plunger stuck to a ramen bowl in mid-air, a horrified slouched diner in pyjamas, and giant Mochi below with its mouth open.

**Core 30 s, solo from the first second.** Every shift opens with YOUR bowl (huge, glowing, "MINE!") at the far edge of your reach. You stretch out, and the arm wobbles more the further it goes. You hook the bowl, drag it without tipping it, and pull it into your mouth zone: SLURP. Then a slow **belt** along the back of the counter brings bowls and tools past every seat. About 2 bowls in 3 stop in your own stretch, for your own reach. The rest stop next door, and that neighbour passes the bowl to you. You never have more than 2 bowls in your stretch, and teammates' bowls are drawn small. Funny failures: overshooting, the spatula flipping the bowl, a neighbour's elbow in the way, the bowl sliding off the front edge. **Minute one has 3 rules: reach, pass, don't drop.**

**Two counters face each other across an aisle, with one cat.** You can see your rivals slurping. A dropped bowl splats into the aisle. Mochi eats it, **grows one size** (5 sizes, the biggest as tall as the counter), and walks toward the counter that dropped it, where it swipes at bowls after a 1 s paw-raise warning. **Fish crackers** ride the belt: flick one across the aisle and Mochi chases it to the rival counter. "Save my bowl or throw a fish?" comes up every few seconds, and fish are the comeback. A drop costs time, the team combo (slurps in a row with no drop), and a bigger cat that's closer to you. The bowl comes back at the hatch.

**Golden Midnight Special (once per shift):** a golden bowl rolls down the aisle on the waiter's trolley for 20 s. **Anyone from either team** can grab it. Up to 8 arms tangle, and whoever slurps it gets x5. **Sneaky Slurp:** slurp a teammate's bowl for +50% personal tips; it resets the team combo, and their seat shows "HEY!".

**Controls, the same for every tool: aim and hold.** A flick is a hold released while moving fast.
- **Mouse:** the cursor moves the arm tip; hold the left button.
- **Touch:** drag anywhere like a trackpad (your finger never covers the tip), with a HOLD button under the other thumb. One thumb: drag, then rest still for 0.2 s to hold.
- **Gamepad:** left stick, and RT to hold.

The camera is a fixed three-quarter view over your stool, with the rival counter in view. **Tools are belt pickups:** grab one ("PLUNGER incoming!") and your current tool goes back on the belt. The tool you've equipped from your Collection is your starting tool and shows up more often. There are no menus.

| Tool (from layout) | Best at | Backfire |
|---|---|---|
| Bare hand | Short, safe drags | Wobbles at full stretch |
| Long Chopsticks (1) | Careful carries | Slip after 3 s and shoot the bowl away |
| Spatula (1) | Flips and launches | Overshoots into the aisle |
| Plunger (1) | Strong pulls, saves | Sticks to the counter for 1 s, then recoils |
| Extendo Fork (1) | Double reach | Wobbles at full length and tips the bowl |
| Soup Ladle (2) | Lifting over spills | A yank flips the bowl |
| Noodle Lasso (2) | Hooking far bowls | Wraps a neighbour's arm |
| Squeaky Hammer (3) | Shoves; bonks Mochi away for 3 s | The bowl hops |
| Paper Umbrella (4) | Gliding over gaps | Steam blows it off course |
| Hand Fan (5) | Steering without touching | Fans your own bowl into the aisle |

**Layouts (5 at launch, rotating each shift), each adding one thing:**
1. Straight Bar
2. Zig-Zag Counter (spills)
3. Steam Kitchen (vents)
4. Rooftop Stall (gaps and the Umbrella: the glider course)
5. Rainy Window (fan gusts)

**Round:** Kit `Rounds`: lobby, then a 4-minute shift, then results and the podium. Most slurp points wins (bowl value times team combo). Bowls: Ramen x1, Noodle Tower x2 (tippy), Jiggle Pudding x2 (bouncy).

**Empty seats:** clumsy NPC diners use the same server arm code with bad aim and slow passes. With 1 to 3 people, NPCs fill both counters, so solo is the same game. They replace seat-hopping and the ghost team.

**Lag and griefers:** your client draws your own arm immediately, and the server decides grips and bowl motion. A grip counts within a generous radius at your own timestamp, rewinding up to 150 ms. That doesn't fully hide lag: above about 150 ms, a pinch or flick can land a beat late. Your lag never moves anyone else's bowl. You can grip only your team's bowls in your own stretch and the hand-off overlaps (the Golden bowl is the exception). If you sit idle for 8 s holding a bowl, the waiter carries it past you.

**Technical risk and the 4A kill test:** arms on shared bowls through Roblox physics. The server owns the bowls and the authoritative tool tips; clients send aim at 20 Hz (Kit `Net`). The test is (1) the opening reach on a phone at 200 ms: funny-floppy or broken? and (2) 8 bot arms on the Golden bowl plus 6 bowls. If both pass, we use real physics. If either fails, we use the **puck sim**: kinematic bowls with our own friction and arcs, and tools as rule-based impulses, deterministic and testable headless like 002's path replay.

| Roll | Status |
|---|---|
| Biggest combo | Used, simplified: slurps in a row with no drop; a best-combo board |
| Noodle shop at midnight | Used: the setting |
| Glider course | **Later only:** layout 4. Kept out of minute one |
| Bubblegum pink | Used: pink and mint bar, pink Mochi, midnight-blue street |
| Death makes enemies stronger | Used: each drop grows the shared cat and pulls it to the dropper |
| Friends bonus | Used: Kit `Social` +10% per friend (up to +30%); friends share a counter |
| Players are the obstacles | Used: neighbours' arms, fish sent at rivals, the Golden bowl brawl. Spice Rack cut |

**Kit:** Rounds, Score, Currency (Tips), Shop (stools, sleeves, tool skins), Collection (tools), Social, Podium, Daily, NextGoal. **Popular:** the name and thumbnail read "lazy arm" in 2 s, and the rivals and a huge cat are always on screen. **Addictive:** your own SLURP every 20 to 30 s, "what tool is next?", the Golden brawl and the cat tug-of-war.

**Roblox description:** Too lazy to leave your stool? Same. Stretch one floppy arm across a midnight noodle bar and drag your ramen to your mouth with whatever slides down the counter: chopsticks, plungers, spatulas, a noodle lasso and more! Pass bowls to neighbours, race the counter across the aisle, and DON'T drop anything, because Mochi the cat eats it and gets BIGGER. Flick fish to send Mochi to the other team, sneak a slurp from a friend, and fight over the Golden Midnight Special. Friends earn bonus tips!

## Producer review
- **Try 1 (Slurp Relay), rated 6:** sent back twice, first for idle seats and too little of your own food, then for the rating (too busy, hook too late).
- **Try 2 (Lazy Arm Ramen): approved as the pick.** It opens on the owner's core (one lazy arm, your own treat), has 3 rules in minute one, and shows the rivals on screen.
- **Roll changes:** accepted. The glider course waits for layout 4 because it crowded minute one, and the combo is simpler.
- **Watch in 4A:** arm feel under lag (the kill test), the phone view, whether the NPC diners are fun, and whether the shared cat is fair.
- **Length:** over 1 page; accepted, because `plan.md` is the owner's version.
