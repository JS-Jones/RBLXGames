# Pitch: Cliff Drop Tycoon

## Source
- **Roll:** Explore the whole map / A sewer system / Shop management / Marble and gold / You bounce off everything / A hidden mini-game in the lobby / Racing league with seasons
- **Queued idea (core):** "Let's work on game 5 now. I want this to a sort of replica of game 2, but we are going to move more toward a tycoon builder sort of style. Player lives on the edge of a mountain. That side of the mountain is where they can drop the ball just like how they do in game 2. The difference is that player always starts at the top and is unlocking pegs, peg types, bottom multipliers, etc. players have to also scavenge for balls. Idk how that would work whether that entails mining rocks and the rocks produce a ball in a machine? Still use stereotypical stepping buttons on the ground to unlock stuff. Generate game plan- I'll approve plans for now"
- **Inspiration used:** game 002 (catalog + owner notes): the drop feel (every peg collides and scores, the falling camera, the live tally, the total slam, the jackpot freeze), the board elements (bumper, spinner, splitter, portal, gold peg), the moving gem rings, bin values shown on the bins, the two-arm overhead carry the owner liked, honest monetization, a fast early game. Kit v2 covers prestige, milestones, events/FEVER, offers, Robux, boards, invites and the HUD. Market check: tycoons are still one of Roblox's biggest genres ([lootbar 2026](https://lootbar.gg/blog/en/the-best-roblox-tycoon-games-of-2026.html), [rowatcher](https://rowatcher.com/news/tycoon-games-the-genre-that-built-roblox-and-still-hasn-t-peaked)). Mining-to-factory tycoons (Miner's Haven, Mining Factory Tycoon) prove the ore-to-machine loop, and nobody owns "peg-drop tycoon".

## Candidates (all keep the owner's core: your own cliff plot, start at the top, step-on buttons, earned balls)

**1. Cliff Drop Tycoon: mine, forge, drop, and build your board down the mountain.**
- **Hook:** your peg board is carved into the cliff below your plot, and every row you buy pushes the bins deeper, so each drop falls further and pays more.
- **Uses:** explore (the goal is to reach the valley floor), marble and gold (the look of the board and balls), bounce (you dive down your own board), hidden mini-game (a secret cave). **Drops:** sewer, shop management, racing league.
- **30 s loop:** whack a glowing rock, carry the ore to the Forge, balls roll into your chute, step on DROP, the camera falls with the balls, the bins pay, step on the next button.
- **Risk:** six boards' worth of ball physics. The fix is 002's representative-ball scheduler with a per-plot cap.

**2. Eruption: a shared volcano rains rocks on everyone's plot.**
- **Hook:** every 45 s the volcano in the middle erupts and showers lava rocks across all plots, and you scramble to grab the best ones before they cool.
- **Uses:** explore, bounce, marble and gold. **Drops:** sewer, shop management, racing, hidden mini-game.
- **Loop:** wait for the eruption, scramble, forge, drop, build.
- **Risk:** your supply depends on a timer and on luck, so there is dead time between eruptions and grabbing feels unfair. AFK is weak, and it pushes PvP-ish stealing the owner rejected in 002.

**3. Dig Drop: you dig the board out of solid rock yourself.**
- **Hook:** the cliff below you is solid stone blocks. Every block you mine gives ore (balls) and opens space, and buttons place pegs into the space you've dug.
- **Uses:** explore, sewer (the dug tunnels become pipe-like chutes), marble and gold. **Drops:** bounce, shop management, racing.
- **Loop:** dig a block, get ore, forge, drop through your tunnels.
- **Risk:** hundreds of destructible blocks per plot blow the 6,000-part budget. Mining also becomes the whole game (a chore), and the early game is slow.

