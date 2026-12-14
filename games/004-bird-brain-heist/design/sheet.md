# Game sheet: Don't Shoot the Pigeons! (v3; 1 page; most agents read only this; detail in gdd.md)

- **Hook (1 line):** one friend is the turret, everyone else is a pigeon flying across a sunny military base;
  one shell = POOF; survive 10 rounds while both sides draft stacking cards.
- **Core loop (30 s):** draft 1 of 3 cards (10 s) → Reveal: see the turret's upgrade (3 s) → siren, gate drops (3 s)
  → DASH out of the Start nest, hop cover, dodge visible shells, poop the turret → dive into the Goal nest
  "CROSSED! +5xR" → recap "6 crossed, 2 poofed" (4 s) → back to Start. Turret: pick an upgrade, lead shots, pop shields.
- **Match (Kit round = 1 match):** Kit lobby 20 s (countdown 5, **min 2 players**) → 10 rounds of Draft 10 / Reveal 3 /
  Countdown 3 / Crossing **≤ 30 s** / Recap 4 → Results 10 s. ~5.8 min. Sweep alarm at 10 s left; at 0 stragglers are
  poofed. Pigeons win if anyone crosses round 10; turret wins on a wipe. No Kit lives: 1 hit = out (shields absorb).
- **Flight (kept):** hold Jump climb **+30** (press pops vy to +18), release glide **-16**, horizontal **42** studs/s,
  10 drift, ceiling Y 110, hitbox r 2.2. **Base DASH:** 0.3 s at 2.5x (**105** studs/s, ~31 studs), flat, steer
  direction, **3.0 s** cooldown, 1 charge; trail + whoosh + FOV kick + ring on the button. Shift / double-tap (PC),
  DASH button (mobile), RB (pad).
- **Turret (base never scales):** centre tower (0,0,0), pivot y 40; Start nest z +260, Goal nest z -260. **1 shot / 2.0 s**, visible shell **r 1.5 at
  150 studs/s**, straight, range 300; stops on cover and nest domes. Mouse aim + click; phone drag-aim + tap-to-shoot
  or FIRE; ZOOM. Crosshair warning: red edge glow on pigeons within 10 studs of the ready aim ray.
  Seat: fewest turns → longest wait → random, never twice in a row; lobby "NEXT TURRET: name".
- **Twist as a rule (the draft):** each round pigeons pick 1 of 3 cards, turret 1 of 3 upgrades; they stack; Reveal
  shows the other side's picks so counters matter. Rarity C60/R28/E10/L2, shifting toward rare each round.
  **M1 pigeon:** Speed Feathers C, Feather Shield C, Poop Bomb C, Dash+ R, Smaller Bird R, Invisibility E, Second
  Chance L. **M1 turret:** Faster Reload C, Bigger Shells C, Faster Shot C, Splash Shot R, Radar Ping R, Double Shot
  E, Barrage L. Small flocks: 1 pigeon starts with 2 free shields + 4-card offers; 2 pigeons, 1 free shield.
- **Bonus (M2):** Ghost Pigeons (poofed players splat the turret's view every 8 s, +2) and field hazards at R3
  Searchlight, R5 Wind Gusts, R7 Cover Shuffle.
- **Threats / targets:** the turret (duel accuracy **25-33 %** at 80-160 studs), the open kill zone (r 40 around the
  tower), the Sweep. **Wipe rate 40-50 %** per flock size; crossing no cards **12-15 s** (11.3 straight);
  lone pigeon median reaches round 5+; straight bot poofed within 3 rounds ≥ 85 %.
- **Crumbs (score 1:1):** turret poof 10, shield pop 2, multi-hit +5, wipe +50. Pigeon cross 5 x round, first
  across +5, close call +1 (≤ 5/round), Poop Bomb splat +3, survive all 10 +100. Everyone finishing +10.
- **PvP / social:** 1 turret vs the flock every round, rotating seat; pigeons race for FIRST ACROSS; live board;
  podium; M2 ghosts and invites.
- **Kit settings:** Rounds (above, entry auto, late joiners fly from the next Draft up to round 4), Lives off,
  Score, Currency **Crumbs** (perPoint 1, minimum 0, cap 1000; finish +10 is a score line), Podium, NextGoal, HudLayout. M2: Shop (skins,
  hats, Dash trails, poof effects, shell skins, turret skins incl. Golden Loaf Hat), Boards (Rounds Survived,
  Turret Poofs, Full Flights), Daily, Milestones, Robux (ids 0): VIP 199, 2x Crumbs 149, Golden Feathers 99,
  packs 25/99/299, Bread Rain 199, Rookie Flock 49.
- **M1 (core):** lobby + 2-player start + turret rotation, flight + Dash, the 6-phase round, shell + poof,
  10-round match, the 7 + 7 draft with Reveal, small-flock shields, Crumbs, results, spectate when out, free-fly
  when waiting. **M2:** full card lists, ghosts, hazards, practice course, server-size rows 5+, shop, boards, Robux.
- **Look:** sunny cartoon military base: bright sky, olive drab, candy red, **magenta** nest domes. Landmarks: the
  turret tower in the centre, Start and Goal nests at each end, hangars/water tower/radar dish/crates/pines
  in 3 lanes (gaps ≥ 18, a hop ≤ 2.5 s, no cover within 40 of the tower or 30 of a nest). Field 260 x 580.
- **Onboarding (first 15 s):** barn balcony looks over the field and the turret → intro 3 lines → first Draft with
  "PICK 1 CARD. THEY STACK!" → gate drop "HOLD JUMP TO FLAP" → "DASH TO DODGE!".
