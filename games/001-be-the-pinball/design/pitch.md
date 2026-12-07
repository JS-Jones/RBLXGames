# Pitch: Be the Pinball: Ghost Rex

## Source
- **Roll:** Get the highest score / A dinosaur valley / Pinball / Haunted grey-green / Enemies are invisible until they're close / Size-changing potions / Mode: not rolled (the creative director chooses; solo + friends is required)
- **Queued idea (if any):** none
- **Inspiration used:** none (`inspiration/general/` is empty, `idea.json` lists no files).
- **Trend check (web, Dec 2026):** the top charts are roleplay, anime combat, simulators, brainrot collecting, and fast-growing light horror. "Steal a ..." and RNG-collection loops are strong. Pinball is almost unserved on Roblox; the one visible pinball title is a build-your-machine RNG game, not a game where you play. Two things we can borrow from the trends: spooky-but-cute horror and collect-the-rare-one variable rewards.

## Candidates (at least 3, genuinely different)

The three candidates differ on all three axes: **who you control** (the ball / the flippers / a tiny avatar on foot),
**the social structure** (shared free-for-all / per-player versus / co-op team) and **the control scheme**
(steer + one flip button / two flip buttons / run + stomp).

### A. "YOU are the pinball": a shared haunted table where every player is a ball
- **Hook:** "You're INSIDE the pinball, and there are invisible ghost dinosaurs on the table that pop out right next to you."
- **Uses:**
  - *Get the highest score:* a classic 3-ball pinball game per player. A live server leaderboard, a saved personal best and an all-time global top 10.
  - *Dinosaur valley:* the table *is* the valley floor. Canyon cliffs are the side rails, the flippers are two giant fossil dino tails, the bumpers are fossil skulls, and the drain is a glowing tar pit.
  - *Pinball:* plunger launch, flippers, bumpers, slingshots, rollover lanes, drain, ball save, bonus multiplier.
  - *Haunted grey-green:* thick grey-green fog, moonlight, dead trees, bone-white fossils, neon-green glows, and ghost dinos made of translucent green parts.
  - *Invisible until close:* ghost dinos roam the table and only fade in when a ball comes near. Until then you only see faint mist footprints, and the ground shakes harder as a big one gets near. You decide moment to moment whether to steer toward the shimmer: it could be a raptor (points), a golden raptor (jackpot) or the Ghost Rex, which swallows you.
  - *Size-changing potions:* flasks on pedestals around the table. **GROW** makes you a giant ball: you smash bumpers for double points, shove other players, and are the only size that can bonk the Ghost Rex for the jackpot. **SHRINK** makes you a tiny ball that can slip through the eye-socket tunnels of the skull into the secret Egg Nest, but tiny balls are easy to knock around and easier to drain.
- **Drops:** none. Mode (unrolled): a drop-in shared table for up to 12 players, endless 3-ball games, plus a server-wide progressive jackpot and timed events.
- **30-second loop:** launch → bounce off skulls (dings, numbers, shake) → spot footprints in the fog → gamble on chasing them → reveal and catch, or get gulped → frantic flip at the tar pit to save yourself. It's addictive because every reveal is a gamble (variable reward), every drain is a near-miss you can fix with timing, and a friend's orb is always flying past doing something you want to beat.
- **Risk:** being the ball could feel passive. Fix: real control through limited steering (nudge), flip timing with a "PERFECT FLIP" window, and potion grabs. The other risk is physics jank with 12 balls. Fix: client-owned balls with scripted impulses, and no ball-to-ball physics (see Build notes).

### B. "Ghost Pinball Royale": per-player flipper tables in a battle royale
- **Hook:** "Every ghost you catch on your pinball table gets sent INVISIBLE onto your friend's table to eat their ball."
- **Uses:**
  - *Highest score:* 3-minute rounds; the highest score wins, and losing all your balls ends your run early.
  - *Valley:* up to 12 fossil pinball cabinets arranged around the rim of a haunted valley, with a giant shared scoreboard skull in the middle.
  - *Pinball:* classic left and right flipper buttons and a custom 2D ball simulation.
  - *Haunted grey-green:* the same palette.
  - *Invisible until close:* the ghosts you catch are sent as "haunts" to a random opponent, where they hide invisibly until that player's ball comes near, then chomp it or block a lane.
  - *Potions:* SHRINK the ball to fit tiny lanes, or GROW it to smash a haunt.
- **Drops:** none.
- **30-second loop:** flip, hit targets, catch a ghost, send it, dodge the haunts sent to you. Addictive because of the attack/defend pressure (a proven "99"-style battle structure) and revenge on friends.
- **Risk:** your avatar is irrelevant (you stand at a cabinet), and "operate a pinball machine" is a weak fantasy for 9-16 year olds who don't know real pinball. It's also the safest idea of the three, and the thumbnail is "a pinball table", which kids scroll past. The physics are the most reliable, though.

