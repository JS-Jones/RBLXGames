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

## The pick: Pegfall (candidate 1, try 2: sharpened after the rating)
- **Hook:** "Pour a tower of pearls into a giant sea-tower peg machine and time your drop for the drifting ×1,000 Jackpot Clam."
- **Core loop (20-25 s):** scoop pearls at the Pearl Pile. Your stack shows on your head, and Strength sets its size. Climb the spiral stairs (Speed sets how fast) and step onto the **Tide Rail**. Hold **DROP** and your stack **pours out as a pearl storm** at 8 pearls/s while the rail keeps moving, so it sprays across the board. Then ride the **Current Slide** back to the Pile in about 4 s. The first payout comes within 20 s of spawning.
- **The drop (the product):** the camera pulls back to frame the whole swarm, not just one pearl. A live tally climbs as pegs plink (+12, +40, +300...), and **every peg hit scores**. It ends in one big total slam with a screen shake, a sound that gets bigger with the total, and the best single pearl called out. Bigger stacks pour longer and louder. The pegs are tuned into readable lanes so that your drop point matters. Above the stack cap (25 physical pearls) you carry **Mega Pearls** (each worth 5 pearls), so the storm stays dense and the physics stays cheap.
- **The twist as a rule (a choice every trip):** the rail **never stops**. A faint drop line under you shows where your pearls will enter. The **Golden Gate**, a glowing ring in the top peg rows, moves to a new lane every 60 s. Pearls that pass through it turn gold (×3) and are the only ones that can win the **Jackpot Clam**: a narrow ×1,000 cup with a pulsing neon sign that drifts side to side along the bottom row and is visible from spawn. You can dump your stack now, or ride on and wait for the gate to line up with the clam, risking a bump. Target odds: about 1 in 80 for a gold pearl that's timed well, and about 1 in 400 for an untimed one. The 11 normal clams pay ×0.5 at the edges up to ×25 in the centre, and Slot Power upgrades all of them except the Jackpot Clam, which stays at ×1,000.
- **Used:** **Ocean** (a deep-navy haze with neon coral and jellyfish lights: loud contrast, built from Parts and Neon). **Twist** (the rail plus the gate). **King of the hill** (the Crown Perch rides the rail: holding it gives a crown and ×2. BUMP is a touch button with a 6 s cooldown that only works on the rail). **Keep everyone happy** (each drop fills the server's Octopus Mood meter, and when it's full everyone gets a 30 s ×2 Frenzy).
- **Dropped:** **Obby** (no jumps; the stair hazards below give the danger instead). **Chalkboard** (low contrast fights the thumbnail). **Museum** (a new system; Collection plus the best-drop board cover it). **Lives** (don't fit an incremental game; losing pearls is the visible loss).
- **Danger and drama:** a bump bursts the victim's top third into the board in the bumper's trail colour, with a "STOLEN by X!" banner and a live steal count. Those points go to the bumper. On the stairs there are 2 light, visible hazards with no jumps. A **Sweeping Current** crosses one landing on a timer, glowing for 1 s first. A **Neon Crab** patrols the upper landing. Each knocks off your top 3 pearls, which tumble back down the stairs. After any loss you get 5 s of immunity (a bubble shield), so nobody can be chain-farmed.
- **Training without dead time:** each step climbed with a stack gives Speed XP, and the weight you carry gives Strength XP. The Anchor Lift and the Current Runner are optional booster stations that train at 2× the climb rate, never the main grind. Higher drop ledges unlock with Speed and pay a value bonus.
- **First 60 seconds:** spawn facing the 120-stud glowing machine as other players' storms rain down, with the ×1,000 sign drifting. An arrow points to the Pile. You grab 1 pearl and take a short climb to the first ledge (a third of the way up). On the rail, DROP, and a tally climbs to ×3. The **instant first upgrade** (Strength 2) is affordable. Slide down and go again with 2 pearls.
- **PvP / social:** Crown fights, steals, the Mood meter Frenzy, and many players' storms falling together.
- **Timed event:** **High Tide** every 5 min (Kit `Rounds`: lobby 240 s, round 60 s, results). It has a HUD countdown. The centre clam becomes ×100, the Jackpot Clam slows down, and the Crown pays ×3. The player with the most points during High Tide takes the podium and bonus Shells. Normal play never pauses.
- **Kit usage:** `Currency` = Shells (saved, earned from every landing). Upgrades are a small leveled panel: Slot Power, Ball Value, Peg Bonus, Golden Gate Size. `Shop` holds trails and pearl skins. `Collection` holds **Sea Buddies** from rare Mystery Clams (1 in 40 landings, plus every jackpot), in 5 rarity tiers with % value bonuses and 3 equip slots. `Score` keeps the best single drop, the total and Dive level. `Daily` provides the streak. **Prestige = "Dive Deeper":** reset Shells and upgrades for +50% permanent value per level and a badge over your head. That is the one new system.
- **Physics:** the server simulates the pearls (network owner nil, and pearls don't collide with each other through a collision group). Cap 40 live pearls per player and 120 per server, with any extra queued into the stream. A pearl stuck for 10 s gets nudged, then lands in the nearest clam. Clients render only effects and the camera.
- **Why popular:** a pearl storm, a tower on your head and a real ×1,000 make a clip and a thumbnail anyone understands. Steals and Crown fights get friends to call each other over.
- **Why addictive:** a 20-25 s trip ends in a swelling tally with jackpot variance. The moving gate, a cheap next upgrade, rare buddies and the High Tide countdown always give you "one more drop".
- **Roblox description:** Carry glowing pearls up the giant sea-tower and pour them into Pegfall, the biggest peg machine under the ocean! Every coral peg pays out, and the clams at the bottom multiply everything. Ride the never-stopping Tide Rail and time your drop through the moving Golden Gate to hit the drifting x1,000 JACKPOT CLAM! Train Strength by carrying bigger stacks and Speed by racing up the stairs, but dodge the sweeping current and the neon crab. Grab the Crown Perch for double points, and watch out: other divers can bump you and steal your pearls! Fill the Octopus Mood meter for a server Frenzy, catch HIGH TIDE every 5 minutes, hatch rare Sea Buddies, upgrade your clams, and Dive Deeper to prestige. How big can your pearl storm get?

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
