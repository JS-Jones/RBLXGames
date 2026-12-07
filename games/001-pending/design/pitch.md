# Pitch: Ghost Rex Pinball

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

## The pick: Ghost Rex Pinball (candidate A)

**Why A:** it's the only candidate where the surprising part, *you are the ball*, is both the thumbnail and the
first 5 seconds of play. It's the most Roblox-native: your avatar is visible, there's physical comedy, and friends
share one table. It also turns all six rolled answers into moment-to-moment decisions: whether to chase the
shimmer, whether to take the potion, whether to risk the tiny lane. B is safer but avatar-less and generic-looking.
C has too much dead time and fails solo. From B we keep server-wide social moments (jackpot banners). From C we keep
the "giant valley-scale table" sense of size.

- **Hook:** "You ARE the pinball. Launch yourself across a haunted dinosaur valley, catch invisible ghost dinos, drink a potion to go GIANT and bonk the Ghost Rex for the jackpot."
- **Player fantasy:** being a fearless glowing pinball that rockets around a spooky prehistoric valley, outsmarting
  ghosts you can't see and showing your friends the giant jackpot bonk.

- **Elements used**, and where each shows up in play:
  - **Get the highest score:** each game is 3 balls (lives). The score climbs from bumpers, slingshots, R-O-A-R rollover lanes, ghost catches, Egg Nest eggs and the Rex Jackpot. The R-O-A-R lanes are four lanes at the top; lighting all four raises your bonus multiplier from x1 up to x5, and it resets on a drain. The HUD always shows your score, balls left, multiplier and your personal best. A live server leaderboard and an all-time global top-10 board stand on the cliff above the table. Beating your best triggers a big "NEW BEST!" celebration.
  - **A dinosaur valley:** the table is a misty valley floor set between canyon cliffs, which act as the side rails. The **Bone Flippers** are two giant fossil dino tails. The **Skull Bumpers** are three fossil dino skulls; the middle skull has two small eye-socket tunnels. The **Rib Slingshots** are ribcages above the flippers. The **Tar Pit drain** glows green and bubbles. The plunger is a **bone catapult** in the right-side launch lane. The **Egg Nest** is the secret bonus room. Dead ferns, dead trees and fossil spines line the cliffs.
  - **Pinball:** plunger launch (hold to charge, release), flippers, bumpers, slingshots, rollover lanes, outlanes, drain, a ball save (the first 8 s after each launch), and a bonus multiplier. This is the real genre, not a theme.
  - **Haunted grey-green:** thick grey-green Atmosphere fog, cold moonlight, bone-white and moss-grey parts, neon-green accents on everything you can score on, and translucent glowing ghost dinos with green Highlights. The palette stays tight; the only off-palette colours are the potions (GROW toxic green, SHRINK pale bone-gold) and the rare Golden Raptor.
  - **Enemies are invisible until they're close (the twist):** ghost dinos wander the table, and each one becomes visible only when a ball is within about 25 studs. It fades in with a shriek. Every client renders the reveal from the positions of the balls, so a friend's ball lights up ghosts for you too, which makes it fun to play near each other. Before a reveal, the only hints are faint glowing **mist footprints**, plus a **ground rumble** (camera shake and sound) that grows as a *big* ghost gets near. Three kinds share the same hint, which is why every chase is a gamble:
    - **Ghost Raptor** (common): hitting it is a GHOST CATCH, +1,000 × multiplier, and adds +1 to your lifetime Ghost Log.
    - **Golden Ghost Raptor** (rare, about 1 in 20 spawns): +10,000, sends a server-wide banner, and counts as a rare catch in the Ghost Log.
    - **Ghost Rex** (one per server, always roaming): if it reveals next to a normal or tiny ball, it **GULPS** you. It holds you for 1.5 s, roars, wipes your lit R-O-A-R lanes and spits you hard toward the bottom of the table. That isn't an automatic drain, and a good flip saves you. A **giant** ball instead **BONKS** it for the **REX JACKPOT**.
  - **Size-changing potions (the bonus):** two bubbling flasks sit on pedestals at random spots. They're shared, so whoever touches one first takes it, and a new one respawns 12 s later. Grabbing one is a race against your friends.
    - **GROW** (10 s, 3x size): bumpers score double, you shove other balls aside with a scripted impulse, you can't be gulped, and it's the only way to bonk the Ghost Rex. You're too big to enter the tunnels.
    - **SHRINK** (10 s, 0.4x size): you fit through the eye-socket tunnels of the middle skull into the **Egg Nest**. There are 3 eggs and rolling into one cracks it for a random reward: +5,000, an extra ball, MEGA GROW (15 s) or **LANTERN** (every ghost is revealed to you for 10 s). Tiny balls get knocked around more and can slip through a wider share of the flipper gap. That's the risk.
  - **Mode (chosen):** a **drop-in shared table** for 1-12 players. There's no waiting room: you join and you play. Each player runs their own endless 3-ball games side by side on the same table (a score race, free-for-all). On top of that sit two server-wide social systems:
    - The **REX JACKPOT** board starts at 25,000, grows by 150 per second until someone bonks the Rex, then resets.
    - **GHOST SURGE** fires every 2 minutes. The fog thickens, the music speeds up, 8 extra raptors spawn and points are x2 for 20 s, for everyone at once.

