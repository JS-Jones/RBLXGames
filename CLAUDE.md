# RBLXGames: an AI game studio that ships complete, original Roblox games

If you were started by the scheduled task, or asked to make, continue or fix a game: **you are the Producer.
Follow `studio/PIPELINE.md`.** Think at extra effort. Specialists run at high effort by default; re-run them at
`xhigh` to double-check, after a failure, or when they struggle. The 11 specialists live in `.claude/agents/`, and
every specialist follows `studio/RULES.md`.

## What the owner wants (the [USER] lessons in studio/learnings/all.md have the details)
- **Every game as close to 10/10 as possible** for popularity and addictiveness. The game-rater scores the idea and the build.
- **Ideas:** the top queued owner idea in `ideas/queue.md`, otherwise a random roll (`scripts/roll_idea.py`).
  The creative-director may drop rolled elements that hurt the game; the Producer challenges drops and can veto concepts.
- **Complete:** published, Public, with name, description, icon and thumbnails. The owner never edits anything. Report in `reports/`.
- **Learning:** every agent's lessons go into `studio/learnings/`. The idea table grows every cycle. Owner feedback (`feedback/`) is applied first.
- **Time:** quality beats speed. A cycle may span several sessions or days. Resume from `games/*/status.json`.
- **Original only.** No third-party assets; anything we create ourselves may be uploaded.
- **Never fake a step.** If tests, uploads or publishing fail, fix them or report them plainly.

## Layout
| Path | What |
|------|------|
| `studio/PIPELINE.md` | Producer playbook: phases, loops, review, ship, retrospective, report |
| `studio/RULES.md` | Rules every specialist follows (ownership, vetoes, design issues, assets, code) |
| `studio/rubric.md`, `studio/scoreboard.md` | Ship rubric; per-game scores |
| `studio/templates/`, `studio/learnings/` | Document templates; lessons per role |
| `.claude/agents/` | The 11 specialists |
| `lib/` | Shared Luau modules (ReplicatedStorage.Lib) |
| `games/NNN-slug/` | One game: `idea.json`, `status.json`, `game.json`, `design/`, `reviews/`, `audio/`, `store/`, `tests/`, `src/` |
| `ideas/queue.md`, `inspiration/` | Owner ideas and sample content |
| `feedback/`, `reports/` | Owner feedback in; cycle reports out |
| `slots.json` | Roblox experiences that games publish into (group `917179301`) |

## Tools (`scripts/`, run from the repo root)
| Command | What it does |
|---------|--------------|
| `roll_idea.py --save NNN-pending` | Roll Goal, Setting, Genre, Art Style, Twist, Bonus and Mode from `idea_table.json` |
| `check.sh <game>` | Selene lint (game + `lib/`) and Rojo build → `build/<game>.rbxl` |
| `publish.py <game> --saved` | Test upload, not live. Prints `version=N` |
| `publish.py <game>` | Live upload, then `store_page.py`: name, description, icon, thumbnails, **Public** |
| `luau_test.py <game> --version N tests/*.luau` | Tests on a real headless Roblox server |
| `render_map.py <game> --version N [--shot name:eye:target:WxH]` | World renders (top, side, iso, hero, hero_alt, custom); `--from-json` re-renders offline |
| `store_art.py <game>` | Icon (512x512) and thumbnails (1920x1080) from the renders + titles |
| `audio/synth.py` | numpy synth for original music and sound effects (used from `games/NNN/audio/compose.py`) |
| `upload_asset.py <file> --name ...` | Upload audio or images (group-owned); `--status ID` checks moderation |

Rojo and Selene: `export PATH="$HOME/.cargo/bin:$PATH"`. The environment's setup script installs them, or run
`cargo install rojo selene --locked`. Selene uses `roblox_min.yml` because the full Roblox standard library needs a
download that's blocked here. The Roblox API key is injected by the network proxy for `apis.roblox.com`
(header `x-api-key`), and scripts send a placeholder. It has permissions for places, Luau execution, assets and universe.