### C. "Inside the Machine": tiny explorers co-op on a valley-sized table
- **Hook:** "You're shrunk down on a pinball table the size of a valley, and your team has to stomp the giant flippers to keep a boulder-sized ball alive."
- **Uses:**
  - *Highest score:* a team score per round, saved as a server/team best.
  - *Valley:* the table is a whole valley you run around in.
  - *Pinball:* one giant fossil-egg ball. Players step on flipper pads, ram bumpers and open gates.
  - *Haunted grey-green:* the same palette.
  - *Invisible until close:* ghost raptors stalk the *players* and appear only when close; a bonked player respawns at the top.
  - *Potions:* GROW makes you a living bumper the ball bounces off; SHRINK lets you crawl into tunnels to relight targets.
- **Drops:** none.
- **30-second loop:** run to your post, stomp a flipper at the right time, dodge a ghost, cheer as the ball lights up the valley. Addictive because of co-op chaos and team saves.
- **Risk:** it's weak solo (one player can't cover both flippers), most players are idle while the single ball is far away, and running avatars are too slow for pinball timing. It's high-concept but has the most dead time.

## The pick: Be the Pinball: Ghost Rex (candidate A)

### Revision 2 (concept try 2, after the idea rating of 6/10)
The game-rater found the hook and the 30-second loop strong but the long loop too thin. This revision keeps the concept and adds the long loop:
- **Ghost Dino Index.** Every ghost now has a visible rarity: 2 species x 7 tiers = 14 Index entries. You can equip up to 3 caught ghosts as companions that orbit your orb.
- **Fossils currency and a Bone Shop.** Every game pays Fossils, including bad runs. The flat Ghost Log is folded in: 3 skins unlock through the Index and the rest are bought.
- **Daily hooks.** A 7-day login streak plus 3 daily challenges, both very small.
- **One escalating event, the Haunt Cycle (every 5 minutes).** It replaces the old standalone Ghost Surge: Calm, then Ghost Surge, then Rex Rampage, then a top-3 **Podium**. The cycle leader wears a **Crown** that a GIANT ball can bonk to steal points.
- **Skill shot and the Spine Ramp.** A skill shot on launch, and one ramp with airtime that is scripted inside the 2D simulation.
- **Scripted first game.** It guarantees a Rare catch, a GROW potion and a Rex bonk inside the first minute. It also has a 20 s ball save and an outlane kickback.
- **New title, leading with the hook: "Be the Pinball: Ghost Rex".**
- **Footprints get a mid-range warm/plain tint, and there's a LANTERN charge button.** The tint narrows the gamble without ending it.
- **Cuts to pay for all this:**
  - The Egg Nest stays at 3 eggs.
  - The shop has 12 items: skins and trails only. Flip-burst and launch-effect cosmetics are cut.
  - There are only 3 dino models (Raptor, Trike, Rex). Companions reuse the scaled-down Raptor and Trike.
  - The friend save and "send a haunt" are out.
  - All companions give the same kind of bonus.

- **Hook:** "You ARE the pinball. Launch yourself across a haunted dinosaur valley, catch invisible ghost dinos of every rarity, drink a potion to go GIANT and bonk the Ghost Rex for the jackpot."
### Revision 3 (concept try 3, after the try-2 rating of 7.5/10)
This revision closes the last gaps: friend pull, solo social, an overloaded first game, the late game, felt companions, crown readability and store art.
- **Friend Boost and Catch Assists.**
  - Friend Boost: +10% Fossils per Roblox friend in the server, up to +30%.
  - Catch Assists: every other ball within 25 studs of a caught ghost gets its Index credit and Fossils, but not its points.
- **Cycle Medals.** Bronze, Silver and Gold cycle-point thresholds that anyone can earn, each paying Fossils.
- **Podium and crown need 2 or more players.** A solo player still gets the countdown, Surge, Rampage and medals.
- **Staged onboarding.**
  - Game 1 teaches only five things: launch and skill shot, flip, footprints to reveal to catch, GROW, and the Rex Echo bonk.
  - Everything else is introduced from the results hub, one or two systems per game.
  - The mobile HUD has a hard limit of 5 always-on items.
- **Index Mastery stars.**
  - Each entry earns stars at 1 / 10 / 50 catches, paying 10 / 50 / 200 Fossils, and each star adds +1% to that companion's bonus.
  - The shop grows to 15 items with 3 prestige cosmetics (a 20,000 trail, and orbs at 35,000 and 50,000).
  - The results hub always shows one **Next Goal**.
- **Felt companions.** A matching companion spins and chirps for +1 Fossil, and the hub shows "Companions earned you +N".
- **Crown readability.** A gold light pillar on the crowned orb, and a HUD arrow to the crown while you're GIANT.
- **Store art direction for the art-director.**
- **Tutorial Rex Echo.** Per the Producer's try-2 fairness note, a new player's first Rex bonk is a private Rex Echo that pays a fixed 25,000. The server Rex and jackpot are untouched.
- **Scope:** no new models, physics, potions or ramps. Everything added is a counter, a multiplier, a threshold or a UI step on events the game already fires.

