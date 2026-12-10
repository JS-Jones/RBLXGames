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
- [ ] Cosmetics to show progress off (skins, trails, size), visible to OTHER players where the action happens (e.g. on dropped items)
- [ ] AFK training stations, one per stat (treadmill = Speed, bench = Strength), so players can choose what to train while idle
- [ ] Every stat visibly changes the avatar or the world: Speed really raises WalkSpeed and feels fast (dust, speed lines, FOV); Strength shows a bigger load
- [ ] A clear top-level goal ladder: areas/floors BOUGHT with currency (not gated on a stat), in order, kept through prestige, with the next cost always visible
- [ ] Motion never freezes during an action: if the player rides or moves, they keep moving while they use the action (no stationary "pause to act")
- [ ] The traversal is clean: no invisible walls, corner barriers or forced jumps on stairs and paths (walk-test every route)

## Feedback and readability
- [ ] Big numbers are formatted (1.2K / 3.4M / 5.6B) everywhere
- [ ] Currency and main stats are always on the HUD, with level-up pops
- [ ] Every reward has a sound and a number (a "ka-ching" on payout)
- [ ] Upgrade panel shows the effect now → next and the cost; affordable items pulse
- [ ] Luck elements show their odds or cues so players can aim intentionally
- [ ] A progress map (e.g. a right-edge height map): every tier, locks and costs, YOU and other players
- [ ] One clear Quests / Milestones board listing every task and exactly what it gives, with CLAIM
- [ ] Tooltips (hover on PC, tap on mobile) for every ability, event, upgrade and area, that STAY until dismissed; toasts that fade fast aren't enough
- [ ] Skill payoffs are shown, not just felt (e.g. "PERFECT SWEEP", "rings threaded: N" on the result card)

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
