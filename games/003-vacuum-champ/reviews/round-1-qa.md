# QA round 1: game 003 Escape the Vacuum Champ (M1 core, Saved v11, slot 3)

## Test results (all run on a real headless server, `luau_test.py --version 11 --per-file --jobs 3 tests/*.luau`)

**RESULT: 52 passed, 6 failed (7 files).** All 6 failures are real bugs or out-of-band numbers, listed below.

| File | Pass / total | What it covers |
|---|---|---|
| `05_engineer_core` (engineer) | 13/13 | boot, jab, slip, bin/steer/OUT, rescue+clutch, glove→teamWin, decay, shrink, shove, payout, Self-Eject, leave |
| `06_engineer_sim` (engineer) | 2/2 | bot sims (they pass, but the rounds end at 7-8 s: see VC-QA-01) |
| `10_qa_load` | 4/5 | every module loads (Shared, Game, World, Lib server side, HudLayout/Format, HudSlots/HudMath); World anchors, **577 parts** (den 320), all anchored, idempotent; 21 Models builders (PrimaryPart, Nozzle 47 parts); 120 Content keys; **HudLayout.check(HudSlots) = empty on phone, smallPhone, tablet, laptop, desktop**. FAIL: AudioIds missing |
| `20_qa_state` | 11/13 | lobby/phase timer, a full 180 s round (bells 1→2→3, shrink, +25/+25/+50, results, payout = expected, Popcorn saved across a rejoin), next round resets everything, lives 2→1→0→OUT with attributes and events, slip cap 20, haymaker whiff→GASSED, latch (far / ragdolled / knockdown / 0.2 s tap denied, 0.4 s hold works), knockdown frees bin without clutch + 5 s flop + Rage + dented glove, team win pays binned and OUT players, binned + late joiner shrink, SNIFF after 10 s in the sofa gap, AFK payout. FAIL: double `out` event, Bell2 lighting never applied |
| `30_qa_exploits` | 9/11 | bad remote args rejected, Action/Shove spam limited, Self-Eject once per round (clutch/knockdown blocks, resets next round), leave+rejoin keeps lives, everyone leaves, 0 players, late join after 120 s waits, latch guard turn, 4-bot score sanity. FAIL: Spot10 live in M1, patrol walks onto the armed zone |
| `40_qa_robux` | 9/9 | catalog, packs granted once per PurchaseId + ledger survives rejoin, Starter Bundle (no multiplier, Day One title), Self-Eject receipt (eject once, replay no-op, banked credit), EjectUse with id 0 = `soon`, Extra Life 3 lives once per round, VIP+Double x2.5 payout, Popcorn Party queue, RobuxBuy id 0 = `soon` without a prompt |
| `50_qa_difficulty` | 3/4 | realistic-bot sims (below). FAIL: current Config outside every measurable band |

Not run / not applicable in M1: Shop can't-afford guardrails, milestones, prestige and Offers (not enabled in `KitConfig`, all M2). Audio checklist: there is no `design/audio.md` and no `AudioIds`, so nothing is triggered; the client stays silent safely (`App.luau:71` pcalls `Sfx.Init` with `{}`). Time between captures was not measured.

## Difficulty (the top issue)

**Bots** (`tests/50_qa_difficulty.luau`, test-driven, dt 0.1): each reacts to a tell after a seeded 0.35-0.7 s, misses 15% of tells, dodges the wrong way 10% of the time, moves at 16 through `Bots.moveVirtual` (blocked by Solid, no walking through furniture), only runs when he hunts them within 18 studs, and keeps cranking until he is 11 studs away. Roles: solo = crank then lure; 4p = crank/lure, co-op cranker, rescuer, popcorn. 20 seeds each.

