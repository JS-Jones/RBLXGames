# Pitch: Pigeon Post Panic! (try 2)

## Source
- **Queued idea (the core):** "I want you to create a new game all about being A carrier pigeon and the struggles with that. Use your best decision, run it though the idea generator and let me know"
- **Inspiration used:** game 004's owner-approved pigeon mesh (`MeshIds.Pigeon` / `PigeonPlain`) and the pure `Shared/Flight.luau`
  (flap, glide, dash). The weight of the stack is a `Mods` input. No turret and no field crossing.
- **Try 1 rating:** 6.9 (`design/idea-rating.md`). Try 2 rebuilds the core around its notes 1 to 5 and the Producer's direction.

| Roll | Use / drop | Reason |
|---|---|---|
| Goal: Make it home | **USE, core** | Paint stays wet until you get home. At the whistle, rain washes away every wet house. |
| Setting: A giant's pocket | **USE** | Home is the warm-coloured loft in the shirt pocket of a Giant Postman. You can see it from anywhere, so nobody gets lost, and the Golden Parcel comes out of it. |
| Genre: Murder mystery | **DROP as genre**, keep as spice in M2 | A deduction round buries the flight fantasy and dies below 6 players. It lives on as the M2 memo rule "Mail Thief Day". |
| Art: Pure black and white | **USE, it's the mechanic** | The ink-and-cream town is the canvas, and deliveries paint it. Colour = progress, score and the thumbnail. |
| Twist: Vote on a rule every round | **USE (M2)** | The Postmaster's Memo goes on the results screen, so it adds no wait. It's spice on a core that already works, so it waits for M2. |
| Bonus: A card for every enemy | **USE (M2)** | A Stamp Album with one stamp per menace or customer (Kit Collection). |
| Mode: Tournament bracket | **DROP** | It benches the losers and can't run solo. Every shift already has a winner and a podium. |

## Candidates (one line each)
- **A. Pigeon Post Panic!:** rival carrier pigeons deliver live orders across an ink town, and every delivery paints the house in their colour. **Picked.**
- **B. Who Stole the Mail?:** a noir social deduction where one courier is the Hawk in disguise. Rated about 5: an MM2 reskin, dead on small servers.
- **C. Homing Run:** a solo journey home from a giant's pocket. Rated about 5: a long fetch with nothing to do together.
- **What changed from try 1:**
  - Paint is the reward and the score, and Golden Parcels are the jackpot.
  - Live orders with customers replace the 12 fixed addresses.
  - There's one greed number. The chain, bullseye, Home Time and Chonk multipliers are cut.
  - A hit becomes a scramble instead of a coin fine.
  - Loading has no menu, and there's a rival bot in M1.
  - M1 is smaller (see the cut list).

## The pick: Pigeon Post Panic!
- **Hook:** "You're a carrier pigeon in a black-and-white town. Every parcel you deliver splashes that house in YOUR colour. Get home before the rain washes it off!"
- **The 30 s loop:** you hover in the pocket chute and parcels clip on under you one per 0.4 s, up to your bag size (M1: 5; leave whenever you like).
  You see 4 live orders across 16 houses. Each beacon shows the customer's face and **the tip**, which grows with distance and danger (hawk
  park, windy rooftops). One order is always a **RUSH** with a 25 s timer and a double tip. Fly with a dangling, swinging tower. Drop on a yard and
  that house **splashes wet in your colour**, and the tip joins the **one big number over your stack** (your bag). Then the greed call: one more order,
  or fly home to the pocket, where your bag banks and every wet house **dries** in a splash wave. Each delivery is a route choice (which tip, which
  colour to steal), and you can see your risk growing on your stack and across the town.
- **The paint rule (the whole rule):** a delivered house takes the deliverer's colour. It's wet until you get home, then dry. Anyone can repaint
  any house by filling a new order there. Orders spawn 50% on grey houses, 40% on rivals' houses and 10% on yours (keeping your customer).
  Whoever owns the most dry houses at the whistle is **Pigeon of the Shift**. There's no street bonus: one rule.
