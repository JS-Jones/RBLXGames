# Game design: Don't Shoot the Pigeons!, v3 (at most 400 lines; keep design/sheet.md in sync)

Binding: `owner-notes.md` (current block) and `redesign-v3.md`. The heist loop (keycards, vault, Golden Loaf, NPC
the old NPC turret) is OUT. Flight, look, tone, models and Kit setup carry over. (rev 3b) Setting: a sunny cartoon military base; the projectile is "the shot" (a paint shell). Genre: asymmetric 1-vs-many survival
(`design/genre-checklist.md`). Every number below goes 1:1 into `src/shared/Config.luau` (programmer-owned) so QA
tunes there. All text is in `src/shared/Content.luau`. Tags: **M1** = core build (Phase 4A), **M2** = full build.
`(rev 3)` = everything in this file is new in the v3 rewrite unless it says "kept".

## 1. The game in one breath
One player is the **turret** in the middle of a sunny military base. Everyone else is a **mind-controlled
pigeon** who must fly from the magenta Start nest to the Goal nest at the far end. One shell = poof into feathers,
out for the match. Survivors go back and do it again, **10 rounds**. Before every round each pigeon drafts 1 of 3
**cards** and the turret drafts 1 of 3 **upgrades**; both stack, so round 10 is chaos. Anyone alive after round 10:
PIGEONS WIN. Flock wiped: TURRET WINS.

## 2. Kit configuration
One Kit "round" = one **match** (10 crossings). The game runs its own round phases inside the Kit's Playing phase.
| Kit part | Setting |
|---|---|
| `Rounds` (M1) | `lobby = 20` (incl. `countdown = 5`), `roundTime = 900` (safety cap only; the game ends the match with `Rounds.endNow`), `results = 10`, `minPlayers = 2`, `entry = "auto"`, `earlyEnd = "none"`, `lateJoin = true`, `lateJoinUntil = 150` (game rule §11 decides when they fly). End reasons: `survived`, `wipe`, `turretLeft`, `flockLeft`. |
| `Lives` | **Off.** Life state is the game's own (one hit = out, shields absorb; §6). |
| `Score` (M1) | Score = Crumbs earned this match (1:1). leaderstats: **Crumbs**, **Wins**. Live board: top 5 + you (rounds survived for pigeons, poofs for the turret). |
| `Currency` (M1) | **Crumbs**. `perPoint = 1`, `minimum = 0`, `winBonus = 0` (finish, win and wipe pay are score lines, §9), `maxPerRound = 1000`. |
| `Podium` (M1) | Top 3 match scores at Results on the barn balcony. |
| `NextGoal` (M1) | "Beat your best", "Play again"; M2 adds shop/daily. |
| `HudLayout` (M1) | Every always-on element is a slot (§12). |
| `Shop` (M2) | §14. Kinds `skin`, `hat`, `trail`, `poof`, `ammo`, `turret`. Cosmetic only. |
| `Collection`, `Prestige`, `Stations` | Off (the card draft is the per-match collection; no AFK training in a round game). |
| `Boards`, `Daily`, `Milestones`, `Social`, `Invites`, `Robux`, `Offers`, `Events` (M2) | §14. Robux ids stay 0 ("SOON") until the owner approves. |

## 3. Difficulty targets (QA measures with bots, §16; tune §5-§8 numbers only)
| Metric | Band |
|---|---|
| **Turret wipes the flock** | **40-50 %** of matches, measured per flock size 1 / 3 / 6 / 10 pigeons (each band 35-55 %) |
| Duel accuracy: aimer bot vs even bot, pigeon in the open at 80-160 studs | **25-33 %** of shots land (shield pop or poof) = ~1 hit per 3-4 shots |
| Crossing with no cards (straight bot / route bot) | **11.3 s** / **12-15 s** median |
| Match length | **5-7 min** (10 rounds x ~35 s + lobby/results); a wipe match ≥ 2 min median |
| Lone pigeon (2 players) | median match reaches **round 5+**; pigeon wins 45-60 % |
| Straight bot (never turns, never dashes) | poofed within 3 rounds ≥ 85 % (danger is real) |
| Sweep (timer 0) poofs | ≤ 5 % of pigeon outs (the timer is a fence, not the threat) |
"Duel accuracy" is per shot at an exposed pigeon. Match-wide the turret lands far fewer, because cover blocks
shells and pigeons are exposed only ~50 % of a crossing (§10 layout). That is how 1-in-3.5 duels and a 40-50 %
wipe rate fit together. The small-flock shields (§8) keep 2-player matches alive.

