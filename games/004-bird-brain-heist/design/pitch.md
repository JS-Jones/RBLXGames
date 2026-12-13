# Pitch v2: Bird Brain Heist (concept try 2)

## Source
- **Roll:** Goal: open the giant vault / Setting: a farm / Genre: wave defense / Art: snowy holiday / Twist: the controls swap every round / Bonus: a jetpack power-up / Mode: speedrun leaderboard
- **Queued idea (the core):** "Round based games where Mind controlled pidgeon flying through military space, while there is a turret that trys to shoot at all the pidgeons."
- **Inspiration used:** `ideas/queue.md` entry + the lead brief (asymmetric, rotating turret, NPC turret on small servers, poof-into-feathers comedy). Owner notes: small scope, one 30-s loop, fun in 10 s, simple mobile flight.

## Candidates (v1 list, kept; A is still the pick)

**A. Pigeons vs Turret (heist).** Hook: a flock of helmeted pigeons robs a snowy army base while one friend mans the big turret. Pigeons grab keycards, carry them to the Giant Vault, crack it, then carry the Golden Loaf home. Pigeons can poop on the turret to splat its screen. 30 s: flap in, grab a card, dodge, slot it, poof or score, respawn with the next flock wave.
Uses all 7 (farm = the pigeons' home silo; wave defense = flock respawn waves; controls swap = the turret's weapon swaps; jetpack = rocket-pigeon pickup; speedrun = fastest heist board). Drops nothing. Risk: two roles to balance; needs an NPC turret.

**B. Coo Gauntlet (race).** Hook: race your pigeon through a fortress obstacle run while a friend in the turret picks you off. Checkpoint hoops, first pigeon to the flagpole wins, fastest times go on a speedrun board. Uses: speedrun, jetpack, snowy. Drops: vault (no heist goal), wave defense, farm. Risk: the turret is just a moving obstacle, pigeons ignore each other, and it's an obby with wings, which is a crowded genre.

**C. Turret Takeover (king of the hill).** Hook: poop on the turret 3 times and YOU take the turret. Free-for-all; the turret is the crown, and score comes from time spent in the seat plus poofs. Uses: wave defense, controls swap (each new owner gets a random gun). Drops: vault, farm, speedrun (no fixed end), jetpack. Risk: feels chaotic and unfair for new players (the best player camps the seat), and there's no shared goal. **The takeover idea survives inside A as a reward for poop hits, not a seat change.**

## The pick v2: Bird Brain Heist (candidate A, rebuilt from the rating)
(M1 = the core build, the Gate C loop. M2 = the full build. Every v2 change is tagged.)

- **Name (3 options):**
  1. **Bird Brain Heist.** The pun says "mind-controlled pigeon" and "heist" at once, and people search for both "bird" and "heist".
  2. Poop the Turret! Funny and clip-able, but it sells the joke rather than the game, and parents may balk at it.
  3. Coo-p Heist. Clever, but nobody searches for it, and it's hard to say out loud.
  **Pick: Bird Brain Heist.**
- **One-liner:** "Mind-controlled pigeons rob an army base's Golden Bread vault while one player (or SGT. SNOWCONE) mans the giant snowball turret."
- **Hook in the first 10 seconds (M1):** you spawn on a lobby balcony that looks straight at the base. SGT. SNOWCONE is already sweeping its red laser and blasting a flock of NPC demo pigeons into feathers. Step on the pad and the siren wails "FLOCK INCOMING!". At 0:05 the silo **catapults** you over the fence (no input needed). At 0:08 the first keycard sits right on your flight line, so you grab it without steering ("GOT IT! TAKE IT TO THE VAULT ↓").
- **Core loop (30 s), pigeon (M1):** a synchronized flock wave launches → hold Jump to flap, let go to glide, steer with the stick → grab a card (white = 1, gold = 3, gold ones sit near the turret) → dodge → fly into the vault slot: BEEP, a lock light, +score. **If you poof, your card drops where you were hit** and glows for 8 s, and anyone can grab it. You rejoin at the next flock wave (3-8 s, with a countdown on screen). **Gold carriers glow** so the turret can see them. Losing a nearly delivered card stings ("one more run"), and saving a teammate's card is the hero moment. Danger now costs something.
- **Round arc, with the climax guaranteed (M1):** 150 s. The number of cards needed scales with the pigeon count, and the NPC turret's difficulty is tuned so **the vault opens at 60-90 s**. If it's still shut at 100 s, the alarm siren reads **"ALARM MALFUNCTION!"** and the vault blows open anyway, with a smaller loaf bonus. Then comes the **Golden Loaf** carry: slow, a glowing beacon, and if the carrier poofs it drops for a fumble chain. Loaf at the silo = pigeons win; timer out = turret wins. A big two-sided vault meter sits at the top of every screen. Target: the loaf appears in about 80% of rounds and pigeons win about 50%.
- **SGT. SNOWCONE, the NPC turret (M1):** a snowman-faced army dome with a beret. Before each shot a red laser sweeps and **locks for 0.5 s** (the tell: break line of sight or juke). It taunts in text bubbles ("I SEE YOU, BIRD", "NO BREAD FOR YOU"), and its difficulty climbs with the clock. Splatted, it whines "MY EYES!". Under 2 players it runs the turret, and on bigger servers it appears in the lobby demo.
- **The turret seat everyone wants:**
  - **M1:** a human turret **from 2 players**, chosen by least turns, with "YOU'RE TURRET NEXT ROUND" shown in the lobby. A feather explosion and a hit marker that climbs in pitch on every poof. **Rising per-poof payout** within a streak: 3 s without a miss → +1 each time. Soft aim assist on touch (a small sticky cone and a lead dot).
  - **M2:** combo callouts ("DOUBLE POOF!", "FLOCK BUSTER x5"), turret projectile skins, and a 3-s weapon roulette in the intermission with a tip ("NET CANNON: SPREAD OUT!").
