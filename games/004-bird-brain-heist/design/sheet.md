# Game sheet: Bird Brain Heist (1 page; most agents read only this; detail in gdd.md)

- **Hook (1 line):** mind-controlled pigeons rob a snowy army base's Giant Vault while one player (or the NPC SGT.
  SNOWCONE) mans the turret; poop on its window to blind it.
- **Core loop (30 s):** catapult out of the silo → grab a keycard (white 1 pt / gold 3 pts by the turret) → dodge the
  laser and pellets → fly into the vault slot (BEEP, +10/+30) → next card, or poof, drop your card (8 s glow, anyone
  grabs it) and relaunch with the next flock wave in 3-8 s. Poop the dome on the way past.
- **Round (kit):** lobby 15 s (countdown 5) → **150 s** round → results 8 s. No lives. Vault need
  `5 + 3 x (pigeons-1)` (5-40) opens it at ~60-90 s; still shut at **100 s** = ALARM MALFUNCTION (opens, loaf bonus
  x0.5). Then the **Golden Loaf** carry to the silo's Home ring. Loaf home = PIGEONS WIN; 0:00 = TURRET WINS.
- **Flight (pinned):** hold Jump = climb **+30 studs/s** (press pops vy to +18); release = glide sink **-16**;
  horizontal **42** studs/s (card **37**, -12 %; loaf **28**, climb +20); no stick = 10 studs/s drift; ground → vault
  slot (Y 40) in ~1.4 s. Camera 14 behind / 5 up / 12° down, follows heading. Ceiling Y 110. Mobile = stick + hold
  Jump + POOP button. Pigeon = 3 feathers (pellet = -1; regen 1 per 2.5 s after 3 s), 4 if ≤ 2 pigeons vs a human.
- **Turret:** human from **2 players** (fewest turns → longest wait → random; must have flown 1 round; "YOU'RE TURRET
  NEXT ROUND" in lobby), else SNOWCONE. **Pellet Minigun:** 8/s (10 at ≥ 10 pigeons), 240 studs/s, 1.0° spread,
  heat 3.5/shot → overheat 1.8 s. Touch assist: 4° sticky, lead dot, +1 stud hit radius. Server spawns/moves every
  pellet. **SNOWCONE:** sweep 0.3 s → **red laser lock 0.5 s** → burst; LOS broken = "DODGED!" +5. Tiers CADET (0-50 s,
  3 pellets, 2.6°) / SERGEANT (50-100 s, 4, 2.0°) / ANGRY (100 s+ or loaf out, 5, 1.4°). Taunts every 8-12 s.
- **Twist as a rule (M2):** the turret's WEAPON swaps every round: Minigun (juke) → Snowball Flak (no bursts below
  Y 20: fly low) → Net Cannon (grounds 2 s: spread out). 3-s lobby roulette with a tip. Pigeon controls never swap.
- **Bonus (M2):** Rocket Pigeon pickup: 1 on the map, every 35 s; 4 s of x1.6 speed, x1.4 climb, +1 feather.
- **Threats:** turret pellets (3 hits = poof), the laser-lock bursts, losing your card, the loaf fumble.
  **Difficulty target:** pigeons win 45-60 % solo vs SNOWCONE, 40-60 % vs a human; vault opens median 60-90 s;
  malfunction ≤ 25 %; pigeon life 15-30 s; juke bot dodges ≥ 60 % of bursts; new mobile pigeon slots a card ≤ 30 s.
- **Scoring:** pigeon: white +10, gold +30, rescue a dropped card +5, dodge +5, splat +25, JAM +50, loaf grab +20,
  carry +2/s, loaf home +150 carrier / +50 every pigeon (x0.5 after malfunction). Turret: hit +2, poof +15,
  carrier +10 / gold +20 / loaf +40 extra, turret win +150. Winning side +25 crumbs.
- **Poop:** 3 s cooldown, falls (inherits 50 % speed). Splat = 1.5 s blind + no fire ("MY EYES!"). **5th splat =
  JAM 4 s** (6/7/8 at ≥ 9/13/17 pigeons), dome turns white; then 6 s "freshly wiped" where splats don't count.
- **PvP / social:** 1 turret vs the flock every round; live round board; podium. M2: bump-steal (2 s immunity,
  "STOLEN BY X", no loaf bumps), MVP crown, turret poof chains (DOUBLE POOF ... FLOCK BUSTER x5), decoy pigeons.
- **Kit settings:** Rounds (above, entry auto, late join ≤ 120 s), Lives off, Score, Currency **Breadcrumbs**
  ("Crumbs": 0.25/point, min 10 with ≥ 1 action, win +25, cap 400), Podium, NextGoal, HudLayout. M2: Shop (feather
  skins, helmets, trails, turret ammo skins), Collection (Loaf Crumb Hats, 35 % drop on loaf home, C60/R28/E10/L2,
  1 slot), Boards (Fastest Heist, Most Poofs, Loaves Home), Daily, Milestones, Robux (ids 0), paid FEVER only.
- **M1 (core):** flight, waves + catapult, keycards + vault + drop-on-poof, malfunction, loaf carry, Pellet Minigun
  (human from 2 players + touch assist), SNOWCONE (laser lock, tiers, taunts), poop + jam, scoring, crumbs, results.
  **M2:** weapon rotation, Rocket Pigeon, bump-steal + crown, chains, decoys + lobby demo pigeons, shop, collection,
  boards, daily, milestones, Robux.
- **Look:** snowy holiday army base, bright and readable from the air: white snow, olive-drab and candy-red, gold
  for anything worth stealing. Landmarks: the farm silo (catapult, Home ring), the turret dome tower in the centre,
  the Giant Vault door on the far side with its glowing slot. Key models: pigeon (tin helmet + antenna), SNOWCONE
  dome, Golden Loaf, keycards, BIG BRAIN on the balcony.
- **Onboarding (first 15 s):** spawn on the farm balcony facing the base, SNOWCONE's laser sweeping → first wave:
  siren "FLOCK INCOMING!" + catapult while the 3 intro lines play → the arc flies through a card ("GOT IT!") →
  "HOLD JUMP TO FLAP" → the vault arrow.