- **Golden Parcel (the jackpot):** at 1:30 and 0:45 left, the Giant Postman pulls a Golden Parcel from his pocket with a siren and a beacon everyone can see.
  Its carrier glows gold and becomes the hawk's first target, and any dash knocks it loose. Delivering it paints **the whole street** dry in your colour.
  It's the comeback, the steal and the clip.
- **Struggles as mechanics:**
  - **Hawk:** its shadow and a screech warn you 1.5 s before it dives at the biggest bag. Dash out of the way for a NEAR MISS.
  - **Rivals:** dash into a stack and its bottom parcel pops loose.
  - **Angry customers:** a missed yard or a late rush gets a slipper lobbed back at you along a visible arc. It knocks off one parcel.
  - **The rain:** the finale.
  - **Hit = a scramble, not a fine:** your parcels tumble onto the rooftops for 8 s, glowing in your colour, and anyone can grab them. Your wet houses wash
    back to grey and their orders reopen at the same tip, so you can win them back if you're quick. A new player's first shift is safe from rival bumps.
- **Make it home (the last minute):** at 1:00 left, storm clouds roll in from one edge and the sky darkens. At 0:45 comes the second Golden Parcel.
  At the whistle the rain sweeps the town and every **wet** house washes back to grey, live, on everyone's screen. The whole server races home, greedy players get caught,
  and the town you see at the end is the scoreboard.
- **Phone aiming (the biggest risk), specified:**
  - A bright ring on the ground shows where the bottom parcel will land (the same ballistic arc runs on the client and the server).
  - Each yard is a big coloured disc with a 10-stud radius. Any landing on it delivers, and the centre (3 studs) is PERFECT: the garden paints too and the tip gets +25%, shown in the number.
  - In the last 6 studs the parcel homes toward the disc (about 14 studs effective). When the ring is on a disc, it turns green and the DROP button glows: one tap.
  - **The first drop can't miss:** the tutorial order is the post-box yard right below the pocket exit. The ring locks on and the parcel lands perfectly wherever you tap.
- **Art:** warm cream paper and bold black ink outlines, never mid-grey. Parcels are red, gold is the jackpot, the pocket loft is warm colour, and so are skins and paint. Store art is at least half colour:
  a pigeon diving with a red stack, and the town behind split grey and colour.
- **First 60 s:**
  - 0 s: you're in the pocket, and the Giant says "MORNING SHIFT!".
  - 3 s: 3 parcels clip on.
  - 8 s: the can't-miss post-box drop. SPLASH, your colour.
  - 15 s: the arrow points to the nearest order (Granny Gladys, tip 40).
  - 30 s: the hawk's first shadow, with a big warning, and a slow-mo near miss on a dash.
  - 45 s: back home. BANKED, and your 3 houses dry in a splash wave.
  - 60 s: the rival bot repaints one of them, and you want it back.
- **PvP / social:** a free-for-all in one shared town: territory repaints, Golden Parcel steals, scrambles and the rain race. It fits the fantasy:
  a cut-throat courier rivalry. When fewer than 3 people are playing, **Gerald**, a rival NPC courier (simple rooftop-line flight, no physics), takes orders and
  repaints, so solo always has a rival. Results: an aerial shot of the town and "You painted 23%".
- **Kit usage:**
  - Rounds: a 240 s shift, then results with the memo vote (M2).
  - Lives: off. The danger is the scramble and the rain.
  - Score: dry houses. Currency: banked tips.
  - Shop: paint colours and skins (your colour is your identity in town), trails, hats, plus upgrades for bag size, wing power and dash recharge.
  - Also: Collection (stamps), Podium, Milestones, Prestige as Promotions, Boards.
- **M1 (core playtest):**
  - the town (16 houses, about 2,000 parts) and the pocket loft
  - Flight with stack weight (up to 8 parcels visible)
  - the auto-load chute
  - 1 parcel type plus the Golden Parcel
  - live orders (4 open, 1 rush)
  - the landing ring and the drop
  - wet, dry and washed paint
  - the bag number and banking
  - 1 hawk and the scramble
  - dash-steal
  - slippers
  - the rain whistle
  - Gerald
  - the Kit round and results
