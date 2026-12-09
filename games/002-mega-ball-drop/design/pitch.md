# Pitch: Pegfall

## Source
- **Roll:** Keep everyone happy / Under the ocean / Obby / Chalkboard / You can't stop moving / A museum of your achievements / King of the hill
- **Queued idea (core):** "Here is an idea that i want you to expand on. there is a giant Plinko machine. players pick up a ball and carry the ball up stair to the top of the machine, then they drop it. the ball falls down the pinball (where the camera spans to watch it fall). it should land on some sort of value multiplier as seen on a plinko machine and those times the value of the ball are the points that the player gets. the player can use the points to upgrade either the multiplier at the bottom of the machine or the value of the ball that falls down. Player can also train stenght to carry more balls at a time, or speed to see how fast they can climb up. there can be other upgrades. There should be a prestige as well."
- **Inspiration used:** none listed. Market check: peg-drop games on Roblox are tiny (largest found ~56 CCU), so the niche is open.

## Candidates (all three keep the owner's full loop: carry up the stairs, drop, camera follows, slot × ball value, upgrades, Strength/Speed training, prestige)

**1. Pegfall: one giant shared machine under the sea, with a crown at the top.**
- **Hook:** your stack of glowing pearls grows into a tower over your head. At the top, a rail that never stops carries you across the board, and you choose your drop spot.
- **Uses:** ocean, the twist (the moving Tide Rail), King of the hill (the Crown Perch), Keep everyone happy (a server Mood meter). **Drops:** obby, chalkboard, museum (reasons in the pick).
- **30-second loop:** grab balls, climb, ride the rail, drop, watch the fall, see the payout, upgrade.
- **Risk:** physics with many balls at once (capped, see the pick).

**2. Drop Duel: two machines side by side, team against team.**
- **Hook:** every ball you score in your machine adds a peg that clogs the rival team's board.
- **Uses:** King of the hill (a shared centre tower gives the holding team ×2), ocean, chalkboard (team score boards). **Drops:** the twist, obby, museum.
- **Loop:** carry, drop, sabotage, upgrade. 5-minute team rounds.
- **Risk:** it needs 4 or more players to work. It breaks solo and idle play, which is how simulators retain players, and it splits the owner's single machine in two.

