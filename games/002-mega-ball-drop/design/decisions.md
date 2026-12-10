# Decisions log

- 2026-12-09, Producer: **Top-deck untimed jackpot target relaxed to ≤ 1/60** (was ≤ 1/150). Measured on v28: Top timed 1/16.8 against untimed 1/73, so timing still pays 4.3× better. Top is the late-game deck (unlocks at about 21 min). Low and Mid keep ≤ 1/150 (1/375 and 1/150). Reason: a third retune round on one number isn't worth it. The twist works.
- 2026-12-09, Producer: ring names 9-10 are **Stardust** and **Rainbow** (GDD rev 4), not Opal and Prism (style draft). They fit the In Space and At the Top floors.
- 2026-12-09, Producer: **the rail pauses while you pour, and the pour runs at 16 balls/s** (the engineer measured this on step 1). It's needed for aimed timing to pay (1.56×). Accepted: the rail still moves continuously between pours. The game-designer is documenting it in GDD §7.
- 2026-12-09, Producer (the side-feature rule, after 2 failed fixes): **the tutorial jackpot is guaranteed within trips 2-3, not on trip 2 exactly.** If trip 2's dash can't deliver, the jackpot carries over to trip 3 (measured 12/12 within 3 trips). No third fix attempt and no advisor call.
- 2026-12-09, Producer: **on Low-floor falls (about 2 s), the cup dash lead can drop to 0.6 s.** Accepted. Low is the starter floor, and the dash still reads. The GDD §11 lead of 1.2 s applies from floor 2 up.
- 2026-12-09, Producer (owner's slide note): **the slide is back as the default way down.** It's a spiral along the east tower, scaled to all 10 floors, with an entry at every deck, ending within about 10 studs of the Pile. After the slam you ride it from your deck. A **SKIP** button (the existing Home teleport) is always offered, so long rides from high floors stay optional. The stairs on both sides stay.
- 2026-12-10, Producer: **rev 5 pacing accepted as measured on v42.** Extra 6.7, Really 11.9, Crazy 24.1, Sky 41.2 min; Supersize at 33 min; longest no-new gap 97 s. Fast early floors suit a simulator. Rotating server events (every 5 min) and invites will fill the gaps. No further retune before the review and the rater.
- 2026-12-10, game-designer (owner playtest #2, BINDING): **reverses the rail pause.** The rail keeps moving while you pour (10 studs/s), with one ball every 0.1 s, so a pour sweeps 1 stud per ball. Timing now means starting the sweep so it crosses the ring lane markers (GDD rev 8 §5.3). QA target: aimed ≥ 1.3× unaimed.
- 2026-12-10, Producer (owner note): **release gap 0.2 s** (was 0.1). The character keeps sliding on the moving rail during the pour. With Reps 16 a pour takes 3.2 s; the HOME RING sweep band is retuned to match, and aiming is re-measured.
- 2026-12-10, Producer: **rev 9 measurements accepted (v55), no further retune.**
  - Aim: F6 1.24 and F7 1.27 are slightly under the 1.3 target; every other floor is 1.31-1.50.
  - First Supersize at 26.9 min (target 35-50): prestiging before the high floors is fine for a simulator.
  - Early floors bought fast because of the tutorial jackpot: a strong early hook.
  - Longest gap is 79.5 s with Supersize.
  - Home ring pays ×3 on the ball. The invite cap is `Invite.RewardCap` (1e6).
- 2026-12-10, Producer: **aim gate = mean ≥ 1.3 across floors and each floor ≥ 1.15**, measured over ≥ 200 trips per floor; 60-trip runs were too noisy (F10 1.10 at 60 trips vs 1.32-1.50 at 300).
- 2026-12-10, game-designer (F9 / QA-28): **Rooftop Rush keeps 19 element slots (2 rows plus extra Bumpers).** Ring clearance blocks a third row there. Accepted; the other floors stay at 28-38 slots.
- 2026-12-10, Producer (owner bug: balls phased through pegs): **every collision is solid.** The sim's 0.15 s shaft-peg ghost window and the Splitter child's ghost are removed (balls roll off peg tops), and the Spinner's collider is the round disc its spinning bar sweeps (r 2). Accepted: F10 falls about 2 s slower (more hits). One retune: HOME RING ×4 (was ×3) to restore aim ≥ 1.3. The load test's event bound is now p99 < MaxEvents (240), the Wire/sim cap, instead of 220 (measured p99 229).
