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
