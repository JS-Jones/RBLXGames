# Game design: Knock Out the Vacuum, v2 (at most 300 lines; keep design/sheet.md in sync)

Binding: `owner-notes.md` (the two newest sections: ONE boss, NO levels, co-op, HARD, the caricature, NO real name
anywhere), `pitch.md` v2 (gun ladder, damage = cash, monetization; its boss levels and Title Fight are REMOVED).
Genre: co-op boss raid + gun simulator (`design/genre-checklist.md`). The owner's rule: **simple is best. Damage = Cash,
Cash buys better guns.** Every number here is mirrored 1:1 in `src/shared/Config.luau`; QA tunes there. All text is in
`src/shared/Content.luau`. Tags: **M1** = core playtest (Phase 4A), **M2** = full build (Phase 4B).

## 1. The game in one breath
The whole server fights ONE giant boxer-vacuum, **K.O. NOZZLE**. Every hit pays Cash. His attacks ragdoll you or
KO you in one hit, but every one is telegraphed on the floor. Drop him before the 4:00 bell and the KO bonus is split
by damage, with an MVP and a Final Blow. Short break, he gets up, the next fight starts. Cash buys the next of 10 guns.

## 2. Kit configuration
| Kit part | Setting |
|---|---|
| `Rounds` (M1) | One round = one **Fight**. `roundTime = 240` (the visible fight clock), `results = 8`, `lobby = 12` (incl. `countdown = 5`) = the break, `minPlayers = 1`, `entry = "auto"`, `lateJoin = true`, `lateJoinUntil = 240`. Early end `Rounds.endNow("ko")` at boss HP 0. `earlyEnd` = none (no lives). |
| `Lives` | **Off.** Getting KO'd costs time (respawn delay §6), never a life. |
| `Score` (M1) | Round score = damage this fight; Best = best fight damage. Live fight board (top 5 + you). leaderstats: Cash, Damage. |
| `Currency` (M1) | **Cash** (`$`), earned LIVE per hit (§7), not from the kit's end-of-round payout (`rate = 0`, `minimum = 0`); the KO bonus is credited by the game at KO. |
| `Shop` (M1 guns, M2 cosmetics) | Kind `weapon` (10 guns §8; kit request, game layer until then), `skin` (gun skins), `trail`. No abilities. |
| `Collection` | Off. |
| `Podium` (M1) | Top 3 fight damage on the Corner podium at Results. |
| `Boards` (M2) | All-time: **Total Damage**, **KOs**, **MVPs** (board wall in the Corner). |
| `Robux`, `Offers` (M2) | §11. Ids stay 0 ("SOON") until the owner approves. |
| `Events` (M2) | Only paid FEVER = **Ring the Bell** (§11), `feverMult = 2`. No schedule, no hype meter. |
| `Stations` (M2) | 4 **Heavy Bags** in the Corner (AFK, §10.4). |
| `Daily`, `Milestones`, `Social`, `Invites`, `NextGoal` (M2; NextGoal M1) | §10. Social +10%/friend, cap +30%. |
| `HudLayout` (M1) | Every always-on element is a slot (§12). |

