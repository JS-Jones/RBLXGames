# Cards and upgrades: Don't Shoot the Pigeons! (rev 4; rules in gdd.md §8; text in Content.Cards / Content.Upgrades)

**Build tags:** **M1** = built in the core · **B2** = the next build (simple: numbers, flags, reused FX) · **Later** =
needs new objects or AI (drones, planes, disguises); ship after B2 proves stable.
**Global rules:** every card stacks up to its cap; maxed cards leave the pool. Abilities: at most **3 distinct
ability cards** per pigeon and **3** for the turret (button slots); a 4th ability card is not offered once you hold 3.
"1/round" uses refill at each Countdown; "1/match" never refill. Catch-up bonus shields (gdd §8, by pigeons alive at each Draft) are separate from Feather
Shield stacks and don't count toward its cap. Every effect is visible to the other side
(icons on the Reveal, a visual on the bird or shot). Numbers below go 1:1 into `Config.Cards`.

## Pigeon cards (29)
| Id | Card | Rarity | Effect | Stack (cap) | Counter | Build |
|---|---|---|---|---|---|---|
| SpeedFeathers | Speed Feathers | C | +12 % flight speed (Dash scales) | +12 % (+60 %) | Faster Shot | M1 |
| FeatherShield | Feather Shield | C | survive 1 hit per round (bubble ring) | +1 (3) | Shield Breaker, Double Shot | M1 |
| PoopBomb | Poop Bomb | C | ability: homing poop splats the turret view 1.5 s; range 120, needs sight; 1/round | +1 use (3) | Tracer Rounds (it can re-aim fast) | M1 |
| BiggerFlap | Bigger Flap | C | +15 % climb | +15 % (+60 %) | Flak Burst | B2 |
| LuckyFeather | Lucky Feather | C | 10 % of hits bounce off ("LUCKY!") | +10 % (30 %) | Barrage, Double Shot (volume) | B2 |
| HeadStart | Head Start | C | first 2 s after the gate: +40 % speed | +1 s (4 s) | Opening Salvo | B2 |
| GlideMaster | Glide Master | C | glide sink -16 → -11 studs/s | -2.5 (-6) | Flak Burst | B2 |
| Adrenaline | Adrenaline | C | each CLOSE CALL refunds 1 s of Dash cooldown | +0.5 s (2 s) | Mega Shell (no close calls) | B2 |
| Hover | Hover | C | no stick input = hold still in the air (drift 0) | - (1) | Sticky Paint | B2 |
| ShowOff | Show Off | C | ability: a dance pose 1 s; not hit in the next 2 s = +3 Crumbs ("SHOW OFF!"); 1/round | +2 Crumbs (3) | any good aim | B2 |
| DashPlus | Dash+ | R | +1 Dash charge; after 3, -0.5 s cooldown | (3 charges, 1.5 s) | EMP Pulse | M1 |
| SmallerBird | Smaller Bird | R | -20 % hitbox and model | x0.8 (50 %) | Bigger Shells, Splash | M1 |
| DecoyPigeon | Decoy Pigeon | R | ability: a fake you flies straight on 4 s; shot = "DECOY!" confetti; 1/round | +1 (3) | Radar Ping (decoys don't blip) | Later |
| Boing | Boing! | R | a shield pop flings you 25 studs toward the Goal ("BOING!") | +10 studs (45) | Piercing | B2 |
| NestEgg | Nest Egg | R | FIRST ACROSS this round = +1 shield next round | +1 (2) | Bounty | B2 |
| QuietWings | Quiet Wings | R | while gliding (not flapping) you're 50 % see-through to the turret | 65 % (2 stacks) | Radar Ping, Sticky Paint | B2 |
| Bodyguard | Bodyguard | R | your shield can take a hit for a pigeon within 10 studs ("TOOK ONE FOR THE FLOCK!") | +5 studs (20) | Splash | B2 |
| FeatherBomb | Feather Bomb | R | when you poof, a feather cloud r 12 hides that spot for 3 s (the flock's cover) | r +4 (20) | Radar Ping | Later |
| Invisibility | Invisibility | E | ability: invisible 5 s (shimmer puff every 1 s); 1/round | +2 s (9) | Radar Ping | M1 |
| FlockUp | Flock Up | E | pigeons within 20 studs of you +10 % speed | +10 studs (40) | Splash, Scatter Shot | B2 |
| SmokeCloud | Smoke Cloud | E | ability: cloud r 14, 5 s, turret can't see in (shots pass); 1/round | r +4 (22) | Radar Ping, Homing | Later |
| CrateDisguise | Crate Disguise | E | ability: hold still (< 5 studs/s) to become a crate up to 5 s; move = pop out; 1/round | +2 s (9) | Radar Ping, Spotter Drone | Later |
| Blink | Blink | E | ability: teleport 25 studs in the steer direction (feather puff both ends); 1/round | +1 use (3) | Homing, Splash | B2 |
| MirrorFeathers | Mirror Feathers | E | the first hit each match bounces back and splats the turret view 2 s ("RETURN TO SENDER!"), no damage to you | +1 (2) | pop it with a cheap shot first | B2 |
| BulletTime | Bullet Time | E | ability: shots within 30 studs of you move at 40 % for 2 s; 1/round | +1 s (4) | Mortar, Air Strike (not shots) | Later |
| SecondChance | Second Chance | L | once per match a poofing hit respawns you in the Start nest (2 s bubble) | +1 (2) | Lockdown | M1 |
| MindSwap | Mind Swap | L | ability 1/match: turret aim wobbles ±6° for 3 s | +1.5 s (6) | wait it out (shown on the turret HUD) | B2 |
| DiscoPigeon | Disco Pigeon | L | ability 1/match: every turret shot for 4 s turns into harmless confetti ("PARTY TIME!") | +2 s (8) | hold fire 4 s | B2 |
| FlockShield | Flock Shield | L | ability 1/match: every living pigeon gets +1 shield this round | +1 use (2) | Shield Breaker, Piercing | B2 |

## Turret upgrades (30)
| Id | Upgrade | Rarity | Effect | Stack (cap) | Counter | Build |
|---|---|---|---|---|---|---|
| FasterReload | Faster Reload | C | -0.2 s reload | 5 stacks (1.0 s; rev 5, was 0.8) | cover | M1 |
| BiggerShells | Bigger Shells | C | +0.3 shot radius (1.3 → 1.6) | +0.3 (2.5; rev 5) | Smaller Bird, Blink | M1 |
| FasterShot | Faster Shot | C | +25 studs/s shot speed (140 → 165) | +25 (240; rev 5) | cover, Bullet Time | M1 |
| Scope | Scope | C | zoom FOV 40 → 32, aim slowdown on zoom | -8 (24) | Quiet Wings | B2 |
| ShieldBreaker | Shield Breaker | C | a shield pop also slows that pigeon 30 % for 1.5 s | +0.5 s (3 s) | Boing!, Bodyguard | B2 |
| OpeningSalvo | Opening Salvo | C | at the gate drop your reload is ready, the next 2 reloads are 50 % faster | +1 shot (4) | Head Start, wait in cover | B2 |
| TracerRounds | Tracer Rounds | C | every shot leaves a 2 s path line (see your misses) | - (1) | Hover, juke | B2 |
| Bounty | Bounty | C | the pigeon with the most crossings wears a gold star; poofing it = +10 Crumbs | +5 (20) | Nest Egg, a shield | B2 |
| SplashShot | Splash Shot | R | impact burst r 4 (rev 5) | +1.5 (8.5) | spread out | M1 |
| RadarPing | Radar Ping | R | every 6 s hidden pigeons (invisible, smoked, see-through, disguised) get a red outline 1.5 s | -1.5 s (3 s) | time abilities after the PING | M1 |
| Piercing | Piercing Shot | R | a shot continues through its first pigeon | +1 pigeon (3) | don't line up | B2 |
| Ricochet | Ricochet | R | a shot bounces once off cover (mirror angle, -20 % speed) | +1 bounce (2) | keep moving behind cover | B2 |
| StickyPaint | Sticky Paint | R | any pigeon within 8 studs of an impact is painted orange 4 s (visible through cover) | +2 s (8) | Smoke Cloud, Blink away | B2 |
| CamoBarrel | Camo Barrel | R | the pigeons' crosshair warning radius -3 studs | (4 studs) | Lucky Feather, dodge on timing | B2 |
| WindCannon | Wind Cannon | R | shots push pigeons they pass within 6 studs 15 studs sideways (no hit) | +5 studs push (25) | Hover, Dash back | B2 |
| SpotterDrone | Spotter Drone | R | a drone circles the field at Y 60; pigeons within 25 studs of it glow 2 s | +10 studs (45) | fly low | Later |
| DoubleShot | Double Shot | E | 2 shots in a V (8° apart; rev 5) | +1 shot (4) | dodge wide | M1 |
| Homing | Homing | E | shots curve 25°/s toward the nearest pigeon in a 30° cone | +10°/s (55) | Dash late, Blink | B2 |
| NetShot | Net Shot | E | every 3rd shot is a net (r 4): netted pigeon drops at -10 studs/s for 1.5 s | +0.5 s (2.5) | Dash+ (dash out) | B2 |
| FlakBurst | Flak Burst | E | shots burst r 8 after 1.2 s of flight (catches far and high birds) | r +2 (12) | fly close/low | B2 |
| Mortar | Mortar | E | ability 1/round: lob a big arc at the aim point; red ground marker 2 s, then r 12 splash | +1 use (3) | move off the marker | Later |
| HotStreak | Hot Streak | E | a hit within 4 s of your last hit cuts the next reload by 0.5 s | +0.25 s (1.0) | shields (pops don't count) | B2 |
| ScatterShot | Scatter Shot | E | after 60 studs a shot splits into 5 small shots (r 0.8, 8° fan) | +2 pellets (9) | get close, or far apart | Later |
| EmpPulse | EMP Pulse | E | ability 1/round: pigeons within 60 studs of the tower lose Dash for 3 s (blue crackle) | +20 studs (100) | stay wide | B2 |
| Barrage | Barrage | L | ability 1/round: 3 s rapid fire at 0.25 s | +1 s (5) | cover for 3 s | M1 |
| JammerField | Jammer Field | L | pigeons within 40 studs of the tower fly 30 % slower (red ring) | +10 studs (60) | wide lanes | B2 |
| MegaShell | Mega Shell | L | ability 1/round: the next shot is r 6 and slow (100 studs/s) ("MEGA SHELL!") | +1 use (2) | it's slow: dodge | B2 |
| Lockdown | Lockdown | L | ability 1/match: the Goal nest gate shuts 4 s (red bars, countdown) | +2 s (8) | hang back, Second Chance | B2 |
| SentryDrone | Sentry Drone | L | a mini sentry on the tallest hangar fires every 5 s at the nearest pigeon (±3° noise) | -1 s (3 s) | its shots are slow and red-marked | Later |
| AirStrike | Air Strike | L | ability 1/match: a cartoon plane paints a lane: red line marker 2 s, then a row of r 8 splats | +1 use (2) | leave the lane | Later |

## Readability and funny moments (for UI and audio)
- Every card has an icon, rarity border and a one-line Desc (Content). The Reveal lists the turret's new pick with a
  Counter tip; the turret's Reveal lists the flock's picks grouped by card.
- Funny beats with a callout and a sound: LUCKY!, BOING!, RETURN TO SENDER!, PARTY TIME! (confetti shots, party
  horn), SHOW OFF! (dance + crowd "ooh"), TOOK ONE FOR THE FLOCK!, MEGA SHELL! (huge slow ball), DECOY! (confetti).
- Pigeon count check: 10 C / 8 R / 7 E / 4 L. Turret: 8 C / 8 R / 8 E / 6 L.
