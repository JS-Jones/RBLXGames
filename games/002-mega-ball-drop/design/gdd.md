# Game design: Mega Ball Drop, rev 4 (full game, 4B) (at most 400 lines; keep design/sheet.md in sync)

Binding: `design/owner-notes.md` (Gate A and **Gate C playtest**), advisor entry #3 (`design/advice.md`).
Co-op simulator: **no PvP, no hazards, no lives, no losing.** One shared machine; everyone's balls are visible.
Rev 4 replaces the M1/M2 split, the 3 decks, the slide, LINED UP, the parked cup, the open-chance roll and the
tutorial waits. Every number is in the **balance table** (§13) and in `src/shared/Config.luau`. QA tunes there.
Kept from rev 1-3 (proven at Gate C): the carry, the Drop Rail + DROP, the server 2D sim (contract §1.1), the fall
feedback (§11), peg scoring, the bins, Tickets, the Ball Value / Peg Bonus / Bin Power upgrades, climb XP.

## 1. Kit configuration
| Kit part | Setting |
|---|---|
| `Currency` | **Tickets**, credited **per drop** at the slam (`Currency.credit(h, n, "drop")`). Round payout off. |
| `Rounds` | **Server events** (§16, rotating each cycle): `lobby = 240` (incl. countdown 5), `roundTime = 60`, `results = 5`, `minPlayers = 1`, `entry = "auto"`, `earlyEnd = "none"`, late join on. |
| `Lives`, `Podium`, `Collection` | **Off.** |
| `Score` | leaderstats **Tickets**, **Best Drop** (best single drop, contract §1.4) and **Floor** (highest floor number). Top-10 **Biggest Drops** wall. No live round board (not a competition). |
| `Shop` | Ball **skins**, ball **trails**, and **5 abilities** (§9). `abilityNeedsRound = false`. One ability equipped at a time (kit rule). Coils and the carpet are **Robux passes** (§17), not Ticket items. |
| `Daily` | Streak (scaled, §10) + 3 challenges. |
| `Social` | Friend bonus 10% per friend, cap 30%, on every drop. |
| `NextGoal` | Game sources first (§10). |
| `UI.Format` | Every number: 1,234 under 10K, then 12.3K / 4.56M / 7.8B / 1.2T / 3.4Qa / 5.6Qi. |

## 2. Targets (no fail state; QA measures pacing, odds and feel)
| Metric | Band |
|---|---|
| Walking climb to a floor at its Speed requirement | ≤ 11 s (every floor) |
| Trip with the **slide** (default, rev 5), walking up, at the floor's requirement | Low 17-24 s, Mid 22-29, High-Extra 27-34, Really-Sky 30-38, Moon-Top 33-42 s |
| Same trip with **SKIP** (teleport home) | Low 9-12 s, Mid 13-17, High-Extra 17-21, Really-Sky 20-25, Moon-Top 23-28 s |
| Same with Jump skips (Jump ≥ floor index × 5) | 35-50% shorter climb |
| Fresh account: 1st / 10th / 20th upgrade | trip 1 / ≤ 3 min / ≤ 8 min |
| First run floor unlocks (walking + slide, no AFK) | Mid 1.5-3 min, High 3-6, Extra 8-12, Really 15-22, Crazy 28-38, Sky 45-60 min |
| Later floors (with Jump + AFK + Supersize) | Moon ~1.5 h, Space ~2 h, At the Top 2.5-4 h of play |
| First Supersize | 35-50 min |
| Jackpots per drop from your highest floor (balls ≥ 24) | 1 in 15-40 |
| Something new (level, milestone, floor, upgrade, ability, FEVER) | longest gap ≤ 75 s, median ≤ 40 s, first 30 min (v40: 111 s) |
| Live representative balls per server | ≤ 120 (§12) |

## 3. Loops
- **Trip (10-28 s):** walk into the **Ball Pile** → your stack jumps onto your head → climb (or **Super Jump**) to a
  floor → the **Drop Rail** carries you along → **hold DROP** to pour → the **fall** threads moving gem rings
  (camera on your swarm) → total slam → **ride the slide down** (trains you) or **SKIP** to teleport to the Pile (rev 5).
- **Session:** upgrades between trips, a level-up or floor unlock every few minutes, FEVER (co-op), Golden Hour
  every 5 min, abilities on cooldown, daily challenges, AFK training when stepping away.
