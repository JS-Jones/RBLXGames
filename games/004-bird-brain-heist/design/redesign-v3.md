# Redesign v3: "Don't Shoot the Pigeons!" (owner, 2026-12-14). Binding; supersedes the heist loop in pitch.md v2.

Owner's words are in owner-notes.md (binding block). This is the Producer's expansion the owner read and then adjusted.
The keycards, vault, Golden Loaf and NPC SGT. SNOWCONE are OUT. Flight, look, tone, models and Kit setup carry over.

## Match (1 turret vs the flock, up to 10 rounds)
- Lobby: needs >= 2 players. Turret seat rotates per match (fewest turns as turret first); lobby shows "NEXT TURRET: <name>".
  Below 2 players: "Waiting for 1 more player..." and the lone player free-flies a practice course (training dummy turret).
- Each round: Draft 10 s (pigeons pick 1 of 3 cards, turret picks 1 of 3 upgrades, at the same time) -> Reveal 3 s
  ("TURRET GOT: PIERCING SHOT" shown to all pigeons) -> Countdown 3 s (siren, safe-zone gate drops) -> Crossing max 30 s
  (Start nest -> Goal nest) -> Recap 4 s ("6 crossed, 2 poofed"), survivors teleport back to Start.
- Match ends after round 10 or when every pigeon is down. Pigeons win if anyone survives round 10; turret wins on a wipe.
  Target ~5-7 min per match; turret wipes the flock in ~40-50 % of matches.

## Rules
- Crossing timer 30 s; "PIGEON SWEEP" alarm at 10 s left; any pigeon not in the Goal at 0 is poofed (no camping).
- Safe zones = glowing magenta domes the turret can't hit. 1 s push-out after the gate drops.
- Turret: stationary in the middle of the field. Base = 1 shot every 2 s, a visible snowball projectile ~150 studs/s
  (not hitscan; dodgeable). Cooldown ring around the crosshair. Mouse aim / tap-to-aim on phone. Base kit NEVER
  scales with server size (owner rule).
- One hit = poof into feathers, out for the match (shields from cards absorb hits).
- Field gains one hazard per round (searchlight sweep, wind gusts, moved cover) so late rounds differ.

## Base pigeon kit (owner: "nice dashing ability at spawn")
- Flight: hold to climb, release to glide (existing Flight numbers).
- DASH from spawn: 0.3 s burst at 2.5x speed in the steer direction; feather-streak trail, whoosh, wing tuck, small
  camera kick, speed-line flash; 3 s cooldown ring on the button. Input: DASH button (mobile), Shift or double-tap
  direction (PC), shoulder button (gamepad).

## Ghost Pigeons (eliminated players)
- Fly freely, can't be shot, can't enter safe zones. Every 8 s can splat the turret's window (smears part of the view
  for 1 s). +2 Crumbs per splat.

## Pigeon cards (1 of 3 per round, stack). Rarity Common 60 / Rare 28 / Epic 10 / Legendary 2; odds rise a little each round survived.
| Card | Rarity | Effect | Stack |
|---|---|---|---|
| Speed Feathers | Common | +12 % flight speed | +12 % each |
| Bigger Flap | Common | faster climb | +15 % each |
| Feather Shield | Common | survive 1 hit per round | +1 hit each |
| Poop Bomb | Common | splat turret window, blinds 1.5 s; 1 use/round | +1 use each |
| Decoy Pigeon | Rare | fake pigeon flies straight on | +1 decoy |
| Dash+ | Rare | upgrades the base Dash: +1 charge or -0.5 s cooldown | each pick |
| Smaller Bird | Rare | -20 % hitbox | to 50 % max |
| Invisibility | Epic | invisible 5 s, once per round | +2 s each |
| Flock Up | Epic | nearby allies +10 % speed | radius grows |
| Smoke Cloud | Epic | cloud the turret can't see through | bigger |
| Second Chance | Legendary | once per match respawn at Start when hit | +1 |
| Mind Swap | Legendary | once per match the turret's aim drifts 3 s | longer |
Mobile: up to 3 active-ability buttons next to FLAP/DASH; passives as small icons.

## Turret upgrades (1 of 3 per round, stack; same rarities)
| Upgrade | Rarity | Effect |
|---|---|---|
| Faster Reload | Common | -0.2 s cooldown (min 0.8 s) |
| Bigger Snowball | Common | +25 % hitbox |
| Faster Shot | Common | +20 % projectile speed |
| Splash | Rare | 5-stud hit area |
| Piercing | Rare | passes through 1 pigeon |
| Radar Ping | Rare | every 6 s reveals invisible/smoked pigeons |
| Double Shot | Epic | 2 snowballs in a V |
| Homing | Epic | slight curve toward the nearest pigeon |
| Net Shot | Epic | every 3rd shot nets a pigeon 1.5 s |
| Freeze Field | Legendary | pigeons within 15 studs of the turret fly 30 % slower |
| Snow Storm | Legendary | once per round, 3 s rapid fire |
Counters matter (Radar vs Invisibility, Smoke vs Homing, Shield vs Piercing): that's why the Reveal step exists.

## Server-size balance (owner: turret base never scales; adjust the cards)
| Pigeons | Pigeon card odds | Turret upgrade strength |
|---|---|---|
| 1-4 | normal | normal |
| 5-9 | Epic/Legendary x0.75 | +25 % (e.g. Splash 6 studs, wider Double Shot) |
| 10+ | Epic/Legendary x0.5 | +50 %, and the turret is offered 4 upgrades instead of 3 |
Starting numbers; tune toward the 40-50 % wipe target.

## Money (Crumbs)
- Turret: 10 per pigeon poofed, +5 per multi-hit shot, +50 for wiping the flock.
- Pigeon: 5 x round number per round survived (round 10 = 50), +100 for surviving all 10.
- Ghost: 2 per window splat. Everyone: +10 for finishing a match.
- Crumbs buy cosmetics only in the lobby shop (pigeon skins, helmets, feather trails, poof effects, turret snowball
  skins). Robux stays honest (Kit v2 framework; products only with the owner's go-ahead).

## Look changes
- Start nest and Goal nest (glowing magenta domes) at each end; the vault is gone. Between them: cover to fly around
  (hangars, water tower, radar dish, crates, snowy pines). The turret dome on a tower at the centre.
- The snowman face (carrot nose, beret) becomes the turret's DEFAULT skin; other turret skins in the shop.
- New UI: the card-draft screen with rarity colours; the reveal banner; ability buttons.
- The Golden Loaf may return only as a cosmetic.

## Scope
- M1 (core, first playable): lobby + 2-player start + turret rotation, flight + base Dash, crossing round with the 2 s
  snowball, poof/elimination, 10-round match, the card draft with ~6 pigeon cards and ~6 turret upgrades, Crumbs payout, results.
- M2: the full card lists, ghost pigeons, per-round hazards, practice course, server-size scaling, shop, boards, Robux.
