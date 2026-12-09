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

## The pick: Pegfall (candidate 1)
- **Hook:** "Carry a tower of pearls up a giant sea-tower, ride the never-stopping rail, and drop them all into the ×1,000 clam."
- **Core loop (30 s):** scoop pearls from the Pearl Pile (the stack is visible on your head, and Strength sets its size), climb the spiral stairs (Speed sets how fast) and step onto the **Tide Rail**. Tap **DROP** to release the whole stack. The camera follows your lead pearl down 9 rows of coral pegs. **Every peg hit scores** (+peg bonus, a pop and a flash) and **golden pegs** double that pearl. Pearls land in 11 clam slots (×0.5 on the edges up to ×25 in the centre, upgradeable) for value × slot, with a big floating number. It's fun on its own because the payoff is a burst of pearls and a chain of plinks, and you aimed it yourself.
- **The twist as a rule:** the Tide Rail is a moving walkway across the top that **never stops**. You can't stand still above the jackpot. You have to time your drop, and if you hesitate the rail dumps you at the far end with your stack still on you. This turns "random" into readable aim: the slot values are visible, and the golden pegs glow.
- **Used:** **Ocean** (a deep-navy haze with neon coral and jellyfish lights: loud contrast, built from Parts and Neon). **Twist** (the Tide Rail). **King of the hill** (the Crown Perch: one spot on the rail moves with it, and holding it gives you a crown and ×2 drops; anyone can take it with BUMP, a touch button with a cooldown that only works on the rail. A bumped player loses the top third of their stack into the board, and the bumper earns those points. This is the real risk, and you choose to take it). **Keep everyone happy** (each drop fills the server's Octopus Mood meter, and when it's full everyone gets a 30-second ×2 Frenzy, which is co-op).
- **Dropped:** **Obby** (carrying through jumps punishes the core loop on mobile, and the stairs should be the Speed fantasy, not a skill check). **Chalkboard** (low-contrast grey that fights the ocean and the thumbnail). **Museum** (a new long-term system. The Kit's Collection and the all-time best-drop board cover the "brag" role). **Lives** (they don't fit an incremental game. Losing your stack to a bump is the visible loss).
- **First 60 seconds:** spawn facing the glowing 120-stud machine while other players' pearls rain down. An arrow points to the Pearl Pile, and you grab 1 pearl. The stairs are short at the start because the first drop ledge is at a third of the height (higher ledges unlock with Speed and pay more per ball). You ride the rail, DROP, watch the fall and land ×3, and the **instant first upgrade** (Strength 2) is affordable. Second trip: 2 pearls, and so on.
- **PvP / social:** the Crown Perch fights, stealing a stack by bumping, the server-wide Mood meter Frenzy, and pearls from many players falling together.
- **Timed event (the round, fitted to a simulator):** **High Tide** every 5 minutes, with a visible countdown on the HUD and a sign on the machine. For 60 seconds the centre clam becomes ×100 and the Crown is worth ×3. The player with the most points during High Tide wins the podium and bonus Shells. Kit `Rounds` runs it (lobby 240 s, round 60 s, results), and normal play never pauses.
- **Kit usage:** `Currency` = Shells (saved, earned from every landing and from High Tide). Upgrades are a small leveled panel: Slot Power, Ball Value, Peg Bonus, Golden Pegs. Strength and Speed train by tapping at the Anchor Lift and the Current Runner, and every climb also gives some XP. `Shop` holds trails and pearl skins. `Collection` holds **Sea Buddies**: a rare Mystery Clam (about 1 in 40 landings, plus every jackpot) hatches a buddy in one of 5 rarity tiers that gives a % value bonus, with 3 equip slots. `Score`/leaderboards track best single drop, total, and Tide level. `Daily` provides the streak. **Prestige = "Dive Deeper":** reset Shells and upgrades for +50% permanent value per level and a Tide badge over your head. That is the one new system.
- **Physics:** the server simulates the pearls (network owner nil, pearls don't collide with each other through a collision group). Cap 40 live pearls per server, with any extra queued as a fast stream. A pearl stuck for 10 s gets nudged, then auto-lands in the nearest slot. Clients only render effects and the camera.
- **Why popular:** a huge glowing machine, a tower of balls on your head, and a giant multiplier number make a thumbnail anyone understands. Stealing the crown and the Frenzy give kids something to call their friends over for.
- **Why addictive:** each trip lasts about 30 s and ends in a number-go-up payout with jackpot variance. A cheap next upgrade, rare buddies and the High Tide countdown always give you "one more drop".
- **Roblox description:** Carry glowing pearls up the giant sea-tower and drop them into Pegfall, the biggest peg machine under the ocean! Every coral peg you hit pays out, golden pegs double your pearl, and the clams at the bottom multiply everything, all the way up to x25 (or x100 during HIGH TIDE!). Train Strength to stack more pearls on your head and Speed to race up the stairs. Ride the never-stopping Tide Rail and time your drop. Grab the Crown Perch for double points, but watch out: other divers can bump you and send your pearls tumbling. Fill the Octopus Mood meter with your server for a Frenzy, hatch rare Sea Buddies from Mystery Clams, upgrade your slots, and Dive Deeper to prestige for permanent boosts. How high can your drop go?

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