- **Long:** 10 floors (lifetime), unlimited Strength (balls), Supersize levels, all 5 abilities, Best Drop.

## 4. The machine and the floors
The machine grows into a tower: a 110-wide board with a dense **bottom board** (8 peg rows, y = 14-70, pegs every
10, rows every 8) and, above it, **ring shafts** for floors 3-10 (24 studs each, 2 peg rows each).
**11 Prize Bins** at the bottom. **RULE: each floor drops straight into the board at its own height** through a
full-width intake. A higher floor = more pegs + more rings below it + a bigger floor multiplier.
| # | Floor | Deck Y | Floor ×  | Speed to unlock | Ring below it (§7) | First-visit reward |
|---|---|---|---|---|---|---|
| 1 | Low | 40 | ×1 | - | Golden | - |
| 2 | Mid | 71.5 | ×2 | 6 | Emerald | 500 |
| 3 | High | 95 | ×3 | 9 | Ruby | 2K |
| 4 | Extra High | 119 | ×5 | **12** (rev 5) | Obsidian | 8K |
| 5 | Really High | 143 | ×8 | **17** (rev 5) | Diamond | 32K |
| 6 | Crazy High | 167 | ×12 | **25** (rev 5) | Sapphire | 128K |
| 7 | Sky High | 191 | ×18 | 35 | Amethyst | 512K |
| 8 | Over the Moon | 215 | ×27 | 44 | Moonstone | 2M |
| 9 | In Space | 239 | ×40 | 54 | Stardust | 8M |
| 10 | At the Top | 263 | ×60 | 65 | Rainbow | 32M |
- **Backdrop (art-director):** blue sky to Sky High, clouds below you at Sky High, a giant moon at Over the Moon,
  starfield and planets for In Space and At the Top. Each floor has a big name sign at its landing.
- **Stairs (owner):** two identical straight switchback staircases, **one on each side** of the machine, 35°,
  10 wide, a 10 × 10 landing at every floor. Walking-line length to floor Y ≤ **2.1 × Y** studs. No obstacles, no
  player collision.
- **Slide (rev 5, owner request, decisions.md):** a spiral along the east tower with an entry at every deck, ending
  ≤ 10 studs from the Pile. It's the default way down after the slam; a **SKIP** button teleports you home instead.
- **Locked floor:** a neon bar across its deck entry, "SPEED 14"; the stairs continue past it. Stepping in = toast.
- **Floor unlock (first time, lifetime):** a full-screen banner "SKY HIGH UNLOCKED!", confetti, the floor's ring
  flashes, the first-visit reward is paid **when you first drop from it**, and a server toast "Sam reached SKY HIGH!".

