# QA round 3: Mega Ball Drop, full game rev 4 (Saved v40, test slot 5)

Tester: qa-playtester. Every number here comes from real headless runs on v40 (slot 5, place 121635570982727).
The old QA tests 50-85 targeted the deleted M1 APIs. They are rewritten as 50, 60, 70, 75 and 80, and 85 is deleted.

## 1. Test results: 84 / 86 passed

| Run | Files | Result |
|---|---|---|
| A | 10-17, 20 (engineer) | **51 / 51** |
| B | 50_qa_boot_world, 60_qa_state_tutorial | **14 / 14** |
| C | 70_qa_exploits_flows | **6 / 8** |
| D | 75_qa_systems | **10 / 10** (after 3 fixes to my own tests: cooldown float, the Supersize rate limit, the Jump 10 maths) |
| E | 80_qa_pacing (measure only, no band asserts) | **3 / 3** |

Both failures are real bugs: QA-15 and QA-19.

There was also an ad-hoc probe, not in `tests/`. It checked live roll wins against the expected Σ p(max rings): Mid-tower 2 won against 2.2 expected, and the Top 4 against 3.2. **The roll is correct.**

## 2. Measurements (pacing is being retuned, so none of these fail a test)

**60-min bot** (walk on the anchors, Super Jumps, 10% AFK):

| Metric | Measured | Target |
|---|---|---|
| Mid unlock | 3.0 min | 1.5-3 |
| High unlock | 6.0 min | 3-6 |
| Extra High unlock | **12.4 min** | 8-12 |
| Really High unlock | **23.3 min** | 15-22 |
| Crazy High unlock | 36.1 min | 28-38 |
| Sky High unlock | 51.1 min | 45-60 |
| 20th upgrade | **3.8 min** | 5-8 |
| 1st Supersize | **28.8 min** | 35-50 |
| Longest gap with nothing new | **138 s** | ≤ 60 |

**Trip times** (they include the slide) climb from F1 18.1 s to F7 28.3 s. The sheet target is Low 9-12 s. The slide alone is 7.0 s from Low and 18.5 s from the Top.

**Walking climb at unlock:** 4.6-9.9 s on every floor (target ≤ 11 s). OK.

**Difficulty: jackpot rate from your top floor** (target 1 in 15-40):

| Floor | Live trips | Probe |
|---|---|---|
| High | 0 / 60 | not run |
| Crazy High | 1 / 60 | about 1 in 55 |
| Top | 0 / 60 | about 1 in 30-37 |

**Below the band on mid floors** (QA-17).

## 3. Bugs (by priority)

| ID | Sev | Owner | File:line | Repro | Expected fix |
|---|---|---|---|---|---|
| QA-15 | **BLOCKER** | world-builder + gameplay-engineer | `src/server/World/init.luau` (no `SupersizePad`); `src/server/Game/Goals.luau:424-455` | `75 :: supersize entry point`. With 50M Tickets at Speed 20, 35 or 65 the next goal is always "Upgrade ballValue", and the world has no `KitAction=Supersize` prompt. The client only opens the panel from that prompt or a "Supersize" goal, and Goals drops the Supersize goal once you can afford it (`balance < cost`). | Build the contract §5 `SupersizePad`. Put Supersize ahead of cheap upgrades once it's affordable. |
| QA-19 | MAJOR | gameplay-engineer | `src/server/Game/Jump.luau:57-64, 96-104` | `70 :: teleport onto a high Jump Pad`. Teleport onto pad W4 with a stack, then call SuperJump before the 10 Hz poll samples you. The jump credits climbed 167 and **deck 6 is entered without climbing.** | In `request`, `Trips.sample(p, hrp.Y)` first. In `land`, credit only `y − max(tripMaxY, pad(from).Y)`. |
| QA-17 | MAJOR | game-designer | gdd §2; `Config.Jackpot` | Section 2: High is 0/60 and Crazy High about 1 in 55, against a target of 1 in 15-40 | Raise `Per` on mid floors, or count the sum of rings rather than the most on one ball |
| QA-18 | MAJOR (pacing) | game-designer | gdd §2 | Section 2: a 138 s gap with nothing new, Supersize at 28.8 min, a fast 20th upgrade, and Low trips of 18 s that include the 7 s slide | Retune (already in progress). Decide whether the slide counts toward trip targets. |
| QA-16 | MINOR | world-builder | `src/server/World/init.luau` | No `HypeMeter` model (contract §5), so `client/Events.luau:184` waits 30 s and gives up. The HUD bar still works. | Build it, or drop it from the contract |
| QA-20 | MINOR | ui-engineer + game-designer | `src/client/Abilities.luau:226`; `Content.AbilityUsed` | Lucky Cup "charged", or Ball Burst / Mega Split "pending", show **"Rings already slowed!"** | One refused string per reason |
| QA-21 | MINOR | gameplay-engineer (Kit) | `lib/Kit/Server/Currency.luau:81-88` | `70 :: balances`. Two 1e308 credits give a balance of `inf`, which breaks the JSON save. Negative, NaN and inf credits are refused correctly. | Refuse a credit when the sum isn't finite, or clamp it at 1e300. Normal play can't reach this. |

