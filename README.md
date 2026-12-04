# Roblox games

A new original Roblox game every other day, built and published automatically by a scheduled Claude session.

| # | Game | Genre |
|---|------|-------|
| 001 | [Prism Drop](games/001-prism-drop) | Round-based survival |

See `CLAUDE.md` for how each game is made, and `slots.json` for where they're published.

## Build one locally

```bash
cargo install rojo selene --locked
scripts/check.sh 001-prism-drop
```

Open `build/001-prism-drop.rbxl` in Roblox Studio to play-test.
