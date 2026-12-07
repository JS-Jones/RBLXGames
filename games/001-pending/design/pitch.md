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
- **Player fantasy:** being a fearless glowing pinball that rockets around a spooky prehistoric valley with a gang of ghost dinos orbiting you. You outsmart ghosts you can't see, and you steal the crown from whoever is winning.

### Elements used, and where each shows up in play

**Get the highest score**
- Each game is 3 balls (lives). Score comes from:
  - bumpers (100), slingshots (50) and R-O-A-R rollover lanes (500 each)
  - the skill shot (5,000) and Spine Ramp runs (2,500, or 5,000 for a ramp combo)
  - ghost catches (by rarity), Egg Nest eggs, crown steals, and the Rex Jackpot
- Light all 4 R-O-A-R lanes to raise the bonus multiplier from x1 to x5. It resets on a drain.
- The HUD always shows your score, balls left, multiplier, personal best and your daily challenge tracker.
- Three leaderboards:
  - the live server board, showing this cycle's points and each player's best;
  - an all-time global top 10 on the cliff;
  - the Haunt Cycle Podium every 5 minutes.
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

*The Index panel.*
- Missing entries show as silhouettes, with a counter like "9/14" and each entry's odds.
- Your catch count per entry is shown.

*Companions.*
- Equip up to **3 caught entries** as tiny ghosts (the same models at 0.25 scale) that orbit your orb. Everyone sees them.
- Each companion gives **+Fossils %** by rarity: 1 / 2 / 3 / 5 / 7 / 10 / 15%.
- The bonus is to Fossils, not score, so the leaderboards stay skill-based.

*The Ghost Rex.* There's one Rex per server and it isn't collectible.
- A normal or tiny ball it reveals next to gets **GULPED**: held for 1.5 s, the lit R-O-A-R lanes are wiped, and the ball is spat hard toward the drain. That's savable with a good flip.
- A **GIANT** ball **BONKS** it for the **REX JACKPOT**.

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
- You can hold up to 3 charges. They come from the Egg Nest, the login streak and daily challenges.

**Fossils and the Bone Shop (the economy)**
- **Every game pays Fossils:**
  - score / 200, plus per-catch Fossils by rarity (see the Index table), plus 15 per Rex bonk;
  - companion bonus %, Podium bonuses and challenge rewards on top;
  - a **minimum of 20 per game**, so a bad run still moves you forward. A typical early game pays 80-200.
- **The Bone Shop** is one UI panel with 12 items: 8 orb skins and 4 trails. Prices run from 150 (about 2 games in) to 8,000 (about 3 hours in). No Robux.
- **3 more skins unlock only through the Index:** Moss Orb at 5 entries, Moon Orb at 10, and the Spectral Orb for completing all 14.
- **The results screen is the hub:**
  - Fossils earned count up, shown next to "X points from your best" and "Next unlock: Amber Orb, 40 Fossils to go";
  - INDEX, SHOP and PLAY AGAIN buttons;
  - a challenge tick list.

**Daily hooks (both kept tiny)**
- **Login streak (7 days):** a chest popup on join.
  - Day by day: 50 / 75 / 100 / 100 + 1 Lantern / 150 / 200 / 300 Fossils.
  - Day 7 also gives a **Rare Lure**: a guaranteed Rare-or-better ghost spawns near you in your next game.
  - Missing a day resets the streak to day 1.
- **3 daily challenges** from a pool of 12 simple counters tied to events the game already fires. Examples: catch 5 ghosts, bonk the Rex, ride the Spine Ramp 3 times, hit a skill shot, light R-O-A-R twice in one ball, crack 2 eggs, steal the crown, land on the Podium, get 3 Perfect Flips in a row.
  - Each pays 50-100 Fossils, plus 100 more for completing all 3.
  - A small HUD tracker shows progress mid-game.

**Mode (chosen): a drop-in shared table with one escalating Haunt Cycle**

