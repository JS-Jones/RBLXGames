# Round 2 QA: Rock Tycoon M1 (Saved v35)

Full suite: `luau_test.py 005-rock-tycoon --version 35 --per-file --jobs 3 tests/*.luau` →
**RESULT: 48 passed, 0 failed (11 files).**

## Round-1 fixes: verified
| ID | Check (all ran on v35) | Result |
|---|---|---|
| B-1 | tests/60 "first buys" + "every M1 pad": after each of 28 buys, `Pad_<id>` is gone at once (renamed `_Bought`, sinks). No two live pad models share a spot after any buy. 1.5 s later there are 0 `_Bought` leftovers and the pad models exactly equal the visible pads. | PASS (stale 0, stacked 0, leftovers 0) |
| M-1 | Guide "fill" stays at 2/3, ends on a full pack, then "pack5". It never comes back after the pack is emptied (saved). | PASS |
| M-2 | After pack5 the step is "next". Its `GameState.guidePad` always names a pad model in the world. Following the arrow buys 7 pads, then the step is "area1" with `Pad_area1` present, then "mineIron". | PASS (0 problems) |
| M-3 | `Pads.bindPrompts` (PromptTriggered → `Pads.buy(P, PadId, "click")`, so distance, funds and rate are validated). | Code review only: PromptTriggered can't be fired headlessly. Needs one manual check in a live session. |
| M-4 | Stage-4 aim accepted at ≥ 1.15 (tests/12). | PASS |
| m-1 | `Content.Solo.Taken`, `Guide.BuyBackpack`, `Guide.BuyNext` exist. | PASS |
| m-2 | Loading the tank sends the `TankLoaded` event and no server Toast with Mining.TankLoaded / TankFull / SafetyNet.Toast. | PASS |
| m-3 | Every vein model resolves to its Anchors entry. Standing at the client's edge (reach + radius − 0.5) in 8 directions, the server never says "far" (55 veins). | PASS |
| m-5 | Bot walks from the vein. The model bot reaches the Cave at 26.9 min (was 26.0). | PASS (pacing below) |
| m-8 | Standing on gate1 with $0, then given $12, buys it with no step-off. | PASS |

## Pacing (v35)
| Metric | Band | Model (aims) | Model (no aim) | Careless |
|---|---|---|---|---|
| First 3 pads | ≤ 60 s | 29 s | 32 s | – |
| $1K | 4-6 min | 4.8 | 6.3 | 6.7 |
| Pads by min 5 | ≥ 12 | 14 | 13 | 13 |
| Quarry / Cave | 3 / 25 min | 2.9 / 26.9 | 3.9 / 36.1 | 4.3 / 33.7 |
| Gap median / longest | ≤ 100 s / ≤ 6.5 min | 19 s / 184 s | 25 s / 185 s | 22 s / 330 s |
| Safety nets | 0 | 0 | 0 | 0 |
| Trek (Quarry, full pack) | 45-200 s | 45 s at the bridge, 50 s at the end of stage 2 | | |

## Remaining
- **MINOR (game-designer):** these round-1 items are still open by design. m-6: the trek is at its 45 s floor. m-7: the finite rocks aren't felt in M1 (162-218 of 800 Quarry rocks used by the Cave Door). m-4: the Mine/RockBreak sound IDs are still 0. Client hooks exist; owner is the audio-composer.
- **M-3:** needs one manual check of the Buy prompt in a live session (Producer).
