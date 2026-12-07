# Round 1: audio integration review (audio-composer, 2026-12-07)

Scope: `src/client/UI/Audio.luau` compared with `design/audio.md`. That covers the 5 wired audit rows, the charge
ratchet fix, the Rampage track for late joiners, caps and gaps, the game-1 filter and the music state.

All 20 asset IDs are Approved. Everything not listed below matches the design:
- `GhostFlee`, `GhostFade` (only for your own revealed ghosts, so the miss bloop survives `GhostGone(Fade)`), `NestDenied` and `BallRescue`/`BallReset` use the planned pitch and volume.
- The ratchet stops when the release is below MinCharge, and when the charge reaches 1.
- Game-1 clients skip `RampageWarning`, `RampageStart`, `CycleEnd`, `MedalEarned`, the late-join Rampage and the kickback ding.
- The caps (Ding 3, Flip 2, Reveal 2, Rumble 2), the 50/60 ms gaps and the 16-voice limit are in place.

## What's wrong

- [ ] **LOW: the `KickbackArmed` ding fires at moments that mean nothing to the player** (owner: ui-engineer).
  The server sends `armed=true` in four places:
  - after `RoarComplete`, where the ROAR fanfare already plays;
  - on `Launch`, after a stale or capped drain;
  - when the hidden no-score "stale" flag clears on the next score (`TableRules` around line 643);
  - on `GameStart` when unlimited.

  So the ding mostly plays when the invisible anti-exploit flag flips, which sounds random. I've changed the design
  row to Silent (`design/audio.md`, Phase 4B event audit).
  **Fix:** remove the `KickbackArmed` sound handler. Keep `kickArmed` state only if something else uses it.
- [ ] **LOW: a late joiner during the Ghost Surge hears Calm at normal speed** (owner: ui-engineer).
  The check 3 s after join only covers Rampage.
  **Fix:** in the same `task.delay(3)` block in `Audio.Start`, add: if `Ctx.gameState("CyclePhase") == "Surge"`, call `Sfx.SetMusic({ speed = 1.122, fade = 1.0 })`. This also applies to game-1 clients, because they get the Surge too.
