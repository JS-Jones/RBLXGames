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

## The pick: Cliff Drop Tycoon (candidate 1), Try 2
**Try 2 (what changed after the 7/10 rating):**
- **Faster supply:** balls in under 3 s, and the first fall within 15 s.
- **Ride the Drop is the twist again:** you dive with your pour, steer, and a bin landing multiplies the whole pour.
- **Short drops:** every drop is capped at 6-8 s, with plunge speed through cleared zones and overlapping pours.
- **One curved cliff:** plots sit side by side on a single arc, so you can see your neighbours' boards.
- **Jackpots:** every zone has a jackpot bin, and gold pegs can crack.
- **Producer review folded in:** all buttons on the summit, no dive ever needed, zone chests, a weekly Deepest Drop board, M1/M2 split.

- **Hook:** "Mine rocks to make balls, pour them down your own mountain, then jump off and RIDE your pour into the jackpot."
- **The one thing no other Roblox tycoon has:** **you ride your own production line.** Your factory's output is a waterfall of balls down a cliff, and you can dive into it as one more ball and steer it, so your aim multiplies everything your tycoon just made.
- **World:** a chunky low-poly mountain with **6 plots side by side along one long curved cliff** (an amphitheatre arc facing a valley).
  - **Boards:** each plot's drop board is the cliff face below it, a **polished white marble slab with gold pegs and gold-trimmed bins**. From any plot you see every neighbour's board, pours and riders.
  - **Depth at a glance:** each board has a giant **depth gauge and zone banner** at its top.