- **Cut from try 1's M1:**
  - snags and clotheslines
  - 2 of the 3 parcel types
  - 3 drop grades (now 2)
  - the chain multiplier
  - the Home Time x2
  - Chonk
  - the "how many" picker
  - coin spill
  - both grannies (M2)
  - the memo vote (M2)
  - the 12 fixed addresses
- **M2:**
  - Bread grannies: the crumbs pull you in, and eating gives a 5 s turbo but costs time.
  - The memo with 6 rules (Windy, Hawk Migration, Bread Festival, Fog, Fragile Day, Mail Thief Day).
  - The Stamp Album.
  - A crown on the biggest bag.
  - Shop, upgrades, Promotions, lobby, audio, store art.
- **Why popular:** a half-grey, half-colour town with a red parcel tower reads in 2 s and stands out in the grid. "My colour is everywhere" is something you show your friends.
- **Why addictive:** a visible greed number, a contested jackpot twice a shift, a town that changes every trip, and a rain finale where it can all wash away.
- **Name:** **Pigeon Post Panic!** stays: the job and the struggle come first, and paint is the reward. The alternatives are "Paint the Town Pigeon" and "Air Mail Splash".
  The web turned up no Roblox game with any of the three names. The closest paint game is "Quick, Paint!", an arena game.
- **Roblox description:** "Be a carrier pigeon in a black-and-white town! Grab a wobbly tower of parcels from the Giant Postman's pocket and
  fly them to grumpy customers. Every delivery SPLASHES their house in your colour! Rush orders pay double, but be late and you'll get a
  slipper. Dodge the diving hawk and knock parcels off rival pigeons to steal their deliveries and repaint their houses. Chase the
  Golden Parcel to paint a whole street at once! But your paint stays wet until you make it home, and when the rain comes, wet paint washes
  away. Paint the most town to become Pigeon of the Shift. Spend tips on bigger bags, stronger wings and new colours. Solo or with
  friends, on phone or PC."

## Producer review
- **Drops challenged:** Tournament bracket and murder mystery as the genre: both ACCEPTED, for the same reasons as in try 1. The black-and-white style went from decoration to the main mechanic.
- **Corrections (binding for pre-production):**
  1. **One bread granny is in M1.** People with bread are part of the carrier pigeon joke, so the owner should meet one at Gate C. The rest of the grannies are M2.
  2. **Orders scale with players.** Four open orders starve a full server: open orders = players + 3 (at least 4), and the house count is set to match the server size.
  3. **A hit must not feel double-punishing.** You lose the parcels (scramble) and your wet paint. If the playtest feels harsh, keep the scramble and spare the paint.
  4. The landing ring and the swinging stack are prototyped first; everything else in M1 waits for them to feel good on a phone.
- **Verdict:** approved for rating.

## Producer decision after the rating (try 2: 7.8; both tries used; these rules override the pitch above)
1. **Only the rain washes paint.** A hawk or rival hit costs parcels (the 8 s scramble), never paint. The HUD shows "5 WET" next to the bag number.
2. **Drying protects.** A house you just dried can't get a rival order for 20 s. New orders go to grey houses first, then to the paint leader's houses,
   wet before dry. The paint leader wears a crown (M1).
3. **The Golden Parcel paints its street (3-4 houses) WET.** The carrier still has to make it home.
4. **Gerald plays by the same rules:** he can be stolen from, the hawk hunts him, and his paint is wet until he's home. Solo HUD: "YOU 7 : GERALD 5", plus a personal best.
5. **One winner:** most dry houses. Each dry house at the whistle also pays a tip bonus.
6. **One fixed map:** 24 houses, up to 8 players. Only the open orders scale (players + 3, at least 4). This replaces "the house count is set to match the server size" in the Producer review.
7. **A late rush order expires** with an angry shout and no slipper. Slippers are only for missed drops. The M1 granny is one crumb cloud with no AI.
These changes haven't been re-rated.
