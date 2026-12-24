# Idea rating: Coo & Carry (game 006, concept restart try 1)

Rated by the game-rater on 2026-12-24. The pitch as it stands, including the binding Producer corrections (bandits, bounty and fence move to M2; HOME only when the satchel is empty; the low sky pays less; one trade under 2 min; trading only while perched). The potential is the full game (M1+M2). M1 alone is rated separately because it is what the owner playtests at Gate C.

Scale: an average Roblox game is a 4-5, and a 10 is a front-page hit. For reference, 002 and 005 both rated 8 as ideas.

## Scores

| | Score | One-line evidence |
|---|---|---|
| **Popularity potential** | **6.0** | A pigeon straining under a crate tower while a hawk dives makes a strong 2-second thumbnail, and bird games are trending. But commodity arbitrage is a niche on Roblox (the genre's reference game has a small player base), "trading" there means swapping pets (Adopt Me), and the top charts are roleplay, simulators, battlegrounds and horror. |
| **Addictiveness** | **6.5** | Every trip ends in a counted payout, the next upgrade is always on the HUD, and Mystery Parcels, Rush Letters and nest raids add variable rewards. But once a player learns the 2-3 best routes, the loop is the same flight again, and the pitch has no fast-changing market event to break the solved route. |
| **Originality** | **7.5** | No bird trading game exists that we found. Altitude used as risk (the Cloud Line), load as flight physics and Homing are fresh twists on an old genre. Docked because the trade loop itself is classic buy low, sell high. |
| **Overall (40/40/20)** | **6.5** | A solid, coherent, buildable idea with a great visual joke at its centre. It sits in a low-ceiling genre, and the two things that would lift it (social friction and a market that changes every couple of minutes) are either in M2 or missing. |
| *M1 alone (Gate C build)* | *5.5* | *Without bandits, M1 is a pleasant PvE delivery loop with one hazard. It stands up for a 20-minute session, but nobody tells a friend "come rob me"-style stories about it. See below.* |

## The specific questions

**Is buying and selling fun for a 9-16 year old on a phone?** Yes, as presented. A big pile means cheap and a big bubble means it pays: that is the best answer I have seen to "trading without a table", and the crate-by-crate chute payout with rising pitch is the right juice. The weak point is that the pitch shows the price four ways (pile, bubble, crate sticker "BEST: +5 at Millwhistle", gold compass ring). The sticker plus the gold ring solve the trade for the player, so the only remaining skill is flying. That is fine for minute one, but by hour one there is no market decision left. Keep the gold ring, cut the sticker, and make the market move fast enough that the gold target changes (change 2).

**Is the 60-90 s flight a string of choices or a commute?** At launch it's a string of choices: low or high sky, thermals, perch stops, Rush Letters and hawk dodges. By the tenth run on the same route it becomes a commute, because each of those is a fixed decision you make once per route (the ribbons, thermals and perches don't move). Hawks give the only repeating second-by-second decision, and that happens only in the high sky. Low-sky trips (the safe, newbie path) have nothing to do for 60 s except steer around hills. The genre's number one complaint is downtime between ports, and this pitch hasn't solved it for the low sky.

**Does M1 without bandits stand up by itself?** Barely, as a core test. It proves that flying and trading are fun, which is the right thing to prove. But it removes the genre's signature risk (other players) and breaks the [USER] rule that shared-space games need player-vs-player interaction. M1's only player-vs-player contact is catching another bird's loose crates and racing for the Big Order podium. That's weak, and the owner will feel it at Gate C. The 2 Pelican haulers exist only as bandit prey, so in M1 they are dead weight.

**Does it work with 1-3 players?** Mostly, yes. NPC Postbirds that really trade, hawks hitting them in view and a player-scaled Big Order are the right answers. With 1 player, though, the Big Order climax becomes "bots and me fill a bar". There's no flashpoint, so it is just a timed x2 event.

**Is anything a chore or bloated?**
- **Puff plus perching** can become a chore. If a full cheese load needs a perch stop on every trip, that's a mandatory pit stop, not a choice. Tune Puff so a perch is an optional shortcut, never required on a starter route.
- **Weight slowing you down** punishes the upgrade you just bought. A bigger satchel means a slower bird unless Wings keep up. The economy bot has to show that every Satchel tier earns more per minute even before the matching Wings.
- **Bloat:** 4 price indicators, 3 stat ladders (Satchel, Wings, Puff) plus Dash cooldown, Roost tiers plus 6 decor slots, 3 boards, Jobs and Dailies. Kit covers most of it, but on a phone the HUD is crowded. Merge Puff and Dash into Wings for M1.
- **Teacups that shatter** are a good joke and good risk. Keep them.

**Is the name good?** It's OK, rated 6/10. "Coo & Carry" is a pun on "cash and carry" that most 9-12 year olds won't get, but "Coo" still reads as bird and the title is short and clean. The real risk is the store suffix "Pigeon Trading": on Roblox, "trading" means trading pets and items, so it draws the wrong searches. Use **"Coo & Carry: Pigeon Delivery Tycoon"** or **"Pigeon Courier Simulator"**-style keywords. "Delivery", "Simulator" and "Tycoon" are words this audience actually searches for.

