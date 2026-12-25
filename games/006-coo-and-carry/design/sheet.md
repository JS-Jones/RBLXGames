# Game sheet: Coo & Carry (1 page; most agents read only this; detail and numbers in gdd.md)

- **Hook (1 line):** you're a pigeon postie: carry letters from person to person (they read them out, react and
  reply) while hauling a wobbling crate tower of cheap goods to the town that pays, past hawks and sneaky pigeons.
- **Core loop (45-70 s trip):** perch at a Post Board, TAKE a letter (red target) → FILL the satchel where the pile is
  big (gold target = best buyer; "ON THE WAY +" when both line up) → fly low (safe) or high (x1.60 with x2.0 ribbons on 75 % of the route, hawks,
  snatchers), then **hold DASH to DIVE** down to town fast (release = swoop) → touch the recipient's sill: DELIVERED + reading + reaction + reply → perch on the Post Chute: crates
  pay one by one → next trip already has a reason (the reply).
- **Round (from the kit):** no Kit Rounds or Lives (persistent world, owner's call). The beat is the **Big Order**
  every 8 min (3:00, live tally, podium, winner); a **Market Flash** every 90-120 s.
- **Twist as a rule:** **Parcel Letters + speed by fill.** 1/3 of letters ask for goods (x1.5 the best price at the
  window), and a fuller satchel flies slower (x0.65 full) while tips need par time. Every trip weighs: the letter's
  window vs the best buyer, and a full tower vs the tip.
- **Bonus:** story arcs (9: wave 1 The Whistle, The Crust Feud, Pen Pals, Who Nicked the Big Wheel?, The Tea Party; wave 2 after them: Haunted Lighthouse, Sheep Who Wanted to Fly, Vote for Mayor Brie!, Birthday Surprise),
  with a Second Copy (no postage) when a story letter is lost ([4B], with letter stealing).
- **Threats:** hawks anywhere in the high sky outside Safe Roofs (1 dive per 18 s of high-sky time x load; Cloud Line y 180; white ring 1.5 s, DASH in the last 0.6 s = DODGE! +5; a hit pops the
  top crate), the Snatch (other players; crates only in M1), washing lines, the sea (SPLOOSH: top crate sinks). Coins and
  upgrades are never lost. **Targets:** 0.8-1.0 dives per high-sky trip at Satchel IV; crate lost on 15-40 % of those
  trips; low-sky earnings 70-80 % of high (hawks + snatches counted); solo Big Order filled 60-80 %.
- **Scoring (Coins):** chute sales (pile/bubble prices), postage (2 + dist/80) x Post Rank, tip 60 % within par,
  parcels 1.5 x best price, arc tips x2 + finale 100 x Rank, Market Flash x2 (first 20 weight), Big Order 2 x base
  (+50 % first delivery, podium +25/15/10 %, filled +20 %), DODGE! +5.
- **PvP / social:** shared living prices; **the Snatch** (high sky outside Safe Roofs; [4B] Big Order approach lane,
  letters): a 0.4 s lunge with a white glint; the target's DASH counters even on cooldown (window 0.42 s) (snatcher Dizzy 2 s and pops ITS top crate); Ruffled 45 s;
  5-min pair cooldown; Fledglings protected; shifty-eye warning at 40 studs. Big Order race tally. Visible towers and roosts.
- **Kit settings:** Currency `Coins` (start 30); Shop kinds satchel / wings / roost at every Post Office counter + Roost Row:
  Satchel 6/10/15/22/32/45 weight (300 / 1K / 2.8K / 7.5K / 20K; tube 2 at III, 3 at V), Wings x1.00-1.32
  (1.2K / 4K / 11K / 28K), Roost Twig / Nest 800 / Loft 3.5K / Dovecote 12K. Tags, Feed, Announce, Tooltip, HudLayout,
  Podium, Events. No collectibles in M1. [4B] skins, trails, Boards (Richest, Most Letters, Best Catches), Milestones,
  Daily, Robux (ids 0: VIP 149, Golden Tube 199, Plumage 249, coin packs, Tea Party Bell 99).
- **Pacing (economy.py):** Satchel II ~4.6 min, III ~12, IV ~29, V ~63, VI ~138. Each tier +15-59 % coins/min.
  Letters-first player 90 % of a trader over 90 min; mixed play 124 % (the intended best). Low sky = 76 % of high (sim). Measured before the Dive: low 125-144 % of high, so the Dive (tuned in Config) is the fix; test 100 re-measures.
- **M1 (core) vs 4B / M2:** M1 = 5 towns, 5 goods, prices + Flash, mail (12 recipients, 5 arcs, templates, parcels,
  replies), flight + tower + stamina (120 base), washing lines, hawks, crate Snatch, 3 NPC Postbirds (trade only), Big
  Order, Roost Row (Loft and Dovecote bonuses), HOME, basket intro. 4B = letter stealing + Second Copy, approach-lane
  Snatch, personal price impact, smoke and thermals, Home Letter, weathervane, audio, cosmetics, Boards, Milestones, Daily, Robux, Sorting Desk AFK, crumb trails, +7 arcs.
  M2 = Pigeongrams between players, bandits/bounties, storms, votes, album.
- **Look:** sunny toy-box: town colour masses (Toast, Lavender, SeaTeal, Rose, Cheese), Cream walls, Ink outlines;
  red = your letter, gold = money, white flash = danger. Landmark: the Giant Scarecrow (0,0,0). Models: 004 pigeon
  mesh + cap/satchel/leg tube, hawk mesh, crate tower, 12 toy-figure recipients (style.md).
- **Onboarding:** 0:00 Gus's basket opens on Windy Hill, a letter clicks into your tube → 0:05 3 rings to Crumbsby →
  0:20 Granny Pip reads "I have learned to WHISTLE!" ... "He has not." (deadpan hold) +coins, reply for Barnaby →
  0:35 FILL 6 Crusts, both targets point to Millwhistle → ~1:00 a hawk bonks an NPC Postbird overhead.
- **Map (x, z):** Crumbsby (0, 850), Roost Row (320, 1050), Windy Hill (-100, 1350), Millwhistle (-1000, 250),
  Gullhaven (1000, 250), Saucerton (600, -850), Rindleford (-650, -800, plateau y 230), Hawk Crag (400, -300).
  Bounds ±1,450. Safe Roofs 220 (Rindleford 300). Adjacent routes 1,107-1,251 studs, far 1,773-2,000. Flight MaxH 55.
