# Owner notes on game 005 (binding; they override the general [USER] lessons for this game)

## Current binding rules (the Producer keeps this block current; agents read only this)
- NAME: **Rock Tycoon**. (2026-12-17)
- SINGLE PLAYER: one player per server; the whole mountain edge is yours. Global leaderboards allowed. (2026-12-17)
- A tycoon spin on game 002 (Mega Ball Drop): reuse its drop feel. The drop board is the cliff below the player's edge, and balls fall all the way to the bottom. (2026-12-17)
- BINS ARE ALWAYS AT THE BOTTOM. Upgrades raise bin multipliers and SPLIT bins into more bins (no moving the bin row). (2026-12-17, supersedes "Extend Down")
- START: spawn next to a platform holding 3 balls; pick them up, carry them to the cliff and drop them through a few basic pegs to the bottom. (2026-12-17)
- FIRST BUYS: pickaxe, tank and furnace. Chain: tank → furnace → long conveyor → the ball platform. (2026-12-17)
- MINING: a small rock vein near the edge gives 3 rocks; LIMITED BACKPACK; carry the rocks to the tank, which feeds the furnace one at a time; the furnace makes balls. (2026-12-17)
- CONVEYOR MULTIPLIERS (upgraders on the belt) make the balls worth more. (2026-12-17)
- BOARD UPGRADES one at a time, like a tycoon: pegs, peg types, peg quantity, bins. Classic step-on ground buttons. (2026-12-17)
- LIMITED ROCK VEINS on the edge; upgrades unlock NEW AREAS with more veins. (2026-12-17)
- GOAL: $1 TRILLION (about 2 hours of play) to REBIRTH. The game is meant to be CHALLENGING. (2026-12-17)
- VEINS NEVER GROW BACK: each area has a fixed number of rocks. Players trek rocks from new areas back to the tank. Backpack and pickaxe upgrades exist. (2026-12-17)
- LATE GAME: new ways to produce balls (water balls and other elemental balls), built at the core area (by the tank/furnace). (2026-12-17)
- Game 002 owner lessons carry over: every peg collides, UI never overlaps on any device, honest monetization (purchase signs, guardrailed can't-afford prompt). (2026-12-17, via lead)
- SOFTLOCK: tune each area's rocks so the next area is always affordable; the safety net (platform refills 3 starter balls) is a LAST RESORT only (no rocks, no balls, nothing affordable, nothing left to mine). (2026-12-17)
- Approved answers: late automation = platform-to-cliff belt after ~$1B plus the elemental producers (mining/trekking stay manual); no Ride the Drop; rebirth = permanent x2 money; the studio designs products, created at ship only with the owner's go-ahead. (2026-12-17)
- The DROP must keep game 002's satisfying sounds and visuals (plinks, camera, tally, slam). Low poly is fine for most areas. Build as complete a game as possible. (2026-12-17)
- PRIORITY NOW: a playable, COMPLETE version as soon as possible. Skip details and small things not needed for core play, but EVERYTHING MUST WORK. (2026-12-18)
- Gate A APPROVED. Gates B and C WAIVED: "Begin production and make your own best decision." (2026-12-17)

## Log (verbatim, dated, newest at the bottom; history only)

### 2026-12-17, new game request (relayed by the lead)
> Let's work on game 5 now. I want this to a sort of replica of game 2, but we are going to move more toward a tycoon builder sort of style. Player lives on the edge of a mountain. That side of the mountain is where they can drop the ball just like how they do in game 2. The difference is that player always starts at the top and is unlocking pegs, peg types, bottom multipliers, etc. players have to also scavenge for balls. Idk how that would work whether that entails mining rocks and the rocks produce a ball in a machine? Still use stereotypical stepping buttons on the ground to unlock stuff. Generate game plan- I'll approve plans for now

What it means: see the binding rules above. Gate A deliverable is a 1-2 page plain-language game plan (design/plan.md).

### 2026-12-17, Gate A reply to the plan
> Single player game.

What it means: one player per server, so the whole mountain is the player's own. Out: the 6-plot cliff, neighbours' boards, co-op events, the Hype Meter shared by players, server toasts and invites. Kept: solo server events and FEVER (from your own hits), global leaderboards (across servers). Plan updated; still awaiting approval of the rest.

### 2026-12-17, Gate A: major redesign (verbatim)
> I think it needs major redesign. The bins should always be at the bottom, but there can be upgrades that allow the bins to have a higher multiplier/ split into more.
>
> Player spawns in with a platform that has 3 balls on it. Player picks up those balls and heads to the cliff and drops them down the cliff which has some basic pegs and it goes all the way to the bottom. After it does, the player uses the money to buy a pickaxe, tank, and furnace. Tank connects to furnace which connects to the platform via a long conveyor belt where the balls drop. Player uses that pickaxe to mine a small rock near the core edge that gives them 3 rocks. The player has a limited backpack space and picks up all 3 and then puts it into the tank which feeds it one at a time into the furnace and hence producing more balls for the player to produce. Player uses those balls to drop again and get more money. Using that money they can buy multipliers on the conveyor belt to make the balls better. We they also have the option to make the dropper pegs, peg types, quantity, etc all better, one at a time just like in a tycoon.
>
> There is a limited number of rock veins in the edge, but some upgrades will unlock new areas with more rock veins. So on and so forth. The ultimate goal is to get 1 trillion dollars (around 2 hours of gameplay) to rebirth. The game is meant to be challenging.
>
> Name is: rock tycoon

What it means: the Try 2 pick (Extend Down, zones that move the bins, Ride the Drop, mining straight into the Forge) is replaced by this design. Rules are in the binding block above. plan.md is rewritten around it.

### 2026-12-17, Gate A reply to plan v2 (verbatim)
> Veins don't grow back. There is a limited number of rocks and player need to trek with the rocks they find in the new areas back to the tank. But there are backpack and pickaxe upgrades.
>
> Eventually there will be different ways to produce balls like water based balls or other elemental balls but those are late game and at the core area.

What it means: rocks are a finite resource per area (no regrowth). Distance is the challenge: areas get further from the tank, and the backpack and pickaxe upgrades make the trek pay. Late game adds elemental ball producers (water and others) at the core area. plan.md is updated.

### 2026-12-17, Gate A approval (verbatim)
> I agree with your first suggestion but only give the safety net as last case scenario
>
> Agree with rest of points. Begin production and make your own best decision. If you run out of usage, set a set a scheduled task to continue production when it comes back. Please build as complete a game as possible. Low poly is fine for most areas. I still want the satisfying noise and visuals from the first game when we drop.

What it means: plan v2.1 is approved with the recommended answers, and the safety net is a last resort only. Gates B and C are waived; the Producer decides. A scheduled resume continues production after usage limits. Full game; low poly is fine; the drop keeps 002's sounds and visuals.

### 2026-12-17, playtest (verbatim)
> No playtest needed, keep going

What it means: Gate C is waived (confirmed). The build runs straight through to ship.

### 2026-12-17, inspiration (verbatim)
> The closest relation to this game is water tycoon on Roblox if you need inspiration

What it means: use the Roblox "Water Tycoon" style of game as a genre reference (its pad flow, pacing, how producing and carrying a resource feels). Use it for feel and pacing only: everything in Rock Tycoon stays original (no copied names, layouts, art or text).

### 2026-12-18, priority (verbatim)
> I want your to build a playable and complete version as soon as possible don't worry about the details or the small things that aren't necessary for core play but make sure everything works

What it means: finish what's in flight that affects play, cut the review's polish items (poster render, mountain peaks, ghost rows, rebirth curve, more rock cuts), run the full regression, then ship: store page, Public on slot 3.

### 2026-12-19, products (verbatim)
> Not now

What it means: don't create the Robux passes or products. They stay designed in store/products.json (ids 0), and the Robux UI stays hidden.
