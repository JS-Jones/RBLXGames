# M1 core-loop gate (advisor, 2026-12-07)

**Verdict: PASS** (scope: table + full game flow + ghost reveal/catch scoring; QA round 2, v25, 59/59).

Criterion 1 (same-frame flip) verified by code review: InputBegan → Input.press → Sim.setFlip; one BindToRenderStep runs Sim.advance + Flippers.update. Camera spring is an analytic solve. Draining/Held/Nest paths have Resync timeouts; no verdict softlock.

## Must-fix before 4B
1. WP-Server: QA-11 committed (game 1 doesn't set best); also skip game 1 in recentGames (TableRules:553 → Hub:33 averages). QA test: after game 1 bestScore/Best/leaderstats = 0; game 2 GameOver isNewBest=true; no mid-game NewBest.
2. WP-Table (MAJOR): stuck flipper on mobile. WindowFocusReleased clears only keys/Mouse1, not touch InputObjects or the `btn` source. Fix: drop sources whose UserInputState is End/Cancel each frame; releaseAll on WindowFocusReleased and GuiService.MenuOpened; drive the button's pressed look from Input.isHeld() only.

## Should-fix in 4B
- WP-Server: Rex lunges outside Rampage clamp to y ≥ 88 (GDD 10.7 flipper-zone safety).
- Game 1 too long: end unlimited kickbacks at the Echo bonk; EchoFallbackGameCap 360 → ~240; target game 1 ≤ 5 min.
- QA-12: after the clamp fix, target ≤ 1 gulp per 40 s in Calm for a non-steering bot. Keep the lane wipe.
- QA-04: add Checks.rampWindow (≥ 6 sim steps on one flipper = learnable). Outlanes ≤ 60% of Competent drains via post/sling tuning.
- Kickback deflector: not now; extend 13_sim_kickback with r = 1.6 and an entry-y sweep; add the deflector only if those loop.
