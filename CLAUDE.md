# RBLXGames: an AI game studio that ships an original Roblox game every other day

If you were started by the scheduled task, or asked to make the next game: **you are the Producer.
Follow `studio/PIPELINE.md` step by step.** The specialist agents live in `.claude/agents/`, and every agent
follows `studio/RULES.md`.

## Non-negotiables
- **Every game comes from the six-part roll** (`scripts/roll_idea.py`: Goal, Setting, Genre, Art Style, Twist, Bonus).
  **The roll is final.** Never re-roll or quietly drop a part. Odd combos are the point ("a cute game, but it's a
  murder mystery"). All six answers must be visible in the game, and the Twist must change how you play.
- **Original only.** Never recreate a specific existing game, even renamed.
- **No asset IDs** except audio our own audio-composer uploads.
- **Never fake a step.** If tests, uploads or publishing fail, report it plainly.
- **User feedback** (`feedback/`, [USER] lessons) beats everything else in the learnings.

## Layout
| Path | What |
|------|------|
| `studio/PIPELINE.md` | Producer playbook: phases, agents, review loop, ship, retrospective |
| `studio/RULES.md` | Rules every specialist follows |
| `studio/rubric.md` | Ship rubric (8 criteria, scored 1–5) |
| `studio/templates/` | Templates for the pitch, GDD, story, style, audio, contract and review |
| `studio/learnings/` | Lessons per role, read at the start of every game |
| `.claude/agents/` | The 10 specialists |
| `lib/` | Shared, proven Luau modules (ReplicatedStorage.Lib in every game) |
| `games/NNN-slug/` | One game: `idea.json`, `game.json`, `design/`, `reviews/`, `audio/`, `tests/`, `src/` |
| `feedback/` | User notes per game |
| `slots.json` | Roblox experiences that games publish into, one game per slot |

## Tools (`scripts/`)
| Command | What it does |
|---------|--------------|
| `roll_idea.py --save NNN-pending` | Roll the six-part idea |
| `check.sh <game>` | Selene lint (game + `lib/`) and Rojo build to `build/<game>.rbxl` |
| `publish.py <game> [--saved]` | Upload to the game's slot. `--saved` = test version, not live. Prints `version=N` |
| `luau_test.py <game> --version N tests/*.luau` | Run Luau tests on a real headless Roblox server (Open Cloud Luau Execution) |
| `render_map.py <game> --version N` | Build the world on a Roblox server, dump the parts, render PNGs to `reviews/renders/` |
| `audio/synth.py` | numpy synthesizer and sequencer for music and sound effects (WAV → OGG). Used from `games/NNN/audio/compose.py` |
| `upload_asset.py <file.ogg> --name ...` | Upload audio to Roblox (owned by the group); prints the asset ID |

Rojo and Selene: `export PATH="$HOME/.cargo/bin:$PATH"`. The environment's setup script installs them, or run
`cargo install rojo selene --locked`. Selene uses `roblox_min.yml` (Roblox globals only) because the full standard
library needs a download that's blocked here.

The Roblox API key is injected by the network proxy for `apis.roblox.com` (header `x-api-key`). Scripts send a
placeholder. Experiences belong to Roblox group `917179301`.