- **Player fantasy:** being a fearless glowing pinball that rockets around a spooky prehistoric valley with a gang of ghost dinos orbiting you. You outsmart ghosts you can't see, and you steal the crown from whoever is winning.

### Elements used, and where each shows up in play

**Get the highest score**
- Each game is 3 balls (lives). Score comes from:
  - bumpers (100), slingshots (50) and R-O-A-R rollover lanes (500 each)
  - the skill shot (5,000) and Spine Ramp runs (2,500, or 5,000 for a ramp combo)
  - ghost catches (by rarity), Egg Nest eggs, crown steals, and the Rex Jackpot
- Light all 4 R-O-A-R lanes to raise the bonus multiplier from x1 to x5. It resets on a drain.
- During play the HUD shows only score with multiplier, balls left and the cycle bar (see the HUD budget). Your best, the challenges and the jackpot slide in when they change.
- Three leaderboards:
  - the live server board, showing this cycle's points and each player's best;
  - an all-time global top 10 on the cliff;
  - the Haunt Cycle Podium every 5 minutes (with 2 or more players), plus Cycle Medals for everyone.
- "NEW BEST!" gets a big celebration.

**A dinosaur valley**
- The table is a misty valley floor between canyon cliffs, which act as the side rails.
- **Bone Flippers:** two giant fossil tails.
- **Skull Bumpers:** three fossil skulls. The middle one has two small eye-socket tunnels.
- **Rib Slingshots:** two ribcages above the flippers.
- **Tar Pit:** the glowing green drain.
- **Bone catapult:** the plunger, in the right-side launch lane.
- **Spine Ramp:** a giant fossil backbone that climbs the left cliff and drops you through a stone Rex skull's open jaws onto the upper table.
- **Egg Nest:** the secret bonus room.
- **The Cliff:** above the table. It holds the leaderboards, the Podium and the jackpot board.

**Pinball**
- **Skill-shot launch.** Hold to charge, then release. The charge meter has a green window and one R-O-A-R lane is lit at random. Release in the window and you roll through the lit lane: SKILL SHOT +5,000, and that letter lights up.
- The rest of the table: flippers, bumpers, slingshots, the ramp, rollovers, outlanes and the drain.
- Ball save: 8 s after each launch (20 s in your first game).
- Bonus multiplier.

**Haunted grey-green**
- Grey-green Atmosphere fog, cold moonlight, bone-white and moss-grey parts.
- Neon green on everything you can score on.
- Translucent glowing ghost dinos.
- Off-palette colours are reserved for things that matter: the potions, and the rarity colours of ghosts, footprints, companions and the crown.

**Enemies are invisible until they're close (the twist)**

Ghost dinos roam the table and only fade in when a ball comes within about 25 studs. Any ball reveals them, so a friend's ball lights them up for you too.

