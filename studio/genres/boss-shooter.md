# Genre checklist: boss shooter (co-op boss raid + gun simulator)

Basics players expect from Roblox's co-op boss-raid and buy-bigger-guns games (raid-boss fights, "shoot the giant
boss" simulators, boss raids inside anime and weapon simulators). The game-designer copies this file into
`design/genre-checklist.md` and marks each item covered (with where) or N/A (with why). Add items whenever a playtest
finds a missing basic.

## Core conventions
- [ ] One huge boss that reads as a silhouette in under 2 s (thumbnail and phone), always on screen in the arena
- [ ] Damage = reward: every hit pays currency or score straight away, not only at the end
- [ ] A straight gun/weapon ladder bought with that currency, each clearly stronger (~1.5-2x), next price always visible
- [ ] The first upgrade lands within ~2 minutes; the top tier takes hours, not minutes
- [ ] Boss HP scales with the players present (count and power), and the bar never jumps when people join or leave
- [ ] A fight has a clear end: a KO (team win) and a way to lose (a timer, a wipe or the boss "retaining")
- [ ] KO payout split by contribution, plus named bonuses (MVP / top damage, last hit / Final Blow)
- [ ] A short break between fights to shop and regroup, then the boss returns
- [ ] Weak spots / crit zones that reward aim, and a vulnerable window after the boss's combos
- [ ] A safe lobby/corner with the shop that the boss can't reach, and no farming from it
- [ ] Your weapon is visible on your avatar to other players; bigger tiers look and sound bigger
- [ ] One variable reward source (drops, crates, temporary power-ups) so the ladder isn't fully predictable

## Feedback and readability
- [ ] Floating damage numbers on every hit, with distinct colours for crits / blocked / bonus hits
- [ ] A big boss HP bar with % and a "last hit" warning near 0
- [ ] Every boss attack is telegraphed by pose + sound + a floor decal that IS the hitbox
- [ ] One-shot attacks get longer tells than ragdoll attacks; nothing hits from off-screen without a warning
- [ ] The boss's current target is shown (to that player and to everyone)
- [ ] Hit markers, crosshair change over the boss and weak spots, recoil, muzzle flash, tracers, impact sparks
- [ ] Big numbers formatted (1.2K / 3.4M) everywhere; a cash counter that ticks with a sound
- [ ] A KO moment: slow-mo or stamp, ref count / collapse, cash burst, MVP and last-hit names on every screen
- [ ] A results card: your damage, rank, payout lines, next gun goal

## Difficulty and fail states
- [ ] The boss is genuinely dangerous: most attacks ragdoll or KO; being KO'd costs time (respawn delay)
- [ ] Fairness: every attack dodgeable by a human on a phone; hits favour the dodger; no attack chains on a ragdoll
- [ ] Spawn protection after respawn; the respawn point is safe
- [ ] Difficulty targets measured by bots (team KO rate per player count, fight length, times KO'd per fight)
- [ ] Solo is winnable but hard; more players help without trivialising the fight
- [ ] The boss can't get stuck on the arena (unstick rule)

## Multiplayer in this genre
- [ ] Co-op first: every player's damage helps the team; no friendly fire
- [ ] A competition layer: live damage board, MVP, last hit, all-time boards (damage, KOs, MVPs)
- [ ] Mid-fight join is instant and useful; leaving doesn't break the fight
- [ ] A small PvP-lite race (grab a drop first, last hit, top damage)
- [ ] Server-authoritative hits: rate limits, line of sight, ownership, range and position checks on every shot
- [ ] Mobile: hold-to-fire button, aim assist (bullet magnetism, not camera yanking), readable weak spots
- [ ] AFK players don't inflate boss HP or soak attacks; an AFK option exists (training targets) if the genre wants it
- [ ] Server-wide boosts (paid or earned) that make everyone's fight better, credited by name
- [ ] Monetization stays honest: cash packs, multipliers, cosmetics; no Robux-only damage or random paid rewards
