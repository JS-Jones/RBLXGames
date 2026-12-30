# Idea rating: game 007

# Try 2: Lazy Arm Ramen (final idea rating)

I'm rating what the try 2 pitch says, fresh. A fix I suggested only earns credit where the pitch turns it into a clear
rule. None of the following has been tested yet: arm feel at 200 ms, the belt pacing, 8 arms on the Golden bowl, and
NPC diners being fun.

| | Try 1 | **Try 2** | One-line evidence |
|---|---|---|---|
| **Popularity potential** | 6 | **7** | The name and the thumbnail (a stretched arm, a plunger stuck to a bowl in mid-air, a giant open-mouthed cat) read "lazy arm" in 2 s. The rival counter and Mochi are always on screen. The Golden brawl and the Sneaky Slurp are clip moments. NPC diners make a 1-player server playable. It's still not a chart genre, and the whole draw is the comedy, so it lives or dies on clips. |
| **Addictiveness** | 6 | **7** | You now get your own reach-and-SLURP from second 1, about every 20 to 30 s. Tools arriving on the belt are a variable reward ("PLUNGER incoming!"). The cat tug of war is a choice that keeps coming back, and each shift ends on the Golden peak. Holding it back: long-term progress is only cosmetics plus "tool shows up more often". The belt speed isn't specified, so "20 to 30 s" is a claim. And the cat only ever grows (see contradiction 2). |
| **Originality** | 8 | **8** | Still unique on Roblox: seated diners and a shared, moving cat on a noodle counter. Nothing was copied in. |
| **Overall** | 6 | **7** | 40/40/20 gives 7.2. It's a big step up, but not 8 until the cat rule, the minute-one load and the Golden netcode are pinned down (below). If the 4A kill test passes and those three fixes land, I'd expect a build that can score 8. |

## What moved it (+1 overall)
- The owner's core is now the opening of every shift, and it works solo: your own bowl, your own reach, SLURP.
- The rivals face you across the aisle with one shared cat, so the versus is something you can see and touch.
- The 3-bowls-in-flight relay is gone: at most 2 bowls in your stretch, and teammates' bowls are drawn small.
- Tools come from the belt, not a menu. The glider course, umbrella and fan arrive with later layouts. The Spice Rack is cut.
- NPC diners replace seat-hopping and the ghost team, so solo is the same game.
- The 2-second title and thumbnail now say "lazy arm".

## Contradictions and unclear rules (fix in the GDD, before Gate B)
1. **The "3 rules in minute one" claim is false as written.** Minute one also includes belt tool swaps, fish
   crackers, the cat's position and size, the team combo multiplier, Sneaky Slurp, and possibly the Golden bowl
   (when it comes is unspecified). That's about 8 things.
2. **The cat has no way back down.** Try 1 had fish shrink the cat. In try 2 fish only *move* it, and nothing
   shrinks it. With 8 players dropping, Mochi hits size 5 in the first couple of minutes and stays there. After that
   "grows on drop" stops meaning anything. It's also undefined which wins when a drop pulls the cat one way and a fish
   pulls it the other in the same second, or where the cat starts.
