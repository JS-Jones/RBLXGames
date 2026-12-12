# Learnings: qa-playtester

Short lessons from past games. Newest at the bottom. Entries marked [USER] come from the user and are never removed.

- All test files run as one script on one shared server: start every test with the kit's T.reset() plus the game's own reset, and leave state reset at the end.
- Per-action rate limits will reject a burst of valid calls made in one frame: step time (T.run) between groups of calls, or tests fail as "limited".
- Step time in exact binary fractions (0.25, not 0.1) so countdown and phase-boundary assertions don't drift.
- Big suites exceed the 300 s task limit: run `luau_test.py --per-file --jobs 3`; use `--affected` between full runs.