## 5. Core mechanics
**5.1 Pick up.** Walk into the Pile (16-stud mound). Auto: if carrying 0 and not on a deck, `Carry = balls(Strength)`.
Two-arm overhead pose (contract §1.2). Up to 6 balls shown; beyond, the top ball wears "×N" (formatted).
**5.2 Climb.** Walk (WASD / thumbstick). WalkSpeed from Speed (§6). Each stud of height climbed while carrying
trains you (§6), "+XP" pops at your feet. Passing a floor's landing flashes its name sign.
**5.3 Super Jump (Jump stat, unlocks at Speed 6).** A glowing **Jump Pad** sits at the stair foot (floor 0) and at
every floor landing, both sides. Standing on one shows the **SUPER JUMP** button (mobile: big button above DROP;
desktop: Space while on a pad; gamepad A). The jump is an arc lasting **1.0 s** up **jumpFloors = 1 + floor(Jump / 5)**
floors, capped at your highest unlocked floor (and at 9). You land on the target floor's pad, so you can chain.
Server checks: on a pad (10 Hz poll), carrying or not, target unlocked, 0.8 s between jumps. The climb counter
(contract §1.3) is credited with the height, so deck entry still validates. Jumping gives **Jump XP** and Strength
XP, **not** Speed XP: walk to train Speed (and reach new floors), jump to go fast.
**5.4 Drop Rail and DROP.** As before: the rail carries you ping-pong at 14 studs/s across the floor; the drop line
shows your entry point and **lights up in a ring's gem colour when it passes over that ring's current position**
(rings below you, predicted at arrival). Hold DROP (mobile button, hold E / click, R2) pours 8 balls/s. AFK guard:
auto-pour after 20 s on the rail.
**5.5 Unlimited balls: weighted representatives.** Carrying N balls pours **M = min(N, 24)** physical balls; each
carries weight **w** (N split evenly; the first N mod M get +1). A ball with w > 1 shows a "×w" badge (formatted)
in the fall. Every payout of that ball × w. Pour time ≤ 3 s at any N. Ability Ball Burst doubles N.
**5.6 The fall and payout.** Server 2D sim per ball at release (contract §1.1). Per ball:
`pay = (BallValue + hits × PegValue) × bin × BinPower × floor × (1 + rings) × w × Supersize × FEVER × friends`
`rings` = number of gem rings this ball threaded (§7). Credited at the slam. Jackpot: §8.
**5.7 Slide or SKIP (rev 5).** At the slam you ride the slide down from your deck (8-14 s). The ride **trains**:
**+0.75 × deckY Strength XP and +0.5 × deckY Speed XP**, paid in "+XP" pops along the way (SKIP forfeits it:
slide = training, SKIP = speed). **SKIP** (always shown): the server `PivotTo`s you to the Pile edge (a "whoosh" puff, the camera eases
back from the fall cam in 0.4 s). Leaving the rail mid-pour is impossible; the stack empties first.
**5.8 Bins show their value.** Each bin's face shows **your** multiplier, `bin × BinPower`, as "×7.5" (client text,
per player). Buying Bin Power makes every bin pop and count up to its new value.
**5.9 Upgrades (Tickets, Booth by the Pile or the HUD UPGRADES button).**
| Upgrade | Effect at level L | Cost L → L+1 | Max |
|---|---|---|---|
| **Ball Value** | BallValue = L | 50 × 2.0^(L−1) | 100 |
| **Peg Bonus** | PegValue = L | 200 × 2.1^(L−1) | 100 |
| **Bin Power** | every bin × (1 + 0.25 × (L−1)) | 500 × 2.2^(L−1) | 100 |
| **Ring Reach** | your balls count a ring if they pass within (ring radius + 0.4 × (L−1)) studs | 5,000 × 3.0^(L−1) | 11 |
Panel: level, effect now → next, cost, pulsing BUY; "BUY MAX" button buys as many levels as affordable.

## 6. Training: Strength, Speed, Jump (climbing and AFK)
- Three stats, each with a level and an XP bar on the HUD (arm, sneaker, spring icons). **Unlimited levels.**
- **XP to level from L:** `floor(20 × L^1.15)` (all three).
- **Strength → balls:** `balls(L) = L + floor(L² / 40)`: 1, 2, 3 … 10→12, 20→30, 40→80, 60→150, 100→350.
  Strength XP per stud of height gained while carrying (walk or jump): `1 + 0.01 × (N − 1)`, max ×3.
- **Speed → WalkSpeed** `min(50, 20 + 0.5 × (L − 1))` and **floor unlocks** (§4). Speed XP: 1 per stud **walked** up.
  Speed requirements scale with floor height so the walking climb at unlock stays ≤ 11 s (§2).
- **Jump** (shown from Speed 6; a banner "JUMP UNLOCKED!"): jumpFloors = 1 + floor(Jump / 5). Jump XP:
  **15 per floor** jumped.
- **AFK stations (owner):** a training yard beside the Pile with 4 **Treadmills** (Speed), 4 **Weight Benches**
  (Strength) and 4 **Jumping Jacks mats** (Jump). Prompt "Train" (or step on) → a looping animation; leaving or
  moving stops it. XP/s = `max(2, highestFloorY / 40)` × Supersize XP bonus (Low 2/s … At the Top 6.6/s): about
  half of active climbing, no Tickets. Server checks the player stays on the station (1 Hz). Roblox's own 20-min
  idle kick still applies; progress is saved every 60 s.
- **Milestones (rev 5):** every **5th level** of any stat pays a bonus of **3 × your last-10 average drop** Tickets
  (min 100) with a "MILESTONE!" banner and chest-pop sound. Slide XP rates differ per stat so Strength and Speed
  level-ups interleave instead of landing together.
