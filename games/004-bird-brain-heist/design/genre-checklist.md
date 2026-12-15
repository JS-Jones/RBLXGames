# Genre checklist: survival (asymmetric 1-vs-many), adapted to a 10-round crossing gauntlet (v3)

Copied from `studio/genres/survival.md` (one player threat vs the flock, rounds, a win for each side). § =
`design/gdd.md` section. Game-specific items at the bottom.

## Core conventions
- [x] One iconic threat readable in < 2 s: the turret dome on the centre tower, white shells (§6, §15)
- [x] Objectives that force players out of hiding with visible progress: you must cross to the Goal nest; ROUND x/10 and survivors left on the HUD (§7, §12)
- [x] Both win conditions on the HUD: ROUND 3/10 (pigeons) and "7 LEFT" (turret) (§12)
- [x] Round timer with phases and escalation: Draft/Reveal/Countdown/Crossing/Recap, Sweep alarm, upgrades stack, FINAL ROUND; M2 hazards at R3/5/7 (§7, §8, §10)
- [x] Chase spaces with cover for juking: 3 lanes, cover every 60-100 studs, open kill zone r 40 at the tower (§10)
- [x] Hiding allowed, never permanent: the 30 s timer + PIGEON SWEEP poofs stragglers; the Start nest pushes out 1 s after the gate (§7)
- [ ] Rescue by teammates on a timer: N/A, one hit = out for the match is the owner's rule; the answer is Second Chance (Legendary card) and the shields (§8)
- [x] Eliminated players keep a view or role: M1 spectate a living pigeon; M2 Ghost Pigeons splat the turret (§11, §13)
- [x] Lobby with countdown and a round variant: 30 s lobby with shops and ready-up, NEXT TURRET shown; every round's draft changes the rules (§2, §8)

## Feedback and readability
- [x] Every attack telegraphed long enough for a phone: visible shell at 150 studs/s (0.5-1 s flight at mid range), cooldown known, crosshair warning glow (§6)
- [x] Proximity cue: red edge glow + tick when the ready aim ray is within 10 studs of you (§6)
- [x] Objective markers and counter: Goal nest glows magenta (visible from the Start), crossing timer, survivors left (§10, §12)
- [x] Teammate status: shield bubbles on every pigeon, survivor count, recap "6 crossed, 2 poofed" (§7, §8)
- [x] Getting caught is funny, never gory: POOF into feathers, "coo!", spectate (§6, §11)
- [x] Near misses celebrated: CLOSE CALL +1, SHIELD POP, FIRST ACROSS (§9)
- [x] Threat's vulnerable state visible: 2 s reload ring, Poop Bomb splat blinds 1.5 s (§6, §8)

## Difficulty and fail states
- [x] The threat can win: wipe target 40-50 % per flock size; straight bot poofed ≥ 85 % in 3 rounds (§3)
- [x] Scales with players without touching the turret base: catch-up shields by pigeons alive, card odds and upgrade strength per flock size (§8)
- [x] Spawn protection, no spawn camping: nests are domes shells can't pass; 1 s push-out after the gate (§7, §10)
- [x] AI never stuck or exploited: N/A for an AI (the threat is a player in a fixed dome); pigeons are pushed out of geometry, Y -10 = poof (§11)
- [x] Power-ups rare and modest: Legendary 2 %, every card capped, nothing makes a pigeon immune (§8)

## Multiplayer in this genre
- [x] Solo works: N/A by owner rule (minimum 2); a lone player free-flies (M1) / runs the practice course (M2) and gets INVITE (§11)
- [x] Join and leave mid-match handled, incl. the turret leaving or going AFK (§11)
- [x] AFK players don't stall or farm: Sweep, AFK flag, no minimum, skipped for the seat; AFK turret ends the match (§11)
- [x] Results with winner side, MVP stats, podium: Kit Results + Podium, recap lines (§2, §9)
- [x] Light survivor-vs-survivor interaction that can't grief: FIRST ACROSS race, live board; pigeons don't collide (§9)
- [x] Visible cosmetics in the round: birds, hats, Dash trails, poof effects, turret and shell skins (§14)
- [x] Saved progression and brag stats: Crumbs, Wins, crossings, full flights, turret poofs; M2 boards (§18, §14)
- [x] Fair monetization: Crumbs and cosmetics only; nothing sold touches cards, shields, speed or the seat (§14)

## Additions for this game
- [x] Flight numbers pinned and mobile-first; base DASH with full feel spec (§5)
- [x] The turret is playable on touch: drag-aim, tap-to-shoot, FIRE, ZOOM, +0.75 hit tolerance (§6)
- [x] The turret seat rotates fairly and is announced in the lobby (§6)
- [x] The draft is readable: rarity colours, 1-line effects, stack counts, the Reveal shows counters (§8)
- [x] Server-authoritative shells, abilities, draft picks and pigeon movement budget (§6, §16)
