# Round 4 QA: final ship regression (Saved v50)

## Results
- **Full suite on v48:** `--per-file --jobs 3` over 21 files: **89 passed, 0 failed**.
- **Full suite on v50:** 22 files: **94 passed, 1 failed**.
  - The failure was in my new test, not the game. `qa4 monetization off` counted the kit's own Buy calling `Offers.cantAfford`, which does run but is refused because `afford.busy` = not Enabled. I fixed the test to count only the pad click and any offer that goes out.
  - After the fix, `86_qa_m2_money` passes **7/7** on v50. So v50 is effectively **95/95**.
- The split GE files 11, 14, 15, 22 and 24 all fit within the 300 s limit (closes round-3 M-3).

## Test changes (tests/ only)
- `85`: the Goals reward check uses rev 3.3: max($10, min(k × avg, 2% of the cheapest visible pad)). A fresh player gets the $10 floor. A late player (avg $1T) gets 2% of the cheapest pad.
- `85`, new test `qa4 regressions`:
  - The Cliff Belt is bought **OFF**, and the platform is not drained until AUTO is turned on (m-4).
  - The next goal is **REBIRTH** once Cash ≥ the cost, even with gate8 or vortex unbought (m-2).
- `86`:
  - The Auto Carry AUTO choice survives a rebirth (m-1).
  - The can't-afford guardrail test sets `Config.Monetization.Enabled = true` for its case and then restores it.
  - New test: with `Enabled = false` (ids 0), a failed pad click never runs can't-afford, and no offer goes out.
- `88`:
  - Session's own `lifetimeAt` must match per-step sampling within 1 min (m-3).
  - It now also records the rocks used per area at the next gate (F4).

**m-1, m-2, m-3 and m-4 are closed**: their regression checks pass on v48 and v50.

## Pacing (88, model bot with aim, v50)
| $1K | $1M | $1B | $1T | **Rebirth** | Quarry / Cave / Magma / Diamond / Altar | Gaps median / longest | Nets | Goals by Rebirth |
|---|---|---|---|---|---|---|---|---|
| 5.1 | 29.0 | 59.0 | 120.6 | **122.5** (band 110-140 ✓) | 3.1 / 25.2 / 41.7 / 72.9 / 106.9 | 22 s / 478 s | 0 | $13.4B |

The M1 checks (80, 21) also pass: Cave at 22.5 min (model), 27.2 min (careless) and 40.4 min (worst). The longest gap, 478 s, is over the 390 s band (MINOR, game-designer).

**F4: rocks used by the next gate (model bot with aim only).** The unaimed and worst-order runs were not re-measured on v48/v50.

| Area | Used by its next gate | Share |
|---|---|---|
| Edge | 10/45 | 22% |
| Quarry | 154/408 | **38%** |
| Cave | 146/392 | **37%** |
| Magma | 440/888 | 50% |
| Diamond | 590/880 | 67% |

The Quarry and Cave are both below the 45-70% target (game-designer).

F7 (run 3) was not measured.

## Issues
- **BLOCKER:** none. 0 server errors and 0 safety nets in every run. Every remote is validated. Monetization is off while every id is 0, and no offer or prompt ever fires.
- **MINOR (game-designer):** Quarry and Cave reserves (F4 above); the longest pad gap is 478 s.