- **Level up:** pop on the bar, chime, "STRENGTH 21! Carry 32 balls!" / "SPEED 14! EXTRA HIGH unlocked!" /
  "JUMP 10! Jump 3 floors!". The stack visibly grows on the next pick-up; the speed-lines puff on Speed.

## 7. The gem rings (the twist, rev 4)
- **One ring per floor**, hung **mid-gap** between peg rows below that floor's intake (rev 4b, advisor #4):
  Golden y = 34, Emerald 58, floors 3-10 at Y_k − 11 (84, 108 … 252); contract §1 `Layout.Rings`). **Ø 9**, facing the camera. Each moves **continuously**, ping-pong over x = −45 … 45, at
  **4 + 0.6 × (k − 1) studs/s**, each with its own start phase (so they drift in and out of line):
| k | Ring | Speed | Colour cue |
|---|---|---|---|
| 1 | Golden | 4.0 | gold |
| 2 | Emerald | 4.6 | green |
| 3 | Ruby | 5.2 | red |
| 4 | Obsidian | 5.8 | black glass, purple rim glow |
| 5 | Diamond | 6.4 | white-blue sparkle |
| 6 | Sapphire | 7.0 | deep blue |
| 7 | Amethyst | 7.6 | violet |
| 8 | Moonstone | 8.2 | pale silver-blue |
| 9 | Stardust | 8.8 | white with star particles |
| 10 | Rainbow | 9.4 | cycling hues |
- **Rings stack (owner):** each ring a ball threads adds +1 to its ring multiplier: **×(1 + n)**. 1 ring ×2,
  2 rings ×3, 5 rings ×6. A ball from floor k can thread up to k rings.
