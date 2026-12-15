# QA round 1: Don't Shoot the Pigeons! M1 (Saved v17, slot 4)

Tester: qa-playtester. Every number below comes from real headless runs on **v17** (`scripts/luau_test.py --per-file --jobs 3`).
The tree has moved on since v17 (lobby/shop/Robux, B2 cards: Pigeons/Turret/Cards/Config/Flight/HudSlots changed in
`834de12`). Nothing below has been re-run on that tree. See §4.

## 1. Results: 79 / 83 passed (12 files)
| File | Result | Covers |
|---|---|---|
| 01-04 engineer | 32/32 | flight, dash, rules, cards, boot, meshes, match, balance (as before) |
| 05_qa_static | 9/11 | module loads, World (anchors, < 6000 parts, anchored, idempotent), 28 model builders, 117 Content keys, card text, **HudLayout.check on phone/smallPhone/tablet/laptop/desktop incl. FLAP/DASH/FIRE/ZOOM (clean, ≥ 64 px, on screen)**, HudMath vs the server's yaw/pitch |
| 06_qa_state | 4/4 | MatchRound 1→2, PhaseEndsAt counts down (0:05…0:01), FlockAlive 3→2→1, FlockCrossed, recap payload/line, live score → Crumbs leaderstat + Wins at Results, persistence into match 2, seat rotation, lobby reset, 1000 cap, ability buttons from attrs |
| 07_qa_cards | 15/15 | **every M1 card and upgrade changes server behaviour** (speed, shields, poop range/uses/splat, Dash+ charges/cooldown, Smaller Bird misses at 3.9, Invis 5+2 s once/round, Second Chance per match, reload, bigger/faster shells, splash, radar, double shot, barrage), caps at 20 stacks, maxed cards leave offers, all maxed = no draft |
| 08_qa_edges | 10/12 | turret leaves in Draft, all pigeons leave, pigeon leaves in Draft, fall/reset (no credit), `error` end, Countdown drop, fire spam (1 of 30), role checks, picks outside the offer / twice / cross-side / out of phase / bad types, NaN, no inbound remote carries a hit/score, Guard flags a teleport |
| 09-12 duel + bands | 7/7 | difficulty, reported below |

Every end reason was hit: survived, wipe, turretLeft (leave + AFK), flockLeft, error, plus a Countdown drop (the kit cancels; no `short` match). No softlocks were found, and errors stayed at 0 in every sim.

