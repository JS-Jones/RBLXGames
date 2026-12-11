# Game design: Mega Ball Drop, rev 10 (owner 2026-12-11: monetization, early pacing) (at most 400 lines; keep design/sheet.md in sync)

Binding: `design/owner-notes.md` (all sections; **Owner playtest #2** overrides earlier notes), advisor #3-#4.
Co-op simulator: **no PvP, no hazards, no lives, no losing.** One shared tower; everyone's balls are visible.
**The goal of the game is to reach the top of the tower.** Floors are bought with Tickets (§4).
Rev 8 removes **Jump** entirely (stat, Super Jump, pads, jumping jacks), Speed-gated floors and the rail pause.
Every number is in the balance table (§14) and `src/shared/Config.luau`. QA tunes there.

## 1. Kit configuration
| Kit part | Setting |
|---|---|
| `Currency` | **Tickets**, credited per drop at the slam. Round payout off. |
| `Rounds` | **Server events** (§12): `lobby = 240` (incl. countdown 5), `roundTime = 60`, `results = 5`, `minPlayers = 1`, `entry = "auto"`, `earlyEnd = "none"`. |
| `Lives`, `Podium`, `Collection` | Off. |
| `Score` | leaderstats **Tickets**, **Best Drop**, **Floor**, **Supersize** (rev 10: "S2", or "-" at 0). Top-10 Biggest Drops wall. No round board. |
| `Shop` | Ball **skins** and **trails** (§11) and **5 abilities** (§10). One ability equipped. `abilityNeedsRound = false`. |
| `Daily` | Scaled streak + 3 daily quests (§13). |
| `Social` | Friend bonus 10% per friend, cap 30%. |
| `NextGoal` | Game sources first (§13). |
| `UI.Format` | 1,234 under 10K, then 12.3K / 4.56M / 7.8B / 1.2T / 3.4Qa / 5.6Qi. |

## 2. Targets (QA measures)
| Metric | Band |
|---|---|
| Stairs | **No invisible walls, never a forced jump**, continuous flights and landings to the top (owner) |
| Walking climb to the newest floor you can afford (typical Speed then) | ≤ 12 s |
| Trip with the slide / with SKIP (rev 8b: sent down at the slam or 8 s after the pour ends, whichever first) | Low 17-24 s / 11-15 s; Star Summit 40-50 s / 24-30 s |
| Fresh account: 1st / 10th / 20th upgrade | trip 1 / ≤ 3 min / ≤ 8 min |
| Floor purchases, first run (rev 10: fast to the middle) | F2 1-2 min, F3 ~3, F4 ~5-6, F5 10-12, F6 17-22, F7 30-40 min, then slower |
| With Supersize and AFK | F8 ~1.5 h, F9 ~2-2.5 h, **the Top 2.5-4 h** of play |
| First Supersize (rev 10b, owner) | ~15 min (owner-set Supersize.Base) |
| Aimed (sweep over the HOME RING) vs unaimed pours, same floor and stack: Tickets per drop | ≥ 1.3× on every floor (rev 9) |
| Jackpots per drop from your highest floor (balls ≥ 16) | 1 in 15-40 |
| Something new (level, milestone, floor, upgrade, ability, FEVER, quest) | longest gap ≤ 75 s, median ≤ 40 s |
| Live representative balls per server | ≤ 200 |

## 3. Loops
- **Trip:** walk into the **Ball Pile** → the stack jumps onto your head → climb either staircase to any floor you
  own → the **Drop Rail** carries you (it never stops) → **hold DROP**: one ball every 0.2 s, swept across the board by
  the moving rail → the fall threads moving gem rings and hits pegs and floor elements → slam → **slide** down
  (trains you) or **SKIP** home.
- **Session:** upgrades, a level-up or milestone every minute or so, the next floor to save for, FEVER, a server
  event every 5 min, abilities, daily quests, AFK training.
- **Long:** buy all 10 floors and reach **Star Summit**; Supersize; all skins, trails, abilities; Best Drop.

## 4. The tower and the floors (owner: better names, bought with Tickets)
A 110-wide board. The **bottom board** has 8 peg rows (y = 14-70, pegs every 10, rows every 8). Above it, each
floor 3-10 has a **24-stud shaft with 3 peg rows at the same density** (rows every 8, pegs every 10, alternate
rows offset 5), and some peg slots hold that floor's **element** (§8). **Each floor drops straight into the board at
its own height.** A ball from floor k passes every row, ring and element below k.
| # | Floor | Deck Y | Floor × | Unlock cost (Tickets) | Ring | New element |
|---|---|---|---|---|---|---|
| 1 | **Tippy Toes** | 40 | ×1 | free | Golden | pegs |
| 2 | **Treetops** | 71.5 | ×2 | 3K | Emerald | pegs |
| 3 | **Rooftop Rush** | 95 | ×3 | 150K | Ruby | Bumpers |
| 4 | **Cloud Hopper** | 119 | ×5 | 1.5M | Obsidian | Spinners |
| 5 | **Cloud Nine** | 143 | ×8 | 15M | Diamond | Bounce Pads |
| 6 | **Jet Stream** | 167 | ×12 | 300M | Sapphire | Gold Pegs |
| 7 | **Thin Air** | 191 | ×18 | 10B | Amethyst | Splitters |
| 8 | **Edge of the Sky** | 215 | ×27 | 250B | Moonstone | Portals |
| 9 | **Moonwalk** | 239 | ×40 | 5T | Stardust | Comet Pegs |
| 10 | **Star Summit** | 263 | ×60 | 100T | Rainbow | Vortex |
- **Buying a floor:** a glowing **gate** across the deck entry shows "TREETOPS · 1K Tickets". Prompt / tap "UNLOCK"
  (or the height map, §9). Server checks funds and order (floors are bought **in order**). Floors are **kept
  forever** (Supersize doesn't remove them). Cost curve (rev 10, owner: fast to the middle): ×10 per floor up to Cloud Nine, then ×20-35 (Jet Stream,
  Thin Air), ×25 to Edge of the Sky and ×20 after; the trip-2 jackpot (~36K) buys Treetops at once. Each new floor takes longer
  but pays a bigger floor multiplier.
- **Unlock moment:** the gate shatters, full-screen "CLOUD NINE UNLOCKED!", confetti, the floor's ring flashes, a
  server toast "Sam reached CLOUD NINE!". First drop from a new floor pays a **first-visit bonus = 25% of its cost**.
- **Environment beats (art-director; client-side, by the camera's height):**
| Floors | Height | Beat |
|---|---|---|
| 1-2 Tippy Toes, Treetops | 0-80 | Sunny plaza, low-poly trees whose tops sit at Treetops' rail, birds circling |
| 3 Rooftop Rush | ~95 | Surrounding low-poly rooftops and water towers below, a few balloons drift by |
| 4-5 Cloud Hopper, Cloud Nine | 110-150 | **A cloud layer drifts past the decks** (slow, soft white parts moving sideways); Cloud Nine sits just above it, clouds below your feet |
| 6 Jet Stream | ~167 | Wind streaks, a toy jet with a contrail crossing every ~40 s, flags snapping |
| 7 Thin Air | ~191 | **The sky starts to darken** (client Lighting/Atmosphere blend by camera Y), the horizon curves, cold blue light |
| 8 Edge of the Sky | ~215 | Deep indigo sky, first faint stars, the Earth's glow below |
| 9-10 Moonwalk, Star Summit | 230-270 | **Black starry sky**, a big moon close by, planets, slow shooting stars; Star Summit has a crown arch and a golden "TOP" beacon |
  Sky/fog/ambient are tweened locally from camera height (smooth, 1.5 s), so each player sees their own altitude.

## 5. Core mechanics
**5.1 Pick up.** Walk into the Pile. Auto: carrying 0 and not on a deck → `Carry = balls(Strength)`. Two-arm
overhead pose; up to 6 balls shown, then "×N". The carried top ball wears your **equipped skin** (§11).
**5.2 Climb.** Two identical straight staircases, one each side, 35°, 10 wide, a landing at every floor. **No
invisible walls; no corner lip or collision box may stop walking** (owner bug). Each stud climbed while carrying
trains Strength and Speed (§6). Each landing shows its floor's name sign; locked decks show their gate.
**5.3 Drop Rail and the pour (rev 9: owner's 0.2 s gap).** On an owned deck the rail carries you ping-pong across the
board at **10 studs/s** and **never stops**, also while you pour. Hold DROP (mobile button, hold E / click, R2):
**one ball every 0.2 s**; every pour is **16 balls** (reps, §5.4), so it takes **3.2 s and sweeps 32 studs**.
Release pauses the pour. AFK: auto-pour after 20 s on the rail.
**The skill: the HOME RING ×4 (decisions.md, solid collisions).** The ring hanging directly under your deck (floor k's ring) is your
**home ring**: a ball that threads it counts it as **4 rings** (adds 4 to n), and the home ring **catches balls
within +2.5 studs** of its rim (Ø 9 → effective 14 for the home ring only; it glows wider to show it). The rail shows
each ring's lane marker (gem colour); the home marker is bigger, and next to it a translucent **32-stud sweep band**
predicts where your pour would land if you started now. Start pouring when the band's centre is on the home marker.
Target: aimed ≥ 1.3× on **every** floor (≈ 1.45 mean); QA re-measures.
**After the pour** you're sent down (slide, or SKIP) at the slam or **8 s after the pour ends**, whichever comes
first; the slam still credits wherever you are, and the fall camera still plays.
**5.4 Unlimited balls.** Carrying N pours M = min(N, 16) balls (rev 8b); each carries weight w (the first N mod M get +1),
shown as a "×w" badge. Every payout × w. Pour ≤ 3.2 s at any N.
**5.5 Payout per ball.**
`pay = (BallValue + elementPoints × PegValue) × bin × BinPower × floor × (1 + rings) × w × Supersize × FEVER × friends`
`elementPoints` = the sum of points from every peg and element hit (§8). Credited at the slam. Jackpot §7.
**5.6 Slide or SKIP.** After the slam you ride the slide from your deck (default; +0.75 × deckY Strength XP and
+0.5 × deckY Speed XP in "+XP" pops) or press **SKIP** to teleport to the Pile (no XP).
**5.7 Bins show their value.** Each bin face shows your `bin × BinPower` ("×7.5"); Bin Power purchases pop them.
**5.8 Upgrades** (Booth by the Pile, or the HUD UPGRADES button; BUY and BUY MAX):
| Upgrade | Effect at level L | Cost L → L+1 | Max |
|---|---|---|---|
| Ball Value | BallValue = L | 50 × 2.0^(L−1) | 100 |
| Peg Bonus | PegValue = L | 200 × 2.1^(L−1) | 100 |
| Bin Power | every bin × (1 + 0.25 × (L−1)) | 500 × 2.2^(L−1) | 100 |
| Ring Reach | ring catch radius + 0.4 × (L−1) studs | 5,000 × 3.0^(L−1) | 11 |

## 6. Training: Strength and Speed (Jump removed)
- Two stats with a level and an XP bar (arm and sneaker icons). Unlimited levels. XP to level from L:
  `floor(20 × L^1.15)`.
- **Strength → balls:** `balls(L) = L + floor(L² / 40)` (10 → 12, 20 → 30, 40 → 80, 100 → 350). XP per stud of
  height climbed while carrying: `1 + 0.01 × (N − 1)` (max ×3), plus slide XP.
- **Speed → WalkSpeed (rev 8, visibly faster):** `WalkSpeed = min(56, 16 + 1.0 × (L − 1))` for L ≤ 11 (16 → 26),
  then `+0.5` per level to the cap 56 at L 71. Speed XP per stud climbed, plus slide XP. **Feel:** footstep dust
  that grows with WalkSpeed, speed lines at ≥ 30, a "whoosh" FOV +4 at ≥ 40, and the HUD shows "26 → 27 speed" on
  level up. Speed no longer unlocks floors; it makes every climb shorter.
- **AFK stations:** 4 **Treadmills** (Speed) and 4 **Weight Benches** (Strength) in the training yard. Prompt "Train"
  → looping animation; moving stops it. XP/s = `max(2, highestFloorY / 40)` × Supersize XP bonus. No Tickets.
- **Level up:** bar pop + chime, "STRENGTH 21! Carry 32 balls!" / "SPEED 14! Walk speed 29!". Every 5th level =
  a milestone (§13).

## 7. The gem rings and the jackpot (the twist)
- One ring per floor, **opaque neon tube, Ø 9, facing the camera** (owner: rings must be clearly visible; the
  transparent look is a bug). Mid-gap heights: Golden y = 34, Emerald 58, floor k ≥ 3 at Y_k − 11.
- Each moves continuously, ping-pong over x = −45 … 45, at its **own distinct speed** (studs/s) and start phase:
| k | Ring | Speed | k | Ring | Speed |
|---|---|---|---|---|---|
| 1 | Golden | 3.0 | 6 | Sapphire | 9.0 |
| 2 | Emerald | 4.2 | 7 | Amethyst | 10.2 |
| 3 | Ruby | 5.4 | 8 | Moonstone | 11.4 |
| 4 | Obsidian | 6.6 | 9 | Stardust | 12.6 |
| 5 | Diamond | 7.8 | 10 | Rainbow | 13.8 |
- **Rings stack:** each ring a ball threads adds 1 to n (**the home ring adds 4**, §5.3) → ×(1 + n). ≥ 1 ring = **gold** ball (sparkle in the last gem's
  colour), "EMERALD! ×3" pop and a gem chime rising per ring.
- **Jackpot Bin (×1,000):** a neon cup drifting along the bottom at 2.4 studs/s. One roll per drop (rev 9, QA-26:
  **sum of rings**): u is drawn at drop open; `p = min(0.06, 0.005 × S)` where **S = the total ring count of every
  ball in the drop** (home ring counts 3; × the ball's w is NOT applied). The jackpot ball is the first ball at which
  the running S makes `u < p` (it has ≥ 1 ring). Golden Hour and Lucky Cup ×2, boosted cap 0.12. The cup
  **DASHES** to catch the jackpot ball ("THE CUP IS COMING!", siren riser). Pays that ball ×1,000 instead of its bin.

## 8. Floor elements (rev 8: same density everywhere, new types up the tower)
Each shaft row keeps 11 or 10 slots like the bottom board. From floor 3 up, **25% of the slots in that floor's shaft**
hold its new element; shafts above also mix in earlier elements (15% of slots). Elements sit at fixed slots (some
move), have a bold distinct shape and colour, and each hit pops its points.
| Element | First floor | Shape (buildable) | What it does | Points (× PegValue) | Sound |
|---|---|---|---|---|---|
| Peg | 1 | small cylinder | normal bounce | 1 | pentatonic plink chain |
| **Bumper** | 3 | fat red cylinder with a white ring | kicks the ball away at 30 studs/s, flashes | 3 | "boing" |
| **Spinner** | 4 | a spinning pinwheel (visual only) around a static round collider | a scripted tangential fling (12 studs/s sideways in the spin direction) | 2 | whirr-tick |
| **Bounce Pad** | 5 | angled green wedge with a spring | launches the ball up-and-sideways (20 studs/s up) for extra hits | 2 | spring "sproing" |
| **Gold Peg** | 6 | gold neon cylinder, sparkle | normal bounce, big points | 5 | bright coin "ting" |
| **Splitter** | 7 | blue diamond wedge | **once per ball: splits it into 2 balls, each keeping w** (doubling that ball's value); at the server cap it doubles w instead | 0 (+1 ball) | glassy "pop-pop" |
| **Portal** | 8 | an orange ring and a blue ring in the same shaft | enter orange → exit blue (same speed, a different column) | 4 | warp "vwoom" |
| **Comet Peg** | 9 | white star-shaped peg with a trail | once per ball: that ball's value ×1.5 | 3 | shimmering chime |
| **Vortex** | 10 | a swirling purple disc at a fixed spot (static collider) | holds the ball at its centre 0.8 s (it spins in place), then drops it straight down | 10 | rising swirl whoosh |
Readability: a floor's new element is introduced with a one-time tooltip on first unlock ("BUMPERS: kick balls,
+3 each!"). Splitter children count as rep balls for the 120 cap; Mega Split doublings and Splitters stack (w cap
×64 per ball from Mega Split; splitters add balls, max one split per ball).

## 9. The height map HUD (owner)
A slim vertical bar on the **right edge** (mobile: 60% screen height; never over DROP): the tower from the Pile
(bottom) to Star Summit (top crown icon "TOP"). Ten ticks, each with the floor's short name and a lock icon with
its cost if not owned (tap a tick → tooltip: name, ×mult, cost or "Owned", the new element). **You** are a large
dot in your skin colour with "YOU"; other players are small dots with name initials (up to 24, updated 5 Hz from
character Y; players on the rail are shown at their deck). Your highest owned floor is highlighted; the next floor's
tick pulses when you can afford it.

## 10. Abilities (Ticket shop; equip one; tooltips §13)
| Ability | Price | Effect | Cooldown |
|---|---|---|---|
| Ring Slow (co-op) | 5K | All rings and the cup at 40% speed for 20 s, server-wide. "Sam slowed all the rings!" | 120 s |
| Hype Spark (co-op) | 75K | +25% to the server Hype Meter (refused during FEVER) | 180 s |
| Lucky Cup | 750K | Jackpot chance ×2 for your next 3 drops | 150 s |
| Ball Burst | 5M | Your next pick-up carries ×2 balls | 90 s |
| Mega Split | 50M | Your next drop: every hit doubles the ball's ×w, up to ×64 per ball | 600 s |

## 11. Ball skins and trails (Ticket shop; owner: visible to everyone, trails must work)
- **Skins colour and material every ball you carry AND drop.** The server attaches your equipped skin id to your
  balls' path message; every client renders those balls with that skin, so everyone sees them in the fall.
- **Trails** render behind each of your dropped balls (client Trail on the pooled ball parts, 0.35 s lifetime,
  width 1.5 → 0), visible to everyone; on the carried stack too. Others' trails at 50% opacity to keep your own
  readable. Gold balls keep their sparkle on top of the trail.
| Skins | Price | Look | Trails | Price | Look |
|---|---|---|---|---|---|
| Classic Red | starter | glossy red | Sparkle | 1K | white twinkles |
| Sky Blue | 500 | light blue | Cloud Puff | 10K | little white puffs |
| Beach Ball | 2K | red/white/blue stripes (3 bands) | Comet | 25K | blue fading tail |
| Lime Glow | 10K | neon green | Rainbow | 150K | cycling hue ribbon |
| Watermelon | 25K | green shell, pink band | Lightning | 750K | flickering yellow zig-zag |
| Lava | 50K | orange neon, dark cracks | Starfall | 5M | white star particles |
| Disco | 250K | mirror (reflective), sparkles | Rocket Flame | 25M | orange-to-blue flame |
| Galaxy | 1M | deep purple neon, star dots | | | |
| Chrome | 5M | reflective silver | | | |
| Neon Prism | 25M | cycling cyan/magenta | | | |
| Moon Rock | 100M | grey slate with craters | | | |
| Black Hole | 1B | black with a purple rim glow | | | |

## 12. Server events (co-op, rotating; tooltips §13)
Every 5 min a 60 s event, rotating Golden Hour → Ball Rain → Ring Rush. HUD chip "RING RUSH IN 3:42" with an (i).
| Event | Rule for 60 s | Results banner |
|---|---|---|
| Golden Hour | Rings Ø ×1.5; jackpot chance ×2 (cap 0.16); sunset-gold sky | "Server jackpots: N" |
| Ball Rain | Every pick-up carries ×2 balls; decorative balls rain on the plaza | "Balls dropped: N" |
| Ring Rush | Rings and cup at 50% speed, Ø ×1.25 | "Rings threaded: N" |
Hype Meter → **FEVER** (co-op): each drop adds `1 + floor(M/6)` (max 5); target 12 × players; FEVER = 30 s ×2 Tickets.

## 13. Quests and Milestones board, tooltips, goals, daily
**13.1 The GOALS board (owner: one clear place).** A HUD **GOALS** button (badge = number claimable) and a big
board in the plaza (same content, read-only, with a "Open GOALS" prompt). Two tabs; every row shows **what to do,
the progress bar, and the reward**, with a glowing **CLAIM** when done (claim = coin burst + sound):
- **Daily Quests** (3 per day, from the Kit Daily pool; resets at UTC midnight, timer shown): `drops` 20 → 10 × avg,
  `pegs` 1,000 → 10 × avg, `rings` 15 → 15 × avg, `deep` a 3-ring ball → 25 × avg, `fever` 1 → 15 × avg,
  `afk` 120 s of training → 10 × avg, `topfloor` 5 drops from your highest floor → 25 × avg. (avg = last-10 average
  drop, min 1K; the kit pays the fixed part, the game tops up.) Plus the **7-day streak** strip at the top.
- **Milestones** (lifetime, one row per track showing the next step):
| Track | Steps | Reward per step |
|---|---|---|
| Strength levels | every 3 (rev 9) | 3 × avg |
| Speed levels | every 3 (rev 9) | 3 × avg |
| Best Drop (rev 9) | 1K, 10K, 100K, 1M … (each ×10) | 5 × avg |
| Floors bought | 2 … 10 | the first-visit bonus (25% of cost) + a title on the board |
| Drops (rev 9: denser) | 10, 25, 50, 100, 150, 200, 300, 400, 500, 750, 1K, 1.5K, 2K, 3K, 5K | 5, 5, 10, 15, 15, 20, 20, 25, 30, 40, 50, 60, 75, 100, 150 × avg |
| Rings threaded | 10, 50, 100, 250, 500, 1K, 2K, 5K, 10K, 50K | 5, 10, 15, 20, 30, 40, 60, 80, 100, 200 × avg |
| Jackpots | 1, 5, 25, 100 | 20, 50, 100, 200 × avg |
| Supersize | S1 … S6 | the tier colour (info row) |
**13.2 Tooltips (owner: readable, no fading).** Every ability (shop row and HUD button), every server event (HUD chip,
start banner), every upgrade, every floor tick and every element first-unlock shows an **(i)**. Hover (desktop) or tap
(mobile) opens a tooltip card (name, 1-2 lines, numbers, cooldown/duration) that **stays until you tap elsewhere or
press ×**. Event start banners stay 4 s and leave the chip with its (i).
**13.3 Next goal line** (HUD, tap = go there): affordable upgrade → next floor ("TREETOPS: 3K, 62%") → claimable goal
→ next ability → Supersize % → Best Drop.
**13.4 Daily streak:** day d pays max(fixed_d, k_d × avg), fixed 1K / 5K / 25K / 100K / 500K / 2M / 10M, k = 5 / 8 /
12 / 16 / 20 / 30 / 50; shown on the GOALS board and auto-opened once per session when claimable.
**13.5 Supersize:** cost **5B × 5^S** (rev 9, QA-24). Resets Tickets, upgrades, Strength. **Keeps floors, Speed, shop items,
abilities, Best Drop, streak.** Tickets and XP ×(1 + 0.5 × S). Bigger carried ball and tier colour. **Rev 10 (owner):** the
  Supersize level is a leaderstat and an **overhead badge visible to everyone** (BillboardGui above the head, "S3" in
  the tier colour, max distance 80 studs; hidden at S0; sits above the VIP tag).

## 14. Balance table
| Value | Number | Why |
|---|---|---|
| Bins (base) | 0.5, 1, 2, 3, 6, 25, 6, 3, 2, 1, 0.5 | Aiming matters; shown × BinPower |
| Floor costs (rev 10) | 0 / 3K / 150K / 1.5M / 15M / 300M / 10B / 250B / 5T / 100T | Interpolated from the rev 8 run (15K@1.2, 200K@2.8, 2.5M@6.9, 30M@12, 400M@20.2 min): F2 ~1, F3 ~2.7, F4 ~5.5, F5 ~10.5, F6 ~19, F7 ~34 min |
| Floor × | 1 / 2 / 3 / 5 / 8 / 12 / 18 / 27 / 40 / 60 | Each floor clearly better |
| Rail / pour | 10 studs/s, never stops / 1 ball per 0.2 s, 16 reps | 3.2 s, 32-stud sweep (owner's gap) |
| Home ring | counts 4 rings; catch radius +2.5 studs | Measured 1.20 at ×2; target ≥ 1.3 every floor |
| Send-down | at the slam or pour end + 8 s | Long falls don't stall trips |
| Rings | Ø 9, speeds 3.0 + 1.2(k−1), ×(1 + n) | Ten distinct speeds |
| Jackpot (rev 9) | p = min(0.06, 0.005 × sum of rings in the drop), ×1,000 | Mid floors were 1 in 50-80; 1 in 15-40 on every floor |
| Elements | §8 points 1-10; Splitter +1 ball; Comet ×1.5 | Higher floors hit more, bigger |
| XP need | 20 × L^1.15 | Level-ups every 1-3 trips early |
| Balls | L + floor(L²/40) | Accelerating stacks |
| WalkSpeed | 16 + 1.0/lvl to 26, then +0.5/lvl, cap 56 | Visible early, steady later |
| Slide XP | Strength 0.75 × Y, Speed 0.5 × Y | Slide trains |
| AFK XP/s | max(2, highestFloorY / 40) | ~half of active |
| Upgrades | §5.8 | Trip 1 (60) buys the first (50) |
| Supersize (rev 10b) | Base owner-set (Config), × 5^S; ×(1 + 0.5S) | Owner target: first at ~15 min |
| Milestone filler (rev 9) | stat every 3 levels, denser drops/rings, Best Drop ×10 steps | Gap ≤ 75 s (was 120 s) |
| Events / FEVER | 60 s every 300 s / ×2 30 s | Co-op peaks |
Sim note (scratch EV model, rev 8): with the floor costs above, the first run reaches F7 at ~42 min and stalls near
F8 without Supersize, so Supersize becomes the path to the top (target 2.5-4 h).

## 15. Players and edge cases
- Solo: everything works; Hype target 12; events on schedule.
- Join/leave: join into any event; a leaver's landed balls are credited; joiners receive all live balls.
- Ball cap (rev 8b): 16 reps per pour, splitter children on their own allowance, 200 per server, shared round-robin ("Machine busy!").
- Stuck ball: nudge at 6 s, settle at 10-15 s. Vortex release and portals never create loops (exit always below entry).
- Floor purchase while carrying: allowed; buying never moves you.
- Death/reset while carrying: stack returns to the Pile.

## 16. Saved data
`upgrades`, `strength`, `speed` = `{ level, xp }`, `floorsOwned` (1-10), `floorsVisited`, `supersize`, `tutorial`,
`stats = { drops, balls, jackpots, rings }`, `milestones` (claimed step per track), `quests` (via Kit Daily),
`skin`/`trail` (Kit Shop). Migration from rev 7: `jump` is dropped; `floorsOwned` = the highest floor the old Speed
level had unlocked (nobody loses a floor).
Rev 10b: the All Floors pass sets `floorsOwned = 10` (saved, so it survives a failed pass check).
Rev 10: `firstJoin` (server time), `starter = { bought }`, `boostLeft` (seconds of ×2 Tickets), `upsell = { lastAt,
declined = { [item] = time } }` (session memory is enough for the 60 s / 5 min rules; `firstJoin` gates the first 2 min).

## 17. Onboarding
- Spawn facing the tower as storms rain through the rings. Intro (3 lines). Arrow to the Pile.
- **Trips 1-2 gate:** DROP shows "WAIT…" / "NOW in 3…" until the sweep will cross the Golden Ring (≤ 10 s), then "NOW!".
- Trip 1: steered through Golden into ×6: 60 Tickets → "Buy Ball Value!" (50).
- Trip 2: forced jackpot with the cup dash (≈ 36K) → "Unlock TREETOPS!" (3K) and "Try BUY MAX!".
- Trip 3: "Start pouring so your sweep crosses the ring markers!". Trip 5+: "Train here while you rest!".
- First new element: its tooltip. First claimable goal: "Open GOALS to claim!".

## 18. Monetization (rev 10: in scope again; honest and within Roblox's rules)
**Rules:** no paid random rewards; floors are earned with Tickets **except the owner's All Floors pass** (rev 10b); every timer and "limited" claim is real and
server-tracked; prompts only open from a player's own click, except the can't-afford flow (18.4), which follows a
Buy click. Receipts grant exactly once (ledger); pass ownership at join and on mid-session purchase.
**18.1 Catalogue.** Ticket packs (scale with your last-10 average drop, the exact amount shown first): Handful 19 R$,
Bucket 79, Crate 249, Vault 699; Server FEVER 49. Passes: ×2 Tickets 399, ×2 Balls 349, Speed Coil 99 (walk ×1.25),
Jump Coil 99 (jump 1.5× higher), Flying Carpet 299 (fly to any owned floor), VIP 199 (+10%, tag, gold skin and trail).
**All Floors pass (rev 10b, owner): 999 R$.** Owning it unlocks all 10 floors at once (at join, or instantly on
purchase: `floorsOwned = 10`, every gate opens, the height map shows all ticks owned). First-visit bonuses still pay
only on a real first drop from that floor; Floor milestones count as visits happen. It's the biggest pass (it skips the
whole climb), so it's priced above ×2 Tickets.
**Auto-Pour is removed** (rev 10, owner): off sale, no toggle, no text.
**18.2 Starter Bundle (new dev product, 79 R$, once per account).** Contents: **max(100K, 100 × avg) Tickets**, a
**30-minute ×2 Tickets boost** (counts down only while you're in the game, saved), and the exclusive **Sunburst**
skin (orange-yellow neon, not sold for Tickets). **Early-bird condition:** offered only during the first **24 h after
the account's first join** (`firstJoin`, saved server time; accounts without it get it set on their next join, so
the 24 h is true for everyone). A kiosk by the spawn and a HUD card show the real time left ("Ends in 13:42:10").
Bought or expired → it disappears for good.
**18.3 Daily Deal (one rotating special offer).** Each UTC day one Ticket pack is the deal, rotating Bucket → Crate →
Vault: that pack grants **+50% Tickets** (same Robux). Expiry = the next UTC midnight, the same for everyone; the
card shows the real countdown and the server checks the purchase time at grant. One deal at a time; no stacking.
**18.4 The can't-afford flow (owner).** On a **click** of BUY / UNLOCK / a shop item without enough Tickets: toast
"Not enough Tickets!", then after **0.5 s** prompt the **smallest pack whose current amount covers the shortfall**
(the Daily Deal amount counts). If no pack covers it, only the toast shows. Guardrails (all server-checked): only
after a click; **never** while pouring or during your fall; at most **once per 60 s**; after a decline, not for the
**same item for 5 min**; never in the **first 2 min of a player's first session**; never for Supersize.
**18.5 Interactive signs and booths** (each opens the purchase on its prompt; never by walking past):
- **Pass Stand** (plaza, existing): one display per pass, prompt "Buy" → `PromptGamePassPurchase`.
- **Ticket Booth** next to the Upgrade Booth: the 4 packs with their live amounts, the Daily Deal highlighted.
- **Starter kiosk** near spawn while the early-bird window is open.
- **Carpet sign** at the stair foot ("Skip the stairs!") and a **VIP rope** with a gold sign by the Booth.
- HUD **STORE** button (existing) with tabs Passes / Tickets / Offers.
**18.6 Invite Friends** stays as built (rev 9 anti-alt rule): invitee stays 10 min and makes 10 drops; inviter gets
`min(max(25K, 10 × avg), 1M)` and +5% Tickets per friend (cap +25%); invitee gift 5K; 10 per day.
