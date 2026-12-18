# Roblox games

An AI game studio that ships a complete, original Roblox game every cycle. You start each cycle, approve the concept and pre-production, and playtest the core game; everything else, including publishing, is automatic.
A Producer session leads 9 specialist agents plus an advisor (creative director, game rater, game designer, art director, world builder, gameplay engineer, UI engineer, audio composer, QA). It takes each idea, either a
random roll or one from `ideas/queue.md`, through concept and rating loops, pre-production, production, real-server
tests, review rounds and a full store page, aiming for 10/10.

- **Add your own idea:** `ideas/queue.md` (plus pictures or models in `inspiration/`)
- **Give feedback:** `feedback/NNN.md`, or open a GitHub issue
- **Read what was made:** `reports/`

| # | Game | Genre |
|---|------|-------|
| 002 | [Mega Ball Drop](https://www.roblox.com/games/135138318039747) | Simulator: carry balls up a 10-floor drop machine and pour them through moving gem rings |
| 005 | [Rock Tycoon](https://www.roblox.com/games/89042303107060) | Single-player tycoon: mine finite rocks, smelt them into balls, drop them down your own cliff board to $1 trillion, then Rebirth |

See `CLAUDE.md` and `studio/PIPELINE.md` for how each game is made, and `slots.json` for where they're published.

## Build one locally

```bash
cargo install rojo selene --locked
scripts/check.sh <game-folder>
```

Open `build/<game-folder>.rbxl` in Roblox Studio to play-test.
