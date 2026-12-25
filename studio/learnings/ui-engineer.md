# Learnings: ui-engineer

Short lessons from past games. Newest at the bottom. Entries marked [USER] come from the user and are never removed.

- Set ScreenGui.ResetOnSpawn = false for persistent HUDs, or they vanish when the player dies.
- Mobile: buttons at least 44 px, and keep the bottom-right clear for the jump button and the bottom-left for the thumbstick.
- Keep pure UI helpers (formatting, sorting, payout line layout) in a module with no services or Instances, so QA can test them on a headless server.
- Results screens must render negative lines (e.g. a "Round limit" cap line) and every server rejection reason from Content.
- Ship the wiring module (Start) and a thin demo client first, then the panels: a set of panels nobody calls can't be playtested.
- (002, 2026-12-13) A string attribute cleared to "" is still truthy in Luau: test `type(v) == "string" and v ~= ""`, never `if GetAttribute(...)`. This bug hid the tutorial's train arrows for two rounds.
- (006) Pure-logic tests miss runtime UI errors (a missing Theme colour would have broken every white element on real clients). Build a client smoke test that really constructs every screen with fake data, from the first UI package on.
- (006) Audit the first ten minutes second by second in code, for phone and keyboard, before anyone plays: it found toasts covering the HUD on every device, three texts at once at 0:00, "DASH!" shown to keyboard players and a core move nobody taught.
- (006, advisor) A compass alone doesn't get players to a target: every target also needs a beacon in the world, with height and distance.
