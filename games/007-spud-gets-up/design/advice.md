# Advisor log (game 007)

## 2026-12-30: plan check, fork physics. Verdict: GO WITH CHANGES (binding for M0)
Base accepted: our own 2D XPBD simulation in pure Luau on the client, 240 Hz, 1 iteration, only + - * / sqrt.
Reviewed on paper only; nothing was run.
1. **Planted grip.** While the tip sticks, it's a world anchor and 100% of the drive correction goes to the chair. It unplants past the slip cone, then slides at dynamic friction.
2. **Pivot at the chair's centre of mass, aim in the world frame.** The drive reaction is a linear force only, no torque on the chair. Critically damped righting spring (about 0.4 s) plus angular damping. Speed caps are relative to the chair.
3. **Fork head = two circles** (tine tip r 0.3, neck r 0.35 about 1 stud back) **plus a colliding shaft capsule** (r 0.25, friction 0.3), so the shaft hangs over corners.
4. **Shaft tunnelling:** swept-wedge test of polygon vertices between the previous and current shaft.
5. **Numbers:** slider force 2.5 m*g; hinge torque 2.2 m*g*Lmax; drive speed limits 9 rad/s and 35 studs/s; chair static friction 0.8; cake mass 0.25 (pushed, dragged or hooked, never speared). The chair is pinned in the cake phase.
6. **Trust:** step on quantised aim sampled every 4 steps, indexed by step. Checkpoints hold all hidden state. Arrays only, no trig, no clocks. Replay must match to 1e-3; a mismatch marks the run unverified (no boards) and falls back to plausibility checks, never a punishment. Save the last verified checkpoint.
7. **Frame drops:** step cap 16; a step under 30 us; time the fastest climb in sim steps.
- Watch: never sleep while the aim changes; mouse sensitivity setting; stick deadzone 0.15 with a precision curve; the camera shows at least 25 studs above the chair.
- Most likely to go wrong: grip feel.

**Producer's additions**
- The pitch's HOLD (dig in) is the planted state made deliberate: hold = tines plant in grip surfaces with a strong but breakable hold; not held = plain contact friction. A follow-up question on how to model it was sent to the advisor.
- Chair unpin beat (the advisor's DESIGN ISSUE): the pitch has cakes 2-4 teach haul, step-hook and fling, which need a movable chair. The game-designer settles it in the GDD; the simulation supports pinned and free.

## 2026-12-30: addendum, the HOLD dig-in. Verdict: GO WITH CHANGES (binding for M0)
Reviewed on paper only. A grab makes this genre much easier, so it stays hard only if digs fail in these visible ways.
1. **One anchor, two modes.** Not holding: planted by friction. Holding: a rigid pin that **pivots freely** (never a weld). The anchor is stored in the surface's own frame.
2. **A dig forms only if:** HOLD is down (press buffered 0.1 s), a tine is within 0.15 studs of a grip material, and the tine approaches under 30 studs/s (faster hits skid). Glass 0.15, metal 0.25 and wet 0.08 friction never dig.
3. **A dig breaks by:**
   - releasing (no bonus impulse)
   - force: (normal pull / 1.6 m*g)^2 + (shear / 3.2 m*g)^2 > 1, averaged over 4 steps, with a creak cue at 70% load
   - **catch jerk:** the fork going taut at over 20 studs/s rips out
   - rot: 1.5 s of grip, crumbling from 1.0 s, reset after 0.5 s off
4. **Moving surfaces run on step count, never the clock.** Roots are a kinematic pendulum, wind pushes only the chair, fabric is one spring per patch returning at most 0.6. All state goes in the checkpoint.
5. **Course validator "ladder check":** flag grip patches under 9 studs apart that climb over 15 studs with no slip section, overhang or dynamic feature. A bot proves each route, and that a fall past it rips out.
6. **Reach 2.5-9 studs;** hinge torque 2.2 m*g*9. Chair friction 0.8: the wheels don't roll.
7. **Save a resting pose only when** verified, touching terrain, under 0.5 studs/s for 0.5 s, and not digging.
- Most likely to go wrong: catching falls. If rule 3's catch jerk is soft, falls stop mattering.

**Producer:** the wheels don't roll (story: roots have grown through them). To check in M0: pulling up from a ceiling may exceed the 1.6 limit, since the slider can pull with 2.5 m*g.

## 2026-12-30: M1 contract review. Verdict: FAIL, fix the trust and sync rules before M1
The simulation is sound. Must-fixes, all accepted by the Producer (decisions.md 7-15):
1. Never adopt a mismatched client state; send a correction. (A client could fly to a height and have it accepted, because only the end point was checked.)
2. Corrections carry an epoch; the client keeps 4 s of input and replays it after a correction, so an honest player isn't snapped back. Old-epoch segments are dropped without penalty.
3. Roots-out and pauses are rules inside the simulation (`pinned` clears when the first cake is eaten; a `frozen` flag for the turn and the summit), not messages tagged with a block.
4. Leaving mid-fall: the server simulates forward (up to 30 s) and saves where the player lands.
5. The save is `{restId, dx, x, y}`, placed on that rest's current top, so it survives map edits.
6. Fastest Climb counts one session only: no rejoin, reset or WIGGLE.
7. Skip search also starts from checkpoints along the routes; reach rule includes flings and pogo; noisy-bot success is a gate.
8. Fix the checkpoint layout for moving surfaces now (Tuning.Id 3).
9. While loading, the client replays a fixture and reports its hash, to detect devices that compute differently.
10. Package changes: routes belong to the designer, Models/Course takes over CourseView's code, S1 lands before any routes are recorded.
- Nice to have: input rate limit by elapsed time, at most 3 zones built at once, integer hash, save on entering a zone, analytics for falls and quits.