3. **Who can reach what.** "Grip only in your own stretch and the hand-off overlaps" conflicts with:
   - the Golden bowl rolling down the aisle "for anyone" (is the aisle inside everyone's reach?);
   - flicking a fish *across* the aisle;
   - the Hammer bonking Mochi, who is in the aisle.
   Each needs a stated reach rule.
4. **The Golden bowl brings back the netcode risk that sank candidate A.** It's "up to 8 arms" on one physics bowl.
   The kill test covers it, but the pitch has no rule for when two people grip it at once (does the strongest pull win?
   the last grip? a tug meter?). Where do you slurp it: into your own mouth zone, from the aisle?
5. **The tool rules are unclear.** Tools are listed "(from layout N)", but an equipped Collection tool is "your
   starting tool". Can a layout 5 Hand Fan start on layout 1? How are tools unlocked (Shop, Tips, Milestones)? And
   "your current tool goes back on the belt" breaks if two neighbours swap at the same moment.
6. **The passing rule is unclear.** "2 bowls in 3 stop in your stretch, the rest stop next door, and the neighbour
   passes it to you". That's fine in the middle seats, but the end seats only have one neighbour, and NPC passes are
   "slow", so solo pacing depends on an NPC timing number that hasn't been set.
7. **The document is stale in places.** The title is still "Pitch: Slurp Relay", candidate B is still labelled the
   pick, and the "Producer review" still describes try 1: "3 bowls in flight", "busy every 5 s", "readable 3 bowls".
   Seats per counter (4?) and what happens to a party of 5 friends ("friends share a counter") aren't stated.

## Top 3 remaining fixes (ranked by impact)
1. **One clear cat rule.** Mochi sits on a single 7-step track across the aisle, starting in the middle at size 1.
   A drop adds +1 size and moves it 1 step toward the dropper. A fish moves it 1 step toward the counter you flicked it
   at. Each clean team slurp-streak of 3 shrinks it by 1. Show it on screen as a cat icon on a track. This keeps the
   twist alive for all 4 minutes and makes fish a real choice.
2. **Introduce one rule at a time across the first shift.** 0 to 30 s: reach and SLURP only, with no fish and no tool
   swaps. 30 to 60 s: the belt starts with tools. Around 60 s: the first fish, with a one-line prompt. Minute 3: the
   Golden bowl, announced 10 s ahead. Sneaky Slurp gets a toast the first time it's possible. Write those times into
   the GDD.
3. **Bound the Golden brawl.** At most 2 grips on it at once: a third grip knocks the weakest off. A tug meter
   decides who holds it, and it has to be pulled to the edge of your own counter to slurp. If the real-physics test
   fails, make it the one object on the puck sim. That keeps the best clip in the game without repeating A's lag
   problem.
(Next: set the belt speed and NPC pass times so the 20 to 30 s own-slurp holds solo, and have the Producer refresh the stale pitch text.)

## Lessons
- A rework that adds a tug of war often removes the way back without anyone noticing. Check that every stat that
  grows during a round has a way down, or it stops mattering by mid-round.
- "N rules in minute one" only counts if there's a written intro timeline. Otherwise every system shows up at once.

---

# Try 1: Slurp Relay (superseded)

Rated on the core loop and the hook only. I assume the Kit supplies rounds, lobby, shop, currency, collection, Daily and
boards. Four claims in the pitch haven't been tested: something to do every 5 s, 3 readable bowls on a phone, aim that
feels fine under lag, and a solo mode that's still fun. I score what's on paper and mark the risk where a claim carries
part of the score.

## Scores

| | Score | One-line evidence |
|---|---|---|
| **Popularity potential** | **6** | A floppy arm stretched over a noodle counter, a flying bowl and a huge pink cat would make a good thumbnail. But "Slurp Relay" doesn't tell you it's about being lazy or having a stretchy arm. The mode also needs 4 to 8 people sitting down at once, while most real servers have 1 to 3, and that only works if the solo fallback is as good as the real thing. Friends shouting about a Sneaky Slurp is something people will clip. It's not in a trending genre (charts are led by roleplay, steal, anime combat and horror), so the whole thing rides on the comedy showing up in clips. |
| **Addictiveness** | **6** | The final reach and SLURP with a combo on the line is a strong payoff every 30 to 60 s. Ten tools with backfires give a real mastery curve. The Golden bowl (1 in 8) is a variable reward. The weak spots: about 70% of your time goes on other people's bowls inside a fixed slice of counter. A 9-year-old on a phone gets about 12 rules in minute one (3 bowls, mine-lines, toppings, crackers, cat sizes, combo bonuses for switching tool and landing upright, Sneaky Slurp, Spice Rack, two tool slots, umbrella hand-offs). The "always busy" target hasn't been tested. |
| **Originality** | **8** | I found no Roblox game where people stuck in their seats pass food along with silly tools. Arm games on Roblox are ragdoll fighters and fling sandboxes. This keeps the owner's lazy-reach core and turns it into a social game, which counts as a real twist rather than a copy. |
| **Overall** | **6** | 40/40/20 gives 6.4. I round down because the pitch's own risk list (lag, staying busy, phone readability, an empty server) all sits on the 40% scores. The idea is strong and original, but it's too busy and depends too much on a full server. It can reach 8 if it's simpler and plays the same with 2 people as with 8. |

## What would make it a 10 (core, hook and twist only, ranked by impact)

1. **Show the hook in the first 5 seconds, alone.** Each shift should open with your own bowl already sitting at the
   far edge of your reach. You do one wobbly reach, drag it in, and SLURP, before any relay starts. That's the owner's
   core (lazy arm, dragging a treat, the fear of dropping it), and it has to feel great with zero teammates. Then the
   relay adds to it. Spend the 4A kill test on this reach. Make the decision between real physics and the "puck" sim on
   one test: does a phone at 200 ms feel funny-floppy, or does it feel broken? Do this before any other system.
2. **Cut minute one down to 3 rules: reach, pass, don't drop.** Never show more than 2 bowls in your stretch at once.
   Keep toppings, umbrella hand-offs, the Spice Rack and the combo bonuses for switching tool or landing upright out of
   the first layout, and bring each one in with a later layout (Rooftop brings gaps and the umbrella, Rainy Window
   brings the fan). Keep the Sneaky Slurp from the first round, because it's the best moment between friends. Each
   seat should show one clear thing: your own "MINE!" bowl is huge and glowing, and teammates' bowls are smaller.
3. **Make the versus physical and visible: one shared Mochi in the aisle between the two counters.** Face the two
   counters toward each other across a narrow aisle, and put one cat in that aisle. Each drop grows Mochi and pulls it
   toward the team that dropped. Flick a fish cracker across the aisle and it pulls Mochi toward the rival counter. This
   fits the roll better ("death makes the ENEMIES stronger" becomes a tug of war), it adds a player-vs-player decision
   every few seconds ("save my bowl, or throw a fish?"), and it puts the rival team on screen. With the current camera
   and two separate counters, you never see who you're racing.
4. **Put candidate A's snatch in as an event.** The Golden Midnight Special lands in the middle of the aisle, and
   anyone from either team can grip it, for 20 s. That gives you six arms tangling, the best clip in the round, once per
   shift. The netcode cost stays small because it's one bowl, rarely.
5. **Tools should slide down the counter as pickups.** Don't use a seat tool plus a pocket swap from a menu. Tools come
   down the counter conveyor, and grabbing one is a reach in itself. That gives a variable reward ("PLUNGER incoming!"),
   a choice (take the tool, or leave it for a teammate), and a reason for the "many tools" pillar to show up all the time
   instead of in a loadout screen. Unlocked tools from the Kit's Collection are your starting tool and a higher chance
   of that tool showing up.
6. **Fill empty seats with clumsy NPC diners, not a camera that hops between stretches.** With 1 to 3 players, AI
   diners with bad aim fill the counters. That keeps the relay, shows off what the bots get wrong, and makes solo the
   same game. The ghost team on the other counter stays as the rival.
7. **A title and thumbnail that say "lazy arm".** For example "Too Lazy To Stand Up: Noodle Bar" or "Stretchy Arm
   Ramen". The thumbnail shows one huge stretched arm with a plunger stuck on a bowl in mid-air, a horrified seated
   character, and giant Mochi with its mouth open below. Test the title in 2 seconds: if you can't tell what you do, it
   fails.

## Candidates

The pick, **B (Slurp Relay)**, is the one I'd rate highest: about 6, and 8 with fixes 1 to 3. It's the only candidate
that keeps every player on the owner's arm-and-tools core and gives you both teamwork and rivalry.
- **A (Snatch Supper)**, about 5: the hook is the easiest to read, but it's luck and lag, with six arms on one physics
  object. It works best as a Golden-bowl event inside B (fix 4).
- **C (Alley Cat)**, about 5.5: asymmetric 1-versus-all games are trending, but the cat player gets none of the core,
  and the pounces would feel unfair to diners who can't move. Its best idea, a cat that's a real threat, carries over
  into fix 3.

## Lessons
- For owner-core comedies, rate the solo first 10 seconds. If the funny core only shows up after other people fill
  seats, the hook isn't in the game for most real servers.
- Count the rules a player meets in minute one. More than 3 or 4 for a phone audience of 9 to 16 year olds costs more
  than any extra feature adds.
- A versus mode only drives "one more round" if you can see the rival on screen. A score bar against a counter you
  can't see feels like solo play.
