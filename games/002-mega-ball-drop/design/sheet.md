# Game sheet: Mega Ball Drop, rev 4 (full game; most agents read only this. Details: design/gdd.md)

- **Hook:** Carry a GIANT stack up a 10-floor ball machine, pour it through stacking gem rings, and hit the ×1,000 Jackpot.
- **Core loop (10-28 s):** walk into the Ball Pile (auto pick-up, both arms overhead) → climb either staircase or
  **Super Jump** pad-to-pad → the Drop Rail carries you (14 studs/s) → **hold DROP** (8 balls/s) → the fall threads
  moving rings, every peg pays, bins multiply → slam → ride the **slide** down (8-14 s, trains +0.75×Y Strength / +0.5×Y Speed XP) or **SKIP** to teleport (rev 5).
- **Floors (Y / × / Speed to unlock / ring):** Low 40 ×1 – Golden (rings hang mid-gap: 34, 58, then Y − 11) · Mid 71.5 ×2 6 Emerald · High 95 ×3 9 Ruby ·
  Extra High 119 ×5 12 Obsidian · Really High 143 ×8 17 Diamond · Crazy High 167 ×12 25 Sapphire · Sky High 191 ×18 35
  Amethyst · Over the Moon 215 ×27 44 Moonstone · In Space 239 ×40 54 Stardust · At the Top 263 ×60 65 Rainbow.
  Each floor drops straight in at its own height. First visit pays 500 × 4^(k−2), with a big unlock celebration.
- **Twist as a rule:** every ring moves continuously (4 + 0.6(k−1) studs/s). Each ring a ball threads: ×(1 + n).
  ≥ 1 ring = gold. One jackpot roll per drop, p = min(0.08, 0.02 × most rings threaded) (rev 6); win = the cup DASHES to catch that ball ("THE CUP IS COMING!"), ×1,000.
  Your drop line glows in a ring's colour when it's over that ring: pour now or wait to line up more rings.
- **Per ball:** `(BallValue + hits × PegValue) × bin × BinPower × floor × (1 + rings) × w × Supersize × FEVER × friends`.
  Bins 0.5/1/2/3/6/25/6/3/2/1/0.5, **shown on each bin × your Bin Power**.
- **Unlimited balls:** Strength L carries L + floor(L²/40); poured as M = min(N, 24) balls, each with a "×w" badge.
- **Training (unlimited levels, XP 20 × L^1.15):** Strength = balls; Speed = WalkSpeed 20 + 0.5/lvl (cap 50) + floor
  unlocks; **Jump** (from Speed 6) = 1 + floor(J/5) floors per Super Jump. Climbing trains Strength + Speed, jumping
  trains Jump. **AFK stations:** Treadmill / Weight Bench / Jumping Jacks, XP/s = max(2, highestFloorY / 40).
- **Upgrades:** Ball Value 50×2.0^(L−1), Peg Bonus 200×2.1^(L−1), Bin Power (+25%/lvl) 500×2.2^(L−1), Ring Reach
  (+0.4 studs) 5K×3^(L−1). BUY MAX.
- **Abilities (shop, equip one):** Ring Slow 5K (co-op, all rings and cup 40% speed for 20 s, cd 120) · Hype Spark 75K
  (co-op, +25% Hype, cd 180) · Lucky Cup 750K (jackpot ×2 for 3 drops, cd 150) · Ball Burst 5M (×2 balls next pick-up,
  cd 90) · Mega Split 50M (every peg hit doubles the ball's ×w, max ×64, cd 600). Coils/carpet are Robux passes.
- **Supersize:** 250M × 5^S (rev 5); resets Tickets, upgrades, Strength; keeps Speed, Jump, floors, shop; ×(1 + 0.5S) Tickets and XP.
- **Server events (rotate every 5 min, 60 s each):** Golden Hour (rings ×1.5 wide, jackpot ×2) → Ball Rain (×2 balls
  per pick-up) → Ring Rush (rings + cup 50% speed, ×1.25 wide). Countdown on HUD + marquee; co-op results banner.
- **Robux (fair, no paid randomness, no floor walls):** packs 19/79/249/699 R$ = max(2K/10K/50K/250K, 10/50/200/700 ×
  last-10 avg drop); Server FEVER 49. Passes: ×2 Tickets 399, ×2 Balls 349, Speed Coil 99 (×1.25 walk), Jump Coil 99
  (+1 Super Jump floor), Flying Carpet 299 (fly to any unlocked floor), Auto-Pour 149, VIP 199 (+10%, cosmetics).
  HUD STORE button + Pass Stand; ≤ 1 gentle upsell per session.
- **Invite:** HUD INVITE → PromptGameInvite; a first-time invitee who stays 3 min gives the inviter max(25K, 100 × avg)
  + permanent +5% Tickets (cap +25%); invitee gets 5K. Daily streak scales: max(fixed, 5…50 × avg drop).
- **Co-op meter:** Hype Meter (1 + M/6 per drop, target 12 × players) → FEVER 30 s ×2 Tickets. Golden Hour every
  5 min for 60 s: rings ×1.5 wide, jackpot ×2. Visible countdowns.
- **PvP:** none. No hazards, lives or losing. Everyone's balls visible; jackpot fountains and unlock toasts for all.
- **Hooks:** next-goal line always on the HUD, floor unlock banners, daily streak + 3 challenges, big-number tally that
  changes colour per suffix, level-ups every few trips, a MILESTONE bonus every 5th stat level (3 × last-10 avg drop), BUY MAX. Gap ≤ 75 s.
- **Targets:** walking climb at unlock ≤ 11 s; trips with slide Low 17-24 s … Top 33-42 s (SKIP: 9-12 … 23-28 s); 1st upgrade trip 1; Extra High 8-12 min;
  first Supersize 35-50 min; At the Top 2.5-4 h; jackpot 1 in 15-40 drops from your top floor; ≤ 120 balls/server.
- **Look:** sunny plaza → clouds → moon → space as the tower rises. Neon gem rings, a tower cabinet, two staircases,
  Jump Pads, a training yard, Booth, Supersize Pad.
- **Onboarding:** trip 1 steered through Golden into ×6 (60 Tickets, buy Ball Value 50); trips 1-2 a ≤ 10 s "WAIT… NOW!" gate over the Golden Ring; trip 2 a forced jackpot with the cup dash
  (≈ 12K, BUY MAX); trip 3 "pour when your line glows"; Speed 6 "JUMP UNLOCKED!".