- **Pigeon vs pigeon:**
  - **M1:** **bump a carrier** in mid-air to knock its card loose and steal it (a 1 s bump cooldown; the loaf carrier can't be bumped by teammates during the climax, so it can't be griefed). A live per-pigeon MVP ranking (cards slotted, splats, loaf carries) with a **crown** over the leader.
  - **M2:** an MVP podium line on the results screen.
- **Poop (M1):** a POOP button with a 3 s cooldown. A splat puts a white blot on the turret's screen for 1.5 s, and SNOWCONE stops firing for that long. **5 splats in a round = "TURRET JAMMED!"**: the dome turns white for everyone to see, and the turret can't fire for 4 s. That's candidate C's power grab done safely.
- **The twist as a rule (controls swap → the turret's weapon swaps each round):** M1 ships the Pellet Minigun only. **M2** adds Snowball Flak (bursts in the air: fly low) and the Net Cannon (grounds a pigeon for 2 s: spread out) on rotation. Pigeon controls never swap.
- **Roll, used / dropped (all 7 used, none dropped):**
  - Goal: the vault is the objective (M1).
  - Setting: the farm silo is the spawn nest and catapult (M1).
  - Genre: wave defense is the synchronized flock waves, seen from the turret (M1).
  - Art: a snowy holiday base, set dressing only, kept bright and readable (M1).
  - Twist: reinterpreted as the turret's weapon swap (M2).
  - Bonus: the Rocket Pigeon firework-jetpack pickup (M2).
  - Mode: the Fastest Heist board (M2).
- **First 60 seconds:**
  - 0:00 the demo battle in view
  - 0:05 catapult
  - 0:08 card on the flight line
  - 0:15 SNOWCONE's laser locks on you, and you juke it
  - 0:25 slot: BEEP, +10, the vault meter jumps
  - 0:35 poofed into feathers, your card drops, and a teammate grabs it
  - 0:42 the next flock wave launches, and you bump a carrier for its card
  - 0:55 the POOP button pulses over the dome: splat, "MY EYES!", +25
- **Kit usage:** Rounds (150 s round, 15 s lobby), no Lives (the cost is the dropped card plus the wave wait), Score per role + MVP, Currency "Breadcrumbs", Podium; M2: Shop (feather colors, helmets, trails, turret ammo skins), Collection (loaf-crack hats), Boards (Fastest Heist, Most Poofs), Daily, Milestones. No new long-term systems.
- **Why it's popular:** a helmeted pigeon, a snowman turret and a poop splat read in 2 s and clip well. The "one friend vs everyone" format starts at just 2 players, and a named NPC carries solo servers.
- **Why it's addictive:** dropped cards make every dodge matter. The loaf climax lands almost every round, the turret seat is always 1-2 rounds away with a growing payout, and the crown gives friends something to fight over.
- **Roblox description:** "You are a MIND-CONTROLLED PIGEON. Your mission: rob the army base's Giant Vault and fly the Golden Loaf home! Grab keycards, dodge SGT. SNOWCONE's laser, and poop on the turret's window. Five splats JAM the turret! Get hit and you POOF into feathers and drop your card, so grab your friends' dropped cards, bump rivals to steal theirs, and earn the MVP crown. Every round one player takes the TURRET: chain poofs for bigger payouts and stop the flock before the vault cracks. Short rounds, flock waves, rocket pigeons, a fastest-heist leaderboard, and feather skins, helmets and trails to unlock. Play solo against SGT. SNOWCONE or bring your friends!"

## Producer review
- **Drops challenged:** none dropped. Reinterpretation "controls swap" -> "turret weapon swaps every round" ACCEPTED: swapping pigeon controls would hurt mobile flight, the core; swapping the turret's weapon keeps the twist visible to every player each round (the pigeons must read and adapt to it).
- **Scope guard (game 003 lesson):** M1 = flap/glide flight, one turret (player or NPC) with ONE weapon, keycards -> vault -> Golden Loaf carry, poof + wave respawn, POOP splat, round timer and results. M2 = weapon rotation (Flak, Net), Rocket Pigeon, Fastest Heist board, shop/cosmetics, Robux. If the M1 loop isn't fun in 30 s, simplify before adding anything.
- **Watch:** turret must be fun AND fair (pigeons win ~50%); NPC turret must be readable (telegraphed aim). Snow is set dressing, not a visual mud: keep the base bright and readable from the air.
- Verdict: concept approved for rating.

## Producer decision (v2, concept locked 2026-12-13; gates waived)
- Idea rating v2: pop 8 / addict 7 / orig 8 / overall 8 (bar 8 met). Concept LOCKED: **Bird Brain Heist**.
- **M1 (core, must be fun in 30 s):** flap/glide flight; one turret (human from 2 players, else SGT. SNOWCONE with 0.5 s laser lock) with the Pellet Minigun and touch aim assist; keycards -> vault -> Golden Loaf carry home; poof drops card (8 s glow, grabbable); flock-wave respawn; POOP splat + 5-splat jam; vault 60-90 s + ALARM MALFUNCTION at 100 s; round timer + results.
- **Moved to M2 (rater bloat flag):** bump-steal + MVP crown (with 2 s steal immunity, "STOLEN by X", MVP points for deliveries not steals), streak payout, lobby demo pigeons, NPC decoy pigeons for small servers, weapon roulette, Rocket Pigeon, Fastest Heist board, shop/cosmetics/Robux.
- Flight numbers must be pinned in the sheet (flap to vault height < 2 s, card slowdown 10-15%). Core-gate test: a new mobile player slots a card within 30 s.
- Store description promises only what ships.
