# Decisions (game 007)

1. **2-4 fling gap is 9 studs** (was 12, which is 98% of a perfect standing fling). 2026-12-30, Producer
2. **1-7: gap 14, drawer floor and lip at most 4 above the shelf**, so it stays a plain fling. 2026-12-30, Producer
3. **Prologue cake 4: gap 12.** 2026-12-30, Producer
4. **Best Height counts verified heights only,** like Fastest Climb. The player's own HUD still shows their real height. 2026-12-30, Producer
5. **Zone lines have one source** (`house.json`). Theme and everything else read it. 2026-12-30, Producer
6. **No art on a zone until bots have proved its route** and failed to skip it except by the listed shortcuts. 2026-12-30, Producer

From the advisor's M1 contract review (2026-12-30, Producer):

7. **The server's own simulation is the authority.** A mismatch is corrected, never adopted. Corrections carry an epoch and the client replays its recent input, so an honest player on a bad connection keeps playing smoothly.
8. **Devices that compute differently get "casual" mode** (added by the Producer). If the loading check doesn't match, or corrections keep repeating, stop correcting: the player keeps playing, their progress saves with plausibility checks, and that run never reaches a leaderboard. Nobody is punished or stuck. Decision 4 stays for this reason.
9. **Roots-out, the turn and the summit pause are simulation rules,** not messages.
10. **Leaving mid-fall saves where you would have landed.**
11. **Saves are stored relative to a resting place,** so later map edits can't strand anyone.
12. **Fastest Climb: one session,** with no rejoin, reset or WIGGLE. Best Height and rebirths are unaffected.
13. **Noisy-bot gate:** ordinary obstacles at least 70% success, signature ones at least 30%, and anything only a scripted bot can do needs at least 50% or gets redesigned.
14. **The checkpoint layout for moving surfaces is fixed now** (Tuning.Id 3), before routes are recorded.
15. **Routes belong to the game-designer;** `Models/Course` belongs to the world-builder.

16. **Space hops by what people do reliably, not by the maximum reach** (2026-12-30, Producer). First correcting-bot scores: prologue 70-100% except the cake 4 fling; most of zone 1 at 0-20% or impossible. Lowering the first ledge (S1) by 2 studs takes it from impossible to 100%. A measured difficulty table replaces the GDD's reach rules R1-R2 for spacing, and zones 1-2 are re-laid from it. For this package the gameplay-engineer edits `design/course_gen.py` directly, keeping the designer's look, order, signature falls and story spots.
