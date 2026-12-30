# Idea rating: Lazy Spud: Fork the Cake (007)

# Try 2 (final idea rating)

I'm rating this fresh, as a single-player game. The owner decided the scope: single player, one fork, lore, rebirth,
small. I'm scoring what the pitch says, not my earlier suggestions. Nothing is tested yet: the fork feel, the time per
cake, or the finale difficulty.

| | Try 1 | **Try 2** | One-line evidence |
|---|---|---|---|
| **Popularity potential** | 5 | **6** | The opening screen sells the idea: Spud's roots cracked through the floorboards, a note from Mum on the fork, and a pink hatch that glows in every ceiling. "Mum hides the cake" gives kids a funny premise in one line. Short, funny single-player story games do well on Roblox. It's still single player, so there are no friends to invite. Sharing comes down to clips and two boards. |
| **Addictiveness** | 6 | **7** | A cake every 15 s, a new trap step every 5 cakes (about every 1 to 2 minutes), and a visible goal: the 5-room strip and the hatch. The 3-candle finale gives "one more try" tension. Rebirth changes the world (traps move rooms, a pot goes on the sill). Two problems hold it down. The rebirth perk doesn't speed progress, because rooms advance by cake count. And the pacing numbers are too optimistic (see below). |
| **Originality** | 6 | **6** | The premise is still the reference game's: a lazy character in a chair, a fork, cake. The rooted potato, Mum, traps that move rooms and the candle finale are ours, but none of that changes the core verb. |
| **Overall** | 6 | **6.5** | The weighted score is 6.4. It's tight, simple, and our team can build it well. It isn't 7 yet because the pacing maths doesn't add up and the rebirth perk does nothing for progress. Both are cheap to fix. |

## Pacing check: does 15 cakes in each of 5 rooms fit 20 to 25 minutes?
**No, not as written.** There are 75 counted cakes before the finale. Dropped cakes don't count toward the room.
- **Kitchen:** room 2 at 3 min means 15 cakes in 180 s, which is 12 s per counted cake. That's possible for the
  easy room.
- **Rooms 2 to 4:** room 5 at 13 min means 45 cakes in 10 min, which is about 13 s per counted cake. That's while the
  traps are at steps 2 and 3, drops cost the whole cake, and Far Shelf cakes sit next to the trap.
- **Stairs:** finale at 17 min means 15 cakes in 4 min, which is 16 s.

A realistic average once drops are included is about 18 to 25 s per counted cake in rooms 2 to 5. That's around 22
to 30 minutes to reach the finale, and about 25 to 33 minutes to the first rebirth. The targets only hold if drops are
rare, and then the traps aren't real danger.

**Rebirths 2 to 5 at 15 to 20 minutes contradict the design.** Those runs need the same 75 counted cakes, plus
remixed traps and a harder finale. The +25% cake perk only buys upgrades faster. It doesn't move you through rooms,
so later rebirths take as long as the first or longer, not shorter.

## Score formula check
`(type value + Sweet Tooth) x Far Shelf (1 or 2) x clean plate (1 to 1.5) x streak (1 to 2) x rebirth (1 + 0.25 per rebirth)`
- **The order isn't stated.** Does Sweet Tooth add to the type value before or after Golden x10 and Tall Tier x3?
  Write it as `(base[type] + ST) x typeMult`, or make the bracket explicit.
- **The worst case is about 135x.** That's Golden 10 x Far Shelf 2 x clean plate 1.5 x streak 2 x rebirth 2.25 at
  rebirth 5, before Sweet Tooth. It's fine for a currency that only buys 3 upgrades and skins. But upgrade costs have
  to scale, or buyers max out all three upgrades within one room after rebirth 2.
- **Sweet Tooth +1 is far too big on a small base.** If Sponge is worth 1, level 1 is +100%. Use base values in the
  tens (Sponge 10, Jelly 12, Cheesecake 15) so +1 per level is a small, steady step, or make it +10% per level.
- **"Clean" means two different things.** The streak counts "clean" cakes and the plate has a "clean" bonus for no
  crumbs. Say plainly that the streak counts no-drop deliveries, and the clean-plate bonus counts crumbs kept.
- **The Teeter Save bonus isn't in the formula.** Add it, for example as +0.2 streak or a flat bonus.

## Remaining contradictions and unclear rules
1. **Progress and the economy are separate.** Rooms advance by counted cakes, and cake buys 3 optional upgrades and
   skins. So the multipliers and the rebirth perk never touch the part players actually chase (the room strip and the
   hatch).
2. **The late finale may be impossible.** It's played with the standard fork at full reach, all 5 traps active, and
   +1 trap step per rebirth up to step 3. By rebirth 2 or 3 it could hit a wall. Failing all 3 candles costs 5 more
   cakes on the stairs, and the pitch gives no success-rate target. It also doesn't say whether Flick is allowed under
   "standard fork".