- **(1) Ball supply, tap to balls in 3 s or less:**
  - **Mining:** 4 glowing rocks sit within 8 studs of the **Forge**, which stands right at the chute on the cliff lip. A pickaxe (tap or click) breaks a rock in 3 hits.
  - **Crit:** a **CRIT** (15%) gives a big flash, a shake and 2x ore.
  - **Carry and deposit:** ore lands straight onto your overhead carry stack (002's two-arm carry is the visual). It **auto-deposits** when you're within 8 studs of the hopper, and balls start streaming 0.5 s later at about 10 balls/s.
  - **Variable reward:** ore tiers you can read by glow from range (Stone, Iron, Gold, Crystal). A hand-only **Geode** gets a big rarity-coloured crack reveal and gives a rare ball (Rainbow, Splitter, Magnet) for the **Marble Collection** (Kit Collection).
  - **Automation by buttons:** Auto-Drill, then a conveyor, then Forge Speed and Balls-per-Ore, then Auto-Pour. That gives AFK income, while hand-mining keeps the crits and Geodes.
- **(2) Why start at the top:**
  - **Extending down:** the board is the whole cliff, and your **Catch Ledge** (the bin row) starts 60 studs down. Each **Extend Down** button (a summit pad) plunges the ledge one zone lower with a rumble and a camera ride, and adds new rows. The 6 zones are Snowcap, Pine Ridge, Waterfall, Crystal Cave, Magma Roots and Gold Valley.
  - **What deeper gives:** more peg hits, bigger bin multipliers, a new peg type per zone (bumper, spinner, splitter, portal, gem ring) and a **zone chest** on each ledge.
  - **The goal:** the Gold Valley Vault is visible from minute one.
  - **Server toast:** "Ann reached Crystal Cave!"
- **(3) The twist as a rule, "you bounce off everything" (Ride the Drop):** the **RIDE pad** sits beside the DROP pad. Step on it, and your pour releases while you jump in with it.
  - **Steering:** you bounce down the same pegs (server knockback pads and funnel rails, no ragdoll) and steer left and right (A/D or on-screen arrows).
  - **Rider-only pickups:** gold pegs and gem rings that only a rider collects.
  - **Landing:** the bin you land in **multiplies the whole pour** (×2, ×5 in the centre, ×10 in a jackpot bin).
  - **The decision every pour:** ride for the multiplier, or stay up top mining and stacking the next pour?
  - **Never required:** a normal DROP never needs a dive. After a ride, a one-tap **Cliff Lift** returns you to the summit in 2 s.
- **Jackpots in every drop:**
  - **Jackpot bins:** each zone's bin row has one small glowing **jackpot bin** (×25 to ×100) that slides along the row, like 002's cup, so near misses are visible.
  - **Cracking pegs:** gold pegs have a small chance to **crack** for a bonus burst, and the chance rises with depth.
  - **The jackpot hit:** the screen holds for 0.6 s with a white flash, then a server-wide toast.
- **(4) Drops stay 6-8 s at any depth:**
  - **Plunge:** balls and the camera run at normal speed through the newest zone and **plunge** with speed lines through zones you've already cleared, so wall-clock time is capped at 8 s.
  - **Overlapping pours:** you can pour again while one is falling, so a deep board looks like a waterfall of payouts.
  - **The sim:** 002's deterministic path replay with per-pour and per-server caps. Every peg, jackpot bin and rider ring passes 002's collision test.
- **First 60 seconds:**
  1. **0:00** Spawn on the summit, looking down the empty marble cliff with locked rows outlined to the valley.
  2. **0:03** An arrow points at the pulsing rock. Three taps give a guaranteed CRIT and **GOLD ore**.
  3. **0:08** The ore auto-deposits, and 5 gold balls stream out.
  4. **0:10** Step on DROP. The camera falls, every peg flashes and the jackpot bin glides past.
  5. **0:15** The bins slam about 50 Gold.
  6. **0:25** The first pad builds 4 pegs that fly in and clamp onto the cliff.
  7. **0:45** The RIDE pad lights up with "Jump in with your balls!" You bounce down with your pour into the ×5 centre bin, and the pour pays ×5.
  8. **0:55** The Cliff Lift brings you back. Extend Down is nearly affordable.
- **Social:**
  - **Watching:** neighbours' pours and riders are visible side by side.
  - **Mother Lode:** every few minutes a Mother Lode lands on the shared summit (Kit Events). Everyone mines it, and loot is split by hits.
  - **FEVER:** co-op hits fill the Hype Meter, which triggers FEVER.
  - **Boards:** a **weekly Deepest Drop** board and an all-time Best Pour board (Kit Boards).
  - **No PvP and no stealing.**
- **(5) Prestige, "Avalanche":** at Gold Valley, step on AVALANCHE. Every peg on your board shakes loose and tumbles down the mountain while the whole server watches and gets a toast. You restart at the top with a permanent multiplier (Kit Prestige), and you keep the Collection, your skins and a new banner tier.
- **Hidden mini-game (roll bonus):** a secret cave behind the Waterfall zone, reachable only by riding a pour through a hidden gap. It holds a one-shot daily **Golden Drop** mini-board that pays a Geode.
- **Kit usage:** no rounds (tycoon/sim). Kit Events supply Gold Rush, Meteor Shower and Mother Lode. Currency **Gold**, saved. The Shop holds ball skins, rider trails and pickaxe skins. Kit also supplies Collection (the Marble book), Milestones, Daily, Offers, Robux (the owner decides the products), Boards and Invites. No new long-term systems.
- **Milestones:** M1 is mine → forge → drop → buttons → extend down → jackpot bins. M2 is Ride the Drop and the Cliff Lift, then the cave.
- **Dropped:**
  - **Sewer:** the owner set the mountain.
  - **Shop management:** the tycoon is already the management layer.
  - **Racing league seasons:** competitive seasons clash with the owner's co-op taste and would be a new system. Their useful part survives as the weekly Deepest Drop board.
- **Scope cuts:** fixed peg slots, one board per plot, 6 zones of about 4 rows each, capped simulated balls.
- **Why popular:** the thumbnail is a kid riding a waterfall of gold balls down a marble-and-gold mountain board toward a glowing ×100 bin. It's a tycoon (a top genre) plus plinko, and neighbours' boards are always in view.
- **Why addictive:** a crit or a Geode in every few taps, a sliding jackpot bin in every drop, and a "ride or mine?" call on every pour. Every button makes the next drop visibly bigger, the Vault pulls you deeper, and Avalanche restarts the run.
- **Roblox description:** "Build the deepest ball drop on the mountain! Mine glowing rocks (land a CRIT for double ore!) and your Forge pours out balls in seconds. Drop them down YOUR cliff through gold pegs into multiplier bins, then RIDE THE DROP: jump in with your balls, steer through rider-only gold rings and land in a bin to multiply the whole pour! Step on buttons for pegs, bumpers, spinners, splitters and portals. Push your board deeper from Snowcap to Gold Valley, and chase the sliding JACKPOT bin in every zone. Crack rare Geodes for Rainbow, Magnet and Splitter balls. Build drills and conveyors so your tycoon runs itself. Team up on the Mother Lode, fill the Hype Meter for FEVER, and trigger an AVALANCHE to restart stronger. How deep can you go?"

## Producer review
**Pick approved (Producer, 2026-12-17)**, with these changes for the plan and pre-production:
- **Drops reviewed.** *Sewer:* accepted, because the owner fixed the setting. *Shop management:* accepted, because the tycoon is already the management layer. *Racing league seasons:* accepted as a drop, but its useful part comes back as a **weekly "Deepest Drop" board** (Kit Boards with a weekly key). That gives a light competitive pull with no new system and no PvP. None of the drops would have made the game more unique done well. The kept roll elements (marble and gold, bounce, the hidden cave) all fit.
- **Buttons stay at the top.** The tycoon's step-on buttons all live on the summit plot, as a growing pad path the owner expects ("stereotypical stepping buttons"). The Cliff Dive becomes an **optional** fast trip with its own payout, so the core loop never forces a dive. Each zone's ledge gets a one-time **zone chest** reward, which keeps "explore the whole map".
- **Physics risk.** A human bouncing down pegs is the riskiest new piece. Use simple server-side knockback pads with funnel rails, no ragdoll, and keep it in M2. M1 is mine → forge → drop → buttons → extend down.
- **The ball sim is 002's deterministic path replay**, so the "6 boards of physics" risk is CPU for path sims, not physics. Keep 002's per-pour cap and representatives, plus a per-server cap.
- **Every peg collides** (002 owner rule): new peg types must go through the same sim collision test as 002.
- **Early pacing (002 rule):** first Extend Down by about 1 min, zone 3 by about 10 min, Gold Valley around 60-90 min, first Avalanche at about that point.
- **Try 2 (Producer, 2026-12-17):** rated 8/10 (pop 8, addict 8, orig 8). Approved. A lean Ride the Drop moves into M1, per the rater: it's the hook, so the core playtest includes it, and if it fails 2 fixes Gate C runs without it. The rater's next points (ride skill combo, outer bins ×1, guest riders, staggered first-session reveals) go to the game-designer in Phase 2.
- **Owner Gate A note (2026-12-17): "Single player game."** One player per server. The 6-plot curved cliff, neighbours, co-op Mother Lode, server toasts and invites are out. Solo events, FEVER from your own hits and global leaderboards stay. plan.md section 6 is updated.
- **SUPERSEDED (2026-12-17):** the owner redesigned the game as **Rock Tycoon** (see owner-notes.md). The pick above is history only; the binding design is design/plan.md plus the owner-notes binding block.
