# Idea rating: Coo & Carry (game 006)

Rated by the game-rater on 2026-12-24. Scale: an average Roblox game is a 4-5, and a 10 is a front-page hit. For reference, 002 and 005 both rated 8 as ideas. The potential is the full game (M1+M2). M1 alone is rated separately because it's what the owner plays at Gate C.

# Try 2 (current; the last rating before the build)

Rated as a fresh pitch: `design/pitch.md` try 2, including the binding Producer corrections (content in two waves, core-first build order, Pigeongrams first in M2, letters never lock the player, the economy bot proves letters keep up).

## Scores

| | Try 2 | Try 1 | One-line evidence |
|---|---|---|---|
| **Popularity** | **6.5** | 6.0 | "Pigeon postie with a wobbling cheese tower" is a clearer fantasy than "pigeon merchant". Named characters reacting at windows are clip material, and stealing between friends creates stories. Still a niche genre, and the jokes are text-heavy for 9-11 year olds on phones. |
| **Addictiveness** | **7.0** | 6.5 | Replies give the next trip a reason before you choose your goods, arcs give a goal gradient, and Market Flash plus the Snatch break the solved route. Held back because flat letter pay falls behind goods within an hour, and the handwritten letters run out. |
| **Originality** | **8.0** | 7.5 | Person-to-person mail inside a trading game, the basket intro taken from real homing pigeons, a whodunnit told through deliveries and the Second Copy joke. Nothing on Roblox does this. |
| **Overall (40/40/20)** | **7.0** | 6.5 | A better game than try 1, not just a longer list. Mail gives it heart and a second reason to fly, and the Snatch gives it friction. It's held back by two economies that don't yet push against each other, content that runs out, and an M1 that's now large. |
| *M1 alone (Gate C)* | *6.5* | *5.5* | *M1 now has stealing, a moving market and characters. It's a full session at Gate C, provided the 5 arcs land and the Snatch feels fair.* |

## What moved it from try 1
- **Up:** mail as a core with its own delivery moment, the Snatch in M1, Market Flash, the crate tower, speed that depends on how full the satchel is, one Wings ladder, and the low-sky dodge course.
- **Not up:** letters and goods don't compete (see below), the one-off letters will feel repetitive once the handwritten ones run out, and the scope grew back.

## The specific questions

**Is mail a real second game or a fetch quest with jokes?** For the first 30-45 minutes it's real. The window reading, the reaction, the reply chain and the arcs are much better than a "go to X" quest. After that it becomes a fetch quest. M1 ships about 25 one-offs and 5 arcs, roughly 45 letters, and at about 1 letter per trip a regular player sees every M1 letter within an hour. The second time through, a joke is a fetch quest. Mechanically a letter is still "go to pin": it weighs nothing and isn't affected by goods, hawks, the market or other players, except Urgent par times and the Snatch. It needs one mechanical hook into the rest of the game (change 1) and content that doesn't run out (change 2).

**Does letters versus goods hold up after an hour?** No, not as written. A letter weighs nothing and the tube is a separate slot, so the best play is always to take a letter and a full tower. The only real trade-off is the Urgent tip, and with at most 1 Urgent letter per player that's an occasional side bet. Postage is flat (8-30 coins) while goods scale with Satchel tier: a Satchel V tower of 32-45 weight at a few coins of margin each earns 150-250 a trip, so after an hour letters are pocket change. Producer correction 5 asks the bot to prove that a pure-letters player isn't left behind, but the design gives the bot no lever to make that true. The real, good choice in the pitch is the **detour**: the letter's window and the best buyer are often in different towns. That choice needs to be visible and needs a payoff (change 1 and change 5).

**Does the Snatch feel fair?** The rules around it are fair: Fledglings are protected, there's the 45 s Ruffled immunity, the per-pair cooldown, the 1 s head start, slow-falling letters, Second Copy, and coins are never lost. The moment itself is not fair, because the snatcher risks nothing and the victim can do nothing except fly away. On mobile, with network lag, a dash-bump will often land before the victim sees it. Every snatch is a free roll for the attacker, so the high sky becomes "who dashes first". The "Top Snatcher" board rewards griefing. A Satchel V bird with a 2-storey tower is the slowest, easiest target, and that is the most invested player. It needs counterplay that a skilled victim can use (change 3).

**Is M1 too big?** Yes, it's the largest M1 the studio has planned:
- trading with Market Flash
- mail with about 12 animated recipients, replies, arcs and Second Copy
- the crate tower
- hawks and the Snatch
- the low-sky course
- 3 NPC Postbirds that trade, carry letters, get hit, can be robbed and rob back
- the Big Order race
- Roost Row

The core-first build order makes it survivable, but the NPC Postbirds are the hidden monster: one AI touches every system. Change 4 trims it.

**Is the first minute clear?** Mostly, yes, and it's much better than try 1. A letter is in your tube within 5 s, and the first payoff (Pip's joke) lands at 0:25. Two risks:
- **0:35-1:30 teaches a second economy straight away.** Pile, bubble, compass and chute arrive before the player has digested the letter. It works only if the trade UI is one tap ("Buy 6 crusts") and the compass ring is unmistakable.
- **Pip's punchline is the first-minute payoff, and it's text.** A 9-year-old who skips reading gets a coin pop and nothing else. The reaction animation must carry the joke without the words: a big jump, a faint or a stomp.

Hawks no longer appear in the first 5 minutes. Show one hitting an NPC Postbird in view during minute 1 or 2, so the danger is visible early.

**Is it popular, and is the name good?** "Coo & Carry: Pigeon Delivery Simulator" is a clear improvement in searchability. The thumbnail should be the tower plus a recipient's reaction, not a trading screen.

