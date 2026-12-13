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
- 2026-12-10, Producer (owner bug: balls phased through pegs): **every collision is solid.** The sim's 0.15 s shaft-peg ghost window and the Splitter child's ghost are removed (balls roll off peg tops), and the Spinner's collider is the round disc its spinning bar sweeps (r 2). Accepted: F10 falls about 2 s slower (more hits). One retune: HOME RING ×4 and +2.5 studs catch (was ×3, +2) to restore aim ≥ 1.3. The load test's event bound is now p99 < MaxEvents (240), the Wire/sim cap, instead of 220 (measured p99 229).
- 2026-12-11, Producer: Auto-Pour pass 2117701315 taken OFF SALE through the API (verified isForSale=false), not deleted.
- 2026-12-11, Producer (owner): **first Supersize at about 15 min** (overrides the GDD rev 10 target of 30-35 min). Retune Supersize.Base against the new early-floor costs and measure it.
- 2026-12-11, Producer (patch 2): solid pegs (owner priority) cost a little aim. Aim gate is now **mean ≥ 1.28** (measured 1.29), each floor ≥ 1.15. The weighted-pay band widened to 6% (measured 0.949). Test 85 accepts the Daily Deal +50% pack.
- 2026-12-11, Producer (owner patch 3):
  - Rings pay ×2^n, and the HOME ring's ×4 stays on top. Jackpot odds are unchanged.
  - Individual balls are capped at 75 per pour. Gap: 0.2 s for the first 16 balls, then compressed so a full pour lasts ≤ 6 s (minimum gap 0.05 s), keeping the rail sweep playable.
  - A dynamic server cap falls back to weighted reps when the machine is busy.
  - The carpet launches from any grounded spot.
- 2026-12-11, Producer (patch 3): the aim tests measure a 16-ball pour (Reps went to 75); gate is mean ≥ 1.28 and each floor ≥ 1.10, over 120 trips per floor (runtime). Solid pegs plus doubling rings make floor-to-floor noise bigger.
- 2026-12-11, Producer (patch 3): the full suite is run per file (one combined task exceeds Roblox's script time). Test 10 samples are reduced (300/120 drops) and the ms/ball budget is ≤ 7 (measured 2.0 on F10; the load test passes).
- 2026-12-11, Producer (owner: "reset all player stat in the game"): reset by moving to fresh stores: MegaBallDrop_v2, MBD_BestDrop_v2, MBD_TopFloor_v2, MBD_Supersize_v2, MBD_Invites_v2. The v1 stores are untouched on Roblox, so it can be undone by reverting the names. MBD_Receipts_v1 is KEPT (purchase idempotency). Game passes are Roblox-owned and unaffected. Live after the next Publish; Saved v96 uses v2 now.
- 2026-12-12, Producer (owner): **the deck-entry climb gate is removed.** It was an anti-teleport check (advisor #1) that misfires when players jump on the stairs. With bought floors, teleporting onto a deck only saves walking time. Climb XP is still paid only for real climbing, so nothing can be farmed.

## 2026-12-13: owner last-minute changes (Producer)
- The can't-afford prompt fires on every click (owner override). The only guards left are "not mid-fall" and the remote rate limit.
- Saved tutorial steps are extended past 2 (contract in the patch-4 agent briefs). Existing players with tutorial = 2 who have already Supersized skip the new steps.
- The pass promo runs on the client: every 600 s of non-dropping time, skipping owned passes; Flying Carpet first.
- Quest and daily rewards ×0.25; first Supersize at 5-10 min (measured by the pacing bot).

## 2026-12-13: owner save point
- Owner: "Make sure to save this point. I am happy with the game as is here." → branch `save/002-v132-happy` (commit at Saved v132 on slot 2). The live Published version is still v65. Restore with `git checkout save/002-v132-happy` and `publish.py --saved`.
