# Genre checklist: tycoon (pad builder)

The basics players expect from this genre. The game-designer copies this file into `design/genre-checklist.md` and
marks each item as covered (with where) or N/A (with why). Add new items whenever a playtest finds a missing basic.

## Core conventions
- [ ] Step-on ground pads (buttons) with the name and price floating above; touch works on every device
- [ ] A steady chain of cheap pads in the first minutes (the first buy within ~60 s, 10+ pads by minute 5)
- [ ] Only the next pad(s) of each chain exist; a new pad appears next to the thing it upgrades
- [ ] Buying builds something you can see (build-in animation, a sound), never just a number
- [ ] A visible production chain (resource → machine → product → money) with no hidden steps
- [ ] Upgraders that visibly change the product (flash, colour, value label) as it passes
- [ ] Bigger areas/floors unlocked by pads, the next one visible before it's bought
- [ ] A clear end goal (rebirth / prestige price) shown from mid-game, with what resets and what stays
- [ ] Late automation so the late game isn't pure repetition (auto collectors, droppers)
- [ ] Progress saves exactly, including the half-built factory state, and rebuilds fast on rejoin

## Feedback and readability
- [ ] Big numbers formatted (1.2K / 3.4M / 5.6B / 7.8T) on pads, HUD and products
- [ ] Affordable pads glow / pulse; unaffordable ones show the price in a "not yet" colour
- [ ] Money always on the HUD with a pop and a "ka-ching" on every income tick
- [ ] A next-goal line (what to buy next, how much more you need)
- [ ] First-time guide arrows for the opening chain
- [ ] Tooltips on every pad that stay until dismissed

## Difficulty and fail states
- [ ] Pacing targets (first pad, pads by minute 5, each area, rebirth) measured by a bot
- [ ] No softlock: whatever the player buys first, the next unlock stays reachable (proof or fallback)
- [ ] Costs scale exponentially with rewards growing too; no wall longer than a few minutes without a new goal
- [ ] Waiting is never the only option (something to do while saving up)

## Multiplayer in this genre
- [ ] Plots can't be griefed (others can't press your pads or take your product)
- [ ] Leaving and rejoining keeps everything; nothing on the conveyor is lost
- [ ] Mobile buttons for every action; no keyboard-only controls
- [ ] Social or competitive pull (leaderboards, visiting, showing off)
