# Genre checklist: survival (asymmetric 1-vs-many), adapted to a flying heist

Copied from `studio/genres/survival.md` (closest fit: one threat vs the team, objectives, a round timer). No
flying-heist genre file exists; the extra items at the bottom are game-specific. § = `design/gdd.md` section.

## Core conventions
- [x] One iconic threat readable in < 2 s: the turret dome / SGT. SNOWCONE on its central tower, red laser (§9, §14)
- [x] Objectives that force players out of hiding with visible progress: keycards → vault meter %, gold cards in the turret's view (§7, §13)
- [x] Both win conditions on the HUD: two-sided vault meter + clock; loaf distance-to-home arrow (§11, §13)
- [x] Round timer with escalation: 150 s, SNOWCONE tiers CADET → SERGEANT → ANGRY, malfunction, loaf finale (§4, §8, §9)
- [x] Chase spaces with cover for juking: hangars, water tower, snow walls, fuel tanks break line of sight (§9)
- [x] Hiding allowed, never permanent: hiding scores nothing; cards and the loaf only score in the open; loaf returns after 15 s untouched (§7, §8)
- [x] Rescue by teammates on a visible timer: dropped cards glow 8 s with a ring timer, the loaf 15 s ("SAVED!" +5) (§7, §8)
- [x] Eliminated players keep a view: poofed pigeons watch from the silo cam, back in 3-8 s (§6)
- [x] Lobby with countdown and a round variant: 15 s lobby; turret pick shown; M2 weapon roulette (§9, §15)

## Feedback and readability
- [x] Every attack telegraphed long enough for a phone: 0.3 s sweep + 0.5 s solid laser lock with a rising beep (§9)
- [x] Proximity cue: the laser beam on you + lock beep; gold carriers glow so they know they're priority (§7, §9)
- [x] Objective markers and counter: vault arrow while carrying, card pads glow, meter % (§13)
- [x] Teammate status: carriers show cards/glow, dropped cards blink, loaf beacon (§7, §8)
- [x] Getting caught is funny, never gory: POOF into feathers, a cartoon "coo!", wave countdown (§5, §6)
- [x] Near misses celebrated: "DODGED!" +5 on a broken lock or empty burst; "SAVED!" on a rescue (§9, §11)
- [x] Threat's vulnerable state visible: splat blot, white JAMMED dome, OVERHEAT on the heat bar (§9, §10)

## Difficulty and fail states
- [x] The threat can win: turret wins on the clock; target pigeon win 40-60 % (§3)
- [x] Scales with players: vault need, gold cards, fire rate, jam threshold, SNOWCONE rest; lone pigeon rule (§7, §9, §10, §12)
- [x] Spawn protection, no spawn camping: 2.5 s launch bubble; the silo is out of reach until the arc ends (§6)
- [x] AI never stuck or exploited: SNOWCONE is a fixed dome (no pathing); requires LOS; can't repeat a target (§9)
- [x] Power-ups rare and modest: Rocket Pigeon 1 at a time, every 35 s, 4 s (M2, §15); no immunity
## Multiplayer in this genre
- [x] Solo works: pigeon vs SGT. SNOWCONE, need 5 (§12)
- [x] Join and leave mid-round handled, incl. leaving while carrying and the turret leaving (§12)
- [x] AFK players don't stall or farm: AFK pigeon 45 s → out, no minimum; AFK turret 20 s → SNOWCONE (§12)
- [x] Results with winner side, MVP stats, podium: kit Results + Podium; turret poofs vs heist time (§2, §11)
- [x] Light survivor-vs-survivor interaction that can't grief: M1 = race for cards/rescues and the round board; M2 bump-steal with 2 s immunity, no loaf bumps (§15)
- [x] Visible cosmetics in the round: M2 feather skins, helmets, trails, ammo skins, loaf hats (§15)
- [x] Saved progression and brag stats: crumbs, cards/splats/poofs/loaves stats, M2 boards (§2, §18)
- [x] Fair monetization: passes are crumb multipliers and cosmetics; nothing buys feathers, speed or the seat (§15)

## Additions for a flying heist (game-specific)
- [x] Flight numbers pinned and mobile-first: hold Jump climb, release glide, stick steers, auto camera (§5)
- [x] The turret role is playable on touch: aim assist, lead dot, hold FIRE button (§9)
- [x] The threat role rotates fairly and is announced before the round (§9)
- [x] A climax every round: ALARM MALFUNCTION opens the vault at 100 s (§8)
- [x] Server-authoritative pellets and pigeon speed checks (§9, §16)