## What would make it a 10 (ranked by impact)

1. **Tie letters to goods: Parcel Letters.** About a third of letters ask for something: "Captain Flounder: bring 3 cheese with my reply!" Delivered with the letter, those goods pay **x1.5 the best market price** at that window. The recipient then acts as a personal buyer with its own small bubble. Now the choice is real every trip ("fill the tower with what Flounder wants, or with what's cheap?"), the detour has a payoff, and letter income scales with Satchel tier, so a letter player is never left behind. That gives correction 5's bot its lever. One letter row adds 2 fields (good, qty). *Cut to pay for it:* the separate Urgent x3 tip. Merge Urgent into Parcel Letters as a par-time bonus.
2. **Never run out of letters: template one-offs.** Replace the 25 handwritten one-offs with about 8 templates per recipient personality (the grumpy one, the gossip, the boaster) × filled slots (good, town, another recipient's name, the latest Big Order). That gives hundreds of variants from about 100 lines of data. Keep the arcs handwritten; they're the gold. Show a **"New arc!"** marker on the board so players chase stories, not filler. *Cut:* half of the 4B one-off backlog becomes templates.
3. **Give the Snatch counterplay and stakes.** A snatcher's dash shows a 0.4 s glint and whoosh on the target. If the victim DASHes in that window, it's **"DODGED!"**: the snatcher is Dizzy for 2 s, and its own top crate pops off for the victim to catch. A snatch attempt also costs the snatcher something (its dash cooldown doubles after a miss). Then the high sky is a duel, not a lottery. Replace the "Top Snatcher" board with **"Best Catches"** (crates caught in the air, from hawks or snatches), which rewards skill on both sides. *Cut:* nothing new to build; it reuses the hawk's red-ring telegraph.
4. **Trim the NPC Postbirds and the low sky for M1.** In M1, bots trade, get hit by hawks and can be snatched from. They don't carry letters and don't snatch back; hawks supply the solo danger. The low-sky course ships with 2 hazard types (washing lines and smoke puffs), and crumb trails come in 4B. This takes the riskiest AI work off the Gate C path. *Cut:* the bot letter and rob-back branches, and the third hazard type.
5. **Make the detour readable at a glance: two markers, one route line.** The gold ring points to the best buyer, and a **blue tube icon** marks the letter's window. When both lie on one line, show **"ON THE WAY +"**. Post Boards favour letters whose destination is near a town that wants the goods piled at the board's town, so a good trip combines both more often than not. *Cut:* nothing; it's HUD and a weighted letter pick.

## Exploits and economy breaks (fix in the GDD)
1. **Second Copy duplicates letters (new).** A friend pair farms it: A takes a letter, B snatches it and delivers it for postage, and A gets a Second Copy 30 s later and delivers it for full pay. That's one letter paid twice every 5 min, per pair and per alt. Fix: the Second Copy pays tip and story progress but **no postage** whenever the original was delivered by someone else. Second Copies exist for arc letters only, and a lost one-off is simply gone.
2. **Snatching NPC Postbirds is a free crate tap (new).** If bots' crates are minted, snatching bots is infinite free goods. Fix: bots buy their crates from the real piles (which also keeps prices honest). A player can snatch a given bot at most once per 5 min, and crates snatched from bots sell at 70%.
3. **Top Snatcher board farming with alts (new).** With per-pair cooldowns, 5 alts give 5 snatches every 5 min. Fix: count unique victims per day, or replace the board with Best Catches (change 3).
4. **Post Board hogging (new).** A player with 2 tube slots can sit at a board and keep refreshing the best letters. Fix: board letters are per-player-visible for 10 s after they appear, then shared. A player can't take a letter they dropped within the last 60 s.
5. **Snatch chain on one victim (new).** The per-pair cooldown doesn't stop 3 different snatchers hitting the same bird one after another. Ruffled covers 45 s per victim; keep it victim-wide (immune to everyone), and log it in tests.
6. **Kept from try 1, still applies:**
   - Price impact is capped per player per town per minute, and your own impact sticks to you for 60 s (in the pitch).
   - Letter destinations are at least 600 studs from their board (in the pitch).
   - The Big Order pays only for delivered crates (in the pitch).
   - The M2 bounty is paid from the bandit's own escrow and capped at the value of the crates lost (in the pitch).
   - A Parcel Letter's x1.5 price must count toward the per-player price-impact cap, or one recipient becomes a fixed money pump.

## Biggest risk
The two economies never meet. If letters stay weightless and flat-paid, players treat them as a free extra for the first hour and ignore them after. Then the owner's core ("mail from person to person") becomes the least-used system in the game. Change 1 is the fix, and it belongs in the GDD, not in 4B.

## Lessons
- When a game has two income systems, make one feed the other (a letter that requests goods). Two parallel systems turn into a "best one" and an ignored one within an hour.
- Handwritten jokes are the best first-hour content and the worst tenth-hour content. Ship templates for repeatable content, and save handwriting for arcs and finales.
- A theft mechanic is fair when the victim can counter it in the moment and the thief risks something. Protection rules alone (immunity, cooldowns) only make it less frequent, not fair.

# Try 1 (superseded)

| Popularity | Addictiveness | Originality | Overall | M1 alone | What held it back |
|---|---|---|---|---|---|
| 6.0 | 6.5 | 7.5 | 6.5 | 5.5 | No player-vs-player risk in M1 (bandits moved to M2), a "BEST" sticker that solved every trade, routes that became a commute once learned, an empty low sky, weight that punished Satchel upgrades, and a store title that drew pet-trading searches. Try 2 addressed all of these. |