| Run | Team win | Champ wins (allOut) | Captures / player / round | Caught at least once | First knockdown (median) | Rounds with a KD | Slips / player | Rescues / 4p round |
|---|---|---|---|---|---|---|---|---|
| **CURRENT solo** | **100%** | 0% | **0.00** | **0%** | **7 s** | 100% | 0.0 | - |
| **CURRENT 4p** | **100%** | 0% | **0.00** | **0%** | **7 s** | 100% | 0.0 | 0.0 |
| Engineer `mixed` / `novice` 4p (8 seeds) | 100% / 100% | 0% | 0 / 0 | - | 8 s (one 42 s) / 7-45 s | 100% | - | - |
| Chase only (glove ignored), solo | 0% | 50% | 1.35 | 80% | - | - | 2.0 | - |
| Chase only (glove ignored), 4p, 180 s | 0% | 0% | 1.01 | 74% | - | - | 1.4 | 2.4 |
| **QA proposal A**, solo | 60% | 40% | 1.35 | 95% | 42 s | 60% | 1.1 | - |
| **QA proposal A**, 4p | 90% | 0% | 0.94 | 55% | **56 s** | **90%** | 0.4 | **2.2** |
| A without the swing rule (Config only), 4p | 100% | 0% | 0.41 | 33% | 37 s | 100% | 0.2 | 0.9 |
| A without the combo changes, 4p | 70% | 0% | 0.95 | 49% | 48 s | 70% | 0.4 | 2.5 |

GDD §2 targets: first knockdown at 4p median 40-80 s and in ≥85% of rounds; ≥75% caught once; slips 2-6; rescues ≥2. Team-win bands (20-30% solo, 35-45% at 4p) assume 3 knockdowns, so they can only be measured in M2. With `KnockdownsToWin = 1`, the M1 "team win" is the first knockdown.

**Cause.** The chase itself is close to the target: without the glove, 74-80% of players are caught and solo players lose 50% of rounds. The glove ends every round at about 7 s, before he ever reaches anyone:
1. The armed zone fires on any state except BELL/KNOCKED_DOWN/FLEX (`Gloves.luau:221`), and his **patrol walks straight across it**. Patrol only skips *goal nodes* inside an armed zone (`Nozzle/init.luau:542`), not the path between nodes. He starts at (-60, 5), the zone is at (-10, 27), and the crank is 72 studs from the spawn: walk 4.5 s, crank 2 s, and he patrols onto the zone at 7 s with nobody luring (confirmed by `30_qa_exploits` "patrol never walks onto an armed zone").
2. Even with a lure, HUNT ignores zones, so kiting him across a 12 x 12 pad takes no skill and carries no risk.
3. The capture combo can't land. A landed Jab ragdolls for 1.0 s, but `PunchTime` 0.4 plus the Suction tell 0.6 = 1.0 s, so the target is up just as the suction starts, and a free player (16) outruns the Normal pull (10). A Haymaker knocks the target about 20 studs from the gloves, out of suction range. The suction opener window is `dist > 12 and ≤ 0.9 x range` (`Rules.luau:122-126`): that is empty solo (10.7) and 12-12.6 at 4p. So nearly every capture comes from a missed tell.

**Proposal A** (prototyped in the test with Config overrides plus two small wrappers; the numbers are above):
- **Rule (code, gameplay-engineer):** the armed zone fires only when he **throws a punch while his root is on the zone** (state ATTACK, punch resolved), not when he walks over it. The lure becomes "bait him into swinging on the gold pad, then slip": a skill with real risk, tied to the Slip loop. This also fixes the patrol bug for free. Also make patrol route around armed zones, as the GDD says.
- **Crank:** `Config.Scaling[*].crank` solo 2.0 → **8.0**, 2-8 players 3.0 → **10.0** (2 crankers with +50% = 6.7 s). `Gloves.Decay` stays 0.10.
- **Combo:** `Attacks.Jab` ragdoll 1.0 → **1.5**, knock 20 → **12**; `Attacks.Haymaker` ragdoll 1.5 → **1.8**, knock 40 → **24**; `Nozzle.PunchTime` 0.4 → **0.2**; a new `Attacks.Suction.followTell = 0.3` (the tell for the follow-up suction after a landed punch, when the target is ragdolled; the opener keeps 0.6).
- Rejected levers (measured): a bigger suction range (18/24) plus pull 12 made solo *easier* (fewer punches, so fewer combos: caught 30%); hunt 16.5-17 made little difference with these bots; crank 6/8 gave a solo KD median of 29 s.
- Still outside the bands with A at M1: caught at least once 55% (the round ends at the first KD; the full-length chase gives 74%) and slips 0.4/player. Both should rise in M2 when 3 knockdowns stretch the round. The game-designer should re-measure then. With A, solo is 60% win / 40% loss for one glove.

## Issues (prioritised)

