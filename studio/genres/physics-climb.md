# Genre checklist: physics climb (one tool, one body, a tall world, real falls)

Basics players expect from physics-climb games (the "climb with one awkward tool" genre and Roblox's tower and
obby climbs). The game-designer copies this file into `design/genre-checklist.md` and marks each item covered (with
where) or N/A (with why). Add new items whenever a playtest finds a missing basic.

## Core conventions
- [ ] One tool and one body; the controls are the same from the first second to the summit
- [ ] Height is the score: a visible summit, a height number and a best-height marker
- [ ] Falls are the punishment: no lives, no deaths, no timers or chasers
- [ ] No (or very rare) checkpoints, and the position persists across sessions and rejoins
- [ ] Distinct sections, each adding one new idea, each with a named signature fall
- [ ] A reward for progress besides height (lore, narration, views, a changing world)
- [ ] An ending worth reaching and a reason to climb again (rebirth / new game plus / speedrun)
- [ ] Skill expression: an expert route far faster than a first clear (tricks such as pogo and fling)
- [ ] A short tutorial that teaches every base move before the real climb

## Feedback and readability
- [ ] Surfaces read at a glance (grip vs slip vs special) by shape and pattern, not colour alone
- [ ] Play surfaces are clearly separated from scenery (nothing climbable-looking that doesn't collide)
- [ ] The camera always shows the next hold and, while hanging or falling, where you'll land; it never rotates
- [ ] Every contact answers with sound and a visual (grip, skid, strain, rip, land)
- [ ] Load or failure is telegraphed before it happens (creak, shake, crumble)
- [ ] Falls feel heavy but brief (a few seconds), with comedy, and a consolation that never mocks
- [ ] Sensitivity settings for every input, and a phone layout that works with two thumbs
- [ ] A progress bar of the whole climb with zone bands

## Difficulty and fail states
- [ ] A measured first-clear target and an expert time, checked by bots
- [ ] Documented fall caps, and every fall lands on a designed catcher
- [ ] No softlocks: every resting place can be left with the standard tool (plus a safety net that never moves you up)
- [ ] Deterministic: no randomness; moving parts run on fixed, visible cycles
- [ ] No blind jumps: every landing is on screen at take-off
- [ ] Rest spots after hard sections; difficulty ramps by section
- [ ] Quitting mid-fall can't undo the fall; the save can't be abused
- [ ] Nothing for sale skips the climb

## Multiplayer in this genre
- [ ] Solo works fully
- [ ] Global leaderboards (height, speed) with plausibility checks against cheating
- [ ] If others share the world: no collisions or griefing between climbers, and others are visible for company
- [ ] Shareable moments (titles, a summit flourish, a generation or completion tag)