## 3. Difficulty target (QA measures with bots; tune only §5/§6/§9 numbers)
| Metric | Band |
|---|---|
| **Team KO rate** (boss KO'd before the 4:00 bell) | solo **45-60%** · 2-3 players **55-70%** · 4-8 players **65-80%** |
| Fight length when KO'd, 4 players | median **2:15-3:15** |
| Times a player is KO'd per fight (4 players) | median **2-4**; ≥ 85% of active players KO'd at least once |
| Times ragdolled per fight | median 3-6 |
| Uptime (time a player can fire) | 50-70% |
| **Fairness bot**: reacts 0.35 s after the tell starts, runs the shortest way out | escapes ≥ 95% of one-shots |
| Standing-still bot | hit by 100% of attacks aimed at it |
| Time to the first new gun (fresh account, 4 players) | median 1:45-2:30 |

## 4. Loops
- **30 s:** aim at the boss, hold fire, watch "$" pop → a floor telegraph appears → dodge (or jump the shockwave) →
  he's GASSED → everyone unloads on the full-gold tooth and vent for 3x → back to dodging.
- **Fight (~3 min):** DING DING → he hunts the loudest shooter → combos and GASSED windows → SECOND WIND at 30% HP (M2)
  → "ONE MORE HIT!" → **K.O.!** cash burst, MVP crown, Final Blow banner → Results → break (shop) → he gets up.
- **Long:** the 10-gun ladder (first new gun ~2 min, last ~3.5 h of play), gun skins and trails, all-time boards,
  daily rewards and goals.

## 5. K.O. Nozzle (the boss)
**Look:** the art-director's high-poly MeshPart from the owner's reference (crawling boxer-vacuum, cyclone canister
torso, clear bin, chrome wand to the floor head, gold tooth, face mark). Size (rev 3, style.md): crawl
**25.4 L x 14.8 W x 19.6 H** (head top 17.7, tooth at y 13.4); reared up **~28 H**. No gloves in the crawl: red gloves
appear in punch poses only (rear-up, jab, haymaker, slam, guard). Den floor ≥ 150 x 110 studs. Never moves into the Corner.
**Hit parts** (invisible, server-owned, welded to the mesh rig; the server validates hits against these only):
| Part | Size (studs) | Multiplier | Note |
|---|---|---|---|
| Body (head, torso, legs, arms, vacuum, bin, wand) | style.md hit Blocks | **1x** (**1.5x** while GASSED) | |
| **Gold Tooth** (front, his upper-left) | ball Ø1.4 (ToothGlow) | **2x CRIT** (**3x** GASSED) | tiny: the sharpshooter's spot |
| **Back Vent** (motor end cap, rear, y 12.4) | disc Ø5.4 (VentGlow) | **2x CRIT** (**3x** GASSED) | the flanker's reward |
| **Floor Head** during Suction only | 13 x 2.5 x 3.6 | **2x CRIT** | face the danger |
| Gloves (punch poses only; no hit part in the crawl) | 3 x 2.5 x 3.5 each | 0.5x (0.25x "BLOCKED" in Guard) | |
Multipliers never stack: a hit takes the highest that applies.

**HP (rev 2):** `MaxHP = 290 x n x crowd(n) x avgBestDPS^0.75` over the n fighting players (§6.4); avgBestDPS = the
average DPS of the best gun each player OWNS (no sandbagging); `crowd` = 1: 0.7 · 2: 0.8 · 3-4: 0.9 · 5-6: 0.95 ·
7-8: 1.0. Sub-linear in gun power, so **every new gun visibly shortens the fight** and a whale can't trivialise it.
Solo fight length (~50% uptime): Pop Pistol ~3:00 (KO ~50%) · Jab Revolver ~2:35 · Southpaw ~1:40 · Title Belt
Cannon ~0:50. 1 Cannon + 3 Pop Pistols: ~1:05. 4 Pop Pistols: ~2:50.
Minimum MaxHP 2,000. When a player joins or leaves, MaxHP is recomputed and current HP keeps the **same %** (the bar
never jumps). Rescaling stops below 10% HP (the Final Blow race is never moved).

### 5.1 Brain (server-owned; attributes `BossState`, `Attack`, `TellEndsAt`, `ImpactAt`, `Target`)
| State | What he does | Exit |
|---|---|---|
| ROAM | crawls toward the target at **12 studs/s**, turns ≤ 90°/s | in range for a chosen attack (max 3 s) → TELL |
| TELL | the attack's telegraph (§5.2); floor decal = exact hit area | → IMPACT |
| IMPACT / RECOVER | hit check, then 0.6 s recover | next attack in the combo, or GASSED |
| GASSED | slumps, head hangs, steam; tooth + vent go full gold; no attacks, no turning | 3.5 s → ROAM |
| GUARD (M2) | peek-a-boo guard, 3 s; not an attack | → ROAM |
| KO | flops, the ref counts, cash burst | fight ends |
**Combo:** 3 attacks, then GASSED 3.5 s. **SECOND WIND (M2)** at ≤ 30% HP, once per fight: red glow, combo 4, crawl 15,
GASSED 2.5 s. Tells are NEVER shortened.
**The twist: AGGRO = DAMAGE.** Every 0.5 s he targets the eligible player with the most damage dealt in the last 8 s
("the loudest fighter"); nobody loud → nearest. Max one switch per 3 s. The target sees a red vignette + "HE'S AFTER
YOU!"; everyone sees a red marker over that player. Decision each moment: keep firing (more Cash, more danger), go
quiet to shed him, or tank him so friends hit the Back Vent. Eligible = in the den, not ragdolled, not
respawn-protected, not AFK. **Rookie window (rev 5, §13):** in the first 60 s of a player's first session he DOES
target and attack them from ~5 s, but tells aimed at a rookie target are **+30% longer**, and any one-shot that hits a
rookie **ragdolls 1.5 s instead** (no KO'd).

### 5.2 Moveset (tells always visible on the floor AND audible; impact time = `TellEndsAt`, server clock)
| Move | Tag | Tell | Hit area (= the decal) | Effect |
|---|---|---|---|---|
| **Haymaker** | M1 | rears up, glove glows RED, wind-up roar, **1.3 s**; tracks the target ≤ 60°/s for 0.6 s, then the red wedge LOCKS (0.7 s to escape) | wedge 90°, radius 16 from his front (floor-head line) | **KO'd** |
| **Suction** | M1 | drops the floor head, LEDs go blue + whine, **0.8 s**; blue trapezoid decal | trapezoid from the floor head (rev 4): 13 wide at the nozzle, 30 wide at the end, 40 long | pulls you toward the floor head at **11 studs/s for 2.5 s** (you walk 16: run out sideways or away). Reach 5 studs of the floor head = **BAGGED** (KO'd, you tumble in his clear bin until respawn) |
| **Canvas Slam** | M1 | rears up with both gloves high, **1.0 s**; solid red disc + thin cream outer ring | disc Ø24 (r 12) centred 5 studs ahead of his front = **KO'd**; then a 2-stud-high cream shockwave ring rolls from r 12 to 60 at 30 studs/s | ring hit while grounded = **ragdoll 2.0 s**, knockback 25. **JUMP it** (jump button) |
| **Jab** | M2 | rear-up, glove flashes white, **0.6 s**; red lane | lane 3 wide (glove) x 18 long from the glove | ragdoll 1.2 s, knockback 25 |
| **Gallop Charge** | M2 | paws the rug, **1.0 s**; red lane decal | lane 15 wide (his width) x 70 long, 50 studs/s | **KO'd**; then he SKIDS 2 s (no attacks, back exposed) |
| **Uppercut** | M2 | glove glows orange and drops low, **0.8 s** | cone 70°, radius 12 from his front | launched up, ragdoll 2.5 s (no fall KO) |
| **Dust Bunny Barrage** | M2 | bin vent glows, rumble, **1.0 s** | up to 5 players > 35 studs away: a red circle r 5 at each one's spot; the ball lands 1.2 s after the circle appears | ragdoll 1.5 s |
| **Peek-a-Boo Guard** | M2 | gloves up, eyes peek | front hits on gloves/head | 0.25x "BLOCKED" for 3 s; the Back Vent still 2x. Used when he took ≥ 8% MaxHP in 2 s from the front; once per 25 s |

**Attack choice (per combo step):** target ≤ 16 in front → Haymaker (M2: Jab 40% / Uppercut 20% if ≤ 12) · target
16-40 → Suction · **target > 40 (anti-kite, rev 5) → Canvas Slam** (its shockwave reaches 60) · 3+ players within 20 of him OR the target > 100° behind him → Canvas Slam · (M2) target 30-70 with a
clear lane → Gallop Charge (combo opener only) · (M2) 2+ players > 35 away → Barrage. Never the same move 3x in a row.
**Ratio:** 4 of 7 attacks one-shot, the rest ragdoll. Nothing just tickles.

### 5.3 Fairness rules (QA tests each; a change that breaks one is a bug)
1. **Every one-shot has a tell ≥ 0.8 s** (Suction then adds a 2.5 s pull you can walk out of) and a floor decal that
   IS the hitbox. Tells play from `TellEndsAt - GetServerTimeNow()` on the client, never from attribute arrival.
2. **Hits favour the dodger:** you're hit only if inside the area at impact AND at impact - 0.1 s (position history).
   Punches need a clear line from the glove to you (furniture blocks; the den has few pieces of cover).
3. **No chains:** ragdolled players are immune to everything, and stay immune for 1.0 s after getting up (blink).
4. **One killer at a time:** only one one-shot tell is live at once; ≥ 2.0 s between one-shot impacts.
5. **Spawn protection:** 3 s after respawn (ends early when you fire). The Corner is never hit.
6. **Off-screen warning:** if a one-shot decal covers you and he's off your screen, an edge arrow + sting plays.
7. A KO cancels any tell in flight; bagged players are released.

### 5.4 Weak spots, GASSED, flinch
- Weak spots glow gold (tooth always; vent dim, full gold while GASSED) so phones can aim at them (§12.2); CRIT numbers are yellow and bigger.
- **GASSED** (after every combo): he slumps (head hangs, so the tooth drops lower), steam, wheeze, "GASSED!"; tooth
  and vent go full gold = **3x**, the rest of him **1.5x**.
- **Flinch (cosmetic, M1):** every hit plays a hit-react scaled by gun tier (tiers 1-3 a twitch, 4-6 a wobble, 7-10 a
  dust puff and a step back). **STAGGER (rule, M2):** if the team deals ≥ 5% MaxHP within 1 s, his current tell is
  delayed +0.5 s ("STAGGERED!"); max once per 4 s. It only ever adds dodge time.

## 6. Players: KO'd, ragdoll, respawn
| Value | 1 player | 2-3 | 4-8 |
|---|---|---|---|
| Respawn delay after KO'd / BAGGED | 4 s | 5 s | 6 s |
- **KO'd:** a cartoon "K.O.!" star burst, you ragdoll, the ref counts you out, then you respawn in the **Corner**
  with spawn protection. Nothing is lost but time. Resetting counts as KO'd (same delay; no exploit).
- **Ragdoll:** kit-style server-built BallSockets, client applies the impulse (advisor item 1 rules hold). You can't
  fire while ragdolled or KO'd.
- **Corner (= lobby, M1):** a raised platform at one end of the den behind ring ropes, wide ramps down (no jumps
  needed). Gun Rack, Wardrobe, Board Wall, Podium, Store booth, Heavy Bags. Guns are holstered here ("No blasting
  from the corner!"). The boss never enters it and no attack reaches it.
- **6.4 Who counts as fighting** (for HP and KO share): in the den (left the Corner) at least once this fight and
  not AFK.

## 7. Damage = Cash (M1)
- **Every hit pays Cash = damage x `Kit.boost(h)`** (VIP, 2x Cash, Ring the Bell, starter boost, friends), live.
  A floating "$" number pops at the hit point (white 1x, yellow "CRIT", orange "x3", grey "BLOCKED"); fast guns merge
  numbers every 0.15 s. Cash counter ticks with a coin sound. The all-time Damage stat uses raw damage.
- **KO bonus pool = 25% of MaxHP** in Cash, split by damage share (damage of present players only).
  **MVP** (top damage): +25% of their share + gold crown overhead until the next KO. **Final Blow** (the hit that takes
  HP to 0; first processed wins): +50% of their share + name banner on every screen. Then x `Kit.boost(h)`.
- **Timeout (the 4:00 bell):** "THE CHAMP RETAINS!", no pool; live Cash is kept. Nobody else loses anything.
- **Expected earning** E ≈ **40 x bestDPS per minute** (QA checks within ±25%). The ladder prices (§8) use E.

## 8. The gun ladder (Mix: realistic shapes early, sci-fi late; no real makes or models; all earnable). This table is the single
source of truth for gun names and prices; the boss attack keeps the name Haymaker, the gun is the Knockdown Pump
All guns: hold to fire (desktop LMB, mobile FIRE button, gamepad RT). Hitscan from the camera crosshair unless noted;
range 160. Server checks (§12.3). Your equipped gun shows on your avatar; tracer colour and thickness grow with tier.
| # | Name | Silhouette | Damage | Rate /s | DPS | Spread / projectile | Price | Time to earn |
|---|---|---|---|---|---|---|---|---|
| 1 | **Pop Pistol** (M1) | compact pistol | 10 | 2.5 | 25 | 1.0° | free | - |
| 2 | **Jab Revolver** (M1) | six-shot revolver | 30 | 1.5 | 45 | 0.5° | $2,000 | ~2 min |
| 3 | **Combo SMG** (M1) | compact SMG | 8 | 10 | 80 | 3.0° | $7,500 | ~4 min |
| 4 | **Knockdown Pump** | pump shotgun | 8 x 20 | 0.9 | 144 | 7° cone; full ≤ 30 studs, 50% at 60+ | $22,500 | ~7 min |
| 5 | **Southpaw Rifle** | assault rifle | 37 | 7 | 259 | 1.5° | $65,000 | ~11 min |
| 6 | **Straight Right** | marksman rifle with a glowing scope | 470 | 1 | 470 | 0°, CRIT x2.5 instead of x2 | $165,000 | ~16 min |
| 7 | **Bell Ringer** | tesla coil blaster | 85 | 10 | 850 | beam, 6° lock cone; every 5th zap arcs to the nearest weak spot (DING) | $450,000 | ~23 min |
| 8 | **Uppercut Launcher** | spring-glove rocket launcher | 1,000 | 1.5 | 1,500 | projectile 120 studs/s, splash r 6 (weak spot in splash counts) | $1.1M | ~32 min |
| 9 | **Flurry** | triple-barrel gold minigun | 135 | 20 | 2,700 | 4°; 0.8 s spin-up; walk -20% while firing | $2.7M | ~45 min |
| 10 | **Title Belt Cannon** | gold championship-belt cannon | 500 | 10 | 5,000 | thick beam, screen shake | $7.5M | ~70 min |
Each step is ~1.8x DPS; time to earn = price / E of the previous gun. Whole ladder ≈ 3.5 h. **Guns are bought in ladder order** (rev 4): only the next unowned gun is buyable; later ones
show LOCKED. Buying auto-equips. You can
equip any owned gun (GUNS panel). Buying works anywhere from the HUD (no walking away from the fight) and at the Rack.

### 8.1 Hot Gun drops (M2; the variable reward)
Every **45-60 s** of fight time (random), a glowing gold gun case falls: a pulsing shadow circle marks the spot for
**2 s** before it lands, 20-45 studs from the boss (risk!). First touch grabs it: your gun becomes **+2 tiers** for
**20 s** (tiers 9-10 get a **GOLDEN** +50% damage instead), rainbow outline + timer. Pays Cash at the boosted damage;
MaxHP ignores it. Unclaimed after 15 s: it fades. Feed: "{name} grabbed a HOT GUN!". Max 1 case on the floor.

## 9. Balance table (the rest; Config.luau mirrors every number in §5-§8 too)
| Value | Number | Why |
|---|---|---|
| Fight clock / results / break | 240 s / 8 s / 12 s | median KO ~2:45 leaves a real chance to fail |
| HP base / gun exponent (rev 2) | 290 / 0.75 | fresh solo Pop Pistol ≈ 3:00; better guns = faster KOs |
| Boss crawl / Second Wind crawl | 12 / 15 studs/s | slower than you (16): dodging is always possible |
| Combo / GASSED | 3 / 3.5 s (Second Wind 4 / 2.5 s) | a GASSED window every ~12-15 s |
| Recover after impact | 0.6 s | |
| Spawn protection / post-ragdoll immunity | 3 s / 1.0 s | §5.3 |
| Aggro window / switch cooldown | 8 s / 3 s | |
| "ONE MORE HIT!" banner | ≤ 5% HP | |
| Max players per server | 8 | readable one-boss fight |
| AFK: no hit and no move for | 45 s → not "fighting"; 120 s → sent to the Corner | |
| Heavy Bag rep (M2) | every 2 s: 2 s x 10% x bestDPS | ~15% of active earning, AFK-friendly |

## 10. Shop, progression, social (M2 unless tagged)
### 10.1 Gun skins (kind `skin`; recolour every gun) and trails (kind `trail`), bought with Cash
| Item | Kind | Price | Look |
|---|---|---|---|
| Sunset Chrome | skin | $5,000 | warm chrome + orange glow |
| Glove Red | skin | $25,000 | glossy red, white laces |
| Ref Stripes | skin | $100,000 | black and white stripes |
| Neon Den | skin | $400,000 | dark with pink/cyan neon |
| Champ Gold | skin | $2,000,000 | polished gold, belt plate |
| Dust Swirl / Ring Rope / Sunset Streak / Confetti Belt / Spark Tracer | trail | $10K / $50K / $200K / $800K / $3M | |
| Gold Plated (VIP) · Rookie Gold (Starter) | skin | Robux only, cosmetic | |
### 10.2 Leaderboards
Live fight board (M1, top 5 damage + you). All-time Board Wall (M2): **Total Damage**, **KOs** (fights you helped KO
with ≥ 1% damage), **MVPs**. Overhead tag: MVP crown (current), "MVP xN" title at 10/50/100.
### 10.3 Daily, goals, invites
- **Daily:** 7-day streak; reward = minutes of E (5, 8, 10, 12, 15, 20, 30) via `scale`. Challenges pool: deal
  {n} damage, land {n} CRITs, jump {n} shockwaves, grab a Hot Gun, be in {n} KOs, land a Final Blow.
- **Milestones (Goals board):** tracks KOs (1, 3, 10, 25, 50, x2...), CRITs, Final Blows, Hot Guns; reward = minutes of E.
- **Invites:** kit defaults; +5%/friend, cap +25%.
### 10.4 Heavy Bags (AFK stations)
4 punching-bag targets in the Corner. Stand and the kit Stations module fires your gun at the bag (§9 rate). Not
"fighting" (no HP, no aggro). Stops on move.

## 11. Monetization (M2; honest; ids 0 = "SOON" until the owner approves; no Robux-only power or random rewards)
| Item | Type | Robux | Gives |
|---|---|---|---|
| **VIP** | pass | 199 | x1.5 Cash, gold name tag, Gold Plated gun skin |
| **2x Cash** | pass | 349 | x2 Cash forever |
| **Pocket of Cash** | product | 29 | 8 min of E (min $1,500) |
| **Bag of Cash** | product | 99 | 30 min of E (min $6,000) |
| **Bin of Cash** | product | 249 | 90 min of E (min $18,000) |
| **Cash Vault** | product | 599 | 200 min of E (min $50,000) |
| **Ring the Bell** | product | 99 | the WHOLE server gets x2 Cash for 10 min (time stacks), announced with the buyer's name |
| **Back in the Ring** | product | 19 | skip your respawn wait once per fight |
| **Rookie Bundle** (starter) | offer | 79 | $15,000 + Rookie Gold skin + 30 min x2 Cash (play time); first 24 h, once per account |
- Packs scale with your best gun (kit quote, snapshot 5 min). **Daily Deal:** one pack/UTC day +50%.
- **Can't afford** (kit Offers `afford`): tap a gun you can't afford → toast "Need $X more!" → the smallest pack that
  covers it. Guardrails (kit): only after your own Buy tap, ≤ 1 per 60 s, 5 min per item after a decline, never in a
  new account's first 2 min, never while you're in the den mid-fight (only Corner/KO'd/break).
- **Back in the Ring fairness check:** it never revives you in place (Corner + normal 3 s protection), is refused when
  boss HP ≤ 10% or ≤ 20 s are left on the clock, and changes no boss rule. §5.3 stays intact, so it's allowed.

## 12. Controls, HUD, aim assist (M1)
### 12.1 Input
| Action | Desktop | Mobile | Gamepad |
|---|---|---|---|
| Aim | mouse (shoulder camera, mouse locked while in the den) | drag right half | right stick |
| Fire | hold LMB | hold FIRE button (bottom right) | hold RT |
| Jump (shockwave) | Space | jump button | A |
| Guns / Shop / Store | G / B / buttons | HUD buttons | menu |
### 12.2 Mobile and gamepad aim assist (not on mouse)
Shots whose ray misses but passes within **5°** of a boss hit part hit the nearest point on it at that part's
multiplier; weak spots get their own **1.5°** magnetism (checked first). No camera yanking. Weak spots glow and
pulse; GASSED makes them full gold. Crosshair turns red over the boss, gold over a weak spot.
### 12.3 Server checks (every shot)
Client sends batched `Fire{gun, origin, dir, part, pos, t}` ≤ 20 msgs/s. The server checks: the gun is owned and
equipped (or the Hot Gun), rate ≤ gun rate x 1.15 (token bucket), the player is alive, not ragdolled, not in the
Corner, in a fight, origin within 8 studs of the root, `part` is a boss hit part and `pos` is inside it at time `t`
(0.25 s rewind), clear line through `DenSolid`, angle(dir, pos-origin) ≤ 6° (assist), spread is server-side cosmetic.
### 12.4 HUD slots
TC: boss name + big HP bar (%, "ONE MORE HIT!") + fight clock · TL: Cash + NextGoal bar ("Jab Revolver $1,240/$2,000")
· TR: live damage board · BR: FIRE (mobile) · BL: GUNS, SHOP, STORE · centre: crosshair, stamps (GASSED!, K.O.!) ·
L: Hot Gun timer (M2) · KO'd card: "K.O.'d! Back in 5" (+ Back in the Ring button, M2).

## 13. Onboarding (first 60 s; M1)
- **0-5 s:** intro card over the live fight (skippable, 3 lines): "K.O. NOZZLE is the champ." / "Blast him! Every hit
  = CASH." / "Red floor = MOVE! Jump the rings!" You stand in the Corner with the Pop Pistol; an arrow says "JUMP IN!".
- **5-20 s:** you leave the Corner, the FIRE button pulses ("HOLD to blast"). First hits: "$10 $10 $10", the counter
  ticks, the NextGoal bar fills.
- **5-45 s:** the **rookie window** (§5.1, rev 5): he attacks you right away, with +30% slower tells, and his one-shots
  only ragdoll you ("BONKED! Next time it's a K.O.!"). One-time tips on first sight teach each dodge: "RED = KO! Get out!", "BLUE = SUCTION! Run sideways!",
  "JUMP the shockwave!".
- **45-60 s:** GASSED: tip "He's GASSED! Shoot the glow! x3". First KO'd: "K.O.'d! Back in 5. Try again!".
- **~2 min:** "You can buy the Jab Revolver!" with a pulsing BUY on the GUNS button (one tap, auto-equips).

## 14. Story and characters (text in Content.luau)
- **K.O. NOZZLE**, "the Undefeated Heavyweight Vacuum Champion of the Den". Silent except motor roars, wheezes and a
  gold-tooth grin. Original gags only; no real quotes, voice, name or incidents.
- **The Ref:** a striped TV remote on little legs (boxes + cylinders) that counts KOs from the ring apron.
- **The Ring Announcer:** text lines only (Content.Announcer).
- The den: the golden-hour living room with our own boxing memorabilia (style.md).

## 15. Players and edge cases
- **Solo:** fully playable; crowd 0.7 (Pop Pistol KO ~3:00, ~50%), respawn 4 s, he always targets you (no grace after 60 s), KO rate 45-60%.
- **Joining mid-fight:** spawn in the Corner, fight right away; MaxHP rescales keeping the %; your KO share counts
  only your damage. Joining during Results/break: you're in for the next fight.
- **Leaving mid-fight:** your share is dropped; MaxHP rescales keeping the % (not below 10% HP).
- **Everyone KO'd at once:** no loss; "EVERYONE'S DOWN!", he flexes, the clock keeps running.
- **Nobody fighting** (all in the Corner/AFK): he walks to the den centre and shadow-boxes; the clock still runs.
- **AFK:** §9; AFK players are never the target but area attacks hit them. Heavy Bags are the AFK option.
- **Corner camping:** guns are holstered there, so nobody earns from safety.
- **Boss stuck** (moved < 2 studs in 3 s while roaming): a comic hop to the nearest open floor node.
- **Final Blow tie:** the first hit the server processes. Damage dealt after HP 0 doesn't count.
- **Hot Gun when you change guns or get KO'd:** the timer keeps running; the boost applies to whatever you hold.
- **Server full:** 8; no reserved slots.

## 16. Saved data (beyond the kit's currency, owned/equipped items, bests)
`TotalDamage`, `KOs`, `MVPs`, `FinalBlows`, `Crits`, `HotGuns`, `EquippedGun`, `TipsSeen` (set), `FirstJoin`
(starter window), `BoostLeft` (starter x2, seconds of play).

## 17. M1 vs M2
- **M1 (core playtest, Gate C):** one boss with **Haymaker, Suction, Canvas Slam**; ROAM/TELL/GASSED/KO; the aggro
  twist; weak spots (tooth, vent, floor head) + GASSED 3x/1.5x; cosmetic flinch; ragdoll/KO'd/respawn; the Corner;
  **3 guns** (Pop Pistol, Jab Revolver, Combo SMG) + the GUNS shop panel; damage = Cash live; KO pool + MVP + Final
  Blow; the 4:00 clock, Results, break; HUD §12.4; mobile FIRE + aim assist; onboarding §13; solo and mid-fight join.
- **M2:** guns 4-10, Hot Gun drops, Jab/Charge/Uppercut/Barrage/Guard, Second Wind, STAGGER, skins and trails, Board
  Wall (Damage/KOs/MVPs), Daily, Goals, Invites, Heavy Bags, monetization §11, Gun Rack world display.
