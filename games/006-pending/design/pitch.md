# Pitch: Coo & Carry (concept restart, try 1 of 2)

## Source
- **Queued idea (the core):** "I want you to create a new game all about being A carrier pigeon and the struggles with that. Use your best decision, run it though the idea generator and let me know"
- **Owner direction (outranks the roll):** "Yeah I want to go with that style [Tradelands] instead generate me a game plan". This is an original open-world trading game in that genre. Nothing is copied: not the name, world, factions, UI, art or content.
- **Inspiration used:** game 004's owner-approved pigeon meshes and the pure `Shared/Flight.luau` (flap, glide, dash, `Mods` for load and speed, `pushOut` zones). The load is a `Mods` input. Guard geese use `pushOut`. Hawks and bots reuse `Flight.step`.
- **Genre lessons (web research, for lessons only):**
  - Sailing-genre reviews name downtime between ports as the main complaint, and friends are what make it fun.
  - Progression gives a trip its purpose.
  - The reference game only lets player robbery pay when a server has enough traders. We keep the idea that robbery needs enough targets, but our rule is our own.
  - The reference game has a small current player base, so an empty server must still feel alive.
  - Open-world bird games are trending (a viral bird MMO; a pigeon flight sim). None of them trade, and that is the gap we fill.

| Roll | Use / drop | Reason |
|---|---|---|
| Goal: Make it home | **USE** | **Homing**: a HOME button flies you back to your roost along a gold line at x1.5 speed, so the trip back is never a commute. It's a real pigeon trait and a joke at the same time. Your roost is your base, and being shown off there is the long-term goal. |
| Setting: A giant's pocket | **USE (landmark)** | The bandit hideout is the coat pocket of a 150-stud **Giant Scarecrow** in the middle field, where crows run a fence market. You can see it from every town, it explains the bandit career, and it works as a compass. |
| Genre: Murder mystery | **DROP in M1**, M2 spice | A deduction game fights a trading loop and dies on small servers. In M2 it could return as "Who nicked my teacups?": a bandit stays unmasked for only 60 s after a robbery. |
| Art: Pure black and white | **DROP as base**, **USE in M2** as the storm look | A trading world needs colour to read goods and towns at a glance. In M2, flying inside a storm cell turns the screen black and white (ColorCorrection), with lightning flashes. It's cheap, and you can clip it. |
| Twist: Vote on a rule every round | **USE (M2)** | **Pigeon Parliament**: before each Big Order the server votes on 1 of 3 cards ("Cheese pays x2", "Hawk Migration", "Tailwind Hour"). It adds a social choice with no waiting. It's spice, so it comes after the core works. |
| Bonus: A card for every enemy | **USE (M2)** | **Wanted Posters** (Kit Collection): one card per enemy type (hawk breeds, guard goose, gull gang, storm). You earn a card by dodging or out-flying it 5 times. M1 has only one enemy, so a set of 1 is pointless. |
| Mode: Tournament bracket | **DROP** | A persistent world has no rounds to bracket, and a bracket benches the players who lose. Big Orders and boards already give winners. |

## Candidates (3, within the direction)
- **A. Coo & Carry (picked).**
  - **Hook:** a pigeon merchant in a sky of 5 rooftop towns. Buy where the pile is big, sell where the bubble is big, and fly the high sky for speed past hawks and bandit pigeons.
  - **Loop:** buy (5 s), then fly (60-90 s of altitude, wind and dodge choices), then sell with a crate-by-crate payout.
  - **Risk:** scope. Pricing, bots, hawks and PvP rules all have to be lean.
- **B. Pocket Giant Bazaar.**
  - **Hook:** every town sits in the clothes of a snoozing giant (hat brim, shirt pocket, boot). Every 10 min he rolls over, and the map, routes and prices reshuffle.
  - **Loop:** the same trading, but on a world that moves.
  - **Risk:** it kills learned routes (traders love mastering a route), it's disorienting on phones, and a moving world is very hard to build. **Uses** the setting fully.
- **C. Flock & Freight.**
  - **Hook:** guild crates are too heavy for one bird, so 2-4 pigeons carry one together in a V. Convoys race rival guilds while hawks raid.
  - **Loop:** form a flock, lift, fly in formation, deliver.
  - **Risk:** it's dead solo or with 1-3 players, and it fails the empty-server rule. Its best part (a visible flock) becomes M2 of A.