- **Elements dropped**, and why: **none.** Every answer is kept and does something in moment-to-moment play: the twist
  drives the chase-or-avoid gamble, and the potions drive the risk lanes and the jackpot. The clash between pinball
  and the invisible enemies is the hook: in pinball you normally see everything, and here you can't.

- **Controls (desktop, mobile, gamepad):**
  - **Hold-and-release LAUNCH** in the plunger lane.
  - **FLIP:** one giant button bottom-right on mobile (about a third of the screen height), Space or left click on desktop, A or R2 on gamepad. It fires both flippers, but only *your* ball is launched by them.
  - **NUDGE:** the thumbstick, WASD or the left stick gives a gentle steering force, so you aim at footprints and potions.
  - A **PERFECT FLIP** window (the ball within the flipper's sweet spot) gives +30% power, a green burst and a ding.

- **Build notes (feasibility):** Parts and code only; no meshes.
  - Dinos, skulls and flippers are chunky block-and-wedge models.
  - Each player's ball is a **client-network-owned Ball part** with the avatar visible inside. The avatar is welded, massless and kept upright. The ball is a clear glass orb with a coloured rim, a trail and a name tag.
  - The table floor is flat or gently tilted, with a **scripted "downhill" force**, speed caps, an invisible ceiling so the ball never leaves the table, and an anti-stuck nudge if the ball sits still for 3 s.
  - **Flippers, bumpers and slingshots apply scripted impulses on the owning client.** We don't rely on physical flipper collisions, which tunnel on Roblox. Flipper swings are animated locally for the player who pressed, and other players see a flip burst on that player's ball.
  - **Balls don't collide with each other.** A giant ball's shove is a scripted impulse relayed by the server.
  - The **server owns** score, ghosts (server-moved, non-colliding), potions, the jackpot and events. It awards points from proximity checks on replicated ball positions, with speed and teleport sanity checks. Clients only send FLIP, LAUNCH and NUDGE input.
  - Data: personal best, lifetime ghosts, golden catches and unlocked skins (`Lib.Data`), plus an OrderedDataStore all-time top 10.

- **First 60 seconds:**
  1. **0-4 s:** the camera swoops from the moonlit valley rim down over the foggy table. Glowing skull bumpers flash, friends' orbs bounce, and a huge translucent Ghost Rex flickers into view beside someone's ball and fades away. A title card reads: "GHOST REX PINBALL: YOU are the ball!"
  2. **4-8 s:** you're inside a glowing orb in the bone catapult. The prompt says "HOLD to charge, RELEASE to launch", with a big pulsing button on mobile. You release, the catapult cracks and you rocket up the launch lane, rattling over a R-O-A-R lane (+500, the letter lights up).
  3. **8-18 s:** you pinball between the Skull Bumpers: DING DING DING, +100 numbers, a green flash and a little camera shake. "BALL SAVE" glows around you. You roll toward the Tar Pit and the FLIP button pulses with a "TAP FLIP!" prompt. You tap, the bone tail swings, a "PERFECT FLIP!" burst fires and you fly back up.
  4. **18-30 s:** glowing footprints appear in the fog ahead, with a hint: "Footprints = a hidden ghost. Steer into it!" You nudge closer and a Ghost Raptor fades in with a shriek. You hit it: "GHOST CAUGHT! +1,000". A spirit fossil flies into your Ghost Log counter: "1/10 to unlock the Bone Orb".
  5. **30-42 s:** a GROW potion bubbles on a pedestal and a friend is heading for it too. You nudge in first: WHOOMP, you're 3x size, bumpers score double and you shove your friend aside. A toast reads: "GIANT! Find the Ghost Rex and BONK it!" The REX JACKPOT board on the cliff reads 31,200 and is climbing.
  6. **42-52 s:** the ground starts rumbling harder. The Ghost Rex reveals right in front of you, roaring. You're still giant, so BONK: "REX JACKPOT +31,200!" A server-wide banner shows your name and confetti fills the screen. (If the potion had run out, the Rex would have gulped you and spat you at the tar pit, followed by a frantic flip.)
  7. **52-60 s:** you miss a flip and splash into the Tar Pit: "BALL 2 OF 3. 4,100 to beat your best!" You relaunch instantly. On the way up you notice a pale SHRINK flask and the two tiny glowing tunnels in the skull's eyes. *What's in there?*

- **Why it's popular:**
  - **Thumbnail hook:** a kid's avatar inside a glowing orb, blasting off a giant bone flipper, with a huge green ghost T-rex face bursting out of the fog. "YOU ARE THE PINBALL" reads in one second and is unlike anything on the front page.
  - **Trend fit:** dinosaurs plus spooky-cute horror-lite (both evergreen with 9-16 year olds), collect-the-rare-one (Golden Raptor, Ghost Log), and short sessions that work on phones.
  - **Social:** friends share one table, see each other's avatars flying around, race for potions, light up ghosts for each other, and steal the jackpot from each other. Server banners turn every big moment into a show-off moment. There's a live leaderboard and a global top 10 to brag about.
  - **Controls:** one big button plus a thumbstick, so it's instantly playable on a phone.

- **Why it's addictive:**
  - **30-second loop with tension:** every drain is a near-miss you could have saved, and every pair of footprints is a gamble.
  - **Variable rewards:** you never know whether a reveal is a raptor, a golden raptor or the Rex. Potion spawns are random, the Egg Nest eggs are a mystery, and the Rex Jackpot keeps growing while everyone watches it.
  - **Visible progression:**
    - Your personal best, always on the HUD.
    - The **Ghost Log**: lifetime catches unlock 6 orb skins and trails at 10 / 25 / 50 / 100 / 250 catches plus 1 golden catch: Bone, Amber, Moss, Moonstone, Tar and Golden.
    - Leaderboards.
  - **One more ball:** a 3-ball game takes 2-4 minutes. The results screen shows "X points from your best" and the next skin's progress, with an instant PLAY AGAIN. Ghost Surge every 2 minutes always feels about to happen.

- **Out of scope:**
  - Multiple tables, true multiball, tilt penalties and table upgrades.
  - Pets, trading, shops, Robux products, quests and daily rewards.
  - Flying ghost pteros, ghost trikes and any third kind of potion.
  - Ball-to-ball physics collisions, custom avatar animations, meshes and imported models.
  - Story cutscenes beyond the 4 s intro swoop.

- **Roblox description** (≤ 1000 chars, family friendly):

> YOU are the pinball! Launch yourself across a spooky, foggy dinosaur valley and rack up the highest score.
>
> HOW TO PLAY
> - HOLD to charge the bone catapult, RELEASE to launch.
> - Bounce off the glowing skull bumpers and light the R-O-A-R lanes to raise your multiplier.
> - Tap FLIP to swing the giant fossil tails, and don't fall in the Tar Pit! You get 3 balls.
> - Steer toward glowing footprints: ghost dinosaurs are INVISIBLE until you get close! Catch Ghost Raptors for points, and hunt the rare Golden Raptor.
> - Watch out for the Ghost Rex. It will GULP you up!
> - Grab a GROW potion to go GIANT and bonk the Ghost Rex for the REX JACKPOT.
> - Grab a SHRINK potion to sneak into the secret Egg Nest.
>
> Play with friends on the same table, race them to the potions, and beat their score. Catch ghosts to unlock new orbs and trails, and get your name on the all-time leaderboard!
>
> Works on phone, tablet, computer and console.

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
