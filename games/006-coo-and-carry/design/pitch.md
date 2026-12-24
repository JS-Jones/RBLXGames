# Pitch: Coo & Carry (approved at Gate A; try 2 adds person-to-person mail and the Snatch)

## Source
- **Queued idea (the core):** "I want you to create a new game all about being A carrier pigeon and the struggles with that. Use your best decision, run it though the idea generator and let me know"
- **Owner direction:**
  - An original open-world trading game in the Tradelands style. It's a genre reference only; nothing is copied.
  - Gate A approved Coo & Carry.
  - Binding notes: "Be closely related to carrier pigeons that carried mail also from person to person" and "You can add stealing". Masks, WANTED, the fence and bounties stay in M2.
- **Inspiration:** game 004's pigeon meshes and `Shared/Flight.luau` (flap, glide, dash; load as a `Mods` input). Hawks and bots use `Flight.step`, and the Snatch reuses the dash.
- **Try 1 rating:** 6.5 (`idea-rating.md`). Try 2 makes mail the core, puts rater change 1 (the Snatch) into M1 because the owner asked for stealing, and folds in changes 2-5 and the exploit fixes.
- **Real pigeon post, used lightly** (checked on the web):
  - Messages were tied to the leg.
  - Homing pigeons only fly home to their own nest, so people carried them out first. In the 1870 siege, balloons took baskets of pigeons out of the city.
  - Tiny photographed letters went about 20 to a bird.
  - Many birds never made it back ("one in six" is Gus's joke).
  - An 1890s island "pigeongram" post flew one way only, printed its own stamps, and had a rival company within months.
  - The "under fire" stories weren't confirmed, so they live on only as hawk-country Urgent letters.
  - No real people are used.

| Roll | Use / drop |
|---|---|
| Make it home | **USE.** You start every life carried out of town in a basket, and you fly home like a real homing pigeon. HOME works only when you carry nothing. Roost Row is the base. |
| A giant's pocket | **USE.** The Giant Scarecrow is the central landmark. Its pocket fence opens with bandits in M2. |
| Murder mystery | **USE as a letter arc, not a genre.** "Who Nicked the Big Wheel?" is a 5-letter whodunnit told through deliveries. It costs no systems. |
| Pure black and white | **M2.** Inside a storm cell the screen turns black and white. |
| Vote on a rule | **M2.** Pigeon Parliament votes on the next Big Order's card. |
| A card per enemy | **M2.** Wanted Posters and mail stamps share one album. |
| Tournament bracket | **DROP.** A persistent world has no rounds, and a bracket benches the players who lose. |

## Candidates (one line each)
- **A. Coo & Carry (approved):** a pigeon courier who trades goods between 5 towns and carries letters between the people who live in them.
- **B. Pocket Giant Bazaar:** towns on a sleeping giant that reshuffle when he rolls over. It kills route mastery and is very hard to build.
- **C. Flock & Freight:** 2-4 pigeons carry guild crates together. It's dead with 1-3 players, so it becomes an M2 Big Order mode.

## The pick: Coo & Carry
- **The core 60 seconds in two sentences:** Grab a letter for a person and fill your satchel with whatever is piled high and cheap. Then fly to the town that wants your goods and the window of the person who gets your letter, while hawks and other pigeons try to knock things off you in the high sky.
- **Hook:** "You're a pigeon postie. Granny Pip reads your letter out at her window and sends a cheeky reply, while you haul a wobbling cheese tower past a hawk, and your mate just snatched your top crate."
- **The weighing (goods against letters):** goods earn by weight, and letters earn by speed. A full tower is slow, a light bird makes the Urgent tip, and a light bird is also the easy one to snatch from.
- **Goods (trade):** 5 towns and 5 goods.

  | Town | Makes | Wants |
  |---|---|---|
  | Crumbsby | Crusts | Seeds, Cheese |
  | Millwhistle | Seeds | Crusts, Fish |
  | Gullhaven | Fish | Seeds, Teacups |
  | Saucerton | Teacups (they shatter if they fall) | Fish, Cheese |
  | Rindleford (cheese mountain, above the Cloud Line) | Cheese | Crusts, Teacups |

  - **Reading the market:** a big pile means cheap, a big throbbing want bubble means it pays, and a gold compass ring points to the best buyer for your load.
  - **Selling:** a crate-by-crate payout down the town's Post Chute.
  - **Trading while perched:** buying and selling happen only while you're perched in a town.
  - **Market Flash:** every 90-120 s a town bell rings, for example "Gullhaven is OUT of seeds! x2.5 for 60 s". The target moves, so a solved route is never the whole game.
- **Mail (person to person; it's core in M1):**
  - **The Post Board.** Each town has a shared **Post Board** with 3 letters, so the first bird there takes the letter.
  - **The leg tube.** A letter clicks into the brass **leg tube** you can see on your bird. You have 1 slot, and Satchel III adds a second.
  - **Recipients.** About 16 named characters live at real spots: a window, a balcony, a moored boat, a field. Examples: Granny Pip at the clock tower, Captain Flounder on his boat, Farmer Oats in the turnip field.
  - **What a letter pays.** A letter weighs nothing. Postage (8-30 coins, by distance) is guaranteed, and a tip is paid for arriving within par time.
  - **Urgent letters.** Red-seal **Urgent** letters (x3 tip) have a par set for a lightly loaded bird and are often routed through hawk country.
- **Why mail isn't a fetch quest:**
  - **The delivery moment.** Perch on the sill and the shutters swing open. The recipient reads the punchline in a big speech bubble, reacts (jumps, stomps, faints, cheers), and the tip coins fly.
  - **Replies.** About half the letters get an instant **reply** that drops into your tube ("Take this to Bess!"), so the next trip has a reason before you've chosen your goods.
  - **Running stories.** About 12 arcs of 3-5 letters each, plus about 60 one-off letters:
    - feuds: the Crust Feud between two bakers
    - pen pals: a farmer and a lighthouse keeper
    - family: a grandson who "learned to whistle"
    - the Big Wheel whodunnit
  - **Finales.** An arc's finale pays a big tip and a whole-town cheer.
  - **Family-friendly.** There are no romance arcs (a studio rule), so the Producer's "romances" become friendships, feuds and families.
  - **Cheap content.** Letters are data rows (sender, recipient, text, reaction, reply id).
- **The Snatch (stealing, core in M1):**
  - **Where.** Only above the Cloud Line and outside the Safe Roof around each town.
  - **How.** Dash-bump another bird and it loses **1 thing**: the top crate of its tower, or its letter if it carries no crates. The thing falls glowing, and **either bird can catch it** within 4 s. The victim gets a 1 s head start, and teacups shatter.
  - **What it can't take.** Never coins, upgrades or anything stored at the roost.
  - **Who's protected.** **Fledglings** (until Satchel II and 10 min of play) can't snatch or be snatched. A bird carrying under 3 weight and no letter can't be snatched from.
  - **Immunity.** The victim is **Ruffled** (immune, with a feather poof) for 45 s, and the same pair is on a 5-min cooldown.
  - **The snatcher's reward.** The snatcher keeps a crate they catch and sells it normally (the fence comes in M2).
  - **During a Big Order** the Snatch also works in the bell town's approach lane, so even 2 players get a flashpoint.
- **Snatched letters (funny, and they never break a story):**
  - **The fall.** A knocked-out letter flutters down slowly like a paper plane, so it's easy to catch.
  - **If someone else delivers it.** The recipient reads it, then sniffs the snatcher: "...Why does this smell of a *different* pigeon?" The snatcher gets **postage only**, with no tip and no story progress.
  - **The story is safe.** The arc always belongs to the bird it was given to. If a story letter is lost or delivered by someone else, the sender rewrites it, and a **"SECOND COPY (be more CAREFUL)"** waits for you on the board 30 s later. The recipient then reads the crosser version aloud.
- **Flight is a string of choices:**
  - **High sky.** Above the visible Cloud Line there are tailwind ribbons (x1.6) and thermals, but also hawks and snatchers.
  - **Low sky.** Below it is safe from both, with a short dodge course: washing-line gaps, chimney smoke puffs that sap stamina, and crumb trails.
  - **Target trip.** 45-70 s.
  - **The crate tower.** Your load is a wobbling **crate tower** that sways in turns. Its height is your progression and your thumbnail, and every hit or snatch pops the top crate off.
  - **Speed.** Speed depends on how **full** the satchel is, not how big it is, so every Satchel tier earns more per minute on its own. **Wings** is the single flight ladder (speed, stamina and dash cooldown together).
- **Hawks:**
  - **The warning.** A shadow and a screech, then a red ring for 1.5 s. **DASH** in time for DODGE! +5.
  - **A hit.** You lose 1-3 crates, with the same falling, catching and head-start rules as the Snatch.
  - **What you keep.** A hit never costs coins, upgrades or letters.
- **Empty server / 1-3 players:**
  - **NPC Postbirds.** 3 NPC Postbirds really trade (so prices move), carry letters, get hit by hawks in plain view, and **can be snatched from**, so solo players still have targets. They snatch back only from non-Fledglings, at most once per 5 min.
  - **No crowd needed.** Market Flash and the Big Order run on the clock, and the letters and characters need no crowd.
- **Session shape and climax:**
  - **Rhythm.** A trip lasts 45-70 s, a story arc 4-6 trips, and a **Big Order** comes every 8 min.
  - **The Big Order.** "Saucerton's Tea Party needs 30 Fish in 3:00!". It has a live race tally on the bell board ("Ana 7, you 5"), +50% for the first delivery, a podium, the Snatch in the approach lane, and it pays only if you deliver.
  - **Ending a session.** Fly HOME to your roost.
- **First 60 seconds:**
  - **0:00** Postmaster Gus's cart stops on Windy Hill and the basket lid pops open. "Pigeons only fly HOME, so we carry you out. Home's that way. And take this." A letter clicks into your tube: *To Granny Pip, clock tower window.*
  - **0:05** You fly home through 3 rings and a washing-line gap.
  - **0:25** Pip reads it out at her sill: "Your grandson says he's learned to whistle." Beat. "...He has not." You get +10 and a reply for Barnaby in Millwhistle.
  - **0:35** The crust pile is huge and the compass glows gold. You buy 6 crusts.
  - **1:30** A double payout at Millwhistle: the chute sells your crusts and Barnaby reacts to the letter.
  - **By 4:30** you've bought Satchel II. The Fledgling badge comes off at 10 min, with a warning: "The high sky is open now. Guard your tower!"
- **Long-term ladder:**
  - **Satchel tiers** (6 → 10 → 15 → 22 → 32 → 45 weight; the second tube slot at III). A taller tower is something everyone sees.
  - **Wings** tiers.
  - **Roost tiers**, visible to all: Twig → Nest → Loft → Dovecote.
  - **Arcs completed.**
  - **Kit Shop** skins and trails, and Kit Milestones (Postmaster's Jobs) and Daily.
  - **Boards:** Richest Courier, Most Letters and Top Snatcher.
- **Exploit fixes:**
  - **Price impact** is capped per player per town per minute, and your own price impact sticks to you for 60 s.
  - **Letter destinations** are at least 600 studs from their board.
  - **Urgent letters:** at most 1 per player at a time.
  - **Big Order** pays only for delivered crates.
  - **HOME** needs an empty satchel and an empty tube.
  - **No snatch farming.** Snatch pairs have a 5-min cooldown, only caught crates count, and there's no bounty in M1.
  - **Cut:** Mystery Parcels and the nest.
- **World:**
  - **Size.** About 2,800 x 2,800 studs, with towns 800-1,400 studs apart.
  - **Part counts.** Towns at most 550 each (2,750). Recipients about 200. Scarecrow and Crag about 250. Roost Row about 600. Ground (big Parts, no Terrain) about 300. Scenery, perches and low-sky hazards about 1,000. That's about 5,100 in total.
  - **Streaming.** StreamingEnabled is on, with Persistent 10-part town impostors.

## M1 (Gate C core)
- **Towns and goods:** 5 towns, 5 goods, piles and bubbles, living prices, Market Flash, the gold compass and the chute payout.
- **Mail:** Post Boards, the leg tube, about 16 recipients, delivery moments, replies, about 12 arcs and 60 one-offs, Urgent letters and the Second Copy rule.
- **Flight and danger:** 004 flight with the fill-based load and the crate tower, Wings, hawks, the low-sky dodge course, loose-item catching and **the Snatch**.
- **Events and home:** the Big Order with its race tally, Roost Row tiers, HOME and the basket intro.
- **Bots, kit and controls:**
  - 3 NPC Postbirds.
  - Kit pieces: Currency, Shop, Milestones, Daily, Boards, Tags (Fledgling, Ruffled), Announce, HudLayout and Tooltip.
  - Mobile controls: stick, FLAP, DASH and HOME in flight; trade buttons only while perched.

## What goes out of M1 to pay for mail and the Snatch
- **For mail:**
  - Mystery Parcels: letters are the surprise now.
  - Rush Letter balloons: replaced by Urgent letters.
  - The hawk nest pile and raids.
  - The Pelican haulers.
  - Roost decor slots.
  - The separate Puff and Dash ladders: merged into Wings.
  - The BEST crate sticker.
  - 1 of the 4 NPC Postbirds.
  - Shiny Buttons and the fence market.
- **For the Snatch:**
  - The rooftop cat: it needed its own AI, and the Snatch reuses the hawk's loose-item code plus 004's dash.
  - 4 of the 20 recipients.
  - The "Snatch is optional" config branch.

## M2 (growth, in order)
1. **Pigeongrams between players.** You build a note at your roost from about 40 preset phrases, plus 1 of 12 stamps, plus an optional crate or coin gift. There's no free text, so nothing needs chat filtering. It's posted as a gold letter with double postage. Any player can carry it, or an NPC Postbird takes it after 60 s. Pigeongrams to offline friends land in their roost inbox (DataStore), and solo players get NPC fan mail.
2. **Bandit careers:** masks, WANTED, the Scarecrow's Pocket fence and guard geese. The bounty is paid out of the bandit's own escrow and capped at the value of the crates lost.
3. **Black-and-white storm cells.**
4. **Pigeon Parliament** votes.
5. **One album** with a stamp per finished arc, plus Wanted Posters for each enemy.
6. **A hired NPC Flock** in a V.
7. **Rival pigeongram agencies** (guilds), plus a "carry it together" Big Order.
8. **New towns, more arcs,** the rooftop cat, roost decor and a night owl.

## Cut list (not in this game's plan)
- Free-text mail.
- Player-to-player item trading.
- Player shops and warehouses.
- Day/night in M1.
- Rounds and brackets.
- Romance letters.
- Robux products until the owner gives the go-ahead.

## Names and store
- **Name:** Coo & Carry.
- **Store title:** "Coo & Carry: Pigeon Delivery Simulator". "Delivery" and "Simulator" are words this audience searches for, and "Trading" pulls in pet-trading searches.
- **Alternates (web-checked):** Flap Freight, Crumb Traders.
- **Roblox description:** You're a pigeon with a satchel, a brass leg tube and a whole town full of people who need their mail! Pick up letters from the townsfolk and fly them to the right window, balcony or boat. Watch them read it out, gasp, stomp or cheer, and carry their cheeky reply back. Solve the mystery of who nicked the Big Wheel, one letter at a time. Fill your satchel with cheap crusts, cheese, fish and teacups and sell them where they're wanted. Big piles mean cheap; big bubbles mean they pay! Ride tailwinds above the Cloud Line, but watch out for diving hawks and sneaky pigeons who'll snatch the top crate off your tower. Catch it before it lands! Race everyone in server-wide Big Orders, upgrade your satchel and wings, stack a ridiculous crate tower, and turn your one-twig nest into the fanciest dovecote on Roost Row. Real pigeons only fly home. You'll fly everywhere.

## Producer review
- **Drops challenged:** only the tournament bracket is dropped: ACCEPTED. The murder mystery came back as a letter arc, which is better than the genre would have been.
- **Corrections (binding for pre-production):**
  1. **Content comes in two waves.** M1 ships 5 story arcs, about 25 one-off letters and 12 recipients. The other arcs, letters and recipients are pure data and land in 4B.
  2. **Core first.** M1 build order: flight with the tower, then trading, then mail, then hawks and the Snatch, then the Big Order. Kit Daily, Boards, Milestones, skins and trails wait for 4B.
     M1 sells only Satchel, Wings and Roost.
  3. **Pigeongrams between players stay first in line for M2.** They're the most literal version of the owner's "person to person", so they can't be cut from the game.
  4. **Letter pacing:** the recipient's reading must never lock the player in place. You can fly off mid-sentence and still get paid.
  5. **The economy bot** proves the low sky pays, every Satchel tier earns more per minute, and a pure-letters player isn't left behind a pure trader.
- **Verdict:** approved for rating (the last rated try).
