# Learnings: producer

- Keep a decisions.md and accept near-miss measurements instead of looping retunes; a side feature that fails 2 fixes gets a simpler rule.
- Use fresh agents when an agent's context passes ~300k; route cross-owner glue (Content keys, stale tests) yourself and note it.
- Usage limits hit often: commit/push after every handback, resume agents with SendMessage after the reset.
- Uploads failing with "Server is busy" for an hour = the owner has the place open in Studio; test on the spare slot meanwhile.
- Verify outward results (visibility, product creation) by reading them back, never trust a script's OK.
- Keep status.json to `now` / `next` (scripts/status.py); history goes to log.md. Game 002's 9 KB notes field was re-read on every resume.
- Owner patches: save branch first, Saved uploads by default, PATCH mode for agents, affected tests per file, the full suite once per round.
- Ask for owner-only steps (Maturity questionnaire, API scopes) at Gate A, not at ship.
- Game 003 was cancelled by the owner after two directions. When the owner is available, get a playable build or visual preview in front of them as early as possible; pipeline docs and specs didn't win them over. Agree on real-person likeness and naming limits before concept work.
- (002, 2026-12-13) publish.py uploads the LAST build/<game>.rbxl; always run check.sh right before it, or the upload is stale. Verify a Saved version's contents with a tiny luau_test probe.
- (005) A tycoon economy needs a real-server full-run bot early: economy.py and the server diverged three times (Goals cash, aim, walks). Measure, then retune once at the root cause.
- (005) Agents sharing one working tree must `git add` only their own paths; a conflicting fix (both sides removed the same toast) needs the Producer to reconcile.
- (005) Set a solo game's serverSize through Open Cloud (`places` PATCH serverSize, read back), now in store_page.py via game.json.
- (005) Schedule a `send_later` resume at every usage-limit reset; a recurring 3-hour resume task alone leaves gaps.