**3. Chalk Climb: a schoolroom chalkboard machine with an obby staircase.**
- **Hook:** the stairs are a down-escalator obby (you can't stop moving, or you lose steps), and your best drops hang as framed chalk drawings in your museum.
- **Uses:** obby, chalkboard, the twist, museum. **Drops:** ocean, King of the hill.
- **Loop:** run the obby while carrying, drop, upgrade.
- **Risk:** carrying through an obby punishes new players and mobile players. A grey-and-white look gives a weak thumbnail. The museum is a new long-term system.

## The pick: Mega Ball Drop (Final (owner changes), Gate A 2026-12-09)
Binding: `design/owner-notes.md`. The game is co-op, with no PvP, no hazards and no competition. The candidates above are history.
- **Name:** **Mega Ball Drop**: the hook (a giant ball, a giant drop) is in the name, and it's searchable.
- **Theme: a literal giant machine standing outside.** It's a 120-stud arcade cabinet with neon pegs, set in a sunny low-poly plaza under a blue sky. Why: it's the simplest choice (daylight, a few materials, no fog), the bright-neon-on-blue silhouette reads from anywhere, and you can watch every ball fall from the plaza.
- **Re-themed names:**
  - ball = **Mega Ball**
  - currency = **Tickets**
  - slots = **Prize Bins** (×0.5 at the edges up to ×25 in the centre, 11 bins)
  - rail = **Drop Rail**
  - gate = **Gold Ring**
  - jackpot = the **×1,000 Jackpot Bin**
  - meter = **Hype Meter**, which triggers **FEVER**
  - prestige = **Supersize**
- **Hook:** "Carry giant balls up a giant machine, pour them in, and time the Gold Ring for the ×1,000 Jackpot Bin."
- **Carry and Strength:** you start with **1 giant ball held overhead with both arms**. Strength stacks more balls on top as a wobbling totem (up to 6 visible). After that the top ball shows a **"×N" badge**, and the arms and ball glow more. Climbing with a load trains Strength, and steps climbed train Speed. A Lift Bench and a Treadmill at the bottom are optional 2× boosters.
- **Core loop (20-25 s):** grab balls at the Ball Pile and climb **plain stairs** (no hazards, no player collision). Step onto the Drop Rail, which never stops: a drop line shows where balls will enter. Hold **DROP**, and the stack pours out at 8 balls/s while the rail moves, as a ball storm. Then ride the **Slide** down in about 4 s.
- **The fall (the product):**
  - **Start:** the camera pulls back to frame your whole swarm. Your balls get your trail colour.
  - **During the fall:** every peg hit scores, makes the peg flash white and throws a spark, and pops a batched "+N". A **combo ladder** on the side counts hits (×10, ×25, ×50...), and the **live tally** spins up like a ticket counter. As the swarm drops, the camera slowly zooms in, the shake builds with the combo, and the bins pulse.
  - **Last rows:** a brief camera dolly slows the moment.
  - **Bin reveal:** each bin pops its number. Then comes the **total slam**: a big number, a shake and a ticket burst.
  - **Jackpot freeze:** the camera holds for 0.6 s with near-silence and a white flash, then "JACKPOT ×1,000", confetti and a ticket fountain from the machine top that the whole server sees.
- **Sound design (synth, original):**
  - **Plinks:** each consecutive hit from your storm climbs one step of a pentatonic scale, then resets after a 0.4 s gap. That "rising chain" is the addictive sound.
  - **Combo ladder:** a bright chime marks each ladder step, and the tally makes a ticker sound.
  - **Landing:** a chord whose brightness follows the bin tier. A low bin gets a soft single note; ×25 gets a full major triad with a sparkle.
  - **Jackpot:** silence, a bell hit, a rising arpeggio and a looping ticket rain.
  - **Other players' balls:** quiet 3D plinks with no combo, so the plaza always sounds alive.
- **Timing choice (kept, not PvP):** the **Gold Ring** moves to a new lane every 60 s. **Only the first ball through it each drop turns gold** (×3), and only a gold ball can win the **Jackpot Bin**, a narrow cup that drifts along the bottom row. Do you pour now, or ride the rail and wait for the ring to line up with the bin? Tuned so a well-timed trip jackpots about once per 15-25 trips; untimed trips almost never do. **Scripted first gold ball:** a new player's 2nd trip lines the ring up and steers that gold ball into the Jackpot Bin, the first-minute WOW (values are tiny then, so it's economy-safe).
- **Shared, co-op machine:** everyone drops into the same machine. While you climb or shop, you watch other players' storms and see name popups for big wins ("Sam: ×1,000 JACKPOT!"). Every ball landed fills the server **Hype Meter**, and when it's full everyone gets **FEVER** (30 s, all Tickets ×2).
- **Server events (co-op, visible countdown, no podium):**
  - (a) **Golden Hour:** the Gold Ring is 2× wide and the Jackpot Bin drifts slower for 60 s.
  - (b) **Ball Rain:** the machine sprays free bonus balls, and every one that lands pays everyone.
  - (c) **Server Goal:** land 500 balls in 2 min to unlock a ticket chest for all.
  - **Pick: Golden Hour,** every 5 min. It powers the hook moment (jackpots) for everyone at once, and it's one rule change.
  - Kit `Rounds`: lobby 240 s, event 60 s, then a 5 s "Server jackpots this Golden Hour: N" summary.
