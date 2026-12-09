# Game design: Mega Ball Drop (at most 400 lines; keep design/sheet.md in sync)

Binding inputs: `design/owner-notes.md` (Gate A), the "Final (owner changes)" pitch, idea-rating Try 2.
Co-op simulator: **no PvP, no hazards, no lives, no losing.** One shared machine; everyone's balls are visible.
Every number lives in the **balance table** (§12) and in `src/shared/Config` (the engineer's file). Tune there.
Economy numbers come from an expected-value sim (sketched in §12); QA confirms them on real physics.

## 1. Kit configuration
| Kit part | Setting |
|---|---|
| `Currency` | name **Tickets**. Credited **per drop** with `Currency.credit(h, n, "drop")`, not per round. Round payout off (`perPoint = 0`, `minimum = 0`). |
| `Rounds` | Drives **Golden Hour** only (§8). `lobby = 240` (incl. countdown 5), `roundTime = 60`, `results = 5`, `minPlayers = 1`, `entry = "auto"`, `earlyEnd = "none"`, `lateJoin = true`, `lateJoinUntil = 60`. |
| `Lives`, `Podium`, `Collection` | **Off.** |
| `Score` | `leaderstats = { "Coins", "Best" }` shown as **Tickets** and **Best Drop**. Best = the biggest single drop (the game calls `Score.add` with each drop total, then `commitBest`; round score isn't shown). All-time top 10 board = **Biggest Drops** wall in the plaza. `live = false` (no round board, not a competition). |
| `Shop` | Skins = **Mega Ball skins**, trails = **ball trails** (in the fall). No abilities. `onEquip` recolours the carried and dropped balls (not the avatar). Items §9. |
| `Daily` (M2) | Streak 100 / 250 / 500 / 1K / 2.5K / 5K / 25K Tickets. Pool §9. |
| `Social` (M2) | Friend bonus 10% per friend, cap 30%, on every drop. |
| `NextGoal` | Game sources first: cheapest upgrade, next deck unlock, Supersize progress (§9). |
| `Net` | Remotes in §4-§8 (the engineer writes the spec). |
| `UI.Format` | Every number: 1,234 below 10K, then 12.3K / 4.56M / 7.8B / 1.2T. |

## 2. Difficulty target (there's no fail state; QA measures pacing and odds)
| Metric | Band |
|---|---|
| Trip time (pick-up to landing at the Pile), Low / Top deck at base Speed | 14-18 s / 22-28 s |
| Jackpot rate on **timed** trips (cup under the ring when you pour) | 1 per 15-25 trips |
| Jackpot rate on **untimed** trips | ≤ 1 per 150 trips |
| Average bin multiplier, single ball poured at the centre of the Low deck | 8-14 |
| Stuck balls (needing the 6 s nudge) | < 1 in 200 |
| Fresh player: 1st / 5th / 10th / 20th upgrade | trip 1 / ≤ 2 min / ≤ 4 min / 5-8 min |
| Mid deck / Top deck unlocked | 3-6 min / 20-30 min |
| First Supersize | 35-50 min |

## 3. Loops
- **Trip (15-25 s):** walk into the **Ball Pile** → the Mega Ball(s) jump onto your head → climb the stairs to a
  deck → the **Drop Rail** carries you along → **hold DROP** to pour → the **fall** (camera on your swarm) while you
  ride the **Slide** down → total slam → you land beside the Pile and the **Upgrade Booth**.
- **5 minutes:** buy upgrades between trips, train up to the next deck, fill the **Hype Meter** for FEVER, and catch
  **Golden Hour** (every 5 min, countdown always visible).
- **Long:** Strength 40, the Top deck, a personal Best Drop, **Supersize** levels (a bigger, shinier ball), skins,
  trails, the Biggest Drops wall, the daily streak.

## 4. The machine (the art-director's question answered)
A 120-stud arcade cabinet in a sunny plaza, its board facing the plaza. Board: 110 wide × 110 tall, a back wall,
a front glass pane, **13 peg rows** every 8 studs (y = 110 down to y = 14), pegs every 10 studs, alternate rows
offset 5. **11 Prize Bins** along the bottom (each 10 wide, y = 0-6).
**Stairs:** one wide (10-stud) zig-zag staircase up the right side, no obstacles, players don't collide with players.
It passes three **decks** (ledges). **RULE: each deck drops straight into the board at its own height** through
a full-width intake slot in the glass. No chutes. A lower deck = fewer peg rows = less value, but more accuracy:
| Deck | Height | Peg rows below | Deck multiplier | Unlock |
|---|---|---|---|---|
| **Low** | y = 40 | 4 | ×1 | always |
| **Mid** | y = 75 | 8 | ×2 | Speed 5 |
| **Top** | y = 115 | 13 | ×4 | Speed 12 |
A locked deck shows a neon bar across its entry with "SPEED 5" on it; the stairs keep going past it (no block).
One **Slide** (a spiral tube on the left side) has an entrance at the left end of every deck and exits at the Pile.

## 5. Core mechanics (M1)
**5.1 Pick up.** Walk into the Ball Pile zone (a 16-stud mound of giant balls). No button: the server checks
you're carrying 0 balls and not on a deck, then sets `Carry = Strength balls` (capped at 40). Pose: **both arms up,
holding the Mega Ball over your head** (R15 and R6 arm Motor6Ds). Balls stack upward as a wobbling totem (spring
sway). Up to 6 balls are shown; beyond that, the top ball wears a "×N" badge and the stack glows brighter.
Sound: a heavy "whump" per ball, rising in pitch. Ball size: 5 studs (Supersize scales the *carried* look, §7).
**5.2 Climb.** Normal walking (WASD / thumbstick). WalkSpeed = Speed stat (§6). Jump is allowed but useless.
You can't pick up again while carrying. The **climb trains you** (§6): XP pops "+1" per step at the feet.
**5.3 Drop Rail.** Step onto any unlocked deck: you're locked onto the **Drop Rail**, a conveyor that carries you
ping-pong along the board's width at **14 studs/s** (110 studs one way ≈ 7.9 s). It never stops. A **drop line**
(a dashed neon beam) shows exactly where your balls will enter. Input: **hold DROP** (big round mobile button
bottom-right; desktop hold **E** or left mouse on the button; gamepad R2). While held, the server pours your stack
at **8 balls/s** from your current rail position; release pauses the pour. The server checks: you're on a deck
rail, you have balls, the rate limit (≤ 10 pour toggles/s). AFK guard: after **20 s** on the rail you auto-pour.
**5.4 The fall.** Balls are server-simulated (network owner nil), collision group `Balls` (no ball-ball, no
ball-player collision). Every **peg hit** by your ball scores **Peg Value** Tickets-points into that ball's tally.
A ball's payout when it lands in a bin:
`ball = (BallValue + hits × PegValue) × bin × BinPower × deck × gold(×3) × Supersize × FEVER × friends`
The drop total is credited at the **total slam** (§10). Jackpot payout: §8.1.
**5.5 Slide.** When your stack is empty, you're seated on a slide sled at the nearest slide entrance and carried
down on a fixed path in **5 s** (Low 3.5 s). You arrive by the Pile as the total slams. Input none; the camera is on
the fall (§10) and returns to you for the last ~1 s with a "whoosh" landing puff.
**5.6 Upgrades (Tickets).** At the **Upgrade Booth** next to the Pile (ProximityPrompt "Upgrades") or the HUD
**UPGRADES** button anywhere. The panel lists each upgrade, its level, the effect now → next, and the cost; a
pulsing "BUY" when affordable. Server checks funds and max level.
| Upgrade | Effect per level | Cost to go L → L+1 | Max | Milestone |
|---|---|---|---|---|
| **Ball Value** (M1) | BallValue = L (1, 2, 3...) | 75 × 2.0^(L-1) | 60 | M1 |
| **Peg Bonus** (M1) | PegValue = L | 200 × 2.1^(L-1) | 60 | M1 |
| **Bin Power** (M1) | every bin (not the Jackpot) × (1 + 0.2 × (L-1)) | 500 × 2.2^(L-1) | 60 | M1 |
| **Gold Ring** (M2) | ring diameter 9 + 0.5 × (L-1) studs | 2,000 × 3.0^(L-1) | 11 | M2 |
First upgrade (Ball Value 2, 75) is affordable after trip 1 (the scripted gold ball pays 90).

## 6. Strength and Speed training (M1; the owner's request)
- **Both stats have a level and an XP bar** on the HUD (left side, icons: a flexing arm, a sneaker).
- **Climbing trains both:** each stud of height you climb **while carrying** gives **1 Speed XP** and
  **1 + 0.05 × (balls − 1) Strength XP** (heavier loads train faster). Low deck = 40 XP, Mid 75, Top 115.
- **XP to level up from L:** `floor(40 × L^1.25)`. Strength 2 arrives at the top of trip 1 (40 XP).
- **Strength = balls carried** (Strength 1 = 1 ball, max 40). This is the main income growth.
- **Speed = WalkSpeed** `16 + 0.6 × (L − 1)`, max level 41 (WalkSpeed 40). Speed **unlocks decks** (Mid 5, Top 12).
- **Training stations (M2, rev 1)** (bottom of the plaza, beside the Pile): the **Lift Bench** (Strength) and the **Treadmill**
  (Speed). Hold the prompt / tap **TRAIN** for **5 s** (an animated lift or run) → **PUMPED**: that stat's XP ×2
  for your next **2 trips** (a flame icon on the bar). Doesn't stack beyond 2 trips. Server checks proximity and
  the 5 s hold. They're optional, but always worth a 5 s detour.
- **Level up:** a pop on the bar, "STRENGTH 3!", a chime, and the new effect ("Carry 3 balls!"). A deck unlock
  gets a banner and its neon bar shatters with a sparkle.
- **Pacing (sim, timed play):** Strength/Speed ≈ 4 by 3 min, 6 by 6 min, 9 by 13 min, 13 by 28 min, 20 by 60 min.

## 7. Supersize (prestige, M2)
- **Unlocks** when you hold the cost. Cost: **2.5M × 4^S** Tickets (S = current Supersize level): 2.5M, 10M, 40M...
- **Resets:** Tickets, all four upgrades, Strength and Speed (levels and XP). **Keeps:** Shop items, Best Drop, daily
  streak, Supersize level, tutorial flags.
- **Bonus per level:** **+50% Tickets** (×(1 + 0.5 × S), additive) and **+50% training XP** (same formula), so the
  rebuild is quick and training matters again every run.
- **Look:** the carried Mega Ball is **+10% bigger per level** (visual only, max +60%) and changes tier colour:
  S1 Silver, S2 Gold, S3 Ruby, S4 Emerald, S5 Diamond, S6+ Rainbow. A badge "S3" on the name tag.
- **Flow:** the Supersize Pad by the Booth glows when affordable. Confirm dialog lists what resets and what you
  gain. Then a growth animation (ball swells, burst, fanfare) and a server toast "Sam SUPERSIZED to S2!".

## 8. The twist: Gold Ring timing + the drifting ×1,000 Jackpot Bin (M1)
**8.1 Rules.**
- The **Gold Ring** (neon gold torus, diameter 9) sits in the board at **y = 34** (below the Low deck intake, so
  every deck can use it), in one of 11 lanes (x = -50 ... 50, step 10). Every **60 s** it moves to a new random lane
  (not the same one, a 3 s blink first). Shared by everyone.
- **The first of your balls through the ring this drop turns gold** (1 gold ball per drop, forever). Gold = ×3 in
  any bin.
- The **Jackpot Bin** is a neon cup (7-stud opening) floating at **y = 10** above the bins. It drifts ping-pong
  along x = -48 ... 48 at **2.4 studs/s** (an 80 s round trip). Normal balls pass through it (no collision) and land
  in the bin below. **Gold balls collide with it**: a gold ball inside = **JACKPOT**.
- **Jackpot payout:** `BallValue × 1,000 × deck × Supersize × FEVER × friends` (plus that ball's peg points).
  Bin Power doesn't apply. Big early (1,000 at Ball Value 1), about 10-20% of income late.
- **Near miss:** a gold ball touching the cup rim but not landing in it → "SO CLOSE!" sting and slow camera.
- **Cup roll (rev 2, measured fix):** when a gold ball enters the cup, the server rolls the deck's **open chance**:
  **Low 0.22, Mid 0.45, Top 0.80** (Config `JackpotOpenChance`). Success = JACKPOT. Fail = the cup's rim flashes red,
  the ball is **kicked out** (upward impulse 25 studs/s, random ±8 sideways), plays the near-miss beat
  ("SO CLOSE! It bounced out!") and still lands in a normal bin as a gold ball (×3). The near miss is part of the chase.
  - Golden Hour: open chance × 1.5 (cap 1.0). Tutorial steered balls (trips 2-4): chance **1.0**.
  - Why: real-server tests showed aligned Low pours turning gold 86% of the time (1 jackpot per 4.6 timed trips) and
    Mid untimed at 1/100; geometry knobs barely moved it. Start values: Low 4.6 × 1/0.22 ≈ 1/21 timed; Mid untimed
    ≈ 1/220. QA tunes each deck's chance so timed = 1/15-25 and untimed ≤ 1/150 (Top usually needs the least cut).
**8.2 Why it's a decision.** Pour now (fast trip, normal value), or **ride the rail and wait** until the cup drifts
under the ring and pour so a ball reaches the ring. Waiting costs seconds; a lower deck is more accurate but worth
less. Readable cues: a faint **gold dotted guide** hangs from the ring to the bottom; when the cup is within 6 studs
of the ring lane, the ring and cup both pulse and the HUD shows **"LINED UP!"** (shared, everyone sees it).
**8.3 Tuning knobs (QA, toward §2):** **the per-deck open chance first (rev 2)**, then cup opening (7), cup speed (2.4), ring height (34), ring diameter (9),
lane change (60 s). Untimed jackpots must stay ≤ 1/150.
**8.4 Golden Hour (M2, kit Rounds, every 5 min).** Lobby phase = "GOLDEN HOUR IN 3:42" on the HUD and the
machine marquee. Playing (60 s): the ring is **2× wide** (18), the cup drifts at **half speed**, the sky turns
sunset-gold, and the music switches to a faster loop. Results (5 s): banner "Server jackpots this Golden Hour: N".
No podium, no ranking.

## 9. The bonus: Hype Meter → FEVER (co-op, M2), shop and goals
- **Hype Meter:** a big vertical meter on the machine's side and a bar on the HUD. Every landed drop adds
  **1 + floor(balls / 10)** points (max 5). Target **12 × players present** (min 12, max 120): about one FEVER
  every 3-4 min at any server size. It doesn't fill during FEVER.
- **FEVER (30 s):** all Tickets **×2** for everyone, the machine's neon strobes, pegs flash rainbow, music +1 tempo
  layer, HUD countdown "FEVER 0:24". The player whose drop filled it gets a toast "You started FEVER!".
- **Shop (kit):** skins 500 Sky Blue, 2K Bubblegum, 10K Lime Glow, 50K Lava, 250K Galaxy, 1M Chrome;
  trails 1K Sparkle, 25K Comet, 150K Rainbow, 750K Lightning. Starter: skin "Classic Red". Prices are fixed (a
  first-run economy), so they're mid-term goals; Supersize doesn't take them away.
- **Daily challenges (M2, counted with `Daily.count`):** `drops` 15 → 1K; `pegs` 500 → 1K; `centre` (×25 bin)
  5 → 2.5K; `gold` 3 → 2.5K; `fever` 1 → 2.5K; `topdeck` 5 → 5K.
- **NextGoal sources:** "X more Tickets for Ball Value 6" (cheapest upgrade) → "Speed 12 unlocks the Top Deck"
  → "Supersize: 41% there" (once Top deck is open).

## 10. The fall's feedback spec (the heart of the game; M1)
All client-side from server events (batched per 0.1 s: `{ballId, pegId, hits}`, `{ballId, bin, pay}`, gold, jackpot).
| Moment | Screen | Sound (synth, original) |
|---|---|---|
| Pour starts | Camera eases (0.35 s) to the **Fall Cam**: front of the board, framing your balls' bounding box + 12 studs, FOV 70. Thin vignette in your trail colour. Tally appears top-centre at 0. | A "glug-pop" per ball poured, pitch rising across the pour. |
| Every peg hit (yours) | The peg flashes white 0.12 s + 6-spark burst; batched "+N" popup (gold if from a gold ball). Tally rolls like a ticket counter. | **Plink chain:** each consecutive hit climbs one step of a C-major pentatonic (15 steps, 3 octaves), max 12 plinks/s; resets after a 0.4 s gap. |
| Combo ladder (side rail) | Rungs at **10, 25, 50, 100, 200, 400, 800** hits light up; screen edges glow; shake 0.05 + 0.02 × rung studs (max 0.25); FOV punch −2. | A bright chime per rung, a semitone higher each rung. Ticker under the tally. |
| Swarm descends | FOV eases 70 → 55 as the median ball nears the bins; bins pulse in rhythm. | Music ducks 30%. |
| Gold ball | The ring flashes, the ball turns neon gold with a sparkle trail, "GOLD!" pop; the camera weights 50% toward it. | Rising whoosh + shimmer. |
| Last rows (lead ball < y = 20) | Camera dollies 4 studs closer over 0.6 s. | A held riser. |
| Each bin landing | The bin flashes and pops its "×6"; ×25 fires a light beam up its column. | Chord by tier: ×0.5-1 a soft note; ×2-3 a two-note; ×6 a triad; ×25 a full triad + sparkle. |
| **Total slam** (all landed, or 1.2 s after 90%) | The tally flies to centre, scale 1.6 → 1, 0.3 s shake, ticket burst flies into the HUD Tickets counter (which counts up). "NEW BEST DROP!" if it is. "MEGA DROP!" if ≥ 10× your last-10 average. | "Ka-CHUNK" + coin roll; a fanfare sting for NEW BEST. |
| **Jackpot** | **0.6 s freeze**: camera holds, near-silence, white flash 0.15 s; then "JACKPOT ×1,000" banner, confetti and a **ticket fountain from the machine top that every player sees**, server banner "Sam hit the JACKPOT!". | Silence → bell hit → rising arpeggio → ticket-rain loop (3 s). |
| Near miss / cup kick-out | 0.4 s camera hold on the cup, red rim flash, "SO CLOSE!" (kick-out: "SO CLOSE! It bounced out!"). | Descending slide-whistle. |
| Other players' balls | Peg flashes visible for everyone's balls (no popups unless the HUD is idle). | Quiet 3D plinks (volume 0.15, no chain), max 8/s per listener: the plaza always sounds alive. |
Skip: none needed (the fall ends while you slide). Reduced-motion setting turns shake off.

## 11. Players and edge cases
- **Solo:** everything works; Hype target 12; Golden Hour runs on schedule.
- **Join mid-anything:** spawn in the plaza facing the machine; join FEVER/Golden Hour instantly; the HUD shows
  the countdowns. **Leave mid-drop:** landed balls are credited and saved; in-flight balls are removed.
- **Many drops at once / ball cap:** at most **40 live balls per player** (Strength max is 40, so no overflow) and
  **120 per server**. When the server is at 120, pours share the free slots round-robin, so each pour just slows;
  the stack waits on your head, labelled "Machine busy!" if it's paused for more than 1 s.
- **Stuck ball:** no movement for 6 s → a nudge impulse; still stuck at 10 s, or alive at 15 s → it pays the
  nearest bin and despawns.
- **AFK:** auto-pour after 20 s on the rail; standing in the plaza is harmless; Roblox's idle kick applies.
- **Death/reset while carrying:** balls go back to the Pile; nothing is lost.
- **No danger by design** (owner note): no hazards, no PvP, no lives. The tension is the timing choice and the odds.

## 12. Balance table
| Value | Number | Why |
|---|---|---|
| Bins (left → right) | 0.5, 1, 2, 3, 6, **25**, 6, 3, 2, 1, 0.5 | Sharp centre: aiming matters; big stacks spray and average ~6 |
| Ball size / peg spacing / row gap | 5 / 10 / 8 studs | Giant balls still bounce between pegs |
| Rail speed / pour rate | 14 studs/s / 8 balls/s | 40 balls spray ~70 studs: a storm |
| Deck multipliers | ×1 / ×2 / ×4 | Top beats Low per second once Speed ≈ 12 |
| Gold | ×3, 1 per drop | Jackpot rare per trip (rating point 1) |
| Jackpot | BallValue × 1,000 × deck | A real ×1,000; shrinks as a share of income later |
| Ring / cup | Ø9 at y=34, lane change 60 s / 7-stud opening, 2.4 studs/s | Geometry for aiming |
| Cup open chance (rev 2) | Low 0.22 / Mid 0.45 / Top 0.80; Golden Hour ×1.5 (cap 1); tutorial 1.0 | 1 jackpot per 15-25 timed trips per deck; untimed ≤ 1/150 |
| XP need | 40 × L^1.25 | Strength 2 on trip 1; ~20 at 60 min |
| WalkSpeed | 16 + 0.6 × (L-1), max 40 | Top-deck climb 13 s → 5 s |
| PUMPED | ×2 XP, 2 trips, 5 s hold | Optional, always worth it |
| Upgrades | §5.6 | Sim: 1st trip 1, 5th ~0.5 min (trip-2 jackpot spree), 10th ~2-3 min, 20th ~6 min, 30th ~13 min |
| Supersize | 2.5M × 4^S; +50% Tickets and XP | First at ~40 min |
| Hype | 1 + balls/10 per drop; 12 × players | FEVER every 3-4 min |
| FEVER / Golden Hour | ×2 Tickets 30 s / every 300 s for 60 s | Shared high points |
| Caps | 40 balls/player live, 120/server, 15 s ball life | Physics budget |
Sim model: per-ball lateral spread sd ≈ 4.5 × √rows studs; trip = 2.5 s walk + climb + 4 s rail + pour + fall.

## 13. Saved data (beyond the kit's Tickets, shop, best, daily)
`upgrades = { ballValue, pegBonus, binPower, goldRing }`, `strength = { level, xp }`, `speed = { level, xp }`,
`supersize`, `tutorial` (0 = new, 1 = gold shown, 2 = jackpot done), `stats = { drops, balls, jackpots }`.
PUMPED and the carried stack aren't saved. Saving uses the kit Store (on leave + every 60 s).

## 14. Onboarding (scripted, per account) (rev 1: reachable-window rule)
The ring and cup are shared, so the tutorial never moves them early; it waits for a **reachable window** instead.
- **Spawn:** facing the machine as storms rain down; the ×1,000 cup blinks. Intro card (≤ 3 lines, 6 s).
  A floating arrow points to the Pile ("Grab a Mega Ball!").
- **Trip 1 (tutorial 0):** arrow up the stairs to the Low deck. The DROP button shows **"WAIT…"** (and is ignored)
  until your rail position is within 5 studs of the ring lane (≤ 8 s, one rail pass), then **"NOW!"**. The server
  **steers** this ball (a gentle horizontal force, sparkle trail) through the ring (it turns gold: "GOLD BALL! Gold
  can win ×1,000!") and into a ×6 bin: (1 + 4) × 6 × 3 = **90 Tickets**. On landing: "Buy Ball Value!" (75).
- **Trip 2 (tutorial 1), the jackpot try:** DROP shows "WAIT…" until a **reachable window**: you're over the ring
  lane AND the cup will be within **R** studs of the ring lane when the ball arrives (~1.5 s from Low; R is
  sim-measured by QA as the steering reach, start R = 12). Then "NOW!" plus the shared "LINED UP!" cue, which
  teaches the real rule. The 20 s auto-pour is **off** while waiting; the wait is **capped at 10 s**. In the window,
  the gold ball is steered into the cup: **JACKPOT ≈ 1,000 + pegs**, then "Spend your jackpot!" (~4 upgrades).
  No window within 10 s: "NOW!" at the ring anyway; the ball still turns gold (×3), "Next time: wait for LINED UP!".
- **Trip 3 (if no jackpot yet):** same as trip 2 (10 s cap).
- **Trip 4 (if still none): guaranteed.** No cap and no auto-pour: "WAIT…" with the cup's distance shown as a
  shrinking arrow until the window opens. Guarantee: whenever the ring makes its **normal 60 s move** while any
  player is in a pending guaranteed jackpot trip, it picks the lane the cup is heading toward (where the cup will
  be in ~10 s), never moving early. That bounds the wait to about one ring cycle.
- After the jackpot: "Wait for LINED UP to win it yourself!" (next trip). Steering is per ball; nobody else's balls
  or the shared ring/cup are affected beyond the lane choice above.

## 15. Milestones (rev 1)
**M1 (core playtest, Gate C):** the plaza and machine (3 decks, Low/Mid/Top with Speed locks), the Pile, two-arm
carry and stack, stairs, Drop Rail + DROP, server ball physics with caps and stuck handling, peg scoring, bins,
Gold Ring + Jackpot Bin (the twist), the slide, **the full fall feedback (§10) with placeholder-free synth
sounds**, Tickets, Ball Value + Peg Bonus + Bin Power, the tutorial trips 1-4, the HUD (Tickets, stats, upgrades),
saving. **Training in M1 = climbing XP, and it must be visible:** Strength and Speed XP bars filling with "+1"
pops per step, a level-up popup + chime ("STRENGTH 3! Carry 3 balls!"), **the stack on your head visibly grows on
the next pick-up**, **WalkSpeed visibly rises** (a speed-lines puff and "You climb faster!"), and the Mid/Top deck
locks opening at Speed 5/12. A fresh player levels both stats on trip 1 and about every 1-2 trips after.
**M2:** training stations (Lift Bench, Treadmill) + PUMPED, Gold Ring upgrade, Supersize, Hype Meter + FEVER,
Golden Hour (Rounds), shop skins/trails, Biggest Drops board, Daily, Social, NextGoal, music, store page.
