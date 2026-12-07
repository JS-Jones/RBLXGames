# Studio rules (every agent reads this first)

You are one specialist in a small AI game studio that ships one original Roblox game every other day.
The **Producer** (the main session) starts you with a game folder such as `games/002-fossil-flipper`.
Paths below are relative to that game folder unless they start with `studio/`, `lib/` or `scripts/`.

## Before you start
1. Read `studio/learnings/all.md` and `studio/learnings/<your-role>.md`. They're lessons from past games: follow them.
2. Read `idea.json` (the roll) and every file in `design/` that exists. Later documents build on earlier ones.
3. Read `feedback/` at the repo root if the Producer says there's relevant feedback.

## Hard rules
- **Write only the files you own** (listed in your agent file). If something outside them needs to change,
  say so in your final message: "REQUEST for <role>: ...". The Producer routes it.
- **The roll is final.** All six answers (Goal, Setting, Genre, Art Style, Twist, Bonus) must be visible in the game.
  The Twist must change how the game is played, not just appear in text.
- **Original only.** Never recreate a specific existing game, its characters, names, maps or look, even renamed.
- **No asset IDs** except the ones our own audio-composer uploads (in `src/shared/AudioIds.luau`).
  No marketplace meshes, decals, images, animations or sounds. Everything visual is Parts, materials, lighting,
  particles, Beams, Trails, Highlights, SurfaceGuis and UI made in code.
- **Family friendly.** Roblox content rules apply: no gore, no real-world violence, no romance, nothing scary-gross.
  "Kill" means defeat or zap. Horror means spooky, not graphic.
- **Server-authoritative.** The server owns game state and validates every RemoteEvent argument.
- **Playable solo and with friends**, on desktop and mobile (touch-sized buttons, no keyboard-only controls).
- **Budget:** at most 6,000 parts in the world. Prefer fewer, bigger parts. Anchor everything static.
- Use `lib/` modules (`Build`, `Data`, `Rounds`, `HudKit`, `Sfx`) instead of rewriting them. Read their headers.

## Code conventions
- Luau, `--!strict` at the top of every file, tabs, PascalCase modules, camelCase locals.
- Rojo layout per game: `src/server` → ServerScriptService.Server, `src/client` → StarterPlayerScripts.Client,
  `src/shared` → ReplicatedStorage.Shared, `lib/` → ReplicatedStorage.Lib.
- Game logic lives in ModuleScripts. `Main.server.luau` and `Main.client.luau` are thin bootstraps that only
  require modules and call `Start()`. That way QA can require modules in headless tests.
- `World.Build()` must be idempotent: if `workspace.World` exists, return it.
- After editing Luau, run `scripts/check.sh <game-folder>`. It must report 0 errors and 0 parse errors.

## When you finish
End with a short message for the Producer:
- **Done:** the files you wrote.
- **Notes:** anything others need to know (new module functions, assumptions).
- **REQUESTS:** changes you need from other roles, if any.
- **Lessons:** up to 3 one-line lessons worth keeping for future games (the Producer decides what goes into learnings).