- **Upgrades (Tickets):** Bin Power (all bins except the Jackpot Bin), Ball Value, Peg Bonus, Gold Ring Size. Strength and Speed come from training. The first upgrade (Strength 2 = a second ball) is affordable after drop 1.
- **Prestige, Supersize:** reset Tickets and upgrades for +50% permanent value per level. Your Mega Ball gets visibly bigger and gets a new colour tier. This is the one new system.
- **First 60 seconds:** spawn facing the machine as storms rain down and the ×1,000 sign blinks. An arrow points to the Pile. You lift your giant ball overhead, make a short climb to the first ledge (a third of the way up; higher ledges unlock with Speed and pay a bonus), drop, and watch the tally. Buy Strength 2, slide, and go again. Trip 2 brings the scripted gold ball and the JACKPOT.
- **Kit:** `Currency` = Tickets (saved). `Shop` holds ball skins and trails. **Collection: none,** to keep scope lean, since Shop skins cover cosmetics. `Score` keeps the best drop, total Tickets and Supersize level. Also `Daily` and `Social` (friend bonus).
- **Physics:** the server simulates the balls (network owner nil, and balls don't collide with each other or with players through collision groups). Cap 40 live balls per player and 120 per server, with any extra queued into the stream. A stuck ball gets nudged at 10 s, then lands in the nearest bin.
- **Why popular / addictive:** a giant ball overhead, a storm of balls and a real ×1,000 make a clip anyone gets in 2 s. A 20-25 s trip ends in a rising-pitch combo and a ticket slam, and the moving ring, a cheap next upgrade, FEVER and the Golden Hour countdown always give you "one more drop".
- **Roblox description:** Lift a GIANT ball over your head, climb the stairs of the biggest ball-drop machine ever built, and pour your balls in! Every peg you hit pays Tickets, your combo climbs with every bounce, and the Prize Bins at the bottom multiply it all. Ride the Drop Rail and time your drop through the Gold Ring. A gold ball can land in the drifting x1,000 JACKPOT BIN! Train Strength to stack more giant balls and Speed to climb faster, then take the slide back down. Fill the Hype Meter with everyone on the server for FEVER, catch Golden Hour every 5 minutes, upgrade your bins, and Supersize for permanent boosts and a bigger ball. How big can your drop get?

## Producer review
- **Owner's must-keeps, all present:**
  - carry the balls up the stairs, then drop them ✓
  - the camera follows the fall ✓
  - multiplier slots, with value × slot ✓
  - upgrades for slot multipliers and ball value ✓
  - Strength = carry more ✓, Speed = climb faster ✓
  - other upgrades (peg bonus, golden pegs) ✓
  - prestige (Dive Deeper) ✓
- **Drops challenged:**
  - **Obby: dropped in full, but challenged in part.** A full obby fights carrying on mobile, so I agree with dropping it. The [USER] "real danger" rule is thin, though, when bumping is the only risk. **In Phase 2,** add 1-2 light, visible stair hazards that knock the top pearls off a stack: a sweeping current, or a crab patrol. That gives Speed and Strength runs some tension without jumps.
  - **Chalkboard: upheld.** Low contrast fights the ocean thumbnail.
  - **Museum: upheld.** It's a new long-term system, and Collection plus the best-drop board cover it.
  - **Lives: upheld.** They don't fit an incremental game, and losing part of your stack is the visible loss.
- **[USER] lessons, fitted to a simulator:**
  - High Tide every 5 min, with a countdown, a winner and a podium ✓
  - saved Shells and a shop ✓
  - PvP: Crown Perch and bump steals ✓
  - a readable aim: visible slot values, glowing golden pegs, the timed rail ✓
  - every peg hit scores ✓
  - rare Mystery Clams and power-ups ✓
- **Watch in pre-production:**
  - **Physics cost.** Server-simulated pearls need the 40-pearl cap and stuck-pearl handling, so the advisor should check the approach.
  - **Bumping.** Make sure bumps can't be chain-farmed on low-level players.
  - **"Plinko" stays out of every name and text.**
- **Verdict:** approved for rating.
- **Try 2 review:** approved for re-rating. **Economy flag for Phase 2:** the target odds are per pearl. A well-timed gold pearl has about a 1-in-80 chance at ×1,000 and ×3, which is worth about ×37 per pearl on average. That beats the ×25 centre clam, and a 40-pearl stack would hit the jackpot almost every trip. The game-designer must make the jackpot rare per *trip* (for example, about one gold pearl per drop, or odds tuned to the stack size) so that it stays a jackpot.