**Would another candidate or sailing ships score higher?** No.
- Sailing ships would score about 5.5: a proven fantasy, but flat, slow commutes and a crew requirement, and that is the genre's known weakness.
- B (Pocket Giant Bazaar) would score about 6, with a better hook and screenshots but worse retention (it kills route mastery) and the most build risk.
- C (Flock & Freight) would score about 7 on a full server and 3 on an empty one. It fails 1-3 players.
- A is the right pick. C's best idea (carrying together) is worth stealing as a Big Order mode in M2.

## Exploits and economy breaks (fix in the GDD)
1. **Bounty minting (M2).** "The game pays the bounty, scaled to stolen value" is an infinite-money loop between two friends: A masks up and robs B, B bonks A, B catches the dropped crates back and collects the bounty. Fix: the bounty is paid out of the bandit's own coins (escrowed at mask-on), or it's capped at the market value of the crates actually lost. The same bandit/victim pair pays no bounty for 30 min.
2. **Mystery Parcel EV.** If the expected payout of a 25-coin parcel (10-250) beats a normal trip's profit per minute, parcels become the whole game. Set the EV just under the cost per trip, and limit Lost & Found stock (a pile like the other goods, so the price rises 3% per buy).
3. **Price griefing.** One rich player can empty a pile (+3% each) or flood a bubble (-4% each) to wreck a route for everyone, and a recovery rate of 1% per 10 s is slow (about 4 minutes to recover from a 25% swing). Cap per-player price impact per town per minute, or make the price impact personal for the next 60 s.
4. **Nest and loose-crate farming.** In M1 a friend pair can deliberately feed the hawk and raid the nest. That's harmless as long as a nest crate is worth no more than the lost crate. Make nest crates cost-neutral and give the nest a hard cap. Strangers hovering near hawk hits to snipe falling crates is legitimate play, but the victim needs a 1 s head start.
5. **Rush Letter farming.** If a balloon spawns close to its named town, it's +40 for free. Spawn letters at least 600 studs from their target and limit them to 1 per player per 2 min.
6. **AFK Big Order.** Bots help fill the bar. A podium or x2 bonus must require at least 1 delivered crate, so AFK players earn nothing.

## What would make it a 10 (ranked by impact)

1. **Put a lean player-vs-player risk back into M1: the Snatch.** Above the Cloud Line, outside Safe Roofs, any non-Fledgling courier can dash-bump a loaded bird (at least 3 weight) to knock out 1 crate, which either bird can catch. The victim is Ruffled for 45 s, and the same pair is on a 5-min cooldown. That brings the genre's risk, "I got robbed!" stories and the [USER] PvP rule into Gate C at a fraction of the bandit system's cost. It reuses the hawk's loose-crate code and the 004 dash. *Cut to pay for it:* the 2 Pelican haulers and Roost decor slots from M1. Masks, WANTED, the fence, geese and bounties stay in M2 as designed.
2. **Make the market move on a 2-minute clock: Market Flash.** Every 90-120 s one town's bell rings: "Gullhaven is OUT of seeds! x2.5 for 60 s", shown as a giant throbbing bubble and a gold compass flick. This turns the solved route into a fresh decision every trip, gives variable rewards in the core loop itself, and makes "one more run" automatic. Big Order stays as the 8-min climax. It reuses Kit Events. *Cut:* the "BEST: +5 at X" crate sticker (the ring already shows it, and the sticker kills the decision).
3. **Make the load visible as a wobbling crate tower on the bird.** The stack height is the progression, the show-off and the thumbnail. Crates sway in turns, a hawk hit pops the top ones off, and a Satchel V bird carries a ridiculous tower. Kids judge each other by what they can see. *Cut:* the Puff stat ladder (fold Puff and Dash into Wings) to keep the HUD and the upgrade menu lean.
4. **Give the low sky its own second-by-second decisions.** Add ground hazards below the Cloud Line (washing-line gaps, chimney smoke puffs that cost Puff, a cat on the rooftops of 1-2 towns that pounces on low birds) and crumb trails along the safe lanes. Then the newbie route is a short dodge course, not a 60 s steer, and the trip length can drop to 45-70 s. *Cut:* reduce the world to about 2,600 studs if travel time goes over target.
5. **Make the Big Order a race people can see.** Show a live per-player tally on the bell board ("Ana 7, you 5"), give a +50% bonus to the first delivery, and make it the only moment the Snatch also works in the Safe Roof approach lane, so the flashpoint happens even with 2 players. *Cut:* nothing. It is tuning of existing systems.

## Lessons
- In a trading game, the visual price cue (piles and bubbles) is the hook, but a "best price" label removes the trade decision. Show where to go, then move the target often with short market events.
- A genre's signature risk (here, other players taking your cargo) belongs in the core playtest in a lean form. Cutting it entirely proves a different, weaker game.
- When load or weight slows the player down, every capacity upgrade must still raise earnings per minute on its own, or the upgrade feels like a punishment.
