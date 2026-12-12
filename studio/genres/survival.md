# Genre checklist: survival (survive-the-threat / asymmetric chase)

Basics players expect from Roblox's top chase-survival games (NPC-threat games like Piggy, Rainbow Friends and
Doors; player-killer games like Survive the Killer, Flee the Facility, Forsaken). The game-designer copies this file
into `design/genre-checklist.md` and marks each item covered (with where) or N/A (with why).

## Core conventions
- [ ] One clear, iconic threat that reads as a silhouette in under 2 s (thumbnail and phone)
- [ ] Objectives that force survivors out of hiding (generators, computers, keys) with visible progress
- [ ] A survivor team WIN condition and a threat win condition, both shown on the HUD
- [ ] A round timer with clear phases and escalation (faster threat, new attacks, a final phase)
- [ ] Chase spaces with loops and obstacles for juking; chokepoints only the survivors can use
- [ ] Hiding is allowed but never permanent (anti-camp: the threat checks or flushes hiding spots)
- [ ] Captured players can be rescued by teammates within a visible timer (freezer pods, cages)
- [ ] Eliminated players keep a role or a good spectate view until the round ends
- [ ] Lobby between rounds with a countdown and a round variant (map, modifier or vote)

## Feedback and readability
- [ ] Every threat attack is telegraphed (pose + sound + floor marker) long enough to react on a phone
- [ ] A proximity cue: chase music or a heartbeat that rises as the threat nears
- [ ] Objective markers / arrows and a remaining-objectives counter on the HUD
- [ ] Teammate status visible (free, caught + timer, out) so rescuers know who needs help
- [ ] Getting caught is clear and funny/spooky (never gory), with the time left before elimination
- [ ] Near-misses and clutch saves are celebrated (pop-up, sound, score)
- [ ] The threat's vulnerable or tired state is visible (punish window)

## Difficulty and fail states
- [ ] The threat can actually win: a measured target for captures and survivor wins
- [ ] Difficulty scales with player count (solo is beatable, full servers are not trivial)
- [ ] Spawn and rescue protection; no spawn camping
- [ ] The AI never gets stuck or exploited on geometry (unstick rule, no safe ledges)
- [ ] Power-ups or items are rare and modest; nothing makes a player immune

## Multiplayer in this genre
- [ ] Solo works (NPC threat or bots)
- [ ] Joining mid-round and leaving mid-round are handled (incl. leaving while caught)
- [ ] AFK players don't stall the round or farm rewards
- [ ] Results screen with who survived, MVP stats and a podium
- [ ] Light survivor-vs-survivor interaction (bump, race) that can't become griefing
- [ ] Visible cosmetics and status (skins, trails, titles, win record) in the round
- [ ] Saved progression: currency, unlocks, a win/streak stat to brag about
- [ ] Monetization stays fair: revives/extra lives are capped, nothing buys the team win
