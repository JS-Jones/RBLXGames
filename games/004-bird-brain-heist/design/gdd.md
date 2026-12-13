# Game design: Bird Brain Heist, v1 (at most 400 lines; keep design/sheet.md in sync)

Binding: `owner-notes.md` (owner's core: round-based pigeons vs a turret; comedy, no gore; small scope; fun in 30 s),
`pitch.md` v2 + its **Producer decision** (the M1/M2 split below follows it exactly). Genre: asymmetric 1-vs-many
survival, adapted to a flying heist (`design/genre-checklist.md`). Every number here goes 1:1 into
`src/shared/Config.luau` (programmer-owned) so QA tunes there. All text is in `src/shared/Content.luau`.
Tags: **M1** = core build (Phase 4A, the loop QA proves), **M2** = full build (Phase 4B).

## 1. The game in one breath
You are a mind-controlled pigeon. A flock launches from the farm silo, flies over the fence into a snowy army base,
grabs keycards and slots them into the Giant Vault while ONE turret (a player, or the NPC **SGT. SNOWCONE**) blasts
pigeons into feathers. Fill the vault, it cracks open, and someone must fly the slow, glowing **Golden Loaf** home to
the silo before the 2:30 clock runs out. Pigeons poop on the turret's window to blind it; five splats JAM it.

## 2. Kit configuration
| Kit part | Setting |
|---|---|
| `Rounds` (M1) | `lobby = 15` (incl. `countdown = 5`), `roundTime = 150`, `results = 8`, `minPlayers = 1`, `entry = "auto"` (Sit Out toggle in lobby), `earlyEnd = "none"`, `lateJoin = true`, `lateJoinUntil = 120`. Pigeon win ends the round with `Rounds.endNow("loaf")`. |
| `Lives` | **Off.** A poof costs your card and a 3-8 s wave wait (§6), never a life. |
| `Score` (M1) | Round score per player (§11). leaderstats: **Crumbs**, **Score**. Live round board (top 5 + you). Best = best round score. |
| `Currency` (M1) | **Breadcrumbs** (short "Crumbs"). `perPoint = 0.25`, `minimum = 10` (only if the player did ≥ 1 action, §12), `winBonus = 25` (every member of the winning side), `maxPerRound = 400`. |
| `Podium` (M1) | Top 3 round scores at Results, on the farm balcony podium. |
| `NextGoal` (M1) | Results line. M1 sources: "Beat your best", "Play again"; M2 adds shop/daily/collection. |
| `HudLayout` (M1) | Every always-on element is a slot (§13). |
| `Shop` (M2) | §15 item list: kinds `skin` (feather colours), `hat` (helmets), `trail`, `ammo` (turret pellet skins). No abilities. |
| `Collection` (M2) | **Loaf Crumb Hats**: dropped when the loaf gets home (§15). 1 equip slot (hat). |
| `Boards` (M2) | **Fastest Heist** (mode max, value = `1500 - tenths of a second` at loaf home), **Most Poofs** (lifetime turret poofs), **Loaves Home** (lifetime). |
| `Daily`, `Milestones`, `Social`, `Invites` (M2) | §15. Social +10 %/friend, cap +30 %. |
| `Robux`, `Offers`, `Events` (M2) | §15. Ids stay 0 ("SOON") until the owner approves. `Events`: paid FEVER only. |
| `Prestige`, `Stations` | Off (a round game; no AFK training). |

## 3. Difficulty target (QA measures with bots; tune only §5-§10 numbers)
| Metric | Band |
|---|---|
| **Pigeon win rate** (loaf home) | solo vs SNOWCONE **45-60 %** · vs a human turret **40-60 %** (bot turret = "aimer bot" §16) |
| Vault opens (card phase ends) | median **60-90 s**; ALARM MALFUNCTION fires in **≤ 25 %** of rounds |
| Golden Loaf appears | **100 %** of rounds that last ≥ 100 s (malfunction guarantees it); loaf carried ≥ 1 time in ≥ 95 % |
| Average pigeon life (launch → poof) | **15-30 s**; poofs per pigeon per round median **3-6** |
| Fairness: "juke bot" (changes direction within 0.3 s of the lock tone) | ≥ **60 %** of SNOWCONE bursts land 0 hits |
| "Straight bot" (flies a straight line in the open) | poofed within 2 bursts ≥ **85 %** |
| **Core gate:** new pigeon (no input skill, mobile) | slots a card within its first **30 s** of flight in ≥ 80 % of tries |

## 4. Loops
- **30-second loop (M1):** wave launch (catapult) → steer to a card (white near, gold by the turret) → dodge the laser
  / pellets, hide behind cover → fly into the vault slot: BEEP, +score, meter jumps → grab the next card, or poof,
  drop it, and relaunch in 3-8 s. Poop the dome whenever you pass it.
- **Round (150 s, M1):** 0-15 s first cards land, SNOWCONE is a Cadet → 50 s it ranks up → vault opens at 60-90 s
  (or ALARM MALFUNCTION at 100 s) → Golden Loaf carry with fumbles, turret goes ANGRY → loaf home = PIGEONS WIN, or
  0:00 = TURRET WINS → Results (8 s: winner side, MVP, turret stats, crumbs, podium) → lobby 15 s → next round.
- **Long loop (M2):** crumbs buy feather colours, helmets, trails, turret ammo skins; loaf hats to collect; daily
  streak; milestones; three all-time boards; the turret seat every few rounds.

## 5. Pigeon flight (M1) - the make-or-break feel
Server-validated, client-driven: the pigeon is a normal character with network ownership; the client drives a
`LinearVelocity` (horizontal + vertical targets below). The server checks speed (§16). Pigeon hitbox = sphere r 2.2.

| Input | Desktop | Mobile | Gamepad |
|---|---|---|---|
| Steer (camera-relative, horizontal) | WASD | thumbstick | left stick |
| FLAP (hold = climb, release = glide) | hold Space | hold the Jump button (made 1.3x bigger) | hold A |
| POOP | F or left click | POOP button (above Jump) | X / RT |
| Camera | auto behind; right-drag to orbit, recenters after 1.5 s | auto behind, no drag needed | right stick, recenters |

| Flight value | Number | Why |
|---|---|---|
| Flap press impulse | vertical velocity jumps to `max(vy, +18)` instantly | the press must feel like a flap NOW |
| Climb (Jump held) | target **+30 studs/s**, accel 90 studs/s² | ground → vault slot (40 studs) in **~1.4 s** (< 2 s rule) |
| Glide (Jump released) | target **-16 studs/s** sink, accel 45 studs/s² | not floaty; tap rhythm holds altitude |
| Horizontal max (no cargo) | **42 studs/s**, accel 80 studs/s², turn ≤ 360°/s | silo → vault ~10 s |
| No stick input | eases to a **10 studs/s** forward drift (keeps facing) | a pigeon never hangs still in mid-air |
| Carrying a card (white or gold) | max **37 studs/s** (-12 %), climb +28 | 10-15 % rule; the cost is the glow, not the speed |
| Carrying the Golden Loaf | max **28 studs/s** (-33 %), climb **+20**, sink -16 | slow, heroic, chaseable |
| On the ground (no flap) | waddle 16 studs/s; one press takes off | landing on roofs is allowed and is cover |
| Ceiling | hard ceiling Y = **110** ("AIRSPACE LIMIT" shimmer) | the turret can always reach you |
| Map edge | soft wall: push-back 30 studs/s + "TURN BACK, BIRD!" | no invisible stop |
| Camera | 14 studs behind, 5 up, 12° down, FOV 75, follows velocity heading with 0.25 s lag | behind and above, never fights the stick |

**Feathers (pigeon health, M1):** 3 feathers (shown above your head and on your HUD). A pellet hit = -1 feather
("ruffled", feather puff, hit sound). 0 = **POOF**: feather explosion, a cartoon "coo!" and you're out until the
next wave. Regen +1 feather per 2.5 s after 3 s without a hit. **Lone pigeon rule:** when ≤ 2 pigeons face a human
turret, pigeons have 4 feathers.

## 6. Flock waves, catapult and respawn (M1)
- Waves launch on a fixed server clock **every 5 s** from round start (tick shown as a silo light). A poofed pigeon
  joins the first wave that is **≥ 3 s** away, so the wait is **3-8 s**, with a big countdown ("NEXT FLOCK 4").
- A wave = every waiting pigeon is put in the silo nest and **catapulted** along a fixed arc (2.0 s, no input
  needed; steering takes over at the arc's end, at Y ≈ 55 just inside the fence). Siren "FLOCK INCOMING!" on the
  first launch of a round and for a player's first launch ever.
- **Launch protection:** 2.5 s from launch (a soap-bubble shimmer). SNOWCONE never targets you; pellets pass through.
- Late joiners and new rounds also start through a wave. While waiting you watch the base from the silo cam.
- The arc passes straight through card pads **W1** and **W2** (pickup radius 7), so a fresh pigeon grabs a card
  with no steering. W1/W2 are the first pads to get cards at round start and refill first.

## 7. Keycards and the Giant Vault (M1)
- **Pads:** 10 white pads (W1-W10) spread over the yard (rooftops, hangar mouths, the water tower, on the flight
  line), 3 gold pads (G1-G3) within 60 studs of the turret dome, in its full view.
- **Active cards:** white = `clamp(3 + pigeons, 4, 10)`; gold = 1 (2 at ≥ 6 pigeons, 3 at ≥ 12). A taken pad refills
  after 5 s (white) / 12 s (gold) at a random empty pad of that colour, W1/W2 first.
- **Pickup:** fly within 7 studs (a pigeon may hold **1 card**). "GOT IT! TAKE IT TO THE VAULT". The card shows in
  your beak; a gold carrier **glows gold** (Highlight) so the turret sees it; a white carrier shows a small white tag.
- **Vault slot:** a 20 x 14 x 10 glowing trigger on the vault door at Y = 40, a big arrow + beam from every carrier.
  Delivering: BEEP, a lock light turns green, +points to the vault meter (white 1, gold 3), +score (§11).
- **Vault need:** `clamp(5 + 3 * (pigeons - 1), 5, 40)` points, pigeons = pigeons in the round. It's recomputed when
  pigeons join during the first 60 s (grows) or leave at any time (shrinks); points already slotted stay. If points
  ≥ need, the vault opens at once. The meter shows **%** so it never jumps backwards visibly.
- **Card drop on poof:** your card drops where you poofed, floats, glows and blinks for **8 s** with a ring timer;
  any pigeon can grab it ("SAVED!" +5). Untouched after 8 s it fizzles and refills a pad.
- Leaving or resetting with a card = a drop.

## 8. Vault opens, ALARM MALFUNCTION and the Golden Loaf (M1)
- **Vault opens** (points ≥ need): doors swing, gold light pours out, "VAULT CRACKED!" for everyone, the loaf rises on
  its pedestal in the vault mouth. Card pads switch off; cards in beaks still count for score but not the meter.
- **ALARM MALFUNCTION:** if the vault is still shut at **100 s** (50 s left), the alarm goes haywire ("ALARM
  MALFUNCTION!"), the doors blow open and the loaf appears with a **smaller bonus** (loaf home bonus x0.5, §11).
- **Loaf carry:** touch the loaf (radius 7) to grab it; drops any card you hold (as a drop). Carrier: §5 speeds, a
  tall gold beacon of light, a crust shield = **+2 feathers** while carrying, can't poop.
- **Fumble:** the carrier poofs or leaves → the loaf drops where it was, floats, glows, and can be grabbed by any
  pigeon (the dropper can't for 1 s). Untouched for **15 s** it slides back to the vault pedestal ("LOAF RETURNED").
- **Home:** the loaf touches the **Home ring** above the silo (radius 22) → PIGEONS WIN, `Rounds.endNow("loaf")`.

## 9. The turret (M1: Pellet Minigun; M2: rotating weapons = the twist)
**Who:** a human from **2 players** in the round, else SGT. SNOWCONE. The dome sits on a 30-stud tower in the
yard's centre with a 360° view; cover (hangars, water tower, snow walls, fuel tanks) breaks line of sight.

**Seat rotation (M1):** chosen at lobby start among players eligible for the next round: entered, not AFK, has flown
≥ 1 round as a pigeon this session, not "Sit out turret". Pick = fewest turret turns this server (tracked by UserId,
survives rejoin) → longest since last turn → random. Lobby shows "YOU'RE TURRET NEXT ROUND!" to them and "TURRET:
name" to all; re-picked if they leave before the countdown ends. Nobody eligible → SNOWCONE.

**Turret controls (human):** camera 12 studs behind and above the barrel, FOV 70. Desktop: mouse aims (locked),
hold left click to fire. Mobile: drag on the right 2/3 of the screen to aim, hold FIRE (bottom right). Gamepad:
right stick + RT. The client sends aim direction (20 Hz, unit vector) + firing bool; the server turns the barrel
(yaw ≤ 270°/s, pitch -10° to +85°) and spawns and moves every pellet itself.

| Pellet Minigun | Number |
|---|---|
| Fire rate | **8 pellets/s** (10/s at ≥ 10 pigeons) after a 0.3 s spin-up |
| Pellet speed / life / range | 240 studs/s, 1.15 s, ~275 studs (reaches the Home ring's far edge) |
| Spread | 1.0° (human), per tier for SNOWCONE |
| Damage | 1 feather per pellet hit |
| Heat | +3.5 per shot; cools 45/s after 0.25 s idle; at 100 = **OVERHEAT 1.8 s** (≈ 3.5 s of fire) |
| Touch aim assist | sticky cone 4° (aim drag slows 50 %), **lead dot** on the pigeon nearest the reticle within 10°, pellet hit radius +1.0 studs (touch and gamepad only) |

**Hit validation (server):** each pellet steps along its path each Heartbeat and sphere-casts against pigeon hitboxes
at their replicated positions (r 2.2 + 0.8 lag tolerance, + assist when owed). Pellets ignore launch-protected pigeons
and stop on world geometry. A turret client that sends aim > 20 Hz, non-unit vectors or NaN is ignored.

**SGT. SNOWCONE (NPC, M1):** acquire → **sweep** a red laser onto the target (0.3 s, turning at its tier speed) →
**lock**: the beam goes solid red with a rising beep for **0.5 s** → if line of sight still holds, it fires a burst
aimed at the predicted position. If LOS breaks during the lock: "LOST YOU!", no shot, the pigeon gets "DODGED!" +5.
A burst that lands 0 hits also gives "DODGED!" +5. Targets: loaf carrier > gold carrier > card carrier > nearest in
LOS; never the same pigeon twice in a row when another target is in LOS; ignores launch-protected pigeons.
| Tier (by clock) | Turn speed | Burst | Spread | Lead used | Rest |
|---|---|---|---|---|---|
| CADET 0-50 s | 150°/s | 3 pellets @ 10/s | 2.6° | 60 % | 1.3 s |
| SERGEANT 50-100 s | 200°/s | 4 | 2.0° | 80 % | 1.0 s |
| ANGRY 100 s+ or loaf out | 260°/s | 5 | 1.4° | 95 % | 0.8 s |
Rest scales x `max(0.5, 1 - 0.06 * (pigeons - 1))` when SNOWCONE covers a big flock (the human turret left).
Taunt bubbles (BillboardGui, Content.Taunts) every 8-12 s and on events (lock, poof, splat, jam, vault, loaf).

**Lobby demo (M1-light):** between rounds SNOWCONE sweeps its laser over the empty base (no pigeons, M1). M2 adds
demo pigeons it blasts on loop.

## 10. Poop, splats and the JAM (M1)
- **POOP** (cooldown **3 s**, button shows a ring): a dropping falls from the pigeon (gravity 120 studs/s², inherits
  50 % of the pigeon's horizontal velocity, so you lead it). Hitting the dome (sphere r 10) = **SPLAT**. Anywhere
  else: a small snow-splat puff and "MISS" (so every poop gets a response).
- **Splat:** a white blot covers the turret's screen (human) and the dome glass for **1.5 s**; the turret can't fire
  for 1.5 s; SNOWCONE whines "MY EYES!". A splat while already blinded counts but doesn't extend the blind.
- **JAM:** the **5th splat** (6 at ≥ 9 pigeons, 7 at ≥ 13, 8 at ≥ 17) jams the turret for **4 s**: the dome turns
  white for everyone, "TURRET JAMMED!", no firing; the splat count resets. Then 6 s "freshly wiped" (shiny dome):
  splats in that window still splat (1.5 s) but don't count toward the next jam.

## 11. Win, lose and scoring
- **Pigeons win:** the Golden Loaf reaches the Home ring. **Turret wins:** the clock reaches 0:00 first. Ties don't
  exist (home beats the clock in the same frame). Everyone on the winning side gets `winBonus`.
| Pigeon action | Score | Turret action | Score |
|---|---|---|---|
| Deliver white / gold card | +10 / +30 | Pellet hit (no poof) | +2 |
| Grab a dropped card ("SAVED!") | +5 | Poof a pigeon | +15 |
| Dodge a SNOWCONE lock or burst | +5 | Poof a card / gold / loaf carrier | +10 / +20 / +40 extra |
| Splat / JAM (5th splat) | +25 / +50 extra | Poof chain (M2, §15) | +5 per link |
| Grab the loaf | +20 (once per carry) | Turret win | +150 |
| Carry the loaf | +2 per second | | |
| Loaf home (carrier / every pigeon) | +150 / +50 (x0.5 after MALFUNCTION) | | |
Typical round: pigeon 100-250 score (25-60 crumbs), human turret 400-700 (100-175 crumbs): the seat pays best.
Every number above floats over the action with a sound (pickup chirp, vault BEEP, splat, poof pop with a hit marker
that climbs a semitone per poof within 4 s for the turret).

## 12. Players and edge cases (M1)
- **Solo (1 player):** pigeon vs SNOWCONE, need 5. Winnable, never trivial.
- **2 players:** one human turret vs one pigeon; lone pigeon rule (4 feathers), need 5. M2 adds decoy pigeons.
- **20 players:** 1 turret vs 19 pigeons: need 40, 10 pellets/s, jam at 8 splats, 3 gold cards.
- **Join mid-round:** until 120 s; you join the next wave. Need grows only in the first 60 s. After 120 s you watch
  from the balcony with the next round countdown.
- **Human turret leaves / goes AFK mid-round** (no aim or fire input for 20 s): SNOWCONE takes over instantly at the
  current tier ("SGT. SNOWCONE TAKES OVER!"); an AFK turret player becomes a pigeon at the next wave. Score so far
  is kept.
- **Pigeon leaves:** its card or loaf drops; need shrinks. **All pigeons leave:** round ends "empty", no win bonus.
- **AFK pigeon** (no input 45 s): sent to the balcony, out of the round (not counted in need), earns no minimum
  payout. A player gets the `minimum` only with ≥ 1 action (pickup, poop, delivery, dodge, hit).
- **Reset / stuck:** Roblox reset = poof with no turret credit (drops the card). Stuck inside geometry: the server
  pushes pigeons out of solid parts; out of bounds below Y = -10 = poof.
- **Simultaneous pickups:** the server's first touch wins. Two pigeons can't hold the same card.
- **Turret and cards:** the turret can't pick up or touch cards; its character sits in a sealed cab (no physics).

## 13. HUD (M1; every always-on element is a HudLayout slot)
| Slot | Pigeon | Turret |
|---|---|---|
| TC | **Vault meter** (two-sided: "VAULT 63 %" gold fill left, clock right; "LOAF!" with a distance-to-home arrow after it opens) | same |
| TL | Feathers (3-4 icons), card held icon | Heat bar + OVERHEAT, splat count "SPLATS 3/5" |
| TR | Kit round board (top 5 + you) | same |
| C | Wave countdown when poofed; "GOT IT!" pops | Reticle, lead dot (touch), splat blot overlay |
| BR | Jump (FLAP) big, POOP above it | FIRE |
| BL | thumbstick (Roblox) | none (drag-to-aim area is the right 2/3) |
World markers: arrow to the vault slot while carrying; beacon to the loaf; dropped cards ring-timer; the gold glow.

## 14. Story and onboarding (all text in Content.luau)
- **Intro (first join, ≤ 15 s, 3 lines, skippable):** "You're a MIND-CONTROLLED PIGEON." / "Fly KEYCARDS into the
  VAULT." / "Then steal the GOLDEN LOAF!" Shown while the player rides their first catapult.
- **Just-in-time hints (each once, first round only):** launch end "HOLD JUMP TO FLAP" → near a card "GRAB THE CARD!"
  → carrying "VAULT ↓ FOLLOW THE ARROW" → first laser lock "RED LASER = MOVE!" → first time near the dome "PRESS
  POOP ON THE DOME!" → first poof "YOUR CARD DROPPED! A FRIEND CAN GRAB IT". Turret first seat: "DRAG/AIM, HOLD FIRE"
  and "POOF THE GLOWING ONES FIRST".
- **Characters (boxes, balls, wedges):**
  - **The pigeons:** grey ball body, small ball head, orange wedge beak, wedge wings, a tin-can helmet (cylinder)
    with a wire antenna and a blinking red bead (the mind control).
  - **BIG BRAIN:** the flock boss on the farm balcony, a pigeon with a giant glass dome helmet over a pink brain
    ball. He shouts the announcements.
  - **SGT. SNOWCONE:** a white sphere dome turret, coal-dot eyes, carrot-wedge nose, green beret, a long barrel
    and a red laser eye.
  - **The Golden Loaf:** a rounded gold block with a wedge crust top and sparkles.
- Signs, announcements, taunts, results, buttons: Content.luau (announcements ≤ 40 chars, signs ≤ 3 lines).

## 15. M2 (full build): the twist, the bonus and the long loop
**Twist as a rule: the turret's weapon swaps every round.** Order: Pellet Minigun → Snowball Flak → Net Cannon,
repeating (`(round - 1) % 3`). A 3-s roulette in the lobby lands on the weapon with a tip. Pigeon controls never swap.
| Weapon | Numbers | Pigeon counter-play |
|---|---|---|
| Pellet Minigun | §9 | juke, break line of sight |
| Snowball Flak | 1.6 shots/s, 160 studs/s, bursts at the aimed point (human: at the reticle distance; NPC: at the target) in a 9-stud radius, 1 feather; **can't burst below Y = 20** | **FLY LOW** |
| Net Cannon | 2 shots/s, 140 studs/s, 6-stud wide net: netted pigeon falls and is grounded 2 s (+1 feather damage), card stays in beak | **SPREAD OUT** |
SNOWCONE uses the same weapon with its tiers (flak: lock 0.5 s then 1 shell; net: lock 0.5 s then 1 net).

**Bonus: Rocket Pigeon** (firework jetpack). One pickup at a time on a random white pad every 35 s (first at 30 s).
Grab = 4 s boost: speed x1.6 (loaf x1.3), climb x1.4, +1 feather, sparkle trail. Rare and modest.

**Bump-steal + MVP crown:** fly into a card carrier at ≥ 20 studs/s relative speed → the card pops to you. 1 s bump
cooldown, **2 s steal immunity** after any pickup, "STOLEN BY name", the loaf can't be bumped. MVP points: white 1,
gold 3, splat 1, loaf carry 1 per 5 s, loaf home 5 (no points for steals). Crown over the live MVP; MVP podium line.
**Turret chain:** each poof within 4 s of the last raises the chain: poof score 15 + 5 x (chain - 1), max chain 6;
callouts DOUBLE POOF (2), TRIPLE POOF (3), FLOCK BUSTER x5 (5+).
**Decoy pigeons:** when pigeons < 4, `4 - pigeons` NPC decoys fly canned routes each wave (turret +3 per decoy poof).
Lobby demo pigeons reuse them.

**Shop (crumbs):**
| Kind | Items (price) |
|---|---|
| skin (feathers) | City Grey (free), Snow White 150, Sunset Orange 300, Midnight Blue 500, Mint 800, Hologram 2500 |
| hat (helmets) | Tin Can (free), Aviator Goggles 250, Army Beret 450, Santa Hat 700, Party Cone 1000, Astronaut Dome 3000 |
| trail | Feather Puff 200, Snowflakes 400, Candy Stripe 900, Rainbow 2000 |
| ammo (turret) | Pellets (free), Popcorn 300, Gumballs 600, Snowflakes 1200 |
**Collection (Loaf Crumb Hats):** on loaf home each pigeon in the round has a 35 % drop: Common 60 % (Crust Cap,
Bagel Ring, Toast Slice), Rare 28 % (Croissant Crown, Pretzel Halo), Epic 10 % (Baguette Antenna), Legendary 2 %
(Golden Loaf Crown). Equip slot: 1 (overrides the shop hat).
**Daily:** kit 7-day streak (50, 75, 100, 150, 200, 250, 500 crumbs); challenge pool: deliver 5 cards, splat the
dome 3 times, poof 15 pigeons as turret, carry the loaf 10 s, win 2 rounds, rescue 2 dropped cards.
**Milestones:** Cards delivered (10, 25, 50, 100, then +100), Splats (5, 15, 40, then +50), Turret poofs (25, 75,
200, then +200), Loaves home (1, 5, 15, then +15). Rewards 100-1000 crumbs.
**Robux (ids 0 = SOON until the owner approves):**
| Key | Kind | Price | Gives |
|---|---|---|---|
| VIP | pass | 199 | x1.5 crumbs, gold beret, VIP tag |
| DoubleCrumbs | pass | 149 | x2 crumbs |
| GoldenFeathers | pass | 99 | Gold feather skin + gold trail |
| CrumbsS / M / L | product | 25 / 99 / 299 | 500 / 2,500 / 9,000 crumbs |
| BreadRain | product | 199 | Server FEVER 10 min: x2 crumbs for everyone, credited by name |
Starter offer "Rookie Flock" (24 h, once): 49 R$ = 1,500 crumbs + Aviator Goggles + 30 min x2. Daily Deal on packs
(+50 %). Nothing sold affects feathers, damage, speed or the turret seat.

## 16. Server checks and QA bots
- Pigeon speed: horizontal ≤ 42 x 1.6 (rocket) x 1.2 tolerance, vertical ≤ 40 up; violators are snapped back and
  logged. Pickups and deliveries are checked server-side by distance (≤ 7 + 3 tolerance studs, slot box + 3).
- POOP: server cooldown 3 s, spawned at the server's pigeon position. FIRE/aim: only from the current turret player.
- QA bots: **straight bot**, **juke bot**, **card bot** (nearest card → vault, poops when over the dome), **aimer bot**
  (human-turret stand-in: tracks the nearest target with 150 ms reaction, 70 % lead, spread 1.0°).

## 17. Balance table (the numbers QA tunes)
| Value | Number | Why |
|---|---|---|
| Round / lobby / countdown / results | 150 / 15 / 5 / 8 s | short, many rounds, turret seat comes often |
| Climb / glide sink / flap impulse | +30 / -16 / +18 studs/s | vault height < 2 s, not floaty |
| Max speed free / card / loaf | 42 / 37 / 28 studs/s | card -12 %, loaf -33 % |
| Feathers / lone pigeon / loaf shield | 3 / 4 / +2 | 3 pellets = poof; carrier survives a burst |
| Regen | +1 per 2.5 s after 3 s | lets jukers recover |
| Wave period / min wait / launch protection | 5 / 3 / 2.5 s | wait 3-8 s |
| Vault need | 5 + 3 x (pigeons - 1), 5-40 | opens 60-90 s |
| White / gold card points | 1 / 3 | gold = 3x for flying by the turret |
| Card drop / loaf drop timers | 8 / 15 s | rescue window; anti-stall |
| ALARM MALFUNCTION | 100 s, loaf bonus x0.5 | climax every round |
| Minigun rate / heat / overheat | 8 (10) /s, 3.5 per shot, 1.8 s | bursts, not a hose |
| Touch assist | 4° sticky, 10° lead dot, +1.0 radius | mobile turret can hit |
| SNOWCONE lock | 0.5 s (all tiers) | the readable tell |
| Poop cooldown / blind / jam | 3 s / 1.5 s / 4 s, jam at 5 (scales) | weaker side's active answer |
| Crumbs | 0.25 per point, min 10, win +25, cap 400 | turret ~ 2-3x a pigeon |

## 18. Saved data (beyond the kit)
`stats = { cards, splats, turretPoofs, loavesHome, roundsPigeon, roundsTurret, bestHeist (tenths) }` (M1 counts them;
M2 boards, milestones and dailies read them). The turret-turn count is server memory, not saved.
