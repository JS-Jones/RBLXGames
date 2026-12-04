# Roblox games

A new original Roblox game every other day, from a random six-part idea roll (Goal, Setting, Genre, Art Style, Twist, Bonus), built and published automatically by a scheduled Claude session.

| # | Game | Genre |
|---|------|-------|

See `CLAUDE.md` for how each game is made, and `slots.json` for where they're published.

## Build one locally

```bash
cargo install rojo selene --locked
scripts/check.sh <game-folder>
```

Open `build/<game-folder>.rbxl` in Roblox Studio to play-test.
