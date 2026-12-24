# Pitch: Pigeon Post Panic! (try 1)

## Source
- **Roll:** Goal "Make it home" / Setting "A giant's pocket" / Genre "Murder mystery" / Art "Pure black and white" /
  Twist "Players vote on a new rule every round" / Bonus "A collectible card for every enemy" / Mode "Tournament bracket"
- **Queued idea (the core):** "I want you to create a new game all about being A carrier pigeon and the struggles with that. Use your best decision, run it though the idea generator and let me know"
- **Inspiration used:** game 004. We reuse the owner-approved pigeon mesh (`MeshIds.Pigeon` / `PigeonPlain`, nodes
  Body/Head/WingL/WingR/Tail) and the pure `Shared/Flight.luau` (flap, glide, dash, `Mods`). The parcel weight
  becomes a new `Mods` input (lower climb, more sink, wider turns). Nothing else from 004: no turret, no field crossing.
- **Trends checked (Roblox Replay 2026):** stealing and banking loops (Steal a Brainrot, Steal An Egg, Escape Tsunami)
  and Murder Mystery 2 are in the top charts. We searched for "Pigeon Post Panic" and found no Roblox game or other game with that name.

## Candidates
**A. Pigeon Post Panic! (stack, drop, make it home).** Rival carrier pigeons share one ink-drawn town during a 4-minute shift.
Load a wobbling tower of red parcels from the loft in a Giant Postman's shirt pocket, aim-drop them into mailboxes,
then fly home to bank the trip's tips before a hawk, a slipper or a rival knocks your stack apart.
- Uses: make it home (bank at the pocket, Home Time finale), giant's pocket (the loft), black and white (the world; colour only on what matters),
  vote (the Postmaster's Memo), cards (a stamp album with one stamp per menace), murder mystery (as one memo rule, "Mail Thief Day", M2).
  Drops: tournament bracket (it benches the losers and needs 8 players; each shift already has a winner and a podium).
- Loop: load, fly, drop, dodge, choose "one more address or go home", bank. **Risk:** the stack has to feel physical and funny, not just like a number.

**B. Who Stole the Mail? (social deduction).** A noir black-and-white post town. Every pigeon delivers letters, but one is
secretly the Hawk in disguise and bonks couriers when nobody is watching. Each delivered letter reveals a clue. Then the vote: who's the Hawk?
- Uses: murder mystery, black and white, vote, cards (suspect cards). Drops: giant's pocket, bracket, make it home (none of them fit a deduction round).
- Loop: deliver, watch, accuse. **Risk:** it's dead on an empty server, needs 6+ players, flight becomes a side activity, it plays like an MM2 reskin, and the owner's "struggles" fade into the background.

**C. Homing Run (solo/co-op journey).** A giant farmer pulls you out of his pocket miles from home. Fly a letter home across
chained countryside stretches (storm, hawk woods, bread fair, the city). The letter's condition sets your pay. Daily runs go into a bracket.
- Uses: make it home, giant's pocket, bracket (daily seeds), cards. Drops: murder mystery and the vote (a run has no rounds to vote on).
- Loop: fly forward and dodge. **Risk:** it's an endless runner with a long fetch, building the world is costly, "getting lost" isn't fun, and the
  only thing players do together is watch each other.

## The pick: Pigeon Post Panic!
- **Name options:** 1) **Pigeon Post Panic!** (the pick: "pigeon" is the search word, and the web turned up no game with this name),
  2) **Stack Post!**, 3) **Coo-rier Rush**. "Pigeon Post" alone is taken many times over (on itch.io), so we avoid it.
- **Hook:** "You're a carrier pigeon with a giant tower of parcels. Drop them down chimneys, dodge the hawk and the angry grannies, and get home before you lose it all."
- **Core loop (30 s):** Hover in the pocket loft. Parcels slide onto your string one by one, up to your bag size (M1: 5), and you pick how many.
  Each parcel hangs under the one above it: more parcels means slower climbs, a wider swing, and a stack that snags on clotheslines and antennas
  (snag = the bottom parcel pops off). The town's 12 addresses glow with tall red stamp beacons. Over a target you press **DROP**: the bottom parcel
  falls along a real arc. Chimney or mailbox = **BULLSEYE x2**. Doorstep = OK. Street = MISS, and the customer leans out and throws a slipper at you.
  Tips go into your unbanked bag and multiply with every delivery in the trip (x1, 1.2, 1.5, 2, 3). Then the greed call: one more address, or fly
  home through the pocket to **BANK**? It's fun with no meta because every few seconds you aim a drop, thread a gap with a swinging tower, dodge something, or weigh up the bank.
- **The struggles are mechanics (each one makes a clip):**
  - Hawk: its shadow and a screech warn you 1.5 s before it dives at the biggest haul. Dash = NEAR MISS (+tips, its stamp). Hit = the stack bursts over the rooftops and half your unbanked tips spill as coins. Anyone can grab them.
  - Bread grannies: a gold crumb cloud *pulls* you in. Eat it and you get +1 Chonk (+1 bag size, +10% tips) but you're heavier and the hawk likes you more.
  - Slipper customers: the punishment for a missed drop, and it's funny.
  - Rival pigeons: dash into someone's stack and their bottom parcel pops loose. Catch it, deliver it, keep the tip. "MAIL THEFT!"
- **Make it home:** the last 20 s of a shift are **HOME TIME**. Deliveries pay x2, but only pigeons inside the pocket at the whistle bank their bag
  and the Shift Bonus. Everyone races back past a doubled hawk.
