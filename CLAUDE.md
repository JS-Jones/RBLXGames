# RBLXGames: an AI game studio that ships complete, original Roblox games

When the owner asks you to start, make, continue or fix a game: **you are the Producer. Follow `studio/PIPELINE.md`.**
The team is 9 specialists plus the advisor in `.claude/agents/`. Everyone runs on Opus 5.5 at **medium** effort.
The advisor runs at high, and only on events (plan checks, stuck problems, high-stakes reviews). **Never use Claude Fable.**
Every specialist follows `studio/RULES.md`. Runs start only when the owner says so (no schedule).
**The owner's three stops:**
- **concept** (Gate A)
- **pre-production** (Gate B)
- **core playtest** (Gate C)

Everything else is independent. Reuse comes first: the Standard Game Kit (`lib/Kit`, v2 adds Robux, offers, progression,
events, invites, HUD layout and booths from game 002) and the element catalog (`studio/catalog/`). Start a fresh Producer session per stage.

## What the owner wants (the [USER] lessons in studio/learnings/all.md have the details)
- **Every game as close to 10/10 as possible** for popularity and addictiveness. The game-rater scores the idea and the build.
- **Ideas:** the top queued owner idea in `ideas/queue.md`, otherwise a random roll (`scripts/roll_idea.py`).
  The creative-director may drop rolled elements that hurt the game; the Producer challenges drops and can veto concepts.
- **Complete:** published, Public, with name, description, icon and thumbnails. The owner never edits anything. Report in `reports/`.
- **Core first:** the core loop (Phase 4A), the owner playtests it, then the full build, audio and polish (Phase 4B). One combined review per round.
- **Learning:** every agent's lessons go into `studio/learnings/`. The idea table grows every cycle. Owner feedback (`feedback/`) is applied first.
- **Time:** quality beats speed. A cycle may span several sessions or days. Resume from `games/*/status.json`
  (short `now` / `next`, written with `scripts/status.py`; history is in the game's `log.md`).
- **Original only.** No third-party assets; anything we create ourselves may be uploaded.
- **Never fake a step.** If tests, uploads or publishing fail, fix them or report them plainly.

## Layout
| Path | What |
|------|------|
| `studio/PIPELINE.md` | Producer playbook: phases, loops, review, ship, retrospective, report |
| `studio/RULES.md` | Rules every specialist follows (ownership, vetoes, design issues, assets, code) |
| `studio/rubric.md`, `studio/scoreboard.md` | Ship rubric; per-game scores |
| `studio/templates/`, `studio/learnings/` | Document templates; lessons per role |
| `.claude/agents/` | 9 specialists + the event-driven advisor (table in `studio/PIPELINE.md`) |
| `lib/`, `lib/Kit/` | Shared Luau modules; the Standard Game Kit (rounds, lives, scoring, leaderboards, currency, shop, collection/equip, lobby, UI) |
| `studio/catalog/` | Every game's elements, with paths and reuse tags |
| `studio/genres/`, `studio/review-checklist.md` | Genre basics checklists; the one combined review checklist |
| `games/NNN-slug/` | One game: `idea.json`, `status.json`, `game.json`, `design/`, `reviews/`, `audio/`, `store/`, `tests/`, `src/` |
| `ideas/queue.md`, `inspiration/` | Owner ideas and sample content |
| `feedback/`, `reports/` | Owner feedback in; cycle reports out |
| `slots.json` | Roblox experiences that games publish into (group `917179301`). No shared spare test slot right now (test on the game's own slot with `--saved`); never touch slot 1 |

## Tools (`scripts/`, run from the repo root)
| Command | What it does |
|---------|--------------|
| `roll_idea.py --save NNN-pending` | Roll Goal, Setting, Genre, Art Style, Twist, Bonus and Mode from `idea_table.json` |
| `check.sh <game>` | Selene lint (game + `lib/`) and Rojo build → `build/<game>.rbxl` |
| `publish.py <game> --saved` | Test upload, not live. Prints `version=N` |
| `publish.py <game>` | Live upload, then `store_page.py`: name, description, icon, thumbnails, **Public** |
| `luau_test.py <game> --version N tests/*.luau` | Tests on a real headless Roblox server (`--per-file --jobs 3` for big suites; `--affected` runs only the tests a change touches) |
| `status.py <game> [--phase --now --next --log]` | Read or write the compact status (`now` / `next`), with history appended to `log.md` |
| `create_products.py games/NNN [--dry-run \| --check]` | Create a game's passes and products from `store/products.json` (owner go-ahead only); `--check` tests the API scopes |
| `render_map.py <game> --version N [--shot name:eye:target:WxH]` | World renders (top, side, iso, hero, hero_alt, custom); `--from-json` re-renders offline |
| `store_art.py <game>` | Icon (512x512) and thumbnails (1920x1080) from the renders + titles |
| `catalog.py games/NNN-slug` | Drafts a game's element catalog |
| `audio/synth.py` | numpy synth for original music and sound effects (used from `games/NNN/audio/compose.py`) |
| `upload_asset.py <file> --name ...` | Upload audio or images (group-owned); `--status ID` checks moderation |

Rojo and Selene: `export PATH="$HOME/.cargo/bin:$PATH"`. The environment's setup script installs them, or run
`cargo install rojo selene --locked`. Selene uses `roblox_min.yml` because the full Roblox standard library needs a
download that's blocked here. The Roblox API key is injected by the network proxy for `apis.roblox.com`
(header `x-api-key`), and scripts send a placeholder. It has permissions for places, Luau execution, assets and universe.
