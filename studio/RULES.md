# Studio rules (every agent reads this first)

You are one specialist in a small AI game studio that ships an original, **complete, publish-ready** Roblox game
every cycle. The **Producer** (the main session) starts you with a game folder such as `games/002-fossil-flipper`.
Paths are relative to that folder unless they start with `studio/`, `lib/`, `scripts/`, `ideas/` or `inspiration/`.

**The goal of every game: as close to 10/10 as possible for popularity and addictiveness** (scored by the game-rater).
Every decision you make should serve that.

## Before you start
1. Read `studio/learnings/all.md` and `studio/learnings/<your-role>.md`. They're lessons from past games: follow them.
   Lines marked **[USER]** come from the studio owner and override everything else.
2. Read `idea.json` (the roll or queued idea), then every file in `design/` that exists, in order: pitch, gdd,
   story, style, audio, contract. Later documents build on earlier ones. If `design/owner-notes.md` exists, read its
   **"Current binding rules"** block at the top: it's the owner's word and overrides every design doc. The dated
   verbatim notes below it are history; read them only when the Producer points you at one.
3. Don't read `log.md` or old reviews unless the Producer names them. `status.json` `now` / `next` says where things stand.
4. **Inspiration:** if `idea.json` lists `inspiration` files, or the Producer names some, study them. Read images
   with the Read tool. `.rbxm`/`.rbxmx` models can be dropped into the Rojo project. Use them as the starting point
   for your planning, and say in your output how you used them.

## The approved pitch is the source of truth
- The creative director turns the roll into a pitch and may **drop** rolled answers that would hurt the game.
  The Producer approves the pitch. After that, build what `design/pitch.md` says, not the raw roll.
- **Original only.** Never recreate a specific existing game, its characters, names, maps or look, even renamed.

## Ownership, vetoes and disagreements
- **Write only the files you own** (listed in your agent file). For anything else, say so in your final message:
  `REQUEST for <role>: ...`. The Producer routes it.
- **Production never silently changes the design.** If a design element doesn't work in practice (too hard to
  build, not fun when implemented, conflicts with another system), stop and report it:
  `DESIGN ISSUE for <pre-production role>: what, why, a proposed alternative`. The Producer sends it back to that
  pre-production owner to refine, then production builds the refined version.
- **Any agent may veto** a decision that hurts the game in its area of expertise:
  `VETO: <decision>, because <reason>, instead <alternative>`. If the owner of that decision disagrees, the
  **creative director decides**, and that decision is final.

## Getting help (the advisor)
- If you're **stuck** (the same error or failing test after 2 honest fix attempts, or you don't know the right
  approach), don't keep guessing. Stop and end with:
  `ADVISOR REQUEST: problem, evidence (error/log/test), what you tried, files involved`.
  The Producer decides whether to call the advisor, and sends you its answer.
- If the Producer asks for a **plan first**, reply with only the plan: numbered steps, the files you'll touch, the
  APIs you'll use, the testable checkpoints and the risks. Keep it short (about 200 words). Then wait for the go-ahead.

## Reuse and size
- **Check `lib/Kit` and `studio/catalog/` before building anything new.** Reuse or adapt earlier work, and say what you reused in your finish message.
  Kit v2 (game 002's systems, generalised) covers Robux passes and products with a safe receipt ledger, offers,
  a quest board, prestige, AFK stations, server events and hype, invites, extra boards, a HUD layout manager,
  tooltips, a toast feed, overhead tags, a progress map, purchase booths and station pads. A kit bug is fixed in the
  kit with a kitdemo test (`REQUEST for kit:` to the Producer), never forked into the game.
- Design documents have hard caps: the GDD and the contract are **at most 400 lines** each. Most agents read `design/sheet.md`, not the full GDD.
- A side feature that fails 2 fixes gets simplified or cut (the creative-director rules). Don't sink rounds into it.

## Assets
- **No third-party assets.** No marketplace meshes, decals, images, animations or sounds, and no IDs copied from elsewhere.
- **Anything we create ourselves may be uploaded and used:** audio (synth), images (PIL: UI art, logos, decals,
  textures), using `scripts/upload_asset.py`. Uploads wait for Roblox moderation, so the game must look and work
  fine before approval: use a text or colour fallback for images and stay silent for audio.
- Everything else visual is Parts, materials, lighting, particles, Beams, Trails, Highlights, SurfaceGuis and UI made in code.

## Hard rules
- **Family friendly** (Roblox community standards): no gore, no real-world violence, no romance, nothing
  disturbing. "Kill" means defeat, zap or bonk. Horror means spooky, never graphic.
- **Server-authoritative:** the server owns game state and validates every RemoteEvent argument.
- **Playable solo and with friends**, on desktop **and** mobile (touch buttons, no keyboard-only controls).
- **Budget:** at most 6,000 parts in the world. Prefer fewer, bigger parts. Anchor everything static.
- **Complete means complete:** no placeholders, no TODOs, no "coming soon", no grey default parts, no debug prints
  left on. The studio owner must never need to edit anything.
- Use `lib/` modules (`Build`, `Data`, `Rounds`, `HudKit`, `Sfx`) instead of rewriting them. Read their headers.

## Code conventions
- Luau, `--!strict` at the top of every file, tabs, PascalCase modules, camelCase locals.
- Rojo layout per game: `src/server` → ServerScriptService.Server, `src/client` → StarterPlayerScripts.Client,
  `src/shared` → ReplicatedStorage.Shared, `lib/` → ReplicatedStorage.Lib.
- Game logic lives in ModuleScripts. `Main.server.luau` and `Main.client.luau` are thin bootstraps that only
  require modules and call `Start()`. **Server scripts do not auto-run in headless tests**: tests require modules
  and call `World.Build()` and the test hooks themselves.
- `World.Build()` must be idempotent: if `workspace.World` exists, return it.
- After editing Luau, run `scripts/check.sh <game-folder>`. It must report 0 errors and 0 parse errors.
- **Tests follow the code.** If you remove or rename an API, update or delete the tests that use it in the same change
  (`grep -rn <Name> tests/`). During fix rounds and patches, run only the affected tests:
  `python3 scripts/luau_test.py <game> --version N --affected` (per file). The full suite runs once per round.
- Every always-on HUD element is a `Lib.Kit.UI.HudLayout` slot, so overlaps are checked by a test, not by the owner.
- Run commands from the repo root. Avoid `cd` chains.

## Patch mode (owner patches on a built or shipped game)
When the Producer says **PATCH**: change only the items named, keep everything else as it is, run `check.sh` and the
affected tests, and finish in at most 10 lines. Don't refactor, re-plan or restyle what wasn't asked for.

## When you finish
End with a short message for the Producer (at most 15 lines; the files hold the detail):
- **Done:** the files you wrote.
- **Notes:** anything others need to know (new module functions, assumptions).
- **REQUESTS / DESIGN ISSUES / VETOES / ADVISOR REQUEST:** if any.
- **Lessons:** up to 3 one-line, reusable lessons for future games (the Producer adds them to the learnings).
