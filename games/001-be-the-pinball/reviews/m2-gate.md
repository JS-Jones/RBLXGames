# M2 core-loop gate (owner redesign), advisor, 2026-12-08

**Verdict: PASS.** No softlock, double count or re-entry hole in the round loop. loseBall is idempotent per ball and entry is keyed by UserId.

## Must-fix before the review round
1. **WP-Server, MAJOR exploit:** a client that hides its Drain claim never loses a ball.
   - Fix: infer the loss on the server in TableRules.step. If the run is in Play and the latest fresh sample is Draining or Plunger more than 1 s after launchAt, with no accepted GateReturn → loseBall.
   - Test: suppress Drain and expect Balls 3→2.
2. **WP-Server:** KNOCKOUT is credited for one-sided contacts.
   - Fix: record the bump only on the reporter's own run (the pushed ball), and drop the allowJump calls.
   - Update 24_s2.
3. **ui-engineer:** Shop or Squad open at round start hides the table and the ball auto-launches behind the panel.
   - Fix: close the panels on GameStart, and skip auto-launch while a panel is open.
4. **environment-artist:** no renders since the redesign.
   - Fix: render play-camera shots (low and mid table) and check that the signs and rarity prints read at mobile size.
   - Also re-run 21_seam on v78.

## Should-fix
- **QA/WP-Server:** report the Rex share of lost balls and the mean ball life with the Rex (targets: about 1 in 3, 30–35 s).
- **ui-engineer:** show PLAY during Intermission.
- **WP-Server:** hitAllowed must require a track sample near t; the sling rate check should use claim t.
- **WP-Server (Hunt/Prints):** Prints.luau:146 ignores Ghost Sense's 85-stud range.
- **ui-engineer:** add a wait fallback to the RoundResults handler when InGame hasn't cleared yet.
- **game-designer, to check live:** the KNOCKOUT value (5k) compared with round scores. The flipper gap change is invisible; the Rex carries "harder".

## Needs a real multi-client session
- How mutual contacts feel and the bump rejection rate under latency.
- Gulp fairness.
- Avatar park and respawn, the terrace walls, mobile controls.
- The winner banner and podium with 2+ players, and late join.