*Approaching a ghost: the hint ladder.* The hints narrow the gamble but never settle it.
- **Far (over 45 studs):** faint footprints, the same for every ghost.
- **Mid-range (25-45 studs):** the footprints are tinted **plain** (grey-green) or **warm** (pale gold). Plain means Common or Uncommon. Warm means Rare or better, *or the Ghost Rex*. Warm is exciting and risky at the same time.
- **Under 30 studs, Rex only:** a ground rumble (camera shake and sound). Warm footprints with no rumble mean a rare catch; warm footprints that rumble mean the Rex, so you run (or bonk it, if you're GIANT).

*The reveal.*
- A shriek and a rarity-coloured burst, plus a nameplate such as **"EPIC! Moon Trike"**.
- Higher rarities flee faster.
- Each revealed ghost fades away 8 s after its first reveal if nobody catches it, so there's urgency.
- Ghosts are shared, so friends race each other to a rare one.

*The Ghost Dino Index (the collection).*
- 2 catchable species x 7 rarity tiers = 14 entries.
- Species, built as 2 models: the **Raptor** (fast, 65% of spawns) and the **Trike** (slow and bulky, 35% of spawns, 1.5x points).
- Rarity is rolled when a ghost spawns. The odds table is visible in the Index panel:

  | Tier | Name | Odds | Points | Fossils |
  |------|------|------|--------|---------|
  | Common | Fog | 50% | 1,000 | 2 |
  | Uncommon | Moss | 25% | 1,500 | 3 |
  | Rare | Bone | 14% | 2,500 | 5 |
  | Epic | Moon | 7.5% | 5,000 | 10 |
  | Legendary | Ember | 2.9% | 10,000 | 25 |
  | Golden | Golden | 0.5%, about 1 in 200 | 25,000 | 50 |
  | Mythic | Shadow | 0.1%, 1 in 1,000 | 50,000 | 150 |

- Golden and Shadow catches trigger a server-wide banner.
- Each tier is one palette, size, Highlight and particle preset applied to the same 2 models.
- The 0.1% Shadow tier works out to about 1 in 1,540 spawns for a Shadow Raptor and 1 in 2,860 for a Shadow Trike.

*Catch Assists (play together, collect together).*
- When a ghost is caught, every *other* ball within the 25-stud reveal radius gets an **ASSIST**: the Index entry, the Mastery count, daily-challenge credit and that tier's Fossils, but **not the points**. The score race stays fair.
- Their screen shows "ASSIST! Golden Raptor".
- A friend grabbing "your" Golden now means you both have it. That makes rolling near your friends the smart play, and it builds on the reveal rule: any ball's light shows ghosts to everyone.

*The Index panel.*
- Missing entries show as silhouettes, with a counter like "9/14" and each entry's odds.
- Your catch count per entry is shown.

*Companions.*
- Equip up to **3 caught entries** as tiny ghosts (the same models at 0.25 scale) that orbit your orb. Everyone sees them.
- Each companion gives **+Fossils %** by rarity: 1 / 2 / 3 / 5 / 7 / 10 / 15%, plus +1% per Mastery star on that entry.
- The bonus is to Fossils, not score, so the leaderboards stay skill-based.
- **You can feel them working.** When you catch (or assist) a ghost that shares a companion's species *or* tier, that companion does a quick spin with a sparkle and a chirp, and pays **+1 Fossil**. Each matching companion pays its own +1.
- The results hub shows **"Companions earned you +N Fossils"**, counting both the % bonus and the matches.

*Index Mastery stars (the long tail).*
- Each of the 14 entries earns a bronze, silver and gold star at **1 / 10 / 50 catches**, assists included. That's 42 milestones.
- A star pays **10 / 50 / 200 Fossils** and adds +1% to that entry's companion bonus.
- The star border shows on the Index card and as a ring colour on the equipped companion.
- This gives hundreds of small goals between Ember and Shadow, and a reason to keep catching Fog Raptors.

*The Ghost Rex.* There's one Rex per server and it isn't collectible.
- A normal or tiny ball it reveals next to gets **GULPED**: held for 1.5 s, the lit R-O-A-R lanes are wiped, and the ball is spat hard toward the drain. That's savable with a good flip.
- A **GIANT** ball **BONKS** it for the **REX JACKPOT**.
- **Tutorial Rex Echo (game 1 only):** a private Rex that only the new player sees, steered to them while they're GIANT.
  - It pays a fixed 25,000 to their game score only. It doesn't count toward cycle points.
  - The server Rex and its jackpot are untouched, so veterans never lose the jackpot they're chasing to a tutorial.

**Size-changing potions (the bonus)**
- Two shared flask pedestals: first touch wins, and a new flask respawns 12 s later.
- **GROW** (10 s, 3x size):
  - bumpers score double;
  - you shove other balls with a scripted impulse;
  - you can't be gulped;
  - it's the only way to bonk the Rex for the jackpot or bonk the **Crown**;
  - you're too big for the eye tunnels.
- **SHRINK** (10 s, 0.4x size):
  - you fit through the skull's eye tunnels into the **Egg Nest**, where 3 eggs each crack for one random reward: +25 Fossils, +1 LANTERN charge, MEGA GROW (15 s) or +1 ball;
  - tiny balls get knocked around more and drain more easily.

**LANTERN (a small second button, shown only while you hold charges)**
- Reveals every ghost within 60 studs, with its rarity, for 5 s.
- You can hold up to 3 charges. They come from the Egg Nest, the login streak and daily challenges. It's introduced after game 3.
- It stays scarce on purpose. If playtests show it being used constantly, cut charge sources first.

**Fossils and the Bone Shop (the economy)**
- **Every game pays Fossils:**
  - score / 200, plus per-catch and per-assist Fossils by rarity (see the Index table), plus 15 per Rex bonk;
  - companion % and match bonuses, then the **Friend Boost**;
  - Mastery stars, medals, Podium bonuses and challenge rewards are paid on top;
  - a **minimum of 20 per game**, so a bad run still moves you forward. A typical early game pays 80-200.
- **Friend Boost:** +10% Fossils for each Roblox friend in the same server, up to +30%.
  - The server checks `Player:IsFriendsWith` when players join and caches the result.
  - It shows as a slide-in ("FRIEND BOOST +20%!") when a friend joins, and as a line on the results hub.
- **The Bone Shop** is one UI panel with **15 items**:
  - 9 orb skins and 4 trails, priced from 150 (about 2 games in) to 8,000 (about 3 hours in);
  - 2 more **prestige orbs**, Ember Crown Orb (35,000) and Shadow-Glass Orb (50,000), plus a prestige trail, Comet of Bones (20,000). Each is just a palette, material and particle preset.
  - The full shop takes about 10-15 hours. No Robux.
- **3 more skins unlock only through the Index:** Moss Orb at 5 entries, Moon Orb at 10, and the Spectral Orb for completing all 14.
- **The results screen is the hub.** Fossils earned count up, broken into lines: score, catches, assists, "Companions earned you +N", Friend Boost, medal. Next to that are "X points from your best" and the **Next Goal**.
- **Next Goal:** exactly one line, never empty. The server picks the nearest of:
  - the cheapest shop item you don't own yet ("Amber Orb: 40 Fossils to go");
  - the nearest Mastery star ("Moss Trike silver star: 3 more catches");
  - the next Index entry ("Index 9/14: find an Ember!");
  - your next Cycle Medal tier.
  - Mastery stars go up to 50 catches on the 1-in-2,860 Shadow Trike, so in practice the list never runs out. If it ever did, the hub falls back to "Beat your best: 84,300".
- **Hub buttons:** INDEX, SHOP and PLAY AGAIN, plus the challenges card. Which of these exist depends on the onboarding stage below.

**Daily hooks (both kept tiny)**
- **Login streak (7 days):** a chest popup on join. For a brand-new player it waits until the results hub after game 2.
  - Day by day: 50 / 75 / 100 / 100 + 1 Lantern / 150 / 200 / 300 Fossils.
  - Day 7 also gives a **Rare Lure**: a guaranteed Rare-or-better ghost spawns near you in your next game.
  - Missing a day resets the streak to day 1.
- **3 daily challenges** from a pool of 12 simple counters tied to events the game already fires. Examples: catch 5 ghosts (assists count), bonk the Rex, ride the Spine Ramp 3 times, hit a skill shot, light R-O-A-R twice in one ball, crack 2 eggs, earn a Silver medal, play with a friend (Friend Boost active for one game), get 3 Perfect Flips in a row.
  - Each pays 50-100 Fossils, plus 100 more for completing all 3.
  - Progress shows on the hub's challenges card. During play it only appears as a slide-in when a counter ticks ("Catch 5 ghosts: 3/5").

**Mode (chosen): a drop-in shared table with one escalating Haunt Cycle**

1-12 players share one table with no waiting room. Each player runs their own endless 3-ball games, and the whole server shares one **5-minute Haunt Cycle**. A cliff board and the thin HUD cycle bar show the phase, the countdown and your next medal.

| Time | Phase | What happens |
|------|-------|--------------|
| 0:00-2:00 | **Calm** | Normal ghosts. 4 roam, plus 1 per 2 players, up to 10. |
| 2:00-2:20 | **Ghost Surge** | The fog thickens, 8 extra ghosts appear, and all points are x2. |
| 2:20-4:30 | **Rising** | The Rex roams faster, the rumble range grows, and the cycle bar reads "REX RAMPAGE 1:30". |
| 4:30-5:00 | **REX RAMPAGE** | The Rex turns visible (the only time it is) and charges around. 3 extra GROW potions spawn, and the jackpot pays double. |
| 5:00 | **MEDALS + PODIUM** | 8 s. Every player gets the **Cycle Medal** they reached. With 2 or more players in the server, the top 3 cycle scorers also appear on the cliff podium as their own avatars, with crowns, a banner and +100 / +60 / +30 Fossils. Then the cycle restarts. |

- **Cycle Medals:** Bronze at 15,000 cycle points, Silver at 40,000 and Gold at 80,000. They pay +20 / +40 / +80 Fossils.
  - Anyone can earn them, solo or in a full server.
  - The thresholds live in Config, tuned so a median player gets Bronze and Gold takes skill.
  - The cycle bar shows "Silver in 6,200".
  - A solo player sees their medal plus "Cycle best: 52,300 (yours)" instead of the Podium.
- **REX JACKPOT:** starts at 25,000 and grows by 150 per second until someone bonks the (server) Rex.
- **Cycle points** are the points earned during the current 5-minute window, across games.
- **The Crown** appears only with **2 or more players** in the server. It sits on the orb of whoever leads in cycle points, from their game 2 onward.
  - The crowned orb has a **tall rarity-gold light pillar** (a Beam) that you can see from anywhere on the table.
  - While you're GIANT, a **HUD edge arrow points to the crown**.
  - A GIANT ball that bonks the crowned orb makes a **CROWN STEAL**: it takes 10% of the leader's cycle points (at least 500) plus +2,500 game points.
  - The victim gets a 5 s shield.
  - Game scores and personal bests are never reduced, so stealing stings without ruining anyone's run.

**Staged onboarding (one new idea at a time)**

| When | What's introduced | Hidden until then |
|------|-------------------|-------------------|
| **Game 1** | Only: launch and skill shot, FLIP, footprints to reveal (rarity nameplate) to catch, GROW, and the Rex Echo bonk. There's one short prompt per idea and no other toasts. The first-game kickback is silent. | Cycle bar, crown, daily slide-ins, LANTERN, Index and Fossil popups, the streak chest. The world still runs (Surge fog, a visible Rampage Rex), with no UI explaining it. |
| **Hub after game 1** | Fossils count up. INDEX glows: "1/14. Pick your first companion!" Tapping a card equips it, and it starts orbiting you right away. | SHOP, challenges, streak. |
| **Game 2** | The thin cycle bar appears, with one prompt: "Every 5 min: REX RAMPAGE! Earn medals." The crown introduces itself the first time it appears ("The leader wears the crown. GIANTS can steal it!"). | |
| **Hub after game 2** | SHOP opens: "You can afford Bone Orb!" The streak chest gives Day 1. | Challenges. |
| **Hub after game 3** | The challenges card appears, with progress already counted from games 1-3. A free LANTERN charge arrives with a one-line explanation. | |

**Mobile HUD budget: 5 always-on items during play**
1. Score with the multiplier chip.
2. Balls left.
3. The thin cycle bar (phase, countdown, next medal). Hidden in game 1.
4. The FLIP button.
5. The nudge thumbstick.

Everything else is contextual and slides in only when it changes or applies: new best, challenge tick, jackpot value, Friend Boost, ASSIST, potion timer ring around your own orb, the crown arrow while GIANT, and the LANTERN button while you hold charges. Your best score and the jackpot live on the cliff board. The Index and the Shop open only from the results hub.

### Controls (desktop, mobile, gamepad)
- **LAUNCH:** hold and release, with the skill-shot window.
- **FLIP:** a huge button bottom-right on mobile; Space or left click on desktop; A or R2 on gamepad. It fires both flippers and only launches *your* ball.
- **NUDGE:** the thumbstick, WASD or the left stick. It is gentle aiming, not driving.
- **LANTERN:** a small button above FLIP, shown only while you hold charges; L, or Y on gamepad.
- **PERFECT FLIP:** a sweet-spot window that adds +30% power.

### Build notes (feasibility, all Parts and code)
- **Table simulation:** a pure-Luau 2D table sim in `src/shared`, as the Producer's review notes specify. The owning client runs it at a fixed step, and the 3D orb is CFramed onto the table.
  - Flippers, bumpers and slingshots are segments and arcs with scripted impulses.
  - The **Spine Ramp** is a scripted path: an entry trigger, a tweened CFrame along the spine and out through the skull jaws, then an exit velocity. It has camera dip, speed lines and a whoosh.
  - Balls don't collide with each other. The GIANT shove and the crown bonk are server-relayed impulses.
- **Server authority:** the server owns score, cycle points, ghosts and their rarity, potions, the jackpot, the Haunt Cycle, the crown, Fossils and data. It validates reported hits with distance, rate and speed checks.
- **Models: only 3 dinos** (Raptor, Trike, Rex), chunky blocks and wedges. Rarity tiers and companions are variants of those models.
- **Podium avatars** come from the player's own avatar, built with `Players:CreateHumanoidModelFromUserId`.
- **Data:** best score, Fossils, Index counts (which give the Mastery stars), owned and equipped items, companions, streak, daily challenges, lantern charges, games played (which drives the onboarding stage) and a first-game flag (`Lib.Data`). An OrderedDataStore holds the all-time top 10.
- **Friendships:** the server checks `Player:IsFriendsWith` in a pcall when a player joins and caches the result per pair.
- **Rex Echo:** a client-only copy of the Rex model, rendered for the new player. The server validates the scripted bonk once per account.

### First 60 seconds (a player's first game ever: scripted, and teaching only 5 ideas)
1. **0-4 s:** the camera swoops from the moonlit rim over the foggy table. Orbs fly off the Spine Ramp, and a green Ghost Rex flickers into view beside someone's ball and fades. A title card reads: "BE THE PINBALL! Ghost Rex".
2. **4-9 s (idea 1: launch):** you're inside a glowing orb in the bone catapult, and the "O" lane is lit. The prompt reads: "HOLD... release in the GREEN!" The green window is wider in game 1. You get **SKILL SHOT +5,000**, and the letter O lights up.
3. **9-18 s (idea 2: flip):** you bounce between the Skull Bumpers: DING DING, +100s, green flashes. A 20 s ball-save glow rings your orb. Near the Tar Pit the FLIP button pulses: "TAP FLIP!" You get a PERFECT FLIP burst and fly back up.
4. **~15-24 s (idea 3: the twist, scripted):** glowing footprints appear in your path, with the one prompt: "Footprints = an INVISIBLE ghost. Roll into it!" You get close, it shrieks, and a gold burst shows **"RARE! Bone Raptor"**. You catch it: **+2,500**. There's no Index popup yet; that's the hub's job.
5. **~25-32 s (idea 4: GROW, scripted):** a GROW potion bubbles up on your path. Whoomp: you're GIANT, and the bumpers you smash pay double. The prompt reads: "GIANT! Bonk the Ghost Rex!"
6. **~33-45 s (idea 5: the Rex Echo, scripted):** the ground rumbles harder and the tutorial **Rex Echo** stomps out of the fog toward you, roaring. **BONK! REX JACKPOT +25,000**, with confetti and a screen flash. You've seen the whole hook: you're the ball, ghosts hide in the fog, potions make you giant, and giants bonk the Rex.
7. **45-60 s:** free play. You slip into an outlane and the first-game kickback silently pops you back. There are no other toasts or trackers. On the way up you see a pale SHRINK flask and two tiny glowing tunnels in the skull's eyes. *What's in there?* When the ball drains: "BALL 2 OF 3", with an instant relaunch.
8. **End of game 1 (about 3 min), the hub:**
   - About 160 Fossils count up line by line.
   - INDEX glows: "1/14: Bone Raptor. Pick your first companion!" One tap and a tiny ghost raptor starts orbiting your orb.
   - **Next Goal:** "Bone Orb: 40 Fossils to go."
   - PLAY AGAIN.

### Store art direction (for the art-director)
- **Icon (512x512):** a close-up of the player-avatar face inside the glowing glass orb, with the Ghost Rex's open green jaws closing around it from behind. Nothing else: no companions, no table, readable at phone icon size.
- **Thumbnail 1 (the hook):** "BE THE PINBALL" in big type. The orb launches off a giant bone flipper while the Ghost Rex bursts out of the grey-green fog.
- **Thumbnail 2 (the collection):** a rarity reveal. A ghost raptor with a big purple-black burst and the nameplate **"MYTHIC! Shadow Raptor"**, with footprints in the fog leading to it.
- **Thumbnail 3 (the social side):** the Podium on the cliff, three avatars with crowns, and below them a GIANT orb bonking a crowned orb that has a gold light pillar. Caption: "STEAL THE CROWN!"

### Why it's popular
- **Thumbnail and icon:** see Store art direction. "BE THE PINBALL" reads in one second, and nothing on the front page looks like it.
- **Trend fit:**
  - RNG rarity reveals and complete-the-Index collecting, with Mastery stars, the loop behind current hits;
  - "steal" mechanics (the crown);
  - dinosaurs and spooky-cute light horror;
  - short phone-friendly sessions.
- **Bring a friend:**
  - The **Friend Boost** (+10% Fossils per friend, up to +30%) is the proven Roblox invite lever.
  - **Catch Assists** mean friends who roll together *both* get the Golden. You light ghosts up for each other and share the Index.
- **Social in any server:**
  - potion races and the crown to steal, which has a light pillar so you can find it;
  - a Podium every 5 minutes with real winners;
  - Rex Rampage, where the whole server chases one monster;
  - when you're alone, Cycle Medals and Surge and Rampage still make every 5 minutes a goal.
- **Show-off:** companions with star rings, prestige skins, Golden and Shadow banners, the crown pillar, and your own avatar on the Podium.

### Why it's addictive
- **30-second loop with tension:**
  - every drain is a savable near-miss;
  - every pair of footprints is a graded gamble (plain, warm, or warm with a rumble);
  - the skill shot and ramp combos reward mastery.
- **Variable rewards:**
  - a 7-tier rarity roll on every reveal, with chases at about 1 in 200 and 1 in 2,860;
  - random Egg Nest rewards and random potion spawns;
  - a climbing jackpot, and Rampage double payouts.
- **A goal gradient that never ends:**
  - the Results hub always shows one **Next Goal**;
  - the Index "x/14", then 42 Mastery stars;
  - a shop item a few games away early, then prestige orbs worth 10-15 hours;
  - Cycle Medals every 5 minutes;
  - your personal best.
- **Companions you can feel:** they spin and chirp when they match a catch, and the hub tells you what they earned. Starring up an entry makes its companion better, so the collection grows in value.
- **Session hooks:**
  - the 7-day streak with a Rare Lure on day 7;
  - 3 daily challenges;
  - a Haunt Cycle that is always counting down to the next Rampage and medal.
- **Staged onboarding:** a new system shows up after each of the first 3 games, and that is itself a reason to play one more.
- **One more game:** 2-4 minute games, then a hub that shows "X points from your best", the Next Goal and the challenge ticks, with instant PLAY AGAIN.

### Out of scope
- Multiple tables, true multiball, tilt penalties and table upgrades.
- Trading, pets beyond the orbiting ghost companions, rebirth, Robux products and gamepasses.
- More than 2 catchable species, flying ghost pteros, a collectible Rex, and companion abilities beyond the Fossil % and the +1 match reaction.
- Any third kind of potion, more than 3 Egg Nest eggs, a second ramp, and more than 15 shop items.
- The friend save, sending haunts to other players, and party or friend invite rewards beyond the Friend Boost.
- Weekly or seasonal events, quests beyond the 3 dailies, and a shop inside the world. The shop is a UI panel.
- Flip-burst and launch-effect cosmetics, ball-to-ball physics collisions, custom avatar animations, meshes and imported models.
- Story cutscenes beyond the 4 s intro swoop.

### Roblox description (≤ 1000 chars, family friendly)

> BE THE PINBALL! Launch yourself across a spooky dinosaur valley and get the highest score.
>
> HOW TO PLAY
> - HOLD to charge, then release in the GREEN for a Skill Shot.
> - Tap FLIP to swing the giant fossil tails. Don't fall in the Tar Pit! You get 3 balls.
> - Ghost dinos are INVISIBLE until you get close! Follow the footprints and catch them. Every ghost has a rarity, from Common to the super-rare Shadow.
> - Fill your Ghost Index, earn Mastery stars, and pick 3 ghosts to orbit your ball.
> - Drink GROW to go GIANT and bonk the Ghost Rex for the JACKPOT. SHRINK lets you sneak into the secret Egg Nest.
> - Every game earns Fossils for new orbs and trails in the Bone Shop.
>
> Every 5 minutes it's REX RAMPAGE! Earn medals, win the Podium, and steal the leader's crown as a giant.
>
> Play with friends: friends boost your Fossils, and ghosts caught near you count for you too!
>
> Daily rewards and challenges. Phone, tablet, PC and console.

## Producer review

**Producer review (concept try 1): APPROVED.**

- **Drops:** the pitch drops none of the six rolled answers, so there are no drops to challenge. The unrolled Mode was
  filled with a drop-in shared table, a server-wide Rex Jackpot and Ghost Surge. That's a good fit: it gives a
  solo-first game a social layer without adding a lobby.
- **Candidates:** they're genuinely different on control, fantasy and social structure. B (per-player flipper tables) is
  the safe, generic option; C fails solo. A is the strongest: "YOU are the pinball" reads from a thumbnail, and the
  rolled clash (pinball shows you everything; here you can't see the ghosts) is the hook. I'm not vetoing.
- **Each element is a decision, not flavour.** Footprints are a shared hint for reward and danger, and the Rex rumble
  is the escalating danger cue. GROW is the only answer to the Rex. SHRINK opens a risky secret room.
- **Notes routed to pre-production and the tech contract.** These are must-answer items; none of them changes the concept:
  1. **Physics approach (gameplay-engineer, Phase 3): biggest technical risk.** Prefer a **pure-Luau 2D table simulation**
     in `src/shared` (a circle against segments and arcs on the table plane, run by the owning client at a fixed step),
     with the 3D ball and avatar CFramed onto the tilted table. That's deterministic, it doesn't tunnel through flippers,
     and the same module can be unit-tested on the headless server. Use Roblox physics only if the contract argues
     convincingly that it's reliable. The server validates reported hits (distance to the element, rate caps, speed caps).
  2. **Camera (game-designer, ui-engineer):** pinball depends on reading the table. Define a tilted chase camera that
     always shows the flippers when the ball is in the lower third, and that looks ahead up-table otherwise. Mobile
     needs a wider field of view.
  3. **Nudge strength (game-designer):** steering must be strong enough to aim at footprints and potions, but weak
     enough that flips and bumpers still decide where the ball goes. Put the numbers in Config.
  4. **Avatar in the orb (gameplay-engineer, ui-engineer):** the avatar must be visible and upright inside the orb, for
     your own view and for friends.
  5. **Table scale (game-designer and art-director):** about 180 x 320 studs is the starting point. Up to 12 players
     must not crowd the flippers, and ghosts, potions and the Egg Nest entrance need room.
  6. **First 10 seconds:** the intro swoop must show a ghost reveal and an orb flying. That's the hook, so it can't be
     skipped before it has played for 3 s.

**Producer review (concept try 2): APPROVED, with notes for pre-production.**
- The revision answers the rater's long-loop gaps without changing the hook, and still drops no rolled answer. The
  added scope is large but made of cheap layers on top of one core (2 models x 7 tiers, one shop panel, counters on
  events that already fire). The core table simulation remains the critical path, and production must build it first.
- **Fairness note (game-designer):** in a busy server, a new player's scripted first-game Rex bonk must NOT reset the
  shared Rex Jackpot that veterans are chasing. Use a **tutorial Rex Echo** that only the new player sees and that pays a
  fixed tutorial jackpot (for example 25,000). Leave the server Rex and jackpot untouched. The crown can still drop on
  them if their cycle points lead.
- **Scope guard (everyone):** anything that threatens the core feel (flip, launch, camera, nudge, reveal) wins over
  long-loop extras. If production runs short, the extras ship lean, but the core never ships weak.

**Producer review (concept try 3): APPROVED.** All 7 of the rater's try-2 items are adopted or adapted with clear
rulings. The Rex Echo resolves my fairness note. Staged onboarding protects the hook in the first minute, and the
5-item mobile HUD budget is the right constraint. Still no rolled answer is dropped. Re-rating.

**Producer: concept approved after 3 tries.** The idea rating for try 3 is 8/10 (Popularity 7.5, Addictiveness 8,
Originality 8), which meets the bar. The rater's try-3 "What would make it a 10" list and its three pitch problems
(the price mismatch, the "Bone" name clash, and two Rexes in game 1) go to pre-production as required changes.

**Producer: GDD changes approved (Phase 2).** I accept all 15 changes in GDD section 0. In particular:
- prestige prices of 12k/20k/30k for a 10-15 h shop;
- hint ranges widened to 60 (tint) and 50/65 (rumble), as a reaction-time fix;
- the Egg Nest as a 3.3 s scripted sequence (scope guard);
- Rex Echo points counting toward the game-1 score only.

**M1 verification is adapted to our tools.** We have no Studio and no human play. Criteria 1, 10 and 11 (same-frame
flip, phone performance, the "feels good" sign-off) are checked by code review plus a **headless bot-play test**: a
scripted flipper policy plays thousands of balls in the pure-Luau sim on the test server and reports ball life, reach,
Perfect Flip rates and stuck balls against the GDD targets.