## 2. Issues (by priority)
| ID | Sev | Owner | Where | Repro | Fix |
|---|---|---|---|---|---|
| QA-01 | MAJOR | gameplay-engineer | `Game/init.luau:131` onJoin | A real mid-match join: the kit's `join()` calls `Rounds.enter` → `Match.join` (spectate + pending), **then** `onJoin` → `Pigeons.setup` resets it to `free`. The joiner free-flies in the lobby state until the next Draft (08 test 4 fails; the engineer's test hid it by calling `Rounds.enter` again) | In onJoin, only `setup` when Role is nil, or re-apply spectate if the player is in `pending` |
| QA-02 | MAJOR | gameplay-engineer | `Config.Rounds.lateJoinUntil 150` / `Match.join` | A join after 150 s or after round 4 never gets `onEnter`, so the player stays `free`. FreeMax covers the whole field, so they fly over the live match as an unhittable bird the turret can't shoot (08 test 5: round 8 → `free`) | Any join while `M.active` → `toSpectate("spectate")`, and keep the free box behind the Start nest during a match |
| QA-03 | MAJOR | ui-engineer | `View/PigeonView.luau:103,126` | Radar Ping sets `RadarPingAt` and sends `radar`, but PigeonView hides invisible pigeons from the turret no matter what. The upgrade does nothing for the turret (GDD §8: a red outline for 1.5 s) | For the turret: show invisible pigeons with a red Highlight while `now < RadarPingAt + Config.Turret.RadarFlash` |
| QA-04 | MAJOR | gameplay-engineer | `Game/Bots.luau` stepAimer | The bot turret is weak because of the bot, not the numbers. See §3 | Lead with the true intercept (closing speed plus the 17-stud barrel) on the horizontal velocity, as `smartMatch` in `tests/10` does |
| QA-05 | MAJOR | gameplay-engineer | `Game/Shells.luau:409-417` | Shells test the segment [tPrev, tNow] against the pigeon at tNow. At the sim's dt 0.25 a **perfect** shot misses 38 % (lateral) or 18 % (approach), so the balance sims are noise | Use relative motion: test segment (a − pPrev) → (b − pNow) against a sphere at 0 (keep each actor's previous position). That also fixes live hitches. Or run the sims at dt ≤ 0.1 |
| QA-06 | MAJOR (ship) | gameplay-engineer | `Config.Guard.Enforce = false` | A 500-stud blink is flagged but not stopped. The goal check trusts the client position, so a speed hacker crosses and gets paid | Flip Enforce after the planned live session shows 0 false flags. This must be done before ship |
| QA-07 | MINOR | audio-composer | `src/shared/AudioIds.luau` missing | The game is silent. `UI/Ctx` waits 2 s for AudioIds and 1 s for ImageIds before any HUD shows | Add the stub (all 0) now. ImageIds stub too (art-director) |
| QA-08 | MINOR | ui-engineer + game-designer | `UI/HudMath.luau` POINT_KEYS, `Content.Pops` | `turretFled` +25 pops as a bare "+25" | Add `turretFled = "TurretFled"` and Pops text |
| QA-09 | MINOR | gameplay-engineer | `Match.join` | A friend joining 2 s into the round-1 Draft waits about 50 s for round 2 | Join the current Draft if the phase is Draft and time is left (send the offer then) |
| QA-10 | MINOR | gameplay-engineer | `Draft.allPicked` | A pigeon who leaves mid-Draft keeps its offer, so the "all picked +1 s" early end never fires (the draft waits the full 10 s) | Drop leavers' offers in `Match.leave` |

Audio section: there are 38 distinct `Ctx.sound` names and the music switches on KitPhase (Lobby/Match). With no AudioIds module everything is silent but safe. Volumes can't be checked until ids exist.
Onboarding: the intro, the FLAP/DASH hints at the gate drop and the turret aim hints per device are all wired. The Content keys exist.

