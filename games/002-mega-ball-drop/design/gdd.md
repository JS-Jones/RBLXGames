# Game design: Mega Ball Drop, rev 8 (at most 400 lines; keep design/sheet.md in sync)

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
| `Score` | leaderstats **Tickets**, **Best Drop**, **Floor**. Top-10 Biggest Drops wall. No round board. |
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
| Floor purchases, first run (no Supersize) | F2 1-2 min, F3 2-4, F4 4-7, F5 8-12, F6 16-24, F7 35-50 min |
| With Supersize and AFK | F8 ~1.5 h, F9 ~2-2.5 h, **the Top 2.5-4 h** of play |
| First Supersize | 35-50 min |
| Aimed (sweep over the HOME RING) vs unaimed pours, same floor and stack: Tickets per drop | ≈ 1.47× (band 1.3-1.6×) |
| Jackpots per drop from your highest floor (balls ≥ 16) | 1 in 15-40 |
| Something new (level, milestone, floor, upgrade, ability, FEVER, quest) | longest gap ≤ 75 s, median ≤ 40 s |
| Live representative balls per server | ≤ 200 |

## 3. Loops
- **Trip:** walk into the **Ball Pile** → the stack jumps onto your head → climb either staircase to any floor you
  own → the **Drop Rail** carries you (it never stops) → **hold DROP**: one ball every 0.1 s, swept across the board by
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
| 2 | **Treetops** | 71.5 | ×2 | 1K | Emerald | pegs |
| 3 | **Rooftop Rush** | 95 | ×3 | 15K | Ruby | Bumpers |
| 4 | **Cloud Hopper** | 119 | ×5 | 200K | Obsidian | Spinners |
| 5 | **Cloud Nine** | 143 | ×8 | 2.5M | Diamond | Bounce Pads |
| 6 | **Jet Stream** | 167 | ×12 | 30M | Sapphire | Gold Pegs |
| 7 | **Thin Air** | 191 | ×18 | 400M | Amethyst | Splitters |
| 8 | **Edge of the Sky** | 215 | ×27 | 6B | Moonstone | Portals |
| 9 | **Moonwalk** | 239 | ×40 | 100B | Stardust | Comet Pegs |
| 10 | **Star Summit** | 263 | ×60 | 2T | Rainbow | Vortex |
- **Buying a floor:** a glowing **gate** across the deck entry shows "TREETOPS · 1K Tickets". Prompt / tap "UNLOCK"
  (or the height map, §9). Server checks funds and order (floors are bought **in order**). Floors are **kept
  forever** (Supersize doesn't remove them). Cost curve: about ×13-20 per floor, so each new floor takes longer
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
**5.3 Drop Rail and the pour (rev 8b, advisor #6).** On an owned deck the rail carries you ping-pong across the
board at **10 studs/s** and **never stops**, also while you pour. Hold DROP (mobile button, hold E / click, R2):
**one ball every 0.1 s**; every pour is **16 balls** (reps, §5.4), so it takes **1.6 s and sweeps 16 studs**.
Release pauses the pour. AFK: auto-pour after 20 s on the rail.
**The skill: the HOME RING ×2.** The ring hanging directly under your deck (floor k's ring) is your **home ring**:
balls that thread it count it **double** (it adds 2 to n instead of 1). The rail shows each ring's lane marker (gem
colour); the home marker is bigger, and next to it a translucent **16-stud sweep band** predicts where your pour
would land if you started now. Start pouring when the band covers the home marker and ride it. Target: aimed ≈ 1.47×.
**After the pour** you're sent down (slide, or SKIP) at the slam or **8 s after the pour ends**, whichever comes
first; the slam still credits wherever you are, and the fall camera still plays.
**5.4 Unlimited balls.** Carrying N pours M = min(N, 16) balls (rev 8b); each carries weight w (the first N mod M get +1),
shown as a "×w" badge. Every payout × w. Pour ≤ 1.6 s at any N.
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
- **Rings stack:** each ring a ball threads adds 1 to n (**the home ring adds 2**, §5.3) → ×(1 + n). ≥ 1 ring = **gold** ball (sparkle in the last gem's
  colour), "EMERALD! ×3" pop and a gem chime rising per ring.
- **Jackpot Bin (×1,000):** a neon cup drifting along the bottom at 2.4 studs/s. One roll per drop at drop open:
  `p = min(0.08, 0.02 × n)` (n = most rings on one ball; Golden Hour and Lucky Cup ×2, boosted cap 0.16). The cup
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
| Strength levels | every 5 | 3 × avg |
| Speed levels | every 5 | 3 × avg |
| Floors bought | 2 … 10 | the first-visit bonus (25% of cost) + a title on the board |
| Drops | 10, 50, 100, 250, 500, 1K, 2.5K, 5K | 5, 10, 20, 30, 50, 75, 100, 150 × avg |
| Rings threaded | 10, 100, 500, 2K, 10K, 50K | 5, 15, 30, 60, 100, 200 × avg |
| Jackpots | 1, 5, 25, 100 | 20, 50, 100, 200 × avg |
| Supersize | S1 … S6 | the tier colour (info row) |
**13.2 Tooltips (owner: readable, no fading).** Every ability (shop row and HUD button), every server event (HUD chip,
start banner), every upgrade, every floor tick and every element first-unlock shows an **(i)**. Hover (desktop) or tap
(mobile) opens a tooltip card (name, 1-2 lines, numbers, cooldown/duration) that **stays until you tap elsewhere or
press ×**. Event start banners stay 4 s and leave the chip with its (i).
**13.3 Next goal line** (HUD, tap = go there): affordable upgrade → next floor ("TREETOPS: 1K, 62%") → claimable goal
→ next ability → Supersize % → Best Drop.
**13.4 Daily streak:** day d pays max(fixed_d, k_d × avg), fixed 1K / 5K / 25K / 100K / 500K / 2M / 10M, k = 5 / 8 /
12 / 16 / 20 / 30 / 50; shown on the GOALS board and auto-opened once per session when claimable.
**13.5 Supersize:** cost 250M × 5^S. Resets Tickets, upgrades, Strength. **Keeps floors, Speed, shop items,
abilities, Best Drop, streak.** Tickets and XP ×(1 + 0.5 × S). Bigger carried ball and tier colour; badge "S3".

## 14. Balance table
| Value | Number | Why |
|---|---|---|
| Bins (base) | 0.5, 1, 2, 3, 6, 25, 6, 3, 2, 1, 0.5 | Aiming matters; shown × BinPower |
| Floor costs | 0 / 1K / 15K / 200K / 2.5M / 30M / 400M / 6B / 100B / 2T | Sim: F2 1.5, F3 2.7, F4 4.6, F5 8.6, F6 19, F7 42 min first run |
| Floor × | 1 / 2 / 3 / 5 / 8 / 12 / 18 / 27 / 40 / 60 | Each floor clearly better |
| Rail / pour | 10 studs/s, never stops / 1 ball per 0.1 s, 16 reps | 1.6 s, 16-stud sweep |
| Home ring | ring under your deck counts 2 rings | Aimed ≈ 1.47× unaimed |
| Send-down | at the slam or pour end + 8 s | Long falls don't stall trips |
| Rings | Ø 9, speeds 3.0 + 1.2(k−1), ×(1 + n) | Ten distinct speeds |
| Jackpot | p = min(0.08, 0.02 n), ×1,000 | 1 in 15-40 drops at the top floor |
| Elements | §8 points 1-10; Splitter +1 ball; Comet ×1.5 | Higher floors hit more, bigger |
| XP need | 20 × L^1.15 | Level-ups every 1-3 trips early |
| Balls | L + floor(L²/40) | Accelerating stacks |
| WalkSpeed | 16 + 1.0/lvl to 26, then +0.5/lvl, cap 56 | Visible early, steady later |
| Slide XP | Strength 0.75 × Y, Speed 0.5 × Y | Slide trains |
| AFK XP/s | max(2, highestFloorY / 40) | ~half of active |
| Upgrades | §5.8 | Trip 1 (60) buys the first (50) |
| Supersize | 250M × 5^S; ×(1 + 0.5S) | First ~40 min |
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

## 17. Onboarding
- Spawn facing the tower as storms rain through the rings. Intro (3 lines). Arrow to the Pile.
- **Trips 1-2 gate:** DROP shows "WAIT…" / "NOW in 3…" until the sweep will cross the Golden Ring (≤ 10 s), then "NOW!".
- Trip 1: steered through Golden into ×6: 60 Tickets → "Buy Ball Value!" (50).
- Trip 2: forced jackpot with the cup dash (≈ 12K) → "Unlock TREETOPS!" (1K) and "Try BUY MAX!".
- Trip 3: "Start pouring so your sweep crosses the ring markers!". Trip 5+: "Train here while you rest!".
- First new element: its tooltip. First claimable goal: "Open GOALS to claim!".

## 18. Monetization (owner-managed)
The Robux framework stays as built (contract-monetization.md, ids 0 = "Soon"). No further design work; the owner
handles products, passes and prices. The Jump Coil is only a plain higher jump. Invite Friends stays as built.
