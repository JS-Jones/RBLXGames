# Game design: Escape the Vacuum Champ, rev 1 (at most 400 lines; keep design/sheet.md in sync)

Binding: `design/pitch.md` (try 2 + Producer reviews), `design/owner-notes.md` (villain look; NEVER the real name,
voice, catchphrases or incidents anywhere, including code, asset names and uploads), `design/idea-rating.md` (try 2 gaps).
Genre: NPC-threat survival ("survive the champ") with a **team win**. Every number lives in the balance table (§15)
and must be mirrored 1:1 in `src/shared/Config.luau`, so QA tunes there. All text is in `src/shared/Content.luau`.
**M1** = the core playtest (Phase 4A). **M2** = the full build (Phase 4B). Every feature is tagged.

## 1. Kit configuration
| Kit part | Setting |
|---|---|
| `Rounds` (M1) | `lobby = 20` (incl. `countdown = 5`), `roundTime = 180` (3 bells x 60 s), `results = 12`, `minPlayers = 1`, `entry = "auto"`, `earlyEnd = "allOut"` (+ the game's own early end "teamWin", §9), `lateJoin = true`, `lateJoinUntil = 120` |
| `Lives` (M1) | `perRound = 2`. Extra Life pass: `Lives.add(h, 1)` at enter (M2). Lost ONLY when the bin empties you (§6.3). |
| `Score` (M1) | leaderstats **Popcorn** (currency), **Wins**. Live round board (score). All-time top 10 = best round score. |
| `Currency` (M1) | **Popcorn**. Payout = `floor(score x 0.5)`, minimum 15 (only if round score >= 10, anti-AFK), cap 400/round before multipliers. |
| `Shop` (M2) | Skins, trails, 4 abilities (§12). One ability equipped. `abilityNeedsRound = true`. |
| `Collection` (M2) | **Champ Cards** + **Titles** in one catalog (§12). 1 equip slot = your Title. |
| `Podium` (M1) | Top 3 round scores on the Locker Room podium. |
| `Daily` (M2) | 7-day streak (day 7 = 1 Champ Card) + 3 challenges from §12. |
| `Social` (M2) | +10% Popcorn per friend in the server, cap +30%. |
| `NextGoal` (M2) | Game sources first: next title, next card tier, cheapest affordable shop item. |
| `World.Lobby` (M1) | The **Locker Room** (§11). |

## 2. Difficulty target (QA measures; tune with §15 only)
| Metric | Band |
|---|---|
| **Team win (NEW CHAMPION) rate, 4 players** | **35-45%** of rounds |
| **Team win rate, solo** | **20-30%** |
| Rounds where the champ wins by bin-out (everyone a Dust Bunny), 4 players | 15-30% |
| A player's time between captures (binned) | median 35-70 s |
| Players caught at least once per round | >= 75% |
| First knockdown, 4 players | median 40-80 s into the round; >= 1 knockdown in >= 85% of rounds |
| Slips per active player per round | 2-6 |
| Rescues per 4-player round | >= 2 |
| Nozzle stuck (moved < 2 studs in 3 s while hunting) | < 1 per round after unstick (§5.6) |
| M1 test hook: a scripted solo bot can crank glove 1 and lure him into zone 1 | must pass (rater gap 1) |

## 3. Loops
- **30 s:** he gallops at you → he REARS UP (the tell) → you dodge ("SLIPPED! +5") → he's GASSED (steam, 3 s) →
  you slip past, grab popcorn, crank a Spring Glove → bait him into the glowing zone → BOING, knockdown, the bin pops.
- **5 min (one Fight Night):** Locker Room (20 s, modifier card) → Bell 1 Normal size, jabs and haymakers →
  BELL, YOU SHRINK (Small), sweep + charge, armchair gaps open → BELL, Championship Round, Tiny, uppercut + Dust
  Storm, mouse hole opens → 3 knockdowns = NEW CHAMPION, or survive the final bell → results, podium, payout.
- **Long:** Popcorn for skins/trails/abilities, Champ Cards (rarity), Titles, the **Fight Record** (W-L + streak)
  shown overhead, daily streak, all-time board.

## 4. Controls (desktop / mobile / gamepad); labels in `Content.Input`
| Action | Desktop | Mobile | Gamepad | Notes |
|---|---|---|---|---|
| Move, jump | WASD, Space | thumbstick, jump | stick, A | Roblox default |
| ACTION (context) | hold/tap **E** | big **ACTION** button (label changes: CRANK / RESCUE / EAT) | X | one button, priority: Rescue > Crank > Eat |
| Shove (M1) | **F** | SHOVE button | B | §7 |
| Ability (M2) | **Q** | ABILITY button | Y | equipped one |
| Steer in the bin (M1) | **A / D** (or Left/Right) | two big **< >** buttons | stick left/right | replaces move while binned |
| Self-Eject (M2, product) | button in bin HUD | same | same | §14 |
| Dust Bunny ping (M2) | click a glove/pile | tap it | aim + X | §8 |

## 5. K.O. Nozzle (the threat)
**Look (art/world: chunky Parts):** a quadruped "boxer body" fused with a stick vacuum, ~16 L x 9 W x 8.4 H studs on
all fours (style.md build scale 0.5; 11 at the handle top), ~15 studs tall reared up. Big head block with heavy brow, scowl, gold tooth and the stylised face mark
over the left eye as a **separate, swappable part group "FaceCues"** (rater gap 2; the read must survive without it).
Brass/copper ribbed canister torso, gold belt round it, **clear dust bin** on the belly (binned players visible
inside), handle + red trigger on the upper back with the **stamina gauge** (3 lit segments), the **bin latch** (gold neon
button, "EJECT!") on the **rear bin hatch** ~2.8 studs up (rev 1: reachable at every size), chrome wand to a floor head with LED strip, red gloves on the front hands, black trunks,
wheel-hub back feet. The rear-up + red gloves + belt + bin full of avatars carry the read on a phone.

### 5.1 States (server-owned; replicated as attribute `NozzleState`)
| State | What he does | Exit |
|---|---|---|
| PATROL | walks node loop at patrol speed, **paths around ARMED zones**, vacuums popcorn piles within 6 studs | sees a target -> HUNT |
| HUNT | chases the target at hunt speed, **ignores zones** (that's the lure) | in range -> WINDUP; lost 6 s -> PATROL |
| WINDUP | the tell for the chosen attack (§5.2); stands still, turns at 90 deg/s max | -> attack |
| ATTACK | punch / suction / sweep / charge / uppercut / storm | next attack in combo, or GASSED |
| GASSED | sits back, steam from canister, gauge empty, cannot turn or attack; **latch reachable** | timer -> HUNT |
| SNIFF | anti-camp (§10.3): goes to the gap, jams floor head in, suction through the gap | 2.5 s pull, then GASSED 1.5 s |
| BELL | 3 s flex at each bell (does nothing, all suction cancels) | -> HUNT |
| KNOCKED_DOWN | flopped 5 s, ref count, bin open | -> HUNT with **Rage** (+10% speed, 8 s) |
| FLEX | round lost by everyone: final pose | round end |

**Targeting:** the nearest visible free player within 60 studs (line of sight from his head), skipping binned,
Dust Bunnies and players with spawn protection. Re-pick every 8 s or when another player is 10+ studs closer.
SNIFF priority beats everything except BELL/KNOCKED_DOWN. Late-round: in Bell 3 he senses everyone (no LOS needed).

### 5.2 Moveset per bell (tells always visible AND audible)
| Move | Bell | Tell (the rear-up) | Hit area | Effect |
|---|---|---|---|---|
| **Jab** | 1+ | rear up 0.5 s, glove flashes white | 9-stud, 60 deg cone | ragdoll 1.0 s, knockback 20 |
| **Haymaker** | 1+ | rear up 0.9 s, glove glows RED, wind-up sound | 12-stud, 90 deg arc | ragdoll 1.5 s, knockback 40 |
| **Suction** | 1+ | drops to the floor, LEDs turn blue + whine, 0.6 s; a blue light cone shows the area | range by size (§10.1), 50 deg cone | pulled 2.0 s toward the floor head; within 3 studs = BINNED |
| **Floor-head Sweep** | 2+ | spins wand back, 0.8 s, a blue 180 deg arc on the floor | 0.8 x suction range, 180 deg, over 1.2 s | pull 8 studs/s; within 3 studs = BINNED |
| **Gallop Charge** | 2+ | paws the rug 0.7 s, a red lane decal 40 studs long | 6-stud-wide lane, 40 studs/s | ragdoll 1.5 s, knockback 35; 1.5 s skid after |
| **Uppercut** | 3 | rear up 0.7 s, glove glows ORANGE and drops low | 8-stud, 70 deg cone | launch up 60 studs/s, ragdoll 2.0 s |
| **Dust Storm** | 3 | bin vent glows 1.0 s, rumble | players within 30 studs | screen-edge fog 4 s; he moves x1.2 during it; max once per 25 s |

**Combos and GASSED:** the gauge shows segments = combo length. Each attack spends one; empty = GASSED.
Bell 1: combo 2, GASSED 3.0 s. Bell 2: combo 3, GASSED 3.0 s. Bell 3: combo 3, GASSED 2.5 s. A whiffed
Haymaker (hits nobody) ends the combo at once ("He whiffed!"). After GASSED he must HUNT 2 s before the next windup.
**Attack choice:** target < 8 studs: Jab (Bell 3: 50% Uppercut); 8-12: Haymaker; a ragdolled player in suction
range: Suction (always the combo's follow-up); 2+ players inside the sweep arc: Sweep; target 20-45 studs with
a clear lane: Charge (opener only); Dust Storm: opener when 2+ players within 30 studs.
**Hits:** server positions at impact, with 0.1 s grace. Ragdolled players are pulled x1.5.

### 5.3 Speeds (studs/s; players walk 16)
| | Bell 1 | Bell 2 | Bell 3 (red glow) |
|---|---|---|---|
| Patrol | 11 | 12 | 13 |
| Hunt | 15 | 17 | 19 |
He's only faster than you from Bell 2; your edge is that he must stop to rear up, he's GASSED after combos, and he
can't fit through gaps. Bin weight slows him (§6.2).

### 5.4 Player-count scaling (multiply the base values; recomputed at each bell from free + binned players)
| Players in round | Hunt speed | Suction range | GASSED | Crank time | Bin timer |
|---|---|---|---|---|---|
| 1 (solo) | x0.88 | x0.85 | +1.0 s | 2.0 s | 8 s |
| 2-3 | x0.95 | x0.95 | +0.5 s | 3.0 s | 15 s |
| 4-5 | x1.0 | x1.0 | +0 | 3.0 s | 15 s |
| 6-8 | x1.05 | x1.05 | -0.5 s | 3.0 s | 15 s |
Max server size: 8.

### 5.5 Feel and comedy
Rear-up = bob-and-weave bounce + peek-a-boo guard. GASSED = steam + wheeze. Every whiff gets an announcer gag.
All lines are original ring-announcer gags (Content.Announcer). No real person's voice, quotes or incidents.
**Proximity cue (M1):** his motor hum rises within 40 studs; a "TARGET" chase beat plays while he hunts YOU.

### 5.6 Navigation (M1)
Pathfinding over a hand-placed node graph of the den (he's big: only open floor). Unstick: if he moves < 2 studs in
3 s while hunting, he **hops** (a 1 s comedic leap) to the nearest node toward the target. He never enters gaps.

## 6. Getting caught
### 6.1 Punches (M1)
A hit ragdolls you (times in §5.2) and costs **no life**. Spawn protection (3 s, blinking) after respawn or rescue.
### 6.2 The clear bin (M1)
Captured by suction (within 3 studs of the floor head) = **BINNED**: your avatar tumbles inside his belly bin
at display scale 0.3 (rev 1; fits 4-6), visible to all, your bin timer shows over him. While binned:
- **Steer (M1):** hold left/right: his heading drifts 20 deg/s that way (sum of all binned players' inputs, cap
  40 deg/s). Each binned player slows him 5%; at 4+ binned: **"BIN FULL!"**, -25% total (cap).
- **Inside Job (M2 score):** if he enters an armed zone while you steered in the last 3 s: +20 "INSIDE JOB!".
### 6.3 Rescue and emptying (M1)
- **Latch:** a free player within 7 studs of the latch (on the rear bin hatch, rev 1) taps/holds ACTION 0.3 s -> the bin
  opens, **everyone** inside pops out behind him with 3 s protection. Server checks distance, rescuer free (not ragdolled,
  binned or a Dust Bunny), Nozzle not KNOCKED_DOWN. He turns to face anyone within 10 studs of his back
  **unless** GASSED/WINDUP/ATTACK (so the safe rescue is the GASSED window).
- **Clutch:** a freed player with < 3 s left on their timer -> "CLUTCH RESCUE!" bonus.
- **Emptied:** your timer runs out (15 s; solo 8 s; §5.4) -> "POOF! Into the trash!", you **lose 1 life**,
  and respawn at the TV Cabinet spawn at your current size with 3 s protection. 0 lives -> Dust Bunny (§8).
- A **knockdown** (§9) pops the bin open for everyone, the same as a rescue (no Clutch credit).
- Solo: nobody can rescue you; the shorter timer limits dead time. M2: Self-Eject product (§14).

## 7. Shove (M1; light PvP)
F / SHOVE: pushes a player within 6 studs in front of you (25 studs/s for 0.3 s, no ragdoll). Bigger shover ->
x1.5. Cooldown 12 s (Big Shove ability: 9 s, 8 studs). Off in the first 10 s of the round and on protected players.
No points (no grief incentive); it gives a "BUMP!" toast and sound. Players collide normally.

## 8. Dust Bunnies (M2; cut first if time runs short)
At 0 lives you become a small floating fluffball (grey sphere + 2 ear wedges, can't be targeted, floats at 12
studs/s, cannot pass gaps). Every 10 s: **PING** a popcorn pile or glove crank -> a 5 s beam + icon for all living
players, +3 score (max 10 pings scored). Bunnies get the team-win bonus and stay in the round until results.

## 9. The Spring Gloves and knockdowns (the team win; M1 = glove 1 only)
Three trophy gloves on springs, each with a **strike zone** on the floor (12 x 12 studs, rope-ring border):
| Glove | Strike zone | Crank (hold ACTION) | Size gate |
|---|---|---|---|
| 1 Fireplace (M1) | rug in front of the fireplace | beside the hearth, in the open | none |
| 2 Memorabilia Wall (M2) | wood floor under the wall | **under Armchair A's skirt** | Small or Tiny |
| 3 Trophy Hatch (M2) | hall floor in front of the Trophy Room hatch | **inside the Trophy Room** (pet flap or mouse hole) | Tiny |
- **Crank:** hold ACTION within 6 studs: 3.0 s (solo 2.0 s; Quick Crank x0.8). A 2nd cranker adds +50% speed
  (cap 2 crankers). Progress stays if you let go but decays 10%/s after 1 s idle. **Only a hit or suction on the
  cranker interrupts** (progress kept, decaying); being near him does not. Ratchet click every 10%.
- **Armed:** zone glows bright gold, glove pulls back on its spring, "GLOVE ARMED!" to all, HUD arrow to the zone.
  It **stays armed** until it fires. It fires only on Nozzle (his root part entering the zone, any state except
  BELL/KNOCKED_DOWN/FLEX), never on players.
- **Knockdown:** BOING (glove hit + spring), he flops 5 s, ref count overlay "1... 2... 3...", the bin pops open
  (frees all, §6.3), crowd roar from the TV. HUD "KNOCKDOWNS n/3". The glove is then **DENTED** (grey, cannot
  re-arm): **each glove knocks him down once per round**, so the shrink paces the win into Bell 3.
- **Lure credit:** the player he was HUNTing when he entered the zone gets "LURED!".
- **Patrol avoids armed zones**, HUNT ignores them: baiting is the skill.
- **3 knockdowns = NEW CHAMPION!** The round ends at once (early end `teamWin`), everyone in the round (binned
  and Dust Bunnies too) gets the team bonus and a W. M1 config: `KnockdownsToWin = 1` (one glove); M2: 3.
- **Door Unlocked:** the first time per round you pass through each of the 5 gaps (Armchair A skirt, Armchair B
  skirt, Sofa underside, Pet Flap, Mouse Hole) -> "+10 DOOR UNLOCKED!" (the rolled "unlock every door" goal).

## 10. The twist: you SHRINK every bell
### 10.1 Sizes (Model:ScaleTo on the character; WalkSpeed stays 16)
| Size | Scale | Fits | Suction range | Pull speed | Punch knockback |
|---|---|---|---|---|---|
| Normal | 1.0 | open floor only | 14 studs | 10 studs/s (you outrun it) | x1.0 |
| Small | 0.6 | armchair skirts, under the sofa (3.6-stud clearance) | 20 | 13 | x1.3 |
| Tiny | 0.35 | + pet flap, mouse hole (2.4 x 2.2 openings) | 26 | 16 (only sideways escapes) | x1.6 |
Gaps are **physical geometry** (no invisible walls), each with a size icon sign. Avatars are normalised to the
default R15 proportions during a round so every avatar fits the same gaps.
### 10.2 The staged shrink (M1 = Bell 2 only; M2 = both bells)
At Bell 2 and Bell 3, every in-round player (binned too) shrinks one step over 1.0 s: the camera pulls back
(FOV +10 for 1.5 s), furniture visibly towers, the "YOU SHRINK!" stamp hits the screen, the sound pitches down,
the BELL rings, and Nozzle flexes 3 s (state BELL). Late joiners spawn at the current bell's base size.
### 10.3 Anti-camp: SNIFFED! (M1)
If a player stays within an 8-stud circle for 10 s **inside a gap volume** (under furniture, the Trophy Room), or
for 15 s anywhere, he gets SNIFF priority: Nozzle goes there and jams his floor head into the gap; suction
reaches through gap walls for 2.5 s at that size's range. A nose meter shows on your HUD from 6 s ("He smells
you!"). The Trophy Room is small enough (24 x 20 studs) that a sniff at the hatch covers it.
### 10.4 Popcorn and EAT (piles M1, EAT M2)
- Popcorn piles (5 kernels) on 10 spots (bowls, rug, under furniture: 3 of them only reachable Small/Tiny);
  4 live at once, a new one 12 s after one is taken. Walk over = +5 kernels, +1 score each, a pop sound.
  Nozzle vacuums piles he passes within 6 studs (the race).
- Kernels also fill your **Belly** (0-10). **EAT** (ACTION when Belly is full and you're not Normal): grow one
  step over 1 s, you keep moving at full speed. Blocked inside a gap volume ("No room to grow here!").
  Bigger = shorter suction range, but the small gaps close. Belly empties on use.
- **Golden kernel (M2, rare):** 1 per round, spawns at a random time 40-150 s on a far spot with a gold beam seen
  across the den -> 1 Champ Card roll + 25 score.

## 11. Places
- **Locker Room (lobby, kit Lobby):** benches, lockers, a big Nozzle poster reared up under "KNOCK OUT THE CHAMP",
  the EntryPad (a ring canvas), Shop and Collection stands, the board wall, the podium, Pass Stand, Popcorn Stand,
  starter kiosk (M2). The **modifier card** flips on a big screen during the countdown.
- **The Den (arena, ~150 x 110 studs, golden hour):** patterned rug centre, wood floor, fireplace (glove 1),
  memorabilia wall of our own generic boxing art and trophies (glove 2), 2 leather armchairs (skirt gaps, crank 2
  under A), sofa (Small gap), lamp, TV cabinet (spawn, showing a cartoon fight replay), tipped popcorn bowls, hall
  with the Trophy Room (24 x 20, pet flap + baseboard mouse hole, crank 3, hatch for glove 3). Loops for juking
  around the sofa and armchairs. Nozzle starts behind the sofa.

## 12. Scoring, payout, shop, collection
### 12.1 Score (all M1 unless tagged; every action gets a number + sound)
| Event | Score |
|---|---|
| Popcorn kernel | +1 |
| SLIPPED! (you were inside the hit area 0.3 s before impact and not at impact) | +5 (scored up to 20 per round) |
| Free and not binned at a bell (Bell 2, Bell 3) | +25 |
| Survived the final bell (free, lives > 0) | +50 |
| Rescue (latch) | +15 per player freed; Clutch +10 more |
| Glove armed (each cranker who added >= 25%) | +20 |
| Knockdown: everyone in the round / the lurer | +30 / +20 more |
| Inside Job (M2) | +20 |
| Door Unlocked (5 gaps, once each per round) | +10 |
| NEW CHAMPION (team win, everyone) | +100 |
| Golden kernel (M2) / Dust Bunny ping (M2) | +25 / +3 |
Typical: survivor 150-250, team win 300-420. Payout = score x 0.5 (so ~75-210 Popcorn), min 15, cap 400.
Multipliers after the cap: VIP x1.5, Double Popcorn x2 (additive: both = x2.5), friend bonus, starter boost x2.
### 12.2 Fight Record (M2)
W = survived the final bell, or a team win. L = ended the round as a Dust Bunny or binned at the final bell, or
**left while binned/Dust Bunny**. Streak = consecutive W. Overhead billboard: "12-3 · Slip Artist" (+ "x4" streak
when >= 3). Leaderstat **Wins**.
### 12.3 Shop (M2; kit Shop, Popcorn)
| Kind | Item (price) |
|---|---|
| Skins (costume parts on the avatar) | Red Corner Robe 250, Blue Corner Robe 250, Sparring Headgear 600, Popcorn Bucket Hat 900, Ref Stripes 1200, Dust Bunny Onesie 1800, Golden Robe 2500, Toaster Challenger 4000 |
| Trails | Popcorn Pop 300, Dust Swirl 500, Sunset Streak 800, Ring Rope 1500, Confetti Belt 3000 |
| Abilities (1 equipped) | Sprint Burst 400 (+40% speed 2 s, cd 20 s), Quick Crank 700 (passive crank x0.8), Big Shove 500 (passive, §7), Light Snack 600 (passive, EAT at Belly 7) |
Can't afford -> §14.4.
### 12.4 Collection (M2): Champ Cards and Titles (1 equip slot = Title)
**Cards** (sources: golden kernel, team win, Daily day 7). Odds: Common 55, Rare 30, Epic 12, Legendary 3.
Duplicate = +40 Popcorn. Common: Rookie Year, Rumble on the Rug, The Bagless Bout, Nozzle vs. The Toaster,
Couch Cushion Classic, Lamp Post Brawl, Crumb Catcher, Morning Roadwork. Rare: Nozzle vs. The Leaf Blower,
Big Belt Energy, Steam Week, Night at the Den. Epic: Spring Glove Surprise (title "Spring Loaded"), Lights Out
Special (title "Night Owl"). Legendary: The Golden Belt (title "Golden Belt").
**Titles** (earned, never sold; Collection items): Rookie (default), Contender (10 W), Slip Artist (50 Slips),
Latch Hero (25 rescues), Clutch Master (5 clutch), Belt Holder (1 team win), Undisputed (10 team wins), Tiny
Terror (lure a knockdown while Tiny), Inside Job (1 Inside Job), Dust Bunny (10 times a bunny), Superfan (all
15 cards), + the 3 card titles, Day One (starter bundle), VIP (pass).
### 12.5 Daily challenges (M2 pool): Slip 5 punches; Rescue 2 friends; Arm 2 gloves; Unlock 3 doors; Survive 2
final bells; Land a knockdown; Grab 50 kernels. Rewards 60-120 Popcorn.

## 13. Fight Night modifiers (M2; one per round, shown on the lobby card; parameter swaps)
First round on a server: **Standard**. Then random, weights Standard 2, each other 1, never the same twice in a row.
| Modifier | Change |
|---|---|
| Lights Out | sun sets: only his LEDs, the red/blue tells, glove zones, popcorn glints and name tags glow |
| Popcorn Party | 10 live piles, respawn 4 s |
| Sugar Rush | players walk x1.3, Nozzle x1.15 |
| Heavyweight | Nozzle scale x1.4, speed x0.85, suction range x1.25 |
M2 stretch, cut first: **Title Shot** (with 4+ players a lobby queue pad lets one volunteer drive Nozzle with the
same moveset, server cooldowns and tells; the NPC runs otherwise).

## 14. Monetization (M2 build; framework idempotent; owner already approved Robux; honest, no paid random rewards)
**Rules:** prompts open only from the player's own click, except the can't-afford flow (after a Buy click).
Receipts grant exactly once (ledger). Pass ownership checked at join and on mid-session purchase. Every timer is
real and server-tracked. Champ Cards are never sold (no paid random rewards). Nothing buys a team win.
**14.1 Passes:** VIP 199 R$ (x1.5 Popcorn, gold name tag, VIP title, VIP Robe skin) · Extra Life 249 R$ (3 lives
per round) · Double Popcorn 349 R$ (x2) · Champ Pack 299 R$ (exclusive Golden Glove trail + Title Belt skin).
**14.2 Dev products:** Popcorn packs: Handful 600 / 29 R$, Bucket 2,500 / 99 R$, Tub 7,000 / 249 R$, Vault
20,000 / 599 R$. **Self-Eject 25 R$**: only while binned, **max 1 per player per round**, never during a knockdown,
never in the last 3 s of your timer (so it can't steal a Clutch Rescue); pops you out with 3 s protection.
**Popcorn Party Vote 49 R$** (server-wide gift): the next round's modifier is Popcorn Party; max 1 per round;
toast "%s bought a POPCORN PARTY!".
**14.3 Starter Bundle 79 R$** (once per account, only in the first 24 h after `firstJoin`): 3,000 Popcorn +
exclusive **Rookie Robe** skin + **Day One** title + 30 min x2 Popcorn boost (rev 2: counts down while you're in the game, saved).
Starter kiosk in the Locker Room and a HUD card with the real time left; gone for good when bought or expired.
**14.4 Daily Deal:** each UTC day one pack (Bucket -> Tub -> Vault) grants +50% Popcorn; ends at UTC midnight;
the card shows the real countdown; checked at grant. **Can't afford:** on a click of a shop item without enough
Popcorn: toast "Not enough Popcorn!", then after 0.5 s prompt the smallest pack covering the shortfall (Deal amount
counts). Guardrails (server): only after a click; only in the Locker Room (never during a round); max once per
60 s; not the same item for 5 min after a decline; never in the first 2 min of the first session.
**14.5 Signs:** Pass Stand (one display per pass, prompt "Buy"), Popcorn Stand (4 packs, Deal highlighted),
starter kiosk, a "SELF-EJECT" button in the bin HUD (shows "Used" after one), HUD **STORE** button (tabs Passes /
Popcorn / Offers).

## 15. Balance table (Config.luau mirrors this)
| Value | Number | Why |
|---|---|---|
| Round / bells | 180 s / 3 x 60 s | short, tense, "one more round" |
| Lobby / countdown / results | 20 / 5 / 12 s | kit defaults, room for the modifier card |
| Lives | 2 (pass 3) | two mistakes allowed; bin-outs are the loss |
| Late join until | 120 s | can still help in Bell 3 |
| Player walk / Sugar Rush | 16 / x1.3 | Roblox default |
| Nozzle patrol / hunt | 11-13 / 15-17-19 | §5.3: he overtakes you only from Bell 2 |
| Tells: jab / hay / suction / sweep / charge / upper / storm | 0.5 / 0.9 / 0.6 / 0.8 / 0.7 / 0.7 / 1.0 s | readable on phones |
| Jab / Haymaker / Uppercut reach | 9 / 12 / 8 studs | |
| Ragdoll: jab / hay / charge / upper | 1.0 / 1.5 / 1.5 / 2.0 s | |
| Suction range N / S / T | 14 / 20 / 26 studs | smaller = lighter |
| Pull speed N / S / T / sweep | 10 / 13 / 16 / 8 studs/s | Normal escapes running |
| Suction duration / capture distance | 2.0 s / 3 studs | |
| Charge | 40 studs @ 40 studs/s, 1.5 s skid | |
| Dust Storm | 30-stud radius, 4 s fog, x1.2 speed, cd 25 s | |
| Combo length B1 / B2 / B3 | 2 / 3 / 3 | |
| GASSED B1 / B2 / B3 | 3.0 / 3.0 / 2.5 s | punish window |
| Rage after knockdown | +10% speed 8 s | |
| Knockdown flop | 5 s | |
| Strike zone | 12 x 12 studs | QA lever #1 for win rate |
| Crank time (solo) / co-op bonus / decay | 3.0 (2.0) s / +50% for a 2nd / 10%/s after 1 s | QA lever #2 |
| Knockdowns to win | M1 1, M2 3 | |
| Bin timer (solo) | 15 (8) s | |
| Bin steer / slow per binned / BIN FULL | 20 deg/s each (cap 40) / 5% / -25% at 4+ | |
| Latch reach / hold | 7 studs / 0.3 s | |
| Clutch threshold | < 3 s left | |
| Spawn protection | 3 s | |
| Slip window | 0.3 s | |
| Shove | 6 studs, 25 studs/s 0.3 s, cd 12 s, off first 10 s | |
| Anti-camp | 8-stud circle, 10 s in a gap / 15 s anywhere; meter from 6 s; sniff 2.5 s | |
| Popcorn | 10 spots, 4 live, 5 kernels, respawn 12 s; he eats within 6 studs | |
| Belly to EAT (Light Snack) | 10 (7) | |
| Golden kernel | 1 per round, 40-150 s | rare on purpose |
| Payout | score x 0.5, min 15 (score >= 10), cap 400 | |
| Player-count scaling | §5.4 | rater gap 1 |
| Card odds | 55 / 30 / 12 / 3, dupe +40 | |
| Dust Bunny ping | every 10 s, beam 5 s | |
QA win-rate levers in order: strike zone size, crank time, GASSED length, hunt speed, bin timer.

## 16. Players and edge cases
- **Solo:** fully playable: scaling (§5.4), 8 s bin, crank 2.0 s; the knockdown frees you; Self-Eject (M2).
- **Join mid-round:** until 120 s; spawn at the TV Cabinet at the current bell's size with 2 lives (Extra Life:
  3) and 3 s protection; after 120 s you wait in the Locker Room ("You'll join the next round!").
- **Leave mid-round:** removed from the bin/round; no record change, except **leaving while binned or as a
  Dust Bunny counts L**. Crank progress you added stays (decaying). Rejoin in the same round keeps lives (kit).
- **Everyone binned at once:** timers run normally; each emptied player loses a life and respawns if they have
  one. **All players Dust Bunnies** -> early end: Nozzle FLEX, "THE CHAMP RETAINS!" (kit allOut).
- **Everyone out vs team win same tick:** team win wins.
- **Bell while sucked/binned:** suction cancels at BELL; binned players still shrink and their timers continue.
- **Knockdown while you crank or are ragdolled:** unaffected; bin opens.
- **EAT inside a gap or at Normal:** refused with a toast. Shrink at Bell 3 while you're Normal (you ate): you go to Small.
- **Player stuck in a gap at size growth** can't happen (EAT blocked in gaps; growth only via EAT).
- **AFK:** no input for 60 s in a round -> sat out of the next round (kit SitOut, a "Tap to play" button);
  AFK players get no minimum payout (score < 10). Nozzle still targets AFK players normally.
- **Nozzle stuck / falls off:** hop unstick (§5.6); out of bounds -> reset to the nearest node.
- **Reset button (rev 2):** disabled during a round (re-enabled in the Locker Room). Any other death while being
  pulled or ragdolled counts as a capture (BINNED); otherwise a normal respawn, no life lost, 3 s protection.
- **Shove into suction:** allowed (for laughs); protected players can't be shoved.

## 17. Saved data (beyond the kit's currency, shop, collection, bests)
`record = { w, l, streak, bestStreak }`, `stats = { slips, rescues, clutch, knockdowns, lures, teamWins, bunnies,
kernels, doors, insideJobs }`, `tutorial = { intro, firstRearUp, firstBin, firstCrank, firstShrink }`,
`firstJoin`, `starter = { bought }`, `boostLeft`, `upsell = { declined = { [item] = time } }`.

## 18. Story and onboarding
**Story (in signs and announcer only):** K.O. Nozzle, the undefeated Heavyweight Vacuum Champion of the Den,
crawls out every Fight Night to clean up the popcorn, and anyone who looks like a crumb. The old trophy gloves on
the walls still have some fight left in them. Characters: Nozzle (§5, boxes, cylinders, wedges); the Ref is a
voice and a striped overlay only; the TV crowd is sound.
**Intro card (first join, <= 15 s, skippable):** "K.O. NOZZLE is hungry!" / "Slip his punches. Don't get binned!" /
"Crank the gloves and KNOCK HIM DOWN!".
**First 60 s:**
- 0-5 s Locker Room: the poster, the intro card, an arrow to the ring-canvas EntryPad (auto-entry anyway).
- 5-20 s countdown: modifier card flips; announcer "In this corner... the UNDEFEATED... K.O. NOZZLE!"
- 20-30 s den drop: he crawls from behind the sofa, taps his gloves; HUD "KNOCKDOWNS 0/3" + arrow to crank 1.
- First rear-up (once): slow-mo 0.3 s + tip "He rears up = PUNCH! Move!". First suction: "Blue light = SUCTION! Run sideways!".
- First GASSED: "He's GASSED! Slip past or hit the latch!". At crank 1: "Hold ACTION to crank!".
- First time binned: "Tap < > to steer him! Friends can free you!". First shrink: "YOU SHRINK! Squeeze under the armchairs!".
Tips show once per account (`tutorial`), each <= 40 chars on one line plus the stamp.

## 19. Milestones
**M1 (core playtest):** den blockout with furniture loops, Nozzle PATROL/HUNT/WINDUP/GASSED/BELL/KNOCKED_DOWN +
Jab, Haymaker, Suction (Bell 1 set, all bells), stamina gauge, Slip, the bin + steer + latch + Clutch + emptying,
lives 2, shove, glove 1 + crank + knockdown (`KnockdownsToWin = 1`), the Bell 2 shrink to Small + armchair/sofa
gaps + Door Unlocked, SNIFF anti-camp, popcorn piles, kit round/score/payout/podium, HUD (timer, bell, lives,
knockdowns, bin timer, nose meter, team strip: free / binned + timer / bunny), onboarding tips, player-count scaling.
**M2:** Bell 2/3 moves (Sweep, Charge, Uppercut, Dust Storm), Bell 3 Tiny shrink + pet flap/mouse hole + Trophy
Room, gloves 2-3, EAT/Belly, golden kernel, Dust Bunnies, Inside Job, modifiers, Fight Record + titles, shop,
cards, Daily, Social, NextGoal, monetization, audio and polish. Stretch (cut first): Title Shot.