## 3. Difficulty (GDD §3) and why the bot turret is weak
| Metric (target) | Bot aimer, dt 0.25 | Smart aimer, dt 0.25 | Smart aimer, dt 0.1 |
|---|---|---|---|
| Wipe 40-50 %, flock 1 | 0/6 (0 %) | 0/6 | 2/3 (67 %) |
| Wipe, flock 3 | 2/6 (33 %) | 4/6 (67 %) | 3/3 (100 %) |
| Wipe, flock 6 | 2/4 (50 %) | 1/4 (25 %) | - |
| Hit/shot, even bots (25-33 % duel) | 4 % / 17 % / 31 % (f1/f3/f6) | 36 / 38 / 31 % | 51 / 73 % |
| Lone pigeon: median round 5+, wins 45-60 % | median 10, wins 6/6 | median 10, 6/6 | median 3, 1/3 |
| Straight bot out by R3 (≥ 85 %) | 10/12 (83 %) | - | - |
| Sweep share of outs (≤ 5 %) | 0 % | 0 % | 0 % |
| Match length (5-7 min incl. ~0.6 lobby+results) | 4.6 / 3.8 min (f1/f3) | | |
Route bots (no dash), flock 3, smart aimer: 4/4 wipes, 57 % hit. Crossing time with no cards was not measured this round (engineer's flight tests only).

**Duel, one shell at a pigeon in the open at 80-160 studs (tests/09).** Live numbers: speed 150, hit radius 2.2 + 1.5 + 0.5 = 4.2, muzzle 17 out.

| Aim and target | dt 0.25 | dt 1/30 |
|---|---|---|
| Perfect intercept vs a steady pigeon | 62-82 % | **100 %** |
| Bots aimer vs approaching steady | 52 % | **35 %** |
| Bots aimer vs even (50 % sideways dash) | 28 % | 20 % |
| Smart aimer vs steady | | 95-100 % |
| Smart aimer vs even | 30 % | 42 % |
| Any aimer vs a square-wave bob (vy +30/−16), instantaneous-vy lead | 0 % | 0 % |

Real Flight holding a height settles to vy ≈ 0, so the bob only matters for low, hopping bots.

**Why:**
1. The aimer's lead time is `|p − pivot| / speed × U(0.8, 1.1)`. It ignores the closing speed and the 17-stud barrel (0.11 s, about 4.8 studs at 42 studs/s, which is more than the 4.2 hit radius), so it overshoots pigeons coming toward it.
2. At dt 0.25 the hit test compares the shell against the end-of-tick pigeon position (up to 10.5 studs off), so the sims are noisy.
3. Even-bot dashes halve any aimer's hits.

Cover is not the limit: the aimer still gets about 4.5 shots per round.

**For the designer:** the shell itself is very lethal (a competent aimer hits 95-100 % of non-dodgers). With a real-skill turret at live-like dt, flocks 1 and 3 are wiped 67-100 %, which is **above** the band, not below. Don't buff the turret. Fix QA-04 and QA-05 first, then re-measure (10 seeds per flock size at dt 0.1). Likely tuning knobs that keep 1 shot / 2 s fixed: Dash cooldown 3.0 → 2.0-2.5 (dodge every shot), small-flock shields, cover gaps or density in the mid-field, and the hit tolerance 0.5 → 0.

## 4. Tree changed after v17 (not tested)
Since v17 these changed: `Pigeons` (+405 lines), `Turret` (+158), `Cards` (no milestone argument; B2 cards), `Flight.live`, `Guard`/`Bots` mods, `HudSlots` (+ShopBtn, StoreBtn, Ready), `HudMath`, and new `UI/Shop` and `UI/Preview`. Owners `Game/init.luau`, `Match.luau` and `PigeonView.luau` did not change, so QA-01, QA-02 and QA-03 still stand. `tests/07` calls `Cards.offer` with a trailing milestone argument, which is now ignored, so its cap assertions may see M2 cards. Re-run the full suite on the next Saved version. The HUD check (05) must pass with the new TR/BC slots.

## 5. Balance v2 re-run (Saved v28, `--affected`: 07, 10, 11, 12 = 20/20 after the asserts were updated)
07 now asserts the v2 numbers: reload floor 1.0 (5 stacks max), radius cap 2.5, speed cap 240, splash 4 → cap 8.5. The hit-radius tests derive from `Rules.hitRadius`, because the tolerance is now 0.35 and the shell r 1.3.
Bands at dt 0.1 (4 seeds each), with the `human` turret from Bots (the tuning target) and the QA `smart` aimer as a ceiling:

| Turret / pigeons | Flock 1 wipe | Flock 3 wipe | Flock 6 wipe | Hit/shot (f1 / f3 / f6) | Pigeons out by R3 |
|---|---|---|---|---|---|
| human / even | 1/4 (25 %) | 2/4 (50 %) | 2/4 (50 %) | 12 / 32 / 32 % | 1/4, 6/12, 16/24 |
| smart / even (ceiling) | 3/4 (75 %) | 3/4 (75 %) | 4/4 (100 %) | 51 / 54 / 55 % | 2/4, 9/12, 21/24 |

- **Other pigeon bots:** human vs straight, flock 3: 3/4 wipes (75 %), 46 % hit, only 4/12 out by round 3 (target ≥ 85 %). Smart vs route, flock 3: 4/4 wipes (100 %).
- **Against the targets:** flocks 3 and 6 sit inside the 40-50 % band. The lone pigeon is just under (25 %). The straight-bot "out by round 3" metric is low (33 %).
- **Ceiling vs the advisor's ≤ 70 % cap:** the ceiling is above it (75-100 %). With 4 seeds that is weak evidence; run 10 seeds before tuning.