3. **Fitting all 5 traps into the attic** (the dog, the washer and the turntable next to the cake) is a big design
   and build job that the pitch doesn't mention.
4. **Smaller issues:**
   - "Golden" is both a potato variety and a cake type. Rename one of them, for example the Gold-Leaf cake.
   - After the 5 varieties there are only "gold-rimmed repeats" and the trap rotation cycles back, so rebirth 6 and
     later have nothing new except the board.
   - Fork physics on the device is honestly described as only cheat-limited. That leaves the Fastest Midnight Cake
     board as the easiest thing to fake. Give it a per-rebirth-level minimum time and a check on the fork path.

## Top 3 fixes (in scope, ranked by impact)
1. **Make room progress come from cake value, not cake count.** Use a "Mum's Patience" meter: each room needs N
   points.
   - Good cakes push you forward: a Golden cake, a long streak or a Far Shelf cake each fill the meter faster.
   - Cap any single cake at 25% of the meter.
   - The +25% rebirth perk then really does shorten rebirths 2 to 5, and the score formula drives progress.
   - Tune N with real time per cake: about 3 min for the Kitchen and about 4 to 5 min per later room, for a first
     rebirth of about 22 to 25 minutes including the finale.
   - If the meter is rejected, cut to **10 cakes per room** and change the trap step every 3 to 4 cakes.
2. **Pin down the score formula.**
   - Write the bracket order explicitly.
   - Use base values in the tens.
   - Define the streak as no-drop deliveries, and add the Teeter Save bonus.
   - Scale upgrade costs by about 1.6x per level and by rebirth, so upgrades last a whole run.
3. **Set the finale's difficulty curve.**
   - Use 3 traps chosen by the current remix, not all 5. That's also a smaller build.
   - Cap trap steps at 2 in the finale.
   - Allow Flick, so skill counts.
   - Target a first-try success rate of about 40% for the first finale and about 25% at the cap.
   - Measure it with a pacing bot in 4A.

## Lessons
- When rooms advance by a fixed count, a multiplier perk speeds up nothing that players care about. Tie rebirth perks
  to the thing they actually chase.
- Check pacing targets by working out seconds per counted unit, including failures. A target that only works with no
  drops means the danger is fake.

---

# Try 1: Lazy Spud (concept try 3, first draft; superseded)

I'm rating this fresh, as a single-player game. These are owner decisions and I'm not marking them down as choices:
single player, one fork, lore, rebirth and the small scope. The scores do reflect what single player costs on Roblox.
None of it has been tested yet: the fork feel, the pacing, or how repetitive it gets.

## Scores

| | Score | One-line evidence |
|---|---|---|
| **Popularity potential** | **5** | The hook is clear and funny in 2 s: a rooted potato, a giant fork, a cake on a ledge, and Mum's "I SAW THAT". It's easy to play on a phone and safe for every age. But with server size 1 there's no friend to invite, nobody on screen to show off to, and only two global boards to compete on. It isn't a trending genre either. All the reach comes from the thumbnail and from clip-friendly fork fails (streamers play physics fails). |
| **Addictiveness** | **6** | The loop of about 20 s per cake is tight. Your goal is always visible: the next fork upgrade, which unlocks the next room. Golden cakes (1 in 20) and Tall Tier cakes are variable rewards. The Teeter Save is a great "almost" moment, and the Cake Streak gives "one more" tension. Rebirth gives a real long-term hook. The risk is repetition: each room has one fixed obstacle. Rooms 2 to 4 take about 30 minutes on 3 obstacles, and rebirths 2 to 5 replay the same 5 rooms. So by the third hour it's the same 5 scenes. |
| **Originality** | **6** | No Roblox game has this. But the core (a lazy character in a chair, a long fork, dragging cake without dropping it) is the reference game's premise almost 1:1. The potato, Mum, the five rooms and the flowerpot family tree are what make it ours. That's legally fine, and it's what the owner asked for, but it's a reskin of the premise, not a new twist. |
| **Overall** | **6** | 40/40/20 gives 5.6. I round up because a simple, readable loop with a physics feel that can be clipped is executable for us at a high standard. It's above the Roblox average of 4 to 5. Two things cap it at 6 for now: single player, and five rooms that never change. Fixes 1 to 3 below can take it to 7. Single player limits it to about 8 at most. |

## Contradictions, unclear rules and pacing

1. **"Physics runs on the client; the server checks for plausibility"** conflicts with RULES (server-authoritative).
   It's also not enough for the cake currency and the global **Fastest Cake** board, which a client could fake for
   free. Client-predicted fork physics is fine for feel. But the server has to validate each delivery: time since the
   cake spawned, distance travelled, and a fork path within its reach. Board times also have to be checked against a
   physical minimum.