Things checked and found OK:
- Spam and bad arguments on all 7 remotes: rejected or rate limited.
- Teleporting up the stairs is blocked by the climb check.
- Exactly one slam per drop.
- Saves persist, and an M1 blob migrates (goldRing 4 → ringReach 4, tutorial 3 → 1).
- Leaving mid-fall credits the landed balls (1,359).
- Leaving mid-slide, mid-jump or on a station, and dying mid-slide, all leave no softlock.
- 0 → 4 → 0 players runs clean.
- Ring Slow is server-wide (τ rate 0.40 for 20 s), the event is broadcast, and a second slow is refused.
- The tutorial: trip 1 waits 1.2-6.1 s, is steered into ×6 and pays ≥ 60. Trip 2's jackpot (10-18K) arrives on the first try in 4 of 4 runs. Jump unlocks after 9 Low trips.
- Golden Hour comes every 305 s with no payout (the kit sends `Results`, and the client doesn't mount it).
- Daily: 3 of 3 challenges done.
- Supersize resets and keeps exactly the right things.
- Audio: all 12 batch-2 IDs are **Approved**. Every planned SFX is triggered, music is Main at 0.35 with a 30% duck and a FEVER speed-up, and volumes are 0.15-0.9.

## 4. Owner-ask checklist (Gate A / Gate C / notes)

| Ask | Status |
|---|---|
| 10 named floors, backdrop sky → moon → space | Present |
| A moving gem ring per floor, each at its own speed, stacking ×(1+n) | Present (rings test) |
| Stairs on both sides, **continuous** (stairs note) | Present. 264 treads per side, 0 breaks, rise 1.00. Renders: `reviews/renders/qa3/stairsW*.png`, `stairsE*.png` |
| Slide back, scaled, with an entry on every floor, ending by the Pile, plus SKIP | Present (7.0-18.5 s rides; exits ≤ 14 studs from the Pile) |
| Unlimited balls | Present (Strength 40 = 80 balls, ×w badges) |
| AFK Treadmill, Bench and Jacks; Jump unlocks at Mid's Speed and skips floors | Present |
| Bin values on the bins, updating with upgrades | Present (×43.75 at Bin Power 4) |
| 5 abilities, Mega Split the priciest (50M); tools on hold | Present |
| Giant two-arm carry, no PvP, others' balls visible | Present |
| A Frenzy meter (Hype) rethemed | HUD bar present, world meter missing (QA-16) |
| "More addictive" | Daily, FEVER, Golden Hour present. **Supersize can't be reached (QA-15)** |

Renders (v40) are in `reviews/renders/qa3/`: hero, hero_alt, top, side and iso views, both stairs plus their floor 1-2 close-ups, the slide, the gym, and the play cameras (spawn, pile, deck1, fallmid, top).
