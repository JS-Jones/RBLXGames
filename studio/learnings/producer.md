# Learnings: producer

- Keep a decisions.md and accept near-miss measurements instead of looping retunes; a side feature that fails 2 fixes gets a simpler rule.
- Use fresh agents when an agent's context passes ~300k; route cross-owner glue (Content keys, stale tests) yourself and note it.
- Usage limits hit often: commit/push after every handback, resume agents with SendMessage after the reset.
- Uploads failing with "Server is busy" for an hour = the owner has the place open in Studio; test on the spare slot meanwhile.
- Verify outward results (visibility, product creation) by reading them back, never trust a script's OK.
- Keep status.json to `now` / `next` (scripts/status.py); history goes to log.md. Game 002's 9 KB notes field was re-read on every resume.
- Owner patches: save branch first, Saved uploads by default, PATCH mode for agents, affected tests per file, the full suite once per round.
- Ask for owner-only steps (Maturity questionnaire, API scopes) at Gate A, not at ship.