2. **"Fastest Cake" isn't defined.** Fastest in which room, and for which cake type? A fork upgrade makes it
   trivially faster. It needs to be per room, measured from spawn to CHOMP, or replaced with "Longest Cake Streak",
   which can't be bought and suits the game better.
3. **What unlocks rooms is unclear.** "Length unlocks rooms" says rooms are gated by upgrades. The lore says "every
   midnight Mum wheels Spud to a new room", which sounds like a timer. Pick one: upgrades, with the lore as flavour.
   Also state whether you can go back to earlier rooms, and where each cake spawns (random within a band? further each
   time?).
4. **Stacking multipliers and three unclear upgrades.**
   - Golden x10, Tall Tier x3, clean plate up to x2 and Cake Streak: it's not said what the streak multiplies, or
     whether they all stack. In the worst case, Golden x10 x2 x streak breaks the economy curve.
   - "Appetite" isn't defined.
   - "Steady" and "Grip" reduce wobble and slipping, so upgrades remove the comedy and the danger the game depends on.
     Later rooms need to get harder faster than the upgrades help.
5. **The Kitchen's obstacle, "the table edge", isn't an obstacle.** Every room has edges. Room 1 needs a small
   thing of its own (a fruit bowl in the way, or a sticky jam patch), or it should be called "tutorial room" honestly.
6. **The Midnight Cake has no rules.** How is it different from an attic cake, how hard is it, and what happens if
   you drop it? It's the climax of every rebirth and it isn't designed.
7. **The pacing looks too long and too flat** for 5 static scenes:
   - At 20 s per cake, the first rebirth takes about 135 cakes.
   - The jump from room 2 to room 5 is 30 minutes, about 10 minutes of the same obstacle per room.
   - Rebirths 2 to 5 each replay all 5 rooms in about 30 minutes.

   A target of 45 minutes to the first rebirth is long for Roblox's young, phone-heavy audience (most simulators
   offer a first rebirth in about 15 to 25 minutes). Here the problem isn't total time. It's the time spent with no
   new scene.

## What would make it a 10 (in scope: one fork, single player, five rooms; ranked by impact)

1. **Make every rebirth remix the rooms with Mum's existing traps.** This turns the lore of "Mum's notes get more
   desperate" into gameplay. Each new potato variety brings one change per room, using only the obstacles that already
   exist:
   - the vacuum moves to the kitchen;
   - the dog naps on the patio turntable;
   - the washer is in the hallway.

   The new note explains it ("Moved the dog. -Mum"). Rebirth 2 then isn't a replay, rebirth means something in the
   world, and no new system or tool is needed.
2. **Shorten the pacing and add steps inside each room.** Suggested times:
   - first upgrade at about 40 s;
   - room 2 at about 3 min;
   - room 5 at about 15 min;
   - first rebirth at about 20 to 25 min;
   - rebirths 2 to 5 at about 15 to 20 min each.

   Inside a room, the obstacle escalates every 5 cakes: the dog stirs more often, the washer goes from Rinse to SPIN,
   and the turntable speeds up. Show a "5 cakes to the next room" bar. Five rooms then feel like 15 beats, not 5.
3. **Make the Midnight Cake a real finale you can see from minute 1.** It's a towering, tippy, glowing cake, with
   the attic's vacuum and the obstacles from rooms 1 to 4 in the way at once. A drop retries from the attic door in
   3 s, and success plays the nap-and-sprout moment (about 5 s, skippable). Keep the attic hatch and the cake glow
   visible from the kitchen ceiling, alongside a 5-room progress strip, so the goal is always in view.
4. **Protect the fork comedy through the upgrades.** Grip, Steady and Length should make you *more capable*, never
   *safer*: the wobble stays at full stretch forever, and the upgrades widen what you can try. Every drop should be a
   clip: a slow-motion SPLAT, Spud's horrified face, Mum's note. Every Teeter Save should be a cheer. The fork feel is
   the whole game. Test it on a phone in 4A before any economy work.
5. **Give the hook something to show off, inside the solo scope.** The windowsill flowerpot family tree should be
   on screen in every room: each rebirth adds a pot and a fork-head skin the player can see. Replace "Fastest Cake"
   with a server-validated **Longest Cake Streak** board. The thumbnail shows a potato rooted in a wheelie chair, a
   giant fork, a Tall Tier cake half over the edge, and "I SAW THAT." on a sticky note.

## Lessons
- In a single-player game with a few fixed rooms, rebirth has to change the world, not just reset it. Reuse existing
  obstacles in new rooms for rebirth variety at almost no cost.
- Upgrades that reduce wobble or slipping remove the danger the game depends on. In physics-comedy games, make
  upgrades add reach and options, not safety.
- Count the minutes with no new scene, not just the total time to rebirth. More than about 5 minutes on one fixed
  obstacle is where young players leave.