1-12 players share one table with no waiting room. Each player runs their own endless 3-ball games, and the whole server shares one **5-minute Haunt Cycle**. A cliff board always shows the phase and a countdown.

| Time | Phase | What happens |
|------|-------|--------------|
| 0:00-2:00 | **Calm** | Normal ghosts. 4 roam, plus 1 per 2 players, up to 10. |
| 2:00-2:20 | **Ghost Surge** | The fog thickens, 8 extra ghosts appear, and all points are x2. |
| 2:20-4:30 | **Rising** | The Rex roams faster, the rumble range grows, and the HUD shows "REX RAMPAGE IN 1:30". |
| 4:30-5:00 | **REX RAMPAGE** | The Rex turns visible (the only time it is) and charges around. 3 extra GROW potions spawn, and the jackpot pays double. |
| 5:00 | **PODIUM** | 8 s. The top 3 cycle scorers appear on the cliff podium as their own avatars, with a crown, a banner and +100 / +60 / +30 Fossils. Then the cycle restarts. |

- **REX JACKPOT:** starts at 25,000 and grows by 150 per second until someone bonks the Rex.
- **Cycle points** are the points earned during the current 5-minute window, across games.
- **The Crown** sits on the orb of whoever leads in cycle points.
  - A GIANT ball that bonks the crowned orb makes a **CROWN STEAL**: it takes 10% of the leader's cycle points (at least 500) plus +2,500 game points.
  - The victim gets a 5 s shield.
  - Game scores and personal bests are never reduced, so stealing stings without ruining anyone's run.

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
- **Data:** best score, Fossils, Index counts, owned and equipped items, companions, streak, daily challenges, lantern charges and a first-game flag (`Lib.Data`). An OrderedDataStore holds the all-time top 10.

### First 60 seconds (a player's first game ever, scripted)
1. **0-4 s:** the camera swoops from the moonlit rim over the foggy table. Friends' orbs fly off the Spine Ramp, and a green Ghost Rex flickers into view beside someone's ball and fades. A title card reads: "BE THE PINBALL! Ghost Rex".
2. **4-9 s:** you're inside a glowing orb in the bone catapult, and the "O" lane is lit. The prompt reads: "HOLD... release in the GREEN!" The green window is wider in your first game. You release and get **SKILL SHOT +5,000**, and the letter O lights up.
3. **9-18 s:** you bounce between the Skull Bumpers: DING DING, +100s, green flashes. A 20 s "BALL SAVE" glow surrounds you. Near the Tar Pit the FLIP button pulses: "TAP FLIP!" You get a PERFECT FLIP burst and fly up toward the pulsing Spine Ramp arrow.
4. **~15-22 s (scripted):** **warm-tinted** footprints appear in your path, with the hint "Footprints = a hidden ghost. Warm ones are RARE!" You roll close, the ghost shrieks, and a rarity burst shows **"RARE! Bone Raptor"**. You catch it: +2,500, **"NEW! Ghost Index 1/14"**, +5 Fossils.
5. **~25-32 s (scripted):** a GROW potion spawns on your path. Whoomp: you're GIANT and bumpers pay double. A toast reads: "GIANT! Bonk the Ghost Rex for the JACKPOT!" The jackpot board shows 31,200 and is climbing.
6. **~35-45 s (scripted):** the Rex is steered toward you. The rumble builds and it reveals with a roar: **BONK! REX JACKPOT +31,200.** A server banner shows your name. You're now this cycle's leader, so a **crown drops onto your orb**: "You're the LEADER! Giants can steal your crown..."
7. **45-60 s:** you slip into an outlane, but the first-game kickback fires ("SAVED!"). The HUD shows "Daily: Catch 5 ghosts 1/5" and "REX RAMPAGE IN 4:15". When the ball finally drains: "BALL 2 OF 3", with an instant relaunch. You've already seen a pale SHRINK flask and the glowing eye tunnels. *What's in there?*
8. **End of the first game (about 3 min):** the results hub counts up 160 Fossils and shows "Bone Orb: you can afford it!" A tap on PLAY AGAIN starts the next game. The streak chest already gave you Day 1.