| ID | Sev | Owner | Where | Repro | Expected fix |
|---|---|---|---|---|---|
| VC-QA-01 | **BLOCKER** | gameplay-engineer + game-designer | `Gloves.luau:221`, `Nozzle/init.luau:542`, `Config.luau:97-104,116-121` | `50_qa_difficulty` CURRENT: every round, solo and 4p, ends by `teamWin` at 7 s with 0 captures, 0 slips, 0 rescues. The [USER] rule "danger must be real" fails. | Apply proposal A above (swing-only zone, patrol avoids armed zones, crank 8/10, combo numbers, `followTell` 0.3), then re-run `50_qa_difficulty`. The game-designer confirms the M1 bands (first KD 40-80 s) and updates GDD §15. |
| VC-QA-02 | MAJOR | gameplay-engineer | `Nozzle/init.luau:542` (stepPatrol) | `30_qa_exploits` "patrol never walks onto an armed zone": arm the glove, protect the only player, set PATROL, and a knockdown happens from PATROL with nobody luring. | Check the segment toward the next patrol node against armed zones (`Nav.waypoint` avoid), or the swing-only rule from VC-QA-01. |
| VC-QA-03 | MAJOR | gameplay-engineer | `Rules.luau:122-126`, `Config.luau:97,102-104` | Code read plus sims: a landed Jab never leads to a capture (ragdoll 1.0 = PunchTime 0.4 + tell 0.6); the solo suction opener window is empty (12 < d ≤ 10.7). | Combo numbers from proposal A; the opener range could be measured from the floor head rather than the gloves. |
| VC-QA-04 | MAJOR | gameplay-engineer | `Popcorn.luau:91` (load) | `30_qa_exploits` "Spot10 never goes live": the M2 Trophy Room spot is live in 37 of 40 checks. Once live it can't be reached (Tiny gate) or eaten, so 1 of the 4 piles is gone for the whole round. | Skip spots with attribute `M2 = true` while `Config.M1` (the world-builder's note). |
| VC-QA-05 | MINOR | gameplay-engineer | `Bells.luau:27-28` | `20_qa_state` "bell 2 applies the Bell2 lighting preset": `Sky.Apply` is never called because Bells checks `Sky.apply` (lowercase), so the bell lighting change is silently skipped. | Call `Sky.Apply(preset)`. |
| VC-QA-06 | MINOR | audio-composer / gameplay-engineer | `src/shared/AudioIds` (missing) | `10_qa_load` AudioIds: contract §11 lists an M1 "AudioIds stub"; it doesn't exist. Safe (silent), but the M1 playtest has no sound. | Add the stub (`return {}` or the synth ids) so the client's `Ctx.AudioIds` resolves; full audio in M2. |
| VC-QA-07 | MINOR | gameplay-engineer | `Bin.luau:223` + `Game/init.luau:253` | `20_qa_state` lives test: at 0 lives `markOut` runs twice (the kit `onOut` hook, then `Bin.empty`), so the `out` event, `toLobby` and `Sizes.apply` fire twice. | Guard `markOut` with `if a.out then return end`, or drop the call in `Bin.empty`. |
| VC-QA-08 | MINOR | gameplay-engineer | `Game/init.luau:302` (onCharacter) | Code read: a character death that isn't grabbed (only possible with an exploit, since the reset button is disabled in rounds) respawns at DenSpawn with 3 s protection, a free escape from a chase. Leaving while binned also clears the bin with no life lost (`onLeave`). | On a mid-round respawn, put the player back at the last position (not DenSpawn) without protection. Low priority. |
| VC-QA-09 | MINOR | world-builder | `World/Den` Nav | `10_qa_load` prints 53 nav nodes against the contract's 30-50. Harmless (no stuck rounds, 0 hops in the sims). | Note it in the contract or prune. |

## Play-through notes (code read, no issue unless listed)
- Join → Locker Room → auto entry → den drop; `FirstArrow` tip. M1 has no shop/modifier card (M2), as planned.
- Mobile: ACTION, SHOVE and BinPad (< > EJECT) are touch buttons and bound HudLayout slots. EJECT hides while the product id is 0 and there is no credit (`Controls.luau:12`). `AbilityBtn` is an M2 slot with no binding yet.
- OUT players are sent to the lobby with nothing to do until results (Dust Bunnies are M2). Acceptable for the playtest.
- The twist (Bell 2 → Small, gaps + SNIFF) works in tests. The bots don't use gaps, so its effect on the numbers is not measured.
- No softlocks seen: every Nozzle state has a failsafe (code read). The CURRENT difficulty batches had 0 round errors, and the engineer sim reports 0 stuck. Stuck counts were not added up in the QA sims.