- **Gold:** a ball that threads ≥ 1 ring turns **gold** (sparkle trail tinted with the last ring's gem) and shows
  "×(1+n)". Each thread pops the ring ("EMERALD! ×3") with a rising gem chime.
- **The decision:** pour now or ride the rail until your drop line lights up over one or more rings. Higher floors
  have more rings to line up and more value, but each ring moves faster. Readable: rings glow, the drop line
  colours, and a small "ring lane" tick on the rail shows each ring below you.
- **Golden Hour** (one of the rotating server events, §16): all rings **Ø 13.5** (×1.5) and jackpot chance ×2.

## 8. The Jackpot Bin (×1,000)
- A neon cup (7-stud opening) drifting continuously along the bottom (x = −48 … 48, 2.4 studs/s, no parking).
- **One jackpot roll per drop (rev 4b, drop-open roll):** when the drop opens, the server draws one number u; the
  first ball whose ring count n gives `u < min(0.08, 0.02 × n)` (rev 6, QA-17: Per 0.01 → 0.02, Cap 0.10 → 0.08) is the **jackpot ball** (equivalent to one roll on
  the drop's best n). Golden Hour and Lucky Cup each ×2; boosted cap 0.16. 0 rings = no jackpot.
- **Delivery: the CUP DASH (rev 4b).** The cup leaves its drift at 60 studs/s, races to wait under the jackpot ball's
  landing point ("THE CUP IS COMING!" for everyone), catches it, then glides back. If the cup is busy with another
  dash, the jackpot carries to that player's next gold ball (contract §1.5). The jackpot ball pays
  **×1,000 instead of its bin**: `(BallValue + hits × PegValue) × BinPower × floor × (1 + n) × 1,000 × w × …`.
- **Fail:** nothing extra (no kick-out). If the best gold ball passes within 6 studs of the cup anyway → "SO CLOSE!".
- Odds feel (rev 6): one ring 2%, 2 rings 4%, 3 rings 6%, 4+ rings 8% (cap). Live v40 at 0.01·n: High 0/60, Crazy
  ~1/55, Top ~1/33; doubling Per puts High ~1/30-50, Crazy ~1/27, Top ~1/15-17 (at the cap).

## 9. Shop abilities (owner: 5, Tickets; equip one, HUD ability button with a cooldown ring)
| Ability | Price | Effect | Cooldown |
|---|---|---|---|
| **Ring Slow** (co-op) | 5K | **Server-wide:** all rings and the cup move at 40% speed for 20 s. Toast to all: "Sam slowed all the rings!" Refused while one is active ("Rings already slowed!"). | 120 s |
| **Hype Spark** (co-op) | 75K | Adds 25% to the server Hype Meter. "Sam sparked the Hype!" Refused during FEVER. | 180 s |
| **Lucky Cup** | 750K | Your next 3 drops: jackpot chance ×2 (boosted cap 0.16). The cup glows your colour. | 150 s |
| **Ball Burst** | 5M | Your next pick-up carries ×2 balls. | 90 s |
| **Mega Split** (final) | 50M | Your next drop: **every peg hit doubles that ball's ×w** (badge ×1 → ×2 → ×4 …), up to 6 doublings (×64) per ball. | 600 s |
Abilities are shop items: kept through Supersize. Using one: the button flashes, a sound, a short banner.

## 10. Hooks: Supersize, FEVER, goals, daily, skins
- **Supersize (prestige):** cost **250M × 5^S** Tickets (rev 5; 250M, 1.25B, 6.25B …), at the Supersize Pad by the Booth.
  **Resets:** Tickets, the 4 upgrades, Strength. **Keeps:** Speed, Jump, floors, first-visit flags, shop items,
  abilities, Best Drop, daily streak. **Bonus:** Tickets ×(1 + 0.5 × S) and training XP ×(1 + 0.5 × S), shown as
  "×2.5 TICKETS FOREVER" on the pad. Carried ball +10% size per level (max +60%) and a tier colour (Silver, Gold,
  Ruby, Emerald, Diamond, Rainbow). Name-tag badge "S3". Confirm dialog lists resets/keeps. Server toast.
- **Hype Meter → FEVER (co-op):** each drop adds `1 + floor(M / 6)` points (max 5); target 12 × players (12-120).
  FEVER = 30 s, all Tickets ×2 for everyone, neon strobe, music layer, HUD "FEVER 0:24".
- **Server events:** §16. Countdown "BALL RAIN IN 3:42" always on the HUD and the marquee.
- **Next goal (always one line on the HUD, tap = go there):** in order: an affordable upgrade ("BUY Ball Value 7!") →
  the next floor ("Speed 14 unlocks EXTRA HIGH: 72%") → the next ability ("Lucky Cup: 41%") → Supersize % → Best Drop.
- **Daily (kit, rev 7: scaled):** day d pays **max(fixed_d, k_d × your last-10 average drop)**, fixed 1K / 5K /
  25K / 100K / 500K / 2M / 10M, k = 5 / 8 / 12 / 16 / 20 / 30 / 50 (the kit pays fixed; the game credits the top-up
  in the same toast). The 7-day strip shows every day's amount at today's scale, day 7 as a big chest; the panel
  opens once per session on join when claimable; the HUD gift button pulses until claimed. Missing a day restarts. Challenges (3 per day from): `drops` 20 → 2K,
  `pegs` 1,000 → 2K, `rings` 15 threads → 5K, `deep` a 3-ring ball → 10K, `fever` 1 → 5K, `afk` 120 s of station
  training → 2K, `topfloor` 5 drops from your highest floor → 10K.
- **Shop cosmetics:** skins 500 Sky Blue, 2K Bubblegum, 10K Lime Glow, 50K Lava, 250K Galaxy, 1M Chrome,
  10M Neon Prism; trails 1K Sparkle, 25K Comet, 150K Rainbow, 750K Lightning, 5M Starfall. Starter: Classic Red.
- **Big-number tally:** the fall tally scales its font and colour by magnitude (white < 1K, gold K, orange M,
  magenta B, rainbow T+), so every new suffix is a moment.

## 11. The fall's feedback spec (kept from rev 1; additions marked rev 4)
| Moment | Screen | Sound (synth) |
|---|---|---|
| Pour starts | Camera eases (0.35 s) to the Fall Cam framing your balls + 12 studs, FOV 70; vignette in your trail colour; tally at 0. **Rev 4:** on floors 3+, the cam starts high and tracks the swarm down the tower. | "Glug-pop" per ball, rising. |
| Peg hit (yours) | Peg flashes white 0.12 s + sparks; batched "+N"; tally rolls. | Plink chain: C-major pentatonic, 15 steps, ≤ 12/s, reset after 0.4 s. |
| Combo ladder | Rungs at 10, 25, 50, 100, 200, 400, 800 hits; edge glow; shake 0.05 + 0.02 × rung (max 0.25); FOV −2. | Chime per rung, a semitone up. |
| **Ring thread (rev 4)** | The ring bursts in its gem colour, "EMERALD! ×3" pops, the ball turns gold and its badge updates; brief edge flash in the gem colour. | Gem chime, pitch up one step per ring this ball has threaded. |
| Mega Split doubling (rev 4) | The ball's ×w badge pulses and doubles. | A "bloop" rising per doubling. |
| Descent | FOV 70 → 55 near the bins; bins pulse. | Music ducks 30%. |
| Last rows | Camera dollies 4 studs in over 0.6 s. | Riser. |
| Bin landing | Bin flashes and pops **its shown value** ("×7.5"); the ×25-base bin fires a beam. | Chord by tier. |
| Total slam | Tally flies to centre, scale 1.6 → 1, shake, tickets fly to the HUD counter. "NEW BEST DROP!", "MEGA DROP!" (≥ 10× last-10 average). | "Ka-CHUNK" + coin roll. |
| Jackpot | 0.6 s freeze, white flash, "JACKPOT ×1,000", confetti, a ticket fountain from the machine top seen by all, server banner. | Silence → bell → arpeggio → ticket rain. |
| **Cup dash (rev 4b)** | "THE CUP IS COMING!" banner, the cup streaks across the bins with a neon trail and speed lines, the camera widens to show cup and ball together, the jackpot ball pulses. | A rising **siren riser** until the catch, then the jackpot freeze. |
| Near miss | 0.4 s hold on the cup, "SO CLOSE!". | Slide-whistle down. |
| Others' balls | Peg flashes and ring bursts visible for all; no popups. | Quiet 3D plinks (0.15), ≤ 8/s. |
| **Floor unlock / level up (rev 4)** | Full-width banner, confetti burst, the stat bar flashes. | Fanfare (unlock), chime (level). |

## 12. Players and edge cases
- **Solo:** everything works; Hype target 12; Golden Hour on schedule; Ring Slow still announces (to you).
- **Join / leave:** join anytime into FEVER/Golden Hour; a leaver's landed balls are credited and saved; in-flight
  balls removed. Joiners receive all live balls.
- **Ball cap:** ≤ 24 representatives per player, **120 per server**; pours share free slots round-robin ("Machine busy!").
- **Many players on the stairs:** two staircases, no player collision, pads on both sides.
- **Stuck ball:** sim nudge at 6 s, settle at 10-15 s. Fall from At the Top ≤ 10 s (MaxSpeed 60).
- **AFK:** stations are the AFK path; auto-pour after 20 s on a rail; idle elsewhere is harmless.
- **Death/reset while carrying:** the stack returns to the Pile; nothing lost. Reset mid-jump lands you at the Pile.
- **Ring Slow + Golden Hour together:** both apply. Two Ring Slows: the second is refused (no cooldown spent).

## 13. Balance table
| Value | Number | Why |
|---|---|---|
| Bins (base) | 0.5, 1, 2, 3, 6, 25, 6, 3, 2, 1, 0.5 | Aiming matters; shown × BinPower |
| Floor × / Y / Speed req | §4 | Climb at unlock ≤ 11 s; a new floor every ~5-20 min early |
| Rings | Ø 9, speed 4 + 0.6(k−1), ×(1 + n) | Advisor #3; stacking = owner's "double" |
| Jackpot (rev 6) | p = min(0.08, 0.02 n) per drop (boosted cap 0.16); ×1,000 the ball | 1 in 15-40 from your top floor |
| Representatives | M = min(N, 24), weight w | Unlimited balls, fixed physics cost |
| XP need | 20 × L^1.15 | Level-ups trips 1, 2, 4, 6, then every 2-4 |
| Balls | L + floor(L²/40) | Accelerating stack growth |
| WalkSpeed | 20 + 0.5(L−1), cap 50 | Stairs stay controllable |
| Jump | 1 + floor(J/5) floors per 1.0 s jump | Skips cut climbs 35-50% |
| AFK XP/s | max(2, highestFloorY / 40) | ~half of active; no Tickets |
| Upgrades | §5.9 | Ball Value 50 so trip 1 (60) buys the first |
| Supersize (rev 5) | 250M × 5^S; ×(1 + 0.5S) Tickets and XP | v40 hit 50M at 28 min; ×5 ≈ +10 min → ~38-42 min |
| Slide XP (rev 5) | Strength 0.75 × deckY, Speed 0.5 × deckY; SKIP = none | Slide time trains; staggers level-ups |
| Milestone (rev 5) | every 5th stat level: 3 × last-10 average drop (min 100) | Fills gaps between floors |
| Abilities | 5K / 75K / 750K / 5M / 50M | One new ability per floor tier |
| Hype / FEVER / Golden Hour | 1 + M/6 per drop, 12 × players / ×2 30 s / every 300 s for 60 s | Co-op peaks |
| Floor first-visit | 500 × 4^(k−2) | Each unlock pays ~3-5 trips |
Sim (scratch EV model, 24 reps, ring thread ≈ 12% per ring): first-run unlocks Mid 1.4 / High 4.2 / Extra 9.6 /
Really 18.8 / Crazy 32.8 / Sky 52.8 min walking only; Mid req raised 5 → 6 after the sim.
Rev 5 (live v40 with slide: Extra 12.8, Really 24.4, Crazy 37.3): Speed reqs 14/20/27 → 12/17/25 (cumulative XP
−29/−30/−16%) plus slide Speed XP (~+10% rate) → estimates Extra ~8.5, Really ~16, Crazy ~29 min.

## 14. Saved data (beyond the kit)
`upgrades = { ballValue, pegBonus, binPower, ringReach }`, `strength`, `speed`, `jump` = `{ level, xp }`,
`supersize`, `floorsVisited` (bitset of first-visit rewards paid), `tutorial` (0, 1, 2),
`stats = { drops, balls, jackpots, rings }`. Ability cooldowns and pending Lucky Cup/Ball Burst/Mega Split charges
are not saved (cooldowns reset on rejoin; pending charges are lost). Saved on leave + every 60 s.
Migration from rev 3 saves: `goldRing` → `ringReach` (same level); `deck` data ignored.
Rev 7: `receipts` (last 50 PurchaseIds), `invites = { count, paidIds }`, `coilOn`, `autoPourOn`, `welcomeGift`.

## 15. Onboarding (rev 4b: a short gate teaches the rings)
- **Spawn:** facing the tower as storms rain through the rings; the ×1,000 cup blinks. Intro (3 lines, 6 s).
  Arrow to the Pile.
- **Trips 1-2 gate (advisor #4):** on the rail, DROP shows **"WAIT…"** with a countdown **"NOW in 3…"** (predicted seconds left, rev 5) until the drop line is over the Golden Ring
  (predicted at arrival), then **"NOW!"**. Capped at **10 s**: at the cap it shows "NOW!" anyway and the steer does the
  rest. Auto-pour is off during the gate. This teaches "pour when your line glows on a ring".
- **Trip 1:** "Climb to LOW!" → gate → the ball is steered through the Golden Ring ("GOLDEN! ×2") into a ×6 bin:
  (1 + 4) × 6 × 2 = **60 Tickets** → "Buy Ball Value!" (50). Strength and Speed level up.
- **Trip 2:** gate → the jackpot is forced (p = 1): **THE CUP IS COMING!** dash and catch: **JACKPOT** (≈ 12K) →
  "Spend your jackpot! Try BUY MAX!".
- **Trip 3:** "Pour when your line glows on a ring!" (no gate from now on). **Trip 5+:** "Train here while you rest!".
- **Speed 6:** "JUMP UNLOCKED! Stand on a pad!". First ability affordable: "Abilities are in the SHOP!".

## 16. Server events (rev 7, owner: "server events"; co-op only, no ranking)
Kit `Rounds` cycle: lobby 240 s (countdown on the HUD and marquee: "RING RUSH IN 3:42") → event 60 s → 5 s results
banner. The event type **rotates in a fixed order**: Golden Hour → Ball Rain → Ring Rush → repeat (each every 15 min).
| Event | Rule for 60 s (everyone) | Look | Results banner |
|---|---|---|---|
| **Golden Hour** | Rings Ø ×1.5; jackpot chance ×2 (boosted cap 0.16) | Sunset-gold sky | "Server jackpots: N" |
| **Ball Rain** | Every pick-up carries ×2 balls; the tower top sprays decorative balls on the plaza | Blue sparkle sky, falling balls | "Balls dropped: N" |
| **Ring Rush** | All rings and the cup move at 50% speed and are Ø ×1.25 | Rings pulse, speed lines reversed | "Rings threaded: N" |
Stacking: Ring Rush × Ring Slow (0.4) = 0.2 speed; Ball Rain × Ball Burst × ×2 Balls = ×8 balls (max). Join mid-event:
it applies at once. Solo: events run on schedule. Content: `Content.Events`.

## 17. Robux store (rev 7, owner request; fair and family-friendly)
**Rules:** no paid random rewards; nothing paid unlocks a floor (floors need Speed levels, which can't be bought);
every floor is reachable free; passes multiply after Supersize, FEVER, events and friends; costs (upgrades,
Supersize, abilities) never change for payers. Receipts: `ProcessReceipt` is idempotent (PurchaseId saved in the
Store blob before granting; `PurchaseGranted` only after the save). Passes: `UserOwnsGamePassAsync` at join (cached)
+ `PromptGamePassPurchaseFinished` grants live.
**Developer Products (Ticket packs scale with you; "avg" = last-10 average drop, the exact amount is shown first):**
| Product | Robux | Grants |
|---|---|---|
| Ticket Handful | 19 | max(2K, 10 × avg) |
| Ticket Bucket | 79 | max(10K, 50 × avg) |
| Ticket Crate | 249 | max(50K, 200 × avg) |
| Ticket Vault | 699 | max(250K, 700 × avg) |
| Server FEVER | 49 | Starts FEVER for **everyone** now (or right after the current one): "Sam started FEVER for everyone!" |
The amount is snapshotted when the prompt opens (kept 5 min) so the grant matches what was shown. Packs aren't
doubled by ×2 Tickets.
**Game Passes:**
| Pass | Robux | Effect |
|---|---|---|
| **×2 Tickets** | 399 | Every drop payout ×2 (bins, pegs, jackpots), plus first-visit and milestone rewards. Not packs, daily or invites. |
| **×2 Balls** | 349 | Balls carried ×2 at every pick-up (N × 2; weights, no extra physics). Training XP unchanged. |
| **Speed Coil** | 99 | A glowing coil worn on the belt (hands hold the ball), toggled on the HUD: WalkSpeed ×1.25 (cap 62). No Speed XP, no floor unlocks. |
| **Jump Coil** | 99 | Normal jumps 1.5× higher; **Super Jump +1 floor** (unlocked floors only; needs Jump, from Speed 6). |
| **Flying Carpet** | 299 | CARPET button at the Pile or any landing: pick any **unlocked** floor, a 3 s flight to its deck. Strength XP for the height; no Speed XP. |
| **Auto-Pour** | 149 | Toggle: DROP auto-holds when your drop line glows over ≥ 1 ring (or after 4 s on the rail). Off during the trip 1-2 gate. |
| **VIP** | 199 | +10% Tickets, gold "VIP" name tag, VIP Gold ball skin and Gold Dust trail. |
**Where (Content.Robux, Content.Invite, Content.Events):** a **STORE** button on the HUD (Robux icon, separate from the Ticket SHOP) with Passes / Tickets tabs, and a
**Pass Stand** in the plaza beside the Booth with a 3D model of each pass. **Upsells (gentle):** at most one soft card
per session, never in the first 10 min, never during a fall or the tutorial, always with a "No thanks"; triggers:
the 3rd floor unlock (Flying Carpet) or the first 5-minute AFK session (×2 Balls). No timers, no "last chance".

## 18. Invite friends (rev 7)
- An **INVITE** button on the HUD (and on the Pass Stand): `SocialService:PromptGameInvite` with
  `ExperienceInviteOptions.LaunchData = { inviter = UserId }`.
- When a player joins whose `GetJoinData()` has `ReferredByPlayerId` (or LaunchData `inviter`), it's their **first
  visit ever**, and they stay **3 minutes**: the inviter gets **max(25K, 100 × avg) Tickets** and a permanent
  **+5% Tickets per invited friend (cap +25%)**; the new player gets a **5K welcome gift**. Each invitee counts once.
  If the inviter is offline, the reward waits in a DataStore (`MBD_Invites_v1`, UpdateAsync) and pays on their next join.
- Toasts: "Sam joined from your invite! +25K" / "Welcome! Your friend's gift: +5K". The existing friend-in-server bonus
  (10% per friend, cap 30%) still applies.

