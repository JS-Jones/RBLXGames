# Redesign build plan (advisor plan check, 2026-12-08: GO WITH CHANGES)

Source: the WP-Server and WP-Table plans plus the advisor's corrections. The rules are in gdd.md 26 and design/decisions.md ("Owner playtest redesign").

## WP-Server corrections
1. **Lobby avatars.** Registry.onCharacter (~:229) anchors characters in CharacterPark with WalkSpeed 0.
   - In the Lobby and Results states: unanchor, WalkSpeed 16, PivotTo the terrace spawn.
   - On round entry: park the character again.
   - Disable the old Overlook SpawnLocation.
   - The client camera gets a `Lobby` mode (Custom on the Humanoid); WP-Table owns it.
   - The environment-artist adds invisible terrace walls.
2. **Entry rules.**
   - Keep `round.entered[UserId]`, which survives leave and rejoin, so there are no fresh balls through OUT → LOBBY → PLAY or a rejoin.
   - onTick returns {} when every present entered player is Out.
   - Hub `Lobby` while alive = quit (endGame then Out).
   - Top 3 needs 2+ players counted from `entered`.
3. **One idempotent `loseBall(ps, cause, t)` per run.ballNumber.**
   - Check the save at gulp time.
   - Reject drain claims while heldUntil > now.
   - Reject drain and score claims with t > RoundEndsAt + 0.3.
   - KO rules: the bump is ≤ 3 s before the loss, the victim is > 3 s past launch, not saved, 1 KO per ballNumber, and the bumper is still present.
4. **Bump timing.** `Bump(otherSlot, x, y, t, vt)`, where vt is the rival's view time (interp delay).
   - Server checks: Track.consistent(reporter, t, x, y); victim track at vt within rA + rB + slack; vt in [t − 0.5, t].
   - Both balls must be in Play.
   - Accept a report from either side and record the contact on both.
5. **onEnd order.** endGame("RoundEnd") for all runs → snapshot → rank (Out players included) → one results payload.
6. **Game-1 strip.** Keep the `run.game1` flag; cut only what it switches on, except the 3 kept behaviours. Add test helper `T.EnterRound(ps)`. Delete the Echo, game-1 and hub-stage tests.
7. **Abilities** are fixed into `run` at entry. Equip is lobby-only.
8. **Leaderstats.** Points is created before Balls. One `setBalls` sets both the attribute and the leaderstat.
9. **Score claims** also need server track speed ≥ 25. The cap is 15/s.

## WP-Table corrections
- Rivals collide only when both balls are in Play.
- With no rivals, setRivals leaves the sim exactly unchanged (the bot baseline).
- Add a two-ball elastic unit check.

## Producer rulings on the advisor's design issues
- **Ball life:** the bot can't simulate the Rex, so the **table-only** Competent meanLife target is **55–70 s**. With Rex gulps, real ball life is about 35–45 s.
- **Ghost Sense** is buffed: tint range 60→85 **and** reveal range 32→40.
- **GIANT fits the R-O-A-R lanes:** accepted. GIANT lasts 10 s, and it's a power fantasy.

## Build order
1. Contract update (WP-Server), frozen before parallel work.
2. **S1 (WP-Server):** rounds, Balls, loseBall, game-1 strip, entry rules, lobby avatars.
   **T1 (WP-Table):** geometry sweep, PostHit, GROW radius, Lobby camera.
   The ui-engineer wires a plain countdown and the Balls icons.
3. **M1 (core round loop), on a saved build, solo:** lobby → round → Balls 3→2→1→0 → OUT → results → lobby. **Green before any UI polish.**
4. **S2 / T2:** Bump/KO, RoundBoard, Rex gulp loss, ghosts, potions, abilities, top 3, rival collisions, spectate. The modeler (BumperC, kiosks) and the environment-artist (terrace, signs, walls) work in parallel.
5. **M2:** core-loop gate (advisor).
6. UI polish: results, podium, Shop/Index/Equip, callouts.

## QA minimum
- Balls 3→2→1→0 → Out, checked on both the leaderstat and the attribute. A drain inside the save leaves Balls unchanged. A second player keeps 3.
- A gulp costs a ball. A gulp plus a drain costs one. A rescue costs zero.
- Late join with ≥ 90 s left. Refused after OUT, and after leave and rejoin.
- All players Out ends the round early → results → lobby.
- Bump: accepted in range, rejected far, rejected over 4/s. KO paid once, never inside the save.
- Scoring: per-element cooldown and the 15/s cap.
- Top-3 Fossils with 2+ players only.
- Data migration for the ability fields.
- Sim: the rival push, and the no-rival baseline.