### Why it's popular
- **Thumbnail and icon:**
  - The thumbnail: your avatar's face inside a glowing orb, three rarity-coloured ghost dinos orbiting it, and a huge green Rex jaw bursting out of the fog.
  - The icon is a close-up of the face in the orb plus the jaws, with no table overview.
  - "BE THE PINBALL" reads in one second, and nothing on the front page looks like it.
- **Trend fit:** RNG rarity reveals and complete-the-Index collecting (the loop behind current hits), "steal" mechanics (the crown), dinosaurs and spooky-cute light horror, short phone-friendly sessions.
- **Social:**
  - one shared table with visible avatars and companions;
  - potion races, and ghosts that friends light up for each other;
  - shared rare ghosts that friends race to catch;
  - the crown to steal, a Podium every 5 minutes with real winners, and Rex Rampage, where the whole server chases one monster.
- **Show-off:**
  - companions and skins that persist and are visible on your orb;
  - Golden and Shadow banners;
  - the crown;
  - your own avatar standing on the Podium.

### Why it's addictive
- **30-second loop with tension:**
  - every drain is a savable near-miss;
  - every pair of footprints is a graded gamble (plain, warm, or warm with a rumble);
  - the skill shot and ramp combos reward mastery.
- **Variable rewards:**
  - a 7-tier rarity roll on every reveal, with 1-in-200 and 1-in-1,000 chases;
  - random Egg Nest rewards and random potion spawns;
  - a climbing jackpot, and Rampage double payouts.
- **Visible progression with a goal gradient:**
  - the Index "x/14";
  - always a next shop unlock a few games away, since every game pays at least 20 Fossils;
  - skins unlocked by the Index;
  - companion upgrades as you catch rarer tiers;
  - your personal best.
- **Session hooks:**
  - the 7-day streak with a Rare Lure on day 7;
  - 3 daily challenges with a HUD tracker;
  - a Haunt Cycle that is always counting down to the next Rampage and Podium.
- **One more game:** 2-4 minute games, then a results hub that shows "X points from your best", "Y Fossils to the next unlock" and the challenge ticks, with instant PLAY AGAIN.

### Out of scope
- Multiple tables, true multiball, tilt penalties and table upgrades.
- Trading, pets beyond the orbiting ghost companions, rebirth, Robux products and gamepasses.
- More than 2 catchable species, flying ghost pteros, a collectible Rex, and companion abilities beyond the flat Fossil %.
- Any third kind of potion, more than 3 Egg Nest eggs, and a second ramp.
- The friend save, sending haunts to other players, weekly or seasonal events, quests beyond the 3 dailies, and a shop inside the world. The shop is a UI panel.
- Flip-burst and launch-effect cosmetics, ball-to-ball physics collisions, custom avatar animations, meshes and imported models.
- Story cutscenes beyond the 4 s intro swoop.

### Roblox description (≤ 1000 chars, family friendly)

> BE THE PINBALL! Launch yourself across a spooky dinosaur valley and get the highest score.
>
> HOW TO PLAY
> - HOLD to charge, then release in the GREEN for a Skill Shot.
> - Tap FLIP to swing the giant fossil tails. Don't fall in the Tar Pit! You get 3 balls.
> - Ride the Spine Ramp and bounce off the skull bumpers.
> - Ghost dinos are INVISIBLE until you get close! Follow the footprints, catch them and roll their rarity, from Common up to the 1-in-1,000 Shadow.
> - Fill your Ghost Index and pick 3 ghosts to orbit your ball.
> - Drink GROW to go GIANT and bonk the Ghost Rex for the JACKPOT. Drink SHRINK to sneak into the secret Egg Nest.
> - Every game earns Fossils. Buy new orbs and trails in the Bone Shop.
>
> Every 5 minutes it's REX RAMPAGE! Top 3 players win the Podium. The leader wears a crown, and giants can steal it!
>
> Daily rewards and challenges. Play with friends on phone, tablet, PC or console.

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