## The pick: Cliff Drop Tycoon (candidate 1)
- **Hook:** "Mine rocks to make balls, drop them down your own mountain, and build your board deeper until it reaches the bottom."
- **World:** a chunky low-poly mountain with **6 plots in a ring around one shared summit**. Each plot is a flat ledge on one face of the mountain, and its drop board is that face. The board is a **polished white marble slab set into the rock, with gold pegs and gold-trimmed bins**, so it reads clearly against grey stone and green pines in a thumbnail.
- **(1) Ball supply, without the chore:**
  - **Rocks:** 4 rock nodes on your plot, 10-20 studs from the **Forge**. A pickaxe tool (tap or click) breaks a rock in 3 hits. Rocks respawn in 8 s.
  - **Carry:** each rock drops one ore chunk, carried overhead with 002's two-arm carry. Strength stacks more chunks. Drop the ore in the Forge hopper and 1.5 s later **N balls roll out** into the chute at the cliff lip.
  - **Variable reward:** ore has visible tiers you can read from range by glow: Stone, Iron, Gold, Crystal, and a rare **Geode** that cracks into a random rare ball (Rainbow, Splitter, Magnet). Rare balls fill a **Marble Collection** book (Kit Collection).
  - **Automation, built with buttons:** Auto-Drill on a node, then a conveyor to the Forge, then Forge Speed and Balls-per-Ore, then **Auto-Drop**. A late plot runs AFK, and mining by hand stays worth doing because only hand-mined rocks can roll Geodes.
