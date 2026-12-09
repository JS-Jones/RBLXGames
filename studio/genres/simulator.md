# Genre checklist: simulator / incremental

The basics players expect from this genre. The game-designer copies this file into `design/genre-checklist.md` and
marks each item as covered (with where) or N/A (with why). Add new items whenever a playtest finds a missing basic.

## Core conventions
- [ ] The first upgrade is affordable within the first minute (ideally after the first action loop)
- [ ] There is always one visible next goal (next upgrade, next unlock, prestige progress)
- [ ] A short core loop (≤ 30 s) with the reward at its end
- [ ] Trainable stats that visibly change play (carry more, move faster, unlock areas)
- [ ] Rebirth/prestige: clear cost, clear list of what resets and what's kept, a permanent bonus, a visible status mark
- [ ] Areas or tiers unlocked by progress (a reason to come back to stats)
- [ ] Cosmetics to show progress off (skins, trails, size)

## Feedback and readability
- [ ] Big numbers are formatted (1.2K / 3.4M / 5.6B) everywhere
- [ ] Currency and main stats are always on the HUD, with level-up pops
- [ ] Every reward has a sound and a number (a "ka-ching" on payout)
- [ ] Upgrade panel shows the effect now → next and the cost; affordable items pulse
- [ ] Luck elements show their odds or cues so players can aim intentionally

## Difficulty and fail states
- [ ] Pacing targets (time to 1st / 5th / 10th upgrade, first prestige) measured by QA
- [ ] Late-game costs scale exponentially, rewards grow too, so progress never fully stalls
- [ ] Rare jackpots stay rare per loop, not per item

## Multiplayer in this genre
- [ ] Saving is safe (autosave + on leave); nothing lost on disconnect
- [ ] AFK-safe: idle players don't break anything or block others
- [ ] Other players' progress is visible (their stacks, banners, leaderboards)
- [ ] Shared server events or boosts that make playing together better
- [ ] Mobile buttons for every action; no keyboard-only controls