## 4. Loops
- **30-second loop (M1):** draft a card (10 s) → see the turret's pick → siren, gate drops → DASH out, hop cover to
  cover, dodge shells, poop the turret → dive into the Goal nest: "CROSSED! +15" → recap.
  Turret: pick an upgrade → see the flock's picks → lead your shots, pop shields, poof birds.
- **Match (5-7 min, M1):** 10 rounds; cards and upgrades stack; the field gets harder (M2 hazards); round 10 =
  FINAL ROUND. The survivor count is always on screen, so every poof matters.
- **Long loop (M2):** Crumbs buy cosmetics (skins, helmets, trails, poof effects, turret skins, shell skins); daily
  streak; milestones; boards (Rounds Survived, Turret Poofs, Full Flights); the turret seat every few matches.

## 5. Pigeon flight and the base DASH (M1) - the make-or-break feel
Client-driven `LinearVelocity` with network ownership; server distance budget (advice #1 fix 2). Flight numbers kept
from v2. Pigeon hitbox = sphere **r 2.2** (Smaller Bird scales it). `PlatformStand` during the match (advice #1 fix 3).
| Input | Desktop | Mobile | Gamepad |
|---|---|---|---|
| Steer (camera-relative) | WASD | thumbstick | left stick |
| FLAP (hold = climb, release = glide) | hold Space | hold FLAP (bottom right, 1.3x Jump size) | hold A |
| **DASH** | Shift, or double-tap a direction key within 0.25 s | DASH button (left of FLAP) | RB |
| Card abilities 1-3 | 1 / 2 / 3 (also E = ability 1) | up to 3 buttons arched above FLAP | X / Y / LB |
| Camera | auto behind; right-drag orbit, recenters 1.5 s | auto behind | right stick |

| Flight value (kept) | Number |
|---|---|
| Flap press impulse | vy jumps to `max(vy, +18)` |
| Climb (held) / glide sink (released) | **+30** studs/s (accel 90) / **-16** studs/s (accel 45) |
| Horizontal max / accel / turn | **42** studs/s / 80 studs/s² / ≤ 360°/s |
| No stick input | eases to **10** studs/s forward drift |
| Ground waddle | 16 studs/s; one press takes off |
| Ceiling / floor out | hard ceiling **Y 110** ("AIRSPACE LIMIT"); below Y -10 = poof (no turret credit) |
| Field edge | soft wall, push-back 30 studs/s, "TURN BACK, BIRD!" |
| Camera | 14 behind, 5 up, 12° down, FOV 75, follows heading with 0.25 s lag |

**DASH (base kit, every pigeon, owner rule):**
| Dash value | Number |
|---|---|
| Burst | **0.3 s** at **2.5x** current max speed (base **105** studs/s), flat (vy held at 0), in the steer direction (no stick = heading) |
| Distance | ~**31.5** studs (vs 12.6 without dashing) |
| Exit | eases 105 → 42 over 0.2 s (no stop) |
| Cooldown / charges | **3.0 s** from dash start / **1** charge (Dash+ card adds) |
| Feel (all on the dasher's client instantly) | wings tuck, feather-streak Trail 0.4 s, whoosh SFX, FOV +8 for 0.3 s, camera kick 0.5 stud back, speed-line flash; others see the trail + whoosh |
| Button | cooldown ring sweeps on the DASH button; a "ding" + flash when ready; pips for charges |
| Server | checks charges/cooldown (0.15 s tolerance); adds 105 x 0.35 s to the Guard budget; ignored in the lobby countdown and during Countdown |
Dash works everywhere a pigeon flies (practice, crossing, Goal nest). Never during the 3 s Countdown.

## 6. The turret (M1)
**Who:** chosen at lobby start among queued players: **fewest turret turns this server** (by UserId, survives
rejoin) → longest since last turn → random; never the same player twice in a row if anyone else is eligible; skips
players flagged AFK last match (§11). Lobby shows "NEXT TURRET: name" to all, "YOU'RE THE TURRET!" to them.
**Where:** the turret dome (default skin "Sergeant": cartoon face, beret) on a **34-stud tower at field centre
(0, 0, 0)**; pivot (dome centre) at **Y 40**; sealed cab, no physics. 360° view.

**Controls:**
| | Desktop | Mobile | Gamepad |
|---|---|---|---|
| Aim | mouse (locked, crosshair centre) | drag anywhere on the right 3/4 of the screen | right stick (+ aim slowdown 40 % near pigeons) |
| Fire | left click | **tap-to-shoot**: a quick tap (< 0.2 s, < 12 px move) fires at the tapped point; or the FIRE button fires at the crosshair | RT |
| Zoom | hold right click (FOV 70 → 40) | ZOOM toggle | LT |
| Abilities (Barrage) | E | BARRAGE button | Y |
Camera: 6 studs above and 10 behind the barrel pivot, FOV 70; pitch range -60° to +80°. The client sends aim at a
steady 15 Hz (unit vector) and a `fire` request with the aim vector; the server spawns and moves every shell.

**Paint shell (base, never scales with server size, owner rule):**
| Value | Number |
|---|---|
| Fire cooldown | **2.0 s** (cooldown ring around the crosshair; "click" + ring flash when ready) |
| Projectile | visible chunky **paint shell r 1.5** ("the shot": bright white round, LaserRed trail per style.md), **150 studs/s**, straight (no gravity), life 2.0 s (range 300) |
| Hit test | server steps it each Heartbeat; sphere vs pigeon sphere (r 2.2) at `pos + vel * clamp(ownerLag, 0, 0.15)`, tolerance +0.5 (advice #1 fix 4); touch/gamepad turret +0.75 more |
| Stops on | world geometry (cover), nest domes (pops with a puff on the magenta shell), field edge |
| Hit | shield → "POP!" (shield bubble bursts, pigeon flung 8 studs, 0.5 s invulnerable); no shield → **POOF** (feathers, "coo!"), out for the match |
| Miss | dust puff where it lands + soft "thud" (every shot responds) |
| Turret feel | muzzle puff, barrel recoil and "FOOMP" play locally on click (advice #1 fix 6); hit marker + rising "pop" pitch per poof within 4 s |
| **Crosshair warning** (pigeon readability) | when the turret's shot is ready and its aim ray passes within 10 studs of you, a red edge glow points at the turret + a soft tick (tunable `warnRadius`, set 0 to disable) |
Fire is locked during Draft/Reveal/Countdown ("LOADING..."). The server ignores aim > 20 Hz, NaN or non-unit vectors,
and fire requests faster than the cooldown - 0.05 s.

## 7. Match flow (M1)
| Phase | Length | What happens |
|---|---|---|
| Lobby (Kit) | 20 s incl. 5 s countdown | barn balcony; "NEXT TURRET: name"; < 2 players: "Waiting for 1 more player..." + practice free-fly (§11) |
| Draft | **10 s** (ends 1 s after everyone picked) | pigeons pick 1 of 3 cards, turret picks 1 of 3 upgrades, at the same time; no pick = random of the 3 |
| Reveal | **3 s** | pigeons see "TURRET GOT: SPLASH SHOT"; the turret sees "FLOCK GOT: 3x Feather Shield, 1x Invisibility" |
| Countdown | **3 s** | pigeons sealed in the Start nest (can hover, no dash); siren 3-2-1; turret locked |
| Crossing | **max 30 s** | gate drops; 1 s later the Start nest stops being safe and pushes out (30 studs/s); fly to the Goal nest |
| Recap | **4 s** | "6 crossed, 2 poofed"; survivors teleport back into the Start nest |
- **Crossed:** a pigeon whose root enters the Goal dome is safe ("CROSSED! +15"), stays inside (soft wall), and
  spectates. Crossing ends early when no living pigeon is outside the Goal.
- **PIGEON SWEEP:** at **10 s** left an alarm + red pulsing timer ("PIGEON SWEEP IN 10!"); at 0 every pigeon not in
  the Goal is poofed ("SWEPT!", no turret pay). Round 10 is announced "FINAL ROUND!".
- **Match end:** after round 10's Recap, or the moment the last pigeon poofs (Recap then Results). Pigeons win if
  ≥ 1 pigeon crossed round 10. Turret wins on a wipe. `Rounds.endNow("survived" | "wipe")`.
- Typical match: 10 x (10 + 3 + 3 + ~15 + 4) ≈ **5.8 min**; worst case 10 x 50 s = 8.3 min.

## 8. The card draft (the twist as a rule; M1 with 7 + 7 cards, M2 full lists)
Both sides build a counter-deck every round, and the Reveal shows what the other side took, so each round asks a
new question ("Radar is out: invisibility is bad now. Splash: don't fly in a clump"). Cards **stack** and last the
whole match; per-round uses refill at each Countdown.
**Offer:** 3 different cards (turret: 3, or 4 at 10+ pigeons). Each slot rolls a rarity, then a random eligible card of
it (maxed cards are not eligible; if a rarity has none, the next lower one). Cards show rarity colour and border:
Common white-grey, Rare blue, Epic purple, Legendary gold with shimmer; name, 1-line effect, stack count "x2 → x3".
**Odds:** Common 60 / Rare 28 / Epic 10 / Legendary 2. They rise per round survived `s` (pigeons) or per round
number - 1 (turret): Common -2s, Rare +1s, Epic +0.7s, Legendary +0.3s (round 10 best: 42 / 37 / 16.3 / 4.7).

**Pigeon cards** (M1 = 7; caps keep stacks sane):
| Card | Rarity | Effect | Stack (cap) | M |
|---|---|---|---|---|
| Speed Feathers | Common | +12 % flight speed (Dash scales with it) | +12 % each (+60 %) | M1 |
| Feather Shield | Common | survive 1 hit per round (bubble ring visible to all) | +1 hit (3) | M1 |
| Poop Bomb | Common | ability: lob a homing poop at the turret (range 120, needs line of sight) → its view is splatted **1.5 s**; 1 use/round | +1 use (3) | M1 |
| Dash+ | Rare | +1 Dash charge; after 3 charges, -0.5 s cooldown | (3 charges, 1.5 s) | M1 |
| Smaller Bird | Rare | -20 % hitbox and model | x0.8 each (50 %) | M1 |
| Invisibility | Epic | ability: invisible **5 s**, once per round; a faint shimmer puff every 1 s gives you away | +2 s (9 s) | M1 |
| Second Chance | Legendary | once per match: a poofing hit instead respawns you in the Start nest (2 s bubble) | +1 (2) | M1 |
| Bigger Flap | Common | +15 % climb | +15 % (+60 %) | M2 |
| Decoy Pigeon | Rare | ability: a fake you flies straight on for 4 s; shooting it = "DECOY!" confetti; 1/round | +1 (3) | M2 |
| Flock Up | Epic | allies within 20 studs +10 % speed | +10 studs (40) | M2 |
| Smoke Cloud | Epic | ability: cloud r 14 for 5 s at you; the turret can't see inside (shells pass); 1/round | r +4 (22) | M2 |
| Mind Swap | Legendary | ability, once per match: the turret's aim drifts ±6° for 3 s | +1.5 s (6 s) | M2 |

**Turret upgrades** (M1 = 7):
| Upgrade | Rarity | Effect | Stack (cap) | M |
|---|---|---|---|---|
| Faster Reload | Common | -0.2 s cooldown | (0.8 s) | M1 |
| Bigger Shells | Common | +25 % shell radius (1.5 → 1.875) | +0.375 (3.0) | M1 |
| Faster Shot | Common | +20 % speed (150 → 180) | +30 (270) | M1 |
| Splash Shot | Rare | impact bursts in a **5-stud** radius (pigeons and geometry hits) | +1.5 (9.5) | M1 |
| Radar Ping | Rare | every **6 s** invisible and smoked pigeons get a red outline for 1.5 s ("PING" sound for all) | -1.5 s (3 s) | M1 |
| Double Shot | Epic | 2 shells in a V (6° apart) | +1 shell (4) | M1 |
| Barrage | Legendary | ability: once per round, **3 s** rapid fire at 0.25 s | +1 s (5 s) | M1 |
| Piercing | Rare | a shell continues through its first pigeon | +1 pigeon (3) | M2 |
| Homing | Epic | shells curve 25°/s toward the nearest pigeon in a 30° cone | +10°/s (55) | M2 |
| Net Shot | Epic | every 3rd shot is a net (r 4): netted pigeon drops at -10 studs/s for 1.5 s, no flight | +0.5 s (2.5) | M2 |
| Jammer Field | Legendary | pigeons within **40 studs** of the tower fly 30 % slower (jammer ring visible) | +10 studs (60) | M2 |
Brief said 15 studs for Jammer Field; the tower's open zone is 40 studs (§10), so 15 would never touch a pigeon.

**Server-size balance** (pigeon count at match start; turret base never changes):
| Pigeons | Pigeon card odds | Turret upgrade strength | Small-flock rule |
|---|---|---|---|
| 1 | normal, offers **4** cards | normal | starts with **2 free Feather Shields** |
| 2 | normal | normal | starts with **1 free Feather Shield** |
| 3-4 | normal | normal | - |
| 5-9 | Epic/Legendary x0.75 (rest to Common) | effect x1.25 (caps unchanged) | - |
| 10+ | Epic/Legendary x0.5 | effect x1.5, offered **4** upgrades | - |
The free shields count toward the Feather Shield cap (3). M1 ships the 1 / 2 / 3-4 rows; the 5+ rows are M2.

## 9. Win, lose and Crumbs (score = Crumbs, 1:1)
| Source | Crumbs | Feedback |
|---|---|---|
| Turret: poof a pigeon | **10** | "POOF! +10", feather burst, rising pop |
| Turret: pop a shield | 2 | "POP! +2" |
| Turret: one shot (or one Double/Barrage volley in 0.3 s) hits 2+ pigeons | +5 | "MULTI-HIT! +5" |
| Turret: wipe the flock | +50 | "FLOCK WIPED!" |
| Pigeon: cross in round R | **5 x R** (R10 = 50) | "CROSSED! +15" |
| Pigeon: first across this round | +5 | "FIRST ACROSS! +5" (competition) |
| Pigeon: close call (a shell passes within 6 studs, no hit) | +1 (max 5/round) | "CLOSE CALL! +1" + whoosh |
| Pigeon: Poop Bomb splats the turret | +3 | "SPLAT! +3" |
| Pigeon: survive all 10 rounds | +100 | "FULL FLIGHT! +100" |
| Ghost (M2): window splat | +2 | "SPLAT! +2" |
| Everyone who finished the match (not AFK) | +10 | "FINISHED! +10" score line at match end |
Typical: survivor of 10 rounds 275 + 100 + bonuses ≈ **400**; pigeon out in round 4 ≈ 40; turret vs 6 pigeons with
a wipe ≈ 130-160. Wins stat +1 for the turret on a wipe, for every pigeon who crossed round 10 on a pigeon win.

## 10. Field (M1; look in style.md, built by the world-builder)
| Value | Number |
|---|---|
| Field | X -130..130 (260 wide), Z -290..290 (580 long); ground Y 0; ceiling Y 110 |
| Start nest / Goal nest | magenta glowing hemispheres **r 22** centred (0, 0, **+260**) / (0, 0, **-260**) (style.md layout; pigeons fly toward -Z); edge-to-edge **476** studs (11.3 s straight at 42) |
| Turret tower | (0, 0, 0), 34 tall, turret pivot / dome centre **Y 40**; **open zone r 40** around it (no cover: the kill zone) |
| Cover | hangars (24 tall), water tower (30), radar dish, crate stacks, pines; max 30 tall; gaps ≥ 18 studs |
| Lanes | left / centre / right lane; along each lane a cover piece every **60-100 studs** so a hop is ≤ 2.5 s in the open (~1 shot) |
| Clear rings | no cover within 30 studs of a nest dome (launch and landing are in view) |
| Lobby | Kit lobby at (0, 30, 350) behind the Start nest, facing -Z |
Route cost: a wide lane (x ±100) adds ~12 % distance but keeps pigeons ≥ 100 studs from the muzzle (0.67 s flight).
Flying above Y 30 clears all cover (fast, straight, fully exposed): a real choice every round.

**Hazards (M2), one new every other round, they accumulate:** R3 **Searchlight** (sweeps half the field every 8 s;
lit pigeons glow orange 2 s, visible through cover to the turret) · R5 **Wind Gusts** (every 7 s, 1 s warning with
dust streaks + windsock, 2 s sideways push 14 studs/s) · R7 **Cover Shuffle** (crates and pines move to layout B) ·
R9-R10 all three.

## 11. Players and edge cases
- **< 2 players:** Kit `KitWaiting`; "Waiting for 1 more player..." + INVITE button. M1: the lone player free-flies
  the empty field with Dash (no threat) from the Start nest. M2: **practice course**: a dummy turret lobs soft
  shells every 2 s ("BONK!", no poof) and 6 rings show a route; "DODGES 7".
- **2 players:** 1 turret vs 1 pigeon with the small-flock shields (§8). **20 players:** 1 vs 19 with the 10+ row.
- **Join mid-match:** joins the flock at the next Draft if that Draft is for round ≤ 4 (gets that round's card and
  the small-flock rule doesn't change); later joiners spectate (M1) / fly as a Ghost (M2) and are queued for the next match.
- **Pigeon leaves:** counts as out (no turret pay). Last pigeon leaves → match ends `flockLeft`: turret keeps its
  pay, no wipe bonus, no win.
- **Turret leaves, or AFK** (no aim change for 15 s while pigeons are outside a nest): match ends `turretLeft`,
  "THE TURRET FLED! PIGEONS WIN!"; living pigeons get +25 and a Win. The AFK turret gets no finish +10.
- **AFK pigeon:** the Sweep poofs it; no input for a whole crossing = flagged AFK: no finish +10, skipped for the turret
  next match. Draft with no pick = random card.
- **Everyone out:** that is the wipe; Recap 4 s, then Results.
- **Poofed pigeons (M1):** spectate: camera follows a living pigeon (◀ ▶ to switch), "YOU'RE OUT! CHEER THE FLOCK",
  live survivor count. **M2: Ghost Pigeons** (§13).
- **Reset / stuck:** Roblox reset = poof (no turret pay); stuck in geometry: server pushes out; below Y -10 = poof.
- **Simultaneous:** two shells on one pigeon in a frame: the first pops a shield, the second poofs (fair).
- **Second Chance + shield:** shields are used first; Second Chance only on a poofing hit.

## 12. HUD (M1; HudLayout slots)
| Slot | Pigeon | Turret |
|---|---|---|
| TC | ROUND 3/10 + crossing timer (red pulse at 10 s) + "7 LEFT" survivor count (pigeon icon) | same |
| TL | shield bubbles, passive card icons with stack counts (tap = tooltip) | upgrade icons with stacks |
| TR | Kit board (top 5 + you) | same |
| C | Crosshair warning edge glow; pops; "CROSSED!" | crosshair + cooldown ring, splat overlay, hit markers |
| BR | FLAP (big), DASH, ability buttons 1-3 arched above | FIRE, ZOOM, BARRAGE |
| BL | thumbstick | none |
Modes overlaid: Draft screen (3 cards, timer bar, "PICK A CARD"), Reveal banner, Recap banner, Spectate bar.

## 13. M2: Ghost Pigeons and the rest
**Ghost Pigeons:** poofed players fly on as translucent ghosts (same flight, no Dash cooldown change), can't be shot,
can't enter nests. **SPLAT** ability every **8 s** within 40 studs of the dome: smears a random quarter of the
turret's view for 1 s (+2 Crumbs). Max 1 ghost splat on screen at a time (no permanent blindness).
Also M2: the 5 full-list cards and 4 upgrades (§8), server-size rows 5+, hazards (§10), practice course (§11), shop,
boards, daily, milestones, Robux (§14).

## 14. M2 long loop
**Shop (Crumbs, cosmetic only):**
| Kind | Items (price) |
|---|---|
| skin | City Grey (free), Cloud White 150, Sunset Orange 300, Midnight Blue 500, Minty Fresh 800, Hologram 2500 |
| hat | Tin Can (free), Aviator Goggles 250, Army Beret 450, Pilot Cap 700, Party Cone 1000, Golden Loaf Hat 4000 |
| trail (Dash trail) | Feather Streak (free), Jet Stream 400, Candy Stripe 900, Rainbow 2000 |
| poof | Feathers (free), Confetti 500, Star Burst 900, Golden Crumbs 2500 |
| ammo (shell) | Paint Shell (free), Popcorn 300, Gumball 600, Pie 1200 |
| turret (skin) | Sergeant (free, default), Toy Soldier 800, Robo-Penguin 1500, Disco Dome 3000 |
**Boards:** Rounds Survived (lifetime crossings), Turret Poofs (lifetime), Full Flights (survived all 10).
**Daily:** Kit 7-day streak (50, 75, 100, 150, 200, 250, 500); challenge pool: cross 10 rounds, poof 10 pigeons,
dash 30 times, splat the turret 3 times, survive to round 5, pick 3 Rare+ cards.
**Milestones:** Crossings (10, 25, 50, 100, +100), Turret poofs (10, 30, 75, +100), Full Flights (1, 5, 15, +15).
**Robux** (ids 0 until the owner approves; nothing sold touches cards, shields, speed or the seat):
| Key | Kind | Price | Gives |
|---|---|---|---|
| VIP | pass | 199 | x1.5 Crumbs, gold beret, VIP tag |
| DoubleCrumbs | pass | 149 | x2 Crumbs |
| GoldenFeathers | pass | 99 | gold feather skin + gold Dash trail |
| CrumbsS / M / L | product | 25 / 99 / 299 | 500 / 2,500 / 9,000 Crumbs |
| BreadRain | product | 199 | server FEVER 10 min: x2 Crumbs for everyone, credited by name |
Starter offer "Rookie Flock" (24 h, once): 49 R$ = 1,500 Crumbs + Aviator Goggles + 30 min x2. Daily Deal on packs.
Invites: Kit defaults (+10 % per friend, cap +30 %).

## 15. Story and onboarding (all text in Content.luau)
- **Intro (first join, ≤ 15 s, 3 lines, skippable):** "You're a PIGEON. The turret is NOT your friend." / "Fly to
  the GOAL NEST. One shell = POOF!" / "Survive 10 rounds. Pick a card each round!" Turret seat first time:
  "You're the TURRET." / "Hit the pigeons before they cross!" / "Pick an upgrade each round."
- **Just-in-time hints (once each):** gate drop "HOLD JUMP TO FLAP" → 2 s later "DASH TO DODGE!" → first shell
  near you "HIDE BEHIND COVER!" → first draft "PICK 1 CARD. THEY STACK!" → first Reveal "THE TURRET SEES YOUR CARDS
  TOO". Turret: "AIM AHEAD OF THEM!" after 2 misses; "POP SHIELDS FIRST?" on the first shield.
- **Characters (boxes, balls, wedges):** the pigeons (grey ball body, ball head, orange wedge beak, wedge wings,
  chrome cap with a magenta antenna bulb: the mind control); the turret (olive dome with a cartoon face, ball eyes,
  maroon beret, olive collar, a fat cannon barrel); **BIG BRAIN** on the barn balcony (a pigeon
  with a glass dome over a pink brain ball) announces rounds.

## 16. Server checks and QA bots
- Pigeon movement: Guard distance budget (cap 42 x speed mult x 1.5, + dash burst), log-only until a live session
  shows 0 false flags (advice #1 fix 2). Goal entry checked server-side (root within dome r 22 + 2).
- Abilities: server owns charges, uses, cooldowns and ranges (Poop Bomb range/LOS, Invisibility time). Draft picks
  must be one of the offered ids.
- Bots: **straight bot**, **route bot** (follows a lane, hops cover, no dashes), **even bot** (route + turns/dashes on
  a shot fired within 120 studs with 50 % chance, 0.25 s reaction), **aimer bot** (turret: 150 ms reaction, 80 % lead
  accuracy, ±1.5° noise, prefers the nearest exposed pigeon). Band sims: 10 seeds per flock size 1 / 3 / 6 / 10.

## 17. Balance table (QA tunes these)
| Value | Number | Why |
|---|---|---|
| Draft / Reveal / Countdown / Crossing / Recap | 10 / 3 / 3 / ≤ 30 / 4 s | ~35 s rounds, 5-7 min matches |
| Sweep alarm | 10 s left | no camping |
| Field nest-to-nest | 476 studs edge to edge | 11.3 s straight, 12-15 s real |
| Flight max / climb / sink | 42 / +30 / -16 | kept from v2 |
| Dash | 0.3 s x 2.5, 3.0 s cooldown, 1 charge | dodge every other shot, not every shot |
| Turret cooldown / shell speed / radius | 2.0 s / 150 / 1.5 (+0.5 tol) | duel 25-33 % at 80-160 studs |
| Pigeon hitbox | r 2.2 | kept |
| Crosshair warning | 10 studs, only when the shot is ready | readable danger |
| Shield pop knock / invuln | 8 studs / 0.5 s | no double-tap from one Splash |
| Rarity | 60 / 28 / 10 / 2, shift per round | Legendary feels special |
| Small-flock shields | 1 pigeon: 2, 2 pigeons: 1 | lone pigeon reaches round 5+ |
| Crumbs | poof 10, pop 2, multi +5, wipe +50; cross 5 x R, first +5, close call +1, splat +3, full +100; finish 10 | brief |

## 18. Saved data (beyond the kit)
`stats = { crossings, fullFlights, turretPoofs, turretWipes, matches, dashes, splats }` (M1 counts; M2 boards,
milestones and dailies read them). Turret-turn counts are server memory.