- **The twist as a rule, the Postmaster's Memo:** in the 15 s between shifts, everyone taps one of 3 rule cards (solo: you pick). M1 has 3 rules:
  Windy Day (gusts swing stacks), Hawk Migration (2 hawks, x1.5 tips), Bread Festival (grannies everywhere). M2 adds Fog (beacons only show up close),
  Fragile Day (every parcel is glass, x3), Fridge Day (co-op: one giant parcel that 2+ pigeons lift together and everyone gets paid), Thunderstorm
  (lightning hits the tallest stack) and Mail Thief Day (murder-mystery spice, 4+ players: one secret thief gets double for steals, bump them to unmask them).
  Each rule changes the route, how big a stack you dare, and when you go home.
- **Black and white:** the town is paper-white and ink-black (high-contrast lighting, black trim, hatch decals). Only parcels (red), bread (gold),
  beacons, coins and **your skin** are in colour. Danger and targets read at a glance, and a coloured skin is a status symbol everyone can see.
- **Dropped:** the tournament bracket (reason above). The murder mystery stays only as one optional memo rule, not the genre.
- **First 60 s:** 0 s: you spawn in the Giant Postman's pocket (he looks down, "MORNING SHIFT!"). Your first time, the memo is Normal Day. 5 s: 3 parcels clip on
  and an arrow points to the nearest beacon. 15 s: the first drop over an easy low roof, the DROP button pulses, BULLSEYE, "+25 (unbanked)".
  25 s: the park, where a granny's crumbs tug at you. 35 s: the first hawk shadow, a big warning and a slow-mo near miss on a dash. 50 s: back in the pocket,
  "BANKED 140, CHAIN x1.5", a coin shower, the bag reloads. By the end of the first minute you've done a whole trip and know the greed call.
- **PvP / social:** competitive free-for-all in a shared town (bump-steals, grabbing spilled coins and parcels, the Home Time rush, a podium for "Pigeon
  of the Shift"), and co-op Fridge Day. Couriers racing for tips is the comedy of the fantasy. Solo works: the hawk, grannies and customers are the
  opposition, and you play against your best shift and the top 10.
- **Phone:** stick plus 3 buttons (FLAP hold / DASH / DROP). Glide is the default and the camera trails high so you can see the stack and the target.
- **Kit usage:** Rounds (240 s shift + 15 s memo + results). Lives off (losing your haul is the real danger). Score = banked tips. Currency = Tips.
  Shop: colour skins, trails, hats (the 004 helmet), plus upgrades for bag size, wing power and dash recharge. Collection = the Stamp Album (one stamp per menace:
  Hawk, Granny, Slipper Customer, Clothesline, Storm Cloud, Giant Postman, Rival, Gold Hawk, with gold variants for near misses and perfects). Podium,
  Milestones (Goals), Prestige = Promotions (Trainee to Postmaster General, an overhead tag), Boards, Daily. No new long-term systems.
- **M1 (core playtest):** one town (about 600x600 studs, around 2,500 parts), the pocket loft, Flight with weight Mods, the stack (visuals, snags, bag 5),
  3 parcel types (letter, box, fragile), the aim-drop and its 3 grades, 12 addresses, 1 hawk, 2 grannies, slippers, bump-steal, the chain bank, Home Time, the Kit round and results,
  Tips, and the 3-rule memo vote. **M2:** shop and upgrades, Stamp Album, Promotions and boards, 5 more rules, Express parcels, a rival NPC pigeon for
  servers with fewer than 3 players, lobby, audio, store art.
- **Why popular:** a thumbnail of a chonky pigeon under a towering red parcel stack in a black-and-white town reads in 2 s. Stealing, banking and grannies are trend-shaped and clip well.
- **Why addictive:** every trip is a greed gamble with a visible multiplier. The memo makes every shift different. Upgrades and coloured skins show progress, and you can always do "one more shift".
- **Roblox description:** "Be a carrier pigeon on the worst job in town! Load a wobbly tower of parcels from the Giant Postman's pocket and drop
  them down chimneys and into mailboxes for big tips. Miss and the customer throws a slipper! Dodge the diving hawk, try (and fail) to resist the
  bread grannies, and knock parcels off rival pigeons to steal their deliveries. Every delivery grows your chain, but tips only count when you
  make it home, so do you risk one more address? Before every shift, vote on the Postmaster's Memo: Windy Day, Hawk Migration, Bread Festival
  and more. Spend tips on bigger bags, stronger wings and colourful skins in a black-and-white town, collect a stamp for every menace, and get
  promoted to Postmaster General. Play solo or with friends, on phone or PC."

## Producer review
- **Drops challenged:** Tournament bracket: drop ACCEPTED (benching players kills a drop-in game, and it can't run solo). Murder mystery:
  drop as the genre ACCEPTED (candidate B is weak alone and buries the owner's fantasy); "Mail Thief Day" keeps the spice, in M2.
  Everything else is used, and the black-and-white world with red parcels makes the game stand out, so it stays.
- **Must be answered in pre-production:** (1) Aiming on a phone: a landing marker on the ground that shows where the bottom parcel will
  fall. (2) Dash does three jobs (dodge, steal, speed): keep it one button, but aim-assist the steal. (3) The stack is the product: it gets
  prototyped first in M1, with a cap on visible parcels. (4) New players need protection from steals on their first shift.
- **Scope guard:** M1 is the town, the stack, the drop, one hawk, grannies, slippers, stealing and banking. If that isn't fun in 30 s, simplify it before adding M2.
- **Verdict:** approved for rating. It's the owner's fantasy, it isn't a fetch quest, and it's clearly different from game 004.
