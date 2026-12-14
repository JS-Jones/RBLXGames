# Owner notes on game 004 (binding; they override the general [USER] lessons for this game)

## Current binding rules (the Producer keeps this block current; agents read only this)
- REDESIGN (2026-12-14) replaces the heist loop (keycards, vault, Golden Loaf, SGT. SNOWCONE NPC turret are out):
- Minimum 2 players to start. (2026-12-14)
- 1 player is always the military turret: stationary in the middle of the field, 1 shot per 2 seconds. (2026-12-14)
- Everyone else is a pigeon: fly from the safe zone at one end of the field to the safe zone at the other end. (2026-12-14)
- A round ends when every pigeon is across or shot down; survivors go back to the first safe zone; repeat until round 10 or all pigeons are dead. (2026-12-14)
- After every round each pigeon picks 1 of 3 cards (abilities such as 5 s invisibility, speed boost, poop); cards have rarities and stack. (2026-12-14)
- After every round the turret picks 1 of 3 upgrades that help it shoot birds down faster. (2026-12-14)
- Money: turret = by pigeons shot down; pigeon = by rounds survived. (2026-12-14)
- Name: "Don't Shoot the Pigeons!" (2026-12-14)
- The turret's starting abilities do NOT scale with server size; balance big servers through the card abilities instead. (2026-12-14)
- Every pigeon starts with a nice-feeling DASH ability from spawn. (2026-12-14)
- Tone: cartoony military base, comedy, no gore; pigeons poof into feathers. NO snowy theme required (owner, 2026-12-14): drop snow/holiday dressing. (2026-12-14)
- All gates (A, B, C) waived: the studio makes every call itself; escalate only true owner-only blockers. (2026-12-13)
- Small scope, core loop fun first, readable at a glance. (2026-12-13)
- Good-looking models matter (mesh pipeline from game 003 works; part-built fallback). (2026-12-13)
- Default pigeon has NO mind-control helmet; the helmet becomes a later hat/skin cosmetic. (2026-12-14)
- Pigeon model approved as is (v2, no helmet). (2026-12-14)
- Turret: military sentry design (asset 104936623661598) APPROVED by the owner. (2026-12-14)
- Between MATCHES (not rounds) there is a lobby where players buy new birds, hats, etc. in shops. (2026-12-14)
- Monetization: the owner asked the studio to design AND apply it (= owner go-ahead to create passes/products with scripts/create_products.py). Keep it honest (Kit v2 guardrails). (2026-12-14)
- Add ~20 more cards for the turret and ~20 more for the pigeons. (2026-12-14)
- Production RESTARTED on the v3 redesign (design/redesign-v3.md). Show the owner the pigeon and turret models when done. (2026-12-14)

## Log (verbatim, dated, newest at the bottom; history only)

### 2026-12-12, ideas/queue.md
> Round based games where Mind controlled pidgeon flying through military space, while there is a turret that trys to shoot at all the pidgeons.

### 2026-12-13, gate waiver (relayed by the lead session)
> By yourself make the best decision

What it means: gates A, B and C are waived for game 004.

### 2026-12-13, chat
> Stop production

What it means: production of game 004 is stopped; phase set to paused. Nothing resumes until the owner says so.

### 2026-12-14, chat (redesign)
> Ok let's redesign this a bit:
> 2 players minimum to start game
> 1 person is always the military turret : turrets can shoot one shot per 2 seconds, and is stationary at the middle of the field
> All the other people are pidgeons and their goal is to fly from one safe zone on one end of the field to the other end of the field which is another safe zone.
>
> Once everyone is to the other side or shot down, the round resets: all the surviving pidegeons go back to the initial safe zone and keep going until round 10 or all the pigeon die.
>
> After every round, every pidgeon gets to choose 1 card out of 3 that helps them get across, this can be an ability like invisibility for 5 second or boost in speed, poop ability, etc each has a different rarity and the abilities stack on top of each other
>
> The turret also gets to choose an upgrade out of 3 that helps them shoot down birds faster.
>
> The amount of money that the player gets is based on how many pidegons they shot down or how many rounds they survived.
>
> Expand on this idea

What it means: the heist loop is replaced by a 10-round crossing gauntlet with a roguelite card draft for both sides. Flight, look and tone carry over.

### 2026-12-14, chat
> Turret initial abilities do not need to scale with with server size, but you can adjust the card abilities. Let's go with don't shoot the pigeons
>
> Also for the pigeon please give some nice dashing ability at spawn.
>
> What art styles are you using?

What it means: turret base stays 1 shot / 2 s for any server size; card strength/odds may scale instead. Name = "Don't Shoot the Pigeons!". Dash is a base pigeon ability (the Dash card becomes an upgrade to it).

### 2026-12-14, chat
> Restart production on the project and show me the pigeon and turret once you are done with it

### 2026-12-14, chat
> You can get rid of the mind control hat. Save that for skins or hats later on

### 2026-12-14, chat (models review)
> Pigeon is good, completely redesign the turret though to look like military unit

### 2026-12-14, chat
> You do not need to have a snowy theme

### 2026-12-14, chat
> I like how the turret looks, proceed with the rest if the game

### 2026-12-14, chat
> In between matches (not rounds) please have a lobby where people can buy new birds, shops, hats, etc. also begin thinking of monetization and apply it. Add around 20 more cars for each turret and bird

What it means: a between-match lobby with shops (birds, hats, more); monetization designed and applied (products created); ~20 more cards per side ("cars" = cards).
