# Game sheet: Mega Ball Drop, rev 8 (most agents read only this. Details: design/gdd.md)

- **Hook:** Carry a GIANT stack up a 10-floor ball tower, pour it through moving gem rings, and buy your way to the top.
- **Goal:** reach **Star Summit** (floor 10). Floors are **bought with Tickets**, in order, kept forever.
- **Core loop:** walk into the Ball Pile (auto pick-up, both arms overhead) → climb either staircase (no invisible
  walls, never a forced jump) → the Drop Rail carries you at 10 studs/s and **never stops** → hold DROP: **16 balls,
  1 per 0.2 s** (a 3.2 s, 32-stud sweep) → rings, pegs and floor elements → slam → slide down
  (+XP) or SKIP. **Skill:** the **HOME RING** (under your deck) counts as 4 rings and catches +2.5 studs wider; start the pour with the sweep band centred on its marker (aimed ≥ 1.3×). Sent down at the slam or 8 s after the pour.
- **Floors (cost / × / ring / new element):** (rev 10) Tippy Toes free ×1 Golden pegs · Treetops 3K ×2 Emerald · Rooftop Rush
  150K ×3 Ruby Bumpers · Cloud Hopper 1.5M ×5 Obsidian Spinners · Cloud Nine 15M ×8 Diamond Bounce Pads · Jet Stream
  300M ×12 Sapphire Gold Pegs · Thin Air 10B ×18 Amethyst Splitters · Edge of the Sky 250B ×27 Moonstone Portals ·
  Moonwalk 5T ×40 Stardust Comet Pegs · Star Summit 100T ×60 Rainbow Vortex. Deck Y 40, 71.5, 95, then +24 to 263.
- **Board:** every floor has peg density like the bottom board (rows every 8, pegs every 10); from floor 3 up, 25% of a
  shaft's slots are its new element (+15% earlier ones). Points × PegValue: peg 1, bumper 3, spinner 2, bounce pad 2,
  gold peg 5, splitter (+1 ball), portal 4, comet 3 (×1.5 once), vortex 10.
- **Environment:** sunny plaza and trees → rooftops → **clouds drift past at floors 4-5** → wind and jets (6) → **sky
  darkens from floor 7** → indigo and first stars (8) → **black starry space, moon, planets (9-10)**. Client-side by camera height.
- **Rings:** opaque neon Ø 9, distinct speeds 3.0, 4.2 … 13.8 studs/s; ×(1 + rings threaded); ≥ 1 = gold.
  Home ring counts 4. Jackpot: one roll per drop p = min(0.06, 0.005 × sum of rings in the drop) (rev 9); the cup DASHES to catch it; ×1,000.
- **Per ball:** `(BallValue + elementPoints × PegValue) × bin × BinPower × floor × (1 + rings) × w × Supersize × FEVER × friends`.
- **Training (no Jump):** Strength = balls L + floor(L²/40); Speed = WalkSpeed 16 + 1/lvl to 26, then +0.5/lvl, cap 56
  (dust, speed lines, FOV whoosh). XP 20 × L^1.15 from climbing, the slide and AFK Treadmills / Weight Benches.
- **Upgrades:** Ball Value 50×2^(L−1), Peg Bonus 200×2.1^(L−1), Bin Power 500×2.2^(L−1), Ring Reach 5K×3^(L−1); BUY MAX.
- **Abilities (Tickets, tooltips):** Ring Slow 5K (co-op) · Hype Spark 75K (co-op) · Lucky Cup 750K · Ball Burst 5M · Mega Split 50M.
- **Skins (visible to all, on dropped balls):** Classic Red, Sky Blue 500, Beach Ball 2K, Lime Glow 10K, Watermelon 25K,
  Lava 50K, Disco 250K, Galaxy 1M, Chrome 5M, Neon Prism 25M, Moon Rock 100M, Black Hole 1B. **Trails (working, on every
  dropped ball):** Sparkle 1K, Cloud Puff 10K, Comet 25K, Rainbow 150K, Lightning 750K, Starfall 5M, Rocket Flame 25M.
- **HUD:** right-edge **height map** (floors, locks + costs, YOU, other players' dots, TOP); **GOALS** board (daily quests,
  streak, milestones with rewards and CLAIM); **(i) tooltips** that stay until dismissed; next-goal line.
- **Co-op:** server events every 5 min (Golden Hour, Ball Rain, Ring Rush), Hype → FEVER ×2, jackpot fountains, unlock toasts.
- **Supersize:** 15B × 5^S (rev 10; leaderstat + overhead "S3" badge for everyone); resets Tickets, upgrades, Strength; keeps floors and Speed; ×(1 + 0.5S).
- **Targets (rev 10):** F2 1-2 min, F5 10-12 min, F7 30-40 min first run, first Supersize ~15 min (owner); the Top in 2.5-4 h; aimed ≥ 1.3× unaimed; gap ≤ 75 s.
- **Monetization (rev 10, honest):** packs 19/79/249/699 R$ (scale with avg drop), Server FEVER 49; passes ×2 Tickets 399,
  ×2 Balls 349, Speed Coil 99, Jump Coil 99, Flying Carpet 299, VIP 199, **All Floors 999** (unlocks all 10 floors) (**Auto-Pour removed**). **Starter Bundle** 79 R$,
  first 24 h after first join, once: max(100K, 100 × avg) + 30 min ×2 boost + Sunburst skin. **Daily Deal:** one pack
  +50% per UTC day (Bucket → Crate → Vault), real countdown. **Can't afford:** toast, 0.5 s, smallest covering pack;
  click only, never in a pour/fall, ≤ 1 per 60 s, 5 min per item after a decline, not in the first 2 min. Pass Stand,
  Ticket Booth, Starter kiosk, Carpet sign, VIP rope. Invite: 10 min + 10 drops; inviter min(max(25K, 10 × avg), 1M).
- **Milestones (rev 9 filler):** stat milestones every 3 levels, denser drop/ring steps, Best Drop ×10 steps; gap ≤ 75 s.
- **PvP:** none. No hazards, lives or losing.
