# Game sheet: Mega Ball Drop (1 page; most agents read only this. Details: design/gdd.md)

- **Hook (1 line):** Carry a GIANT ball up a giant machine, pour it in, and time the Gold Ring for the ×1,000 Jackpot Bin.
- **Core loop (15-25 s):** walk into the Ball Pile (auto pick-up, both arms overhead) → climb the plain stairs to a
  deck (Low y40 / Mid y75 / Top y115) → the Drop Rail carries you side to side (14 studs/s) → **hold DROP** to pour
  8 balls/s → the fall: camera on your swarm, every peg pays, bins multiply → you ride the Slide down (5 s) → total slam
  → upgrade → repeat. **Each deck drops straight into the board at its own height** (fewer rows below = less value).
- **Round (from the kit):** none for play. Kit `Rounds` only runs **Golden Hour**: 240 s countdown → 60 s event → 5 s
  summary. No lives, no losing (owner note).
- **Twist as a rule:** the Gold Ring (shared, new lane every 60 s) turns the **first** ball through it gold (×3, 1 per
  drop). Only a gold ball can land in the drifting **Jackpot Bin** (BallValue × 1,000 × deck). A gold ball in the cup
  rolls the deck's open chance (Low 0.22 / Mid 0.45 / Top 0.80; Golden Hour ×1.5; tutorial 1.0); fail = kicked out, "SO CLOSE!", lands ×3. Pour now, or ride the
  rail and wait for "LINED UP!" (cup under the ring). Target: 1 jackpot per 15-25 timed trips.
- **Bonus:** the co-op **Hype Meter** (every drop fills it) → **FEVER** 30 s, ×2 Tickets for all. **Golden Hour** every
  5 min: ring 2× wide, cup half speed.
- **Threats:** none by design. QA targets: trip 14-18 s (Low) / 22-28 s (Top); 1st upgrade trip 1, 10th ≤ 4 min, 20th
  5-8 min; Top deck 20-30 min; first Supersize 35-50 min; untimed jackpots ≤ 1/150.
- **Scoring:** per ball `(BallValue + pegHits × PegValue) × bin × BinPower × deck × gold × Supersize × FEVER × friends`.
  Bins 0.5/1/2/3/6/**25**/6/3/2/1/0.5. Deck ×1/×2/×4. Credited at the slam.
- **Training:** climbing while carrying gives Strength XP (balls carried = Strength, max 40) and Speed XP (WalkSpeed
  16 → 40; Speed 5 / 12 unlock Mid / Top). XP need 40 × L^1.25. M1 shows it: XP pops, level-up popup, the stack grows, speed rises. M2: Lift Bench / Treadmill, 5 s hold → PUMPED ×2 XP for 2 trips.
- **Upgrades:** Ball Value 75×2.0^(L-1), Peg Bonus 200×2.1^(L-1), Bin Power (+20%/lvl) 500×2.2^(L-1), Gold Ring (M2) 2K×3^(L-1).
- **Prestige: Supersize** 2.5M × 4^S: resets Tickets, upgrades, Strength, Speed; +50% Tickets and XP per level; bigger ball, new colour tier.
- **PvP / social:** none. Co-op only: one shared machine, everyone's balls visible, shared Hype/FEVER, jackpot banners and
  ticket fountain everyone sees, friend bonus 10%/friend (cap 30%). No player collisions.
- **Kit settings:** currency **Tickets** (per drop); leaderstats Tickets + Best Drop; Biggest Drops top-10 wall; shop = ball
  skins (500-1M) and ball trails (1K-750K), no abilities; no Collection, Lives or Podium; Daily + Social + NextGoal (M2).
- **Caps:** 40 live balls per player, 120 per server (pours share slots), stuck ball nudged at 6 s, settled at 10-15 s.
- **M1 (core) vs M2 (rest):** M1 = machine, 3 decks, carry, climb, rail + DROP, ball physics, pegs, bins, Gold Ring +
  Jackpot, slide, the full fall feel (screen + sound), Tickets, 3 upgrades, visible climb training + deck locks,
  tutorial, saving. M2 = training stations + PUMPED, Gold Ring upgrade, Supersize, Hype/FEVER, Golden Hour, shop, board, Daily, Social, music, store page.
- **Look:** sunny sky blue, cabinet red, neon gold. A 120-stud arcade cabinet in a low-poly plaza; the blinking ×1,000
  cup and the gold ring read from spawn. Key models: the cabinet, Ball Pile, stairs + 3 decks, spiral slide, Booth, Lift
  Bench, Treadmill.
- **Onboarding:** spawn facing falling storms; arrow to the Pile; trip 1's ball is steered gold (pays 90, buy Ball
  Value 75); trips 2-3 wait (≤ 10 s, "WAIT… NOW!") for a reachable ring/cup window and steer the gold ball into the JACKPOT
  (~1,000); trip 4 guarantees it (no cap; the ring's normal move picks the cup's lane). Shared ring/cup never move early.