- **(2) Why start at the top:** the board is the whole cliff, but your **Catch Ledge** (the bin row) starts only 60 studs down.
  - **Extending down:** each "Extend Down" button drops the Catch Ledge one zone lower with a rumble and a camera ride, and opens new peg rows above it. The 6 zones are Snowcap, Pine Ridge, Waterfall, Crystal Cave, Magma Roots and Gold Valley.
  - **Deeper pays more:** every peg hit adds value, deeper zones show bigger multipliers on their bins, and each zone unlocks a new peg type (bumper, spinner, splitter, portal, then the zone's gem ring).
  - **The goal:** the fall camera literally falls further, and the long-term goal is visible all game: **reach the Gold Valley Vault at the bottom** (this is the roll's "explore the whole map").
- **(3) The twist as a rule, "you bounce off everything":** going down is a **Cliff Dive**. You jump off your plot and bounce down your own pegs like a ball (bouncy pegs, no fall damage, funnel rails keep you on the board). A **human drop that lands in a bin pays out**.
  - **Deeper buttons:** they sit on the Catch Ledge, so building deeper means diving. A one-tap **Cliff Lift** brings you back to the top. No jumps are needed to go up.
  - **The decision:** dive now to cash in and press deeper buttons, or keep mining.
- **First 60 seconds:**
  1. Spawn at the summit edge with a dizzying view of the empty cliff, where locked rows glow as outlines down to the valley.
  2. An arrow points at a pulsing rock. Three taps crack it into a guaranteed **GOLD ore**.
  3. Carry it 10 studs to the Forge, which spits out 5 gold balls.
  4. Step on DROP. The camera falls with the balls through 3 sparse rows, and they hit the bins for about 50 Gold with a slam.
  5. The first button (10 Gold) builds 4 pegs that fly in and clamp onto the cliff.
  6. By about 0:45 the "Extend Down" button is affordable. The ledge plunges, and the HUD says "Dive down to your new ledge!" You jump off and bounce down your own pegs into a ×5 bin.
- **Social:** neighbours' boards sit side by side, so you watch their balls fall while you mine. Every few minutes a **Mother Lode** lands on the shared summit (Kit Events): everyone hits it, and loot is split by hits. Co-op hits fill the Hype Meter, which triggers **FEVER**. Top-10 boards: Deepest Board, Best Drop. Plots wear the owner's prestige flag. There is no PvP and no stealing (owner taste from 002).
- **(5) Prestige, "Avalanche":** once you reach Gold Valley, hit the Avalanche button. Every peg shakes loose and tumbles down the mountain (the server sees it), and you restart at the top with a permanent ×multiplier (Kit Prestige). You keep the Collection and your best pickaxe skin. Each Avalanche also re-skins your plot's banner tier.
- **Hidden mini-game (roll bonus, kept small):** a secret cave behind the Waterfall zone, reached only by diving. It holds a one-shot daily **Golden Drop** mini-board that pays a Geode.
- **Kit usage:** no rounds (tycoon/sim, like 002). Kit Events supply the 5-min server events (Gold Rush with all-gold ore, Meteor Shower, Mother Lode). Currency **Gold**, saved. The Shop holds ball skins, ball trails and pickaxe skins. Collection is the Marble book. Kit also supplies Milestones/Goals, Daily, Offers, Robux (product list for the owner to decide), Boards and Invites. No new long-term systems.
- **Dropped:**
  - **Sewer:** the owner set the setting (a mountain), and grime clashes with the snow-to-gold descent.
  - **Shop management:** the tycoon already is the management layer, and a second sell-the-balls economy would delay the drop payoff.
  - **Racing league seasons:** competitive seasons fight the owner's co-op taste from 002 and would be a new long-term system.
- **Scope cuts:** fixed peg slots (no free placement), one board column per plot, 6 zones of about 4 rows each, at most 40 simulated balls per plot (with 002's weighted representatives).
- **Why popular:** the thumbnail is a gold-and-marble peg board hanging down a huge mountain with balls pouring out. It's a tycoon (a top genre) plus plinko payoffs, which nobody else combines.
- **Why addictive:** each ore is a tiny gamble (Geodes), and each button makes the very next drop visibly bigger. "One more row" pulls you deeper toward the Vault, and Avalanche restarts the climb down.
- **Roblox description:** "Build the deepest ball drop on the mountain! Mine glowing rocks, carry ore to your Forge and watch it pour out balls. Drop them down YOUR cliff and watch them bounce through gold pegs into multiplier bins. Step on buttons to add pegs, bumpers, spinners, splitters and portals. Push your board deeper, from Snowcap to Gold Valley, so every drop falls further and pays more. Dive off your cliff and bounce down your own board! Crack rare Geodes for Rainbow, Magnet and Splitter balls and collect them all. Build drills and conveyors so your tycoon runs itself. Team up on the Mother Lode, fill the Hype Meter for FEVER, and trigger an AVALANCHE to restart stronger. How deep can you go?"

## Producer review
**Pick approved (Producer, 2026-12-17)**, with these changes for the plan and pre-production:
- **Drops reviewed.** *Sewer:* accepted, because the owner fixed the setting. *Shop management:* accepted, because the tycoon is already the management layer. *Racing league seasons:* accepted as a drop, but its useful part comes back as a **weekly "Deepest Drop" board** (Kit Boards with a weekly key). That gives a light competitive pull with no new system and no PvP. None of the drops would have made the game more unique done well. The kept roll elements (marble and gold, bounce, the hidden cave) all fit.
- **Buttons stay at the top.** The tycoon's step-on buttons all live on the summit plot, as a growing pad path the owner expects ("stereotypical stepping buttons"). The Cliff Dive becomes an **optional** fast trip with its own payout, so the core loop never forces a dive. Each zone's ledge gets a one-time **zone chest** reward, which keeps "explore the whole map".
- **Physics risk.** A human bouncing down pegs is the riskiest new piece. Use simple server-side knockback pads with funnel rails, no ragdoll, and keep it in M2. M1 is mine → forge → drop → buttons → extend down.
- **The ball sim is 002's deterministic path replay**, so the "6 boards of physics" risk is CPU for path sims, not physics. Keep 002's per-pour cap and representatives, plus a per-server cap.
- **Every peg collides** (002 owner rule): new peg types must go through the same sim collision test as 002.
- **Early pacing (002 rule):** first Extend Down by about 1 min, zone 3 by about 10 min, Gold Valley around 60-90 min, first Avalanche at about that point.