## The pick: Coo & Carry
- **Hook (a kid says it):** "You're a pigeon who buys crusts for 4 and sells them for 9. Fly high for the tailwinds, but that's where the hawks are."
- **A trade in 5 seconds, no table:** each town's goods sit in a **pile** on its market roof, and **a big pile means cheap**. Above each town floats a **want bubble** with its 2 goods, visible from 1,000 studs, and **a big, throbbing bubble means it pays a lot**. Tap a crate to buy one, or hold to fill your satchel (coins fly off). Every crate has a sticker, "BEST: +5 each at Millwhistle", and a **compass ring** around your bird shows every town's price for what you carry, with the best one in gold. To sell, fly into the town's **Post Chute**. Crates pop out one by one with a coin burst, the price ticks down (9, 9, 8, 8...) with rising pitch, and a **PROFIT +31** stamp lands at the end.
- **Living prices:** each buy shrinks the pile (the price goes up 3%), and each sale shrinks the bubble (the price goes down 4%). Both regrow about 1% every 10 s. NPC traders move them too, so markets drift on an empty server.
- **Goods M1 (weight):** Crusts 1, Seeds 2, Fish 3, Teacups 2 (fragile: they shatter if knocked loose), Cheese 5, Shiny Buttons 1 (sold only at the Scarecrow's Pocket), and the **Mystery Parcel** 3 (Lost & Found, 25 coins; it pays 10-250 when opened at its town, a variable jackpot).
- **Towns M1:**
  - **Crumbsby**, the home bakery village. It makes Crusts and wants Seeds and Cheese.
  - **Millwhistle**, a windmill farm. It makes Seeds and wants Crusts and Fish.
  - **Gullhaven**, a harbour. It makes Fish and wants Seeds and Teacups.
  - **Saucerton**, a pottery cliff. It makes Teacups and wants Fish and Cheese.
  - **Rindleford**, cheese caves high on a mountain, above the Cloud Line. It makes Cheese and wants Crusts and Teacups.
  - The **Scarecrow's Pocket** is the crow fence.
- **Flight is a string of choices (60-90 s):**
  - **Two skies.** Below the visible **Cloud Line** (about 140 studs) it's safe, and you go around hills. Above it are **tailwind ribbons** (x1.6) and **thermals**, which are shimmering spirals over chimneys that lift you for free.
  - **The catch.** Hawks and bandits work only above the Cloud Line, and the richest town (Rindleford) sits above it.
  - **Load.** Weight lowers your speed and climb, raises your sink and drains **Puff** (flap stamina). Gliding refills it. Perching on any statue, lamppost or weathervane refills it fully. A full cheese load means struggling up thermals with sweat drops and straining flaps, which is the pigeon's struggle as a mechanic.
  - **Mid-air pickups.** **Rush Letters** (balloons): grab one for +40 if you reach the named town in 45 s, so you may change your route. **Crumb trails** give Puff back. **Loose crates** fall wherever someone got hit.
- **The hazard (M1): hawks.**
  - **Where they hunt.** 3 hawks patrol the high sky over their **Hawk Crag**. A hawk targets the heaviest-loaded bird in range, whether player or bot.
  - **Telegraph.** You see a shadow on you, hear a screech, then see a red ring for 1.5 s. **DASH** in time and you get **DODGE! +5**.
  - **A hit.** You lose 1 crate, plus 1 more for every 6 weight you carry (at most 3). The crates fall glowing, and you can dive and **catch them within 4 s** (teacups shatter instead). The hawk takes 1 crate to its **nest pile** on the Crag. Anyone can raid the nest while the hawk is out: free crates, with real danger.
  - **What you never lose:** coins and upgrades.
- **PvP rules (tense, not a newbie-shredder):**
  - **Who can rob.** Only **Bandits** (opt-in: put on the mask at the Scarecrow), and only **above the Cloud Line**, outside the **Safe Roof** bubble around each town.
  - **Who can be robbed.** Couriers who are not **Fledglings** (protected until both their first upgrade and 15 min of play) and who carry at least 3 weight.
  - **A rob.** Dash-bump the courier. Each bump knocks out 1 crate, at most 2 per encounter. The victim is then **Ruffled** (immune for 45 s), and the same bandit can't rob the same courier again for 5 min. Loose crates can be caught by either bird.
  - **What the robber gets.** Stolen crates are red-tagged, sell only at the Pocket fence for 70% of the best price, and raise the bandit's **WANTED** bounty (shown as an overhead tag).
  - **While WANTED.** **Guard geese** honk the bandit out of every Safe Roof.
  - **Bounty hunting.** Any courier can **bonk** a WANTED bandit (3 dash hits within 20 s). The bandit then drops every stolen crate and sits 30 s in the **Lost Feathers coop**. The hunter earns the bounty, which the game pays and which scales with the stolen value.
  - **Taking the mask off.** Perch at the Scarecrow for 60 s ("lying low").
  - **Server size.** With fewer than 3 eligible couriers, bandits rob NPC Pelicans instead (below).
- **Empty server / 1-3 players:**
  - **4 NPC Postbirds** fly simple splines between towns. They really buy and sell (so prices move), and hawks hit them in plain view, which shows new players the hazard.
  - **2 Pelican Parcel Co. haulers** are slow, carry 6 crates each, and are the rival post firm and the bandit's PvE prey.
  - **The Big Order** (below) is scaled to the number of players, and bots help fill it.
- **Session shape and climax (no rounds):**
  - **The beat.** One trade is a 60-120 s beat, and the HUD always shows the next upgrade ("Satchel III 340/500").
  - **The climax.** Every 8 min a **Big Order** (Kit Events) rings a town bell: "Saucerton's Tea Party needs 30 Fish in 3:00!". Every crate pays x2, everyone sees one shared fill bar, the top 3 get a podium at that town, and it pays a bonus.
  - **Why it's tense.** Everyone converges on one route, so bandits know where to wait. That's the server's flashpoint and the clip.
  - **Ending a session.** **Make it home**: tap HOME and fly to your roost.
- **First 5 minutes:**
  - **0:00** You spawn in a one-twig gutter nest on Crumbsby's clock tower. Postmaster Gus: "That's your house. Let's fix that."
  - **0:10** 3 flight rings (flap, glide, perch).
  - **0:30** You tap the crust pile and buy 6 with your 30 starter coins.
  - **0:40** The compass glows gold toward Millwhistle (40 s, low sky, with one thermal shown).
  - **1:20** You sell through the chute: PROFIT +25.
  - **1:40** Gus suggests a Rindleford run "for the brave": the first high-sky crossing.
  - **2:30** A scripted hawk telegraphs, and the DASH button pulses. Dodge or catch your falling crate; either way you learn it.
  - **3:30** You sell crusts at Rindleford, buy 1 cheese and glide it down to Saucerton.
  - **4:30** At 150 coins you buy **Satchel II** at Gus's stand. Your satchel visibly grows, and the next goal appears.
  - **About 5:00** The first Big Order bell rings, or a personal Starter Order for new joiners.
- **Long-term ladder (hours to weeks):**
  - **Satchel** (6 → 10 → 15 → 22 → 32 → 45 weight).
  - **Wings** (speed, and a smaller weight penalty).
  - **Puff** (stamina) and **Dash** cooldown.
  - **Roost**, visible to everyone on **Roost Row** (8 pigeonholes on the clock tower): Twig → Nest → Loft → Dovecote, with 6 decor slots (bottle-cap mirror, lost-sock hammock).
  - **Bird skins and trails** (Kit Shop).
  - **Mystery Parcel** jackpots.
  - **Boards:** Richest Courier, Most Wanted, Top Bounty Hunter.
  - **Jobs and dailies:** Postmaster's Jobs (Kit Milestones) and Daily challenges ("Deliver cheese while a goose chases you").
- **Kit usage:**
  - Currency (coins, saved, earned per sale).
  - Shop (skins and trails, plus upgrades as a shop kind).
  - Events (Big Order, and later Migration and Tailwind Hour).
  - Milestones, Daily, Boards and Podium (Big Order).
  - Tags (WANTED, Fledgling, Bandit mask).
  - Announce ("Ana sold 12 cheese for 640!").
  - HudLayout, Tooltip, Invites.
  - Robux comes later, with the owner's go-ahead.
  - No Rounds, no Lives.
- **New systems (the core only):** Market (piles, bubbles, prices), Cargo (satchel, weight, loose crates), Hawks, Bandit/Bounty rules, NPC traders, Homing.
- **World and budget:**
  - **Size.** About 3,200 x 3,200 studs, with towns 900-1,600 studs apart (40-90 s at a loaded cruise of 30-42 studs/s).
  - **Ground.** About 300 big Parts (a sea plane, field patches, wedge hills and the mountain). We avoid Terrain because our render pipeline skips it.
  - **Part counts.** Towns at most 550 each (2,750 total). Scarecrow and Crag about 350. Roost Row about 800 (8 x 100). Scenery and perches about 1,000. That's about 5,200 in total.
  - **Effects without parts.** Thermals, ribbons and the Cloud Line are Beams and particles.
  - **Streaming.** StreamingEnabled is on, and each town has a 10-part landmark impostor (windmill, lighthouse, cheese mountain, kiln, clock tower) marked Persistent, so every destination is always visible.
- **Look and tone:** a sunny, chunky storybook with a warm palette, one colour per town, and Neon want bubbles. The struggle is played for laughs: crates stamped "DEFINITELY NOT BREAD", Gus's grumpy memos, geese honking, and "MY TEACUPS!" with a feather poof when you're hit.
- **M1 (core, Gate C):** 5 towns plus the Pocket, 7 goods, dynamic prices, hawks, the Bandit/Bounty rules, NPC Postbirds and Pelicans, the Big Order, Satchel/Wings/Puff/Roost levels, Homing, onboarding, and mobile controls (004 flight: stick, FLAP, DASH, HOME).
- **M2 (growth):**
  - **Weather:** black-and-white storm cells (gusts, a shortcut with risk).
  - **Pigeon Parliament** votes and **Wanted Posters** cards.
  - **A Flock:** hire 1-3 NPC pigeons that carry extra satchels and fly in a V behind you, which shows progression at a glance.
  - **3 Post Guilds** with a weekly guild board.
  - **New towns** across the sea, and free decor placement in the roost.
  - **Spice:** "Who nicked it?" bandit disguise, and a night owl.
- **Cut from M1:** guilds, storms, votes, cards, the flock, extra towns, day/night, player-to-player trading, player shops, warehouses, more than one hazard, hawk breeds, Robux products.
- **Why it's popular:** a pigeon hauling a comically big stack past a diving hawk is a thumbnail kids get in a second. Trading plus robbery creates "I got robbed!" stories, and the Big Order brings everyone together.
- **Why it's addictive:** every trip ends in a counted payout, and the next upgrade is always close. Mystery Parcels, Rush Letters and nest raids are variable rewards. One more run, because the bubble at Saucerton is huge right now.
- **Sailing ships instead (honest take):** ships are the proven fantasy of this genre, but they make the commute flat and slow, need a crew to be fun, and cost far more parts. The pigeon gives us altitude choices, a dodge skill, the owner's own idea, and flight code and meshes we already own. Pick ships only if the owner misses sailing itself.
- **Names (web-checked 2026-12-24, no Roblox title found):** **Coo & Carry** (pick; store title "Coo & Carry: Pigeon Trading"), **Flap Freight**, **Crumb Traders**.
- **Roblox description:** You're a pigeon with a satchel and big dreams. Buy crusts, cheese, fish and teacups cheap in one rooftop town, then fly them to the town that wants them most and watch the coins pour out. Big piles mean cheap; big bubbles mean they pay! Ride tailwinds and thermals above the Cloud Line for speed, but watch for diving hawks and masked bandit pigeons. Dodge, catch your falling crates, or bonk a WANTED bandit for the bounty. Join server-wide Big Orders, open Mystery Parcels, upgrade your satchel and wings, and turn your one-twig nest into the fanciest dovecote on Roost Row. Pigeon life is hard. Get paid for it.

## Producer review
- **Drops challenged:** Tournament bracket and murder mystery: ACCEPTED, since a persistent world has no rounds and the owner's direction outranks the roll. The memo vote, cards and black-and-white storms are good M2 spice.
- **Corrections (binding for pre-production):**
  1. **M1 is still too big. The bandit, bounty and fence systems move to the start of M2.** M1 proves the thing the genre lives on: trading and flying are fun by themselves, with hawks as the danger.
     The PvP rules above stay as the design. M1 keeps the Giant Scarecrow as the central landmark, without its pocket market, so Shiny Buttons also wait and M1 has 6 goods.
  2. **HOME works only with an empty satchel.** With cargo it would be a free, faster delivery to Crumbsby.
  3. **The low sky must pay less, not nothing.** Low routes earn a steady small profit and high routes clearly more; the economy bot measures both before Gate C.
  4. **One trade must be under 2 minutes** door to door on a starter bird, measured on a real server.
  5. **Tap targets:** buying and selling happen only when perched in a town, so the flight buttons and trade buttons never share the screen.
- **Verdict:** approved for rating.
