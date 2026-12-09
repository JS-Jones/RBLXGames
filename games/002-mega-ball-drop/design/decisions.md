# Decisions log

- 2026-12-09, Producer: **Top-deck untimed jackpot target relaxed to ≤ 1/60** (was ≤ 1/150). Measured on v28: Top timed 1/16.8 against untimed 1/73, so timing still pays 4.3× better. Top is the late-game deck (unlocks at about 21 min). Low and Mid keep ≤ 1/150 (1/375 and 1/150). Reason: a third retune round on one number isn't worth it. The twist works.
- 2026-12-09, Producer: ring names 9-10 are **Stardust** and **Rainbow** (GDD rev 4), not Opal and Prism (style draft). They fit the In Space and At the Top floors.
- 2026-12-09, Producer: **the rail pauses while you pour, and the pour runs at 16 balls/s** (the engineer measured this on step 1). It's needed for aimed timing to pay (1.56×). Accepted: the rail still moves continuously between pours. The game-designer is documenting it in GDD §7.
- 2026-12-09, Producer (the side-feature rule, after 2 failed fixes): **the tutorial jackpot is guaranteed within trips 2-3, not on trip 2 exactly.** If trip 2's dash can't deliver, the jackpot carries over to trip 3 (measured 12/12 within 3 trips). No third fix attempt and no advisor call.
- 2026-12-09, Producer: **on Low-floor falls (about 2 s), the cup dash lead can drop to 0.6 s.** Accepted. Low is the starter floor, and the dash still reads. The GDD §11 lead of 1.2 s applies from floor 2 up.
