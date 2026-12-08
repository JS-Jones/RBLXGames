# Round 2 review: creative-director (build v53)

Inputs: round-1 Fix list, `reviews/round-4-qa.md` (v52 plus R4b on v53, all green, lastGoodVersion 53), the "Round 1
fixes check" in `round-1-art.md`, and the v50 renders (hero.png checked).

## Rubric

| # | Criterion | R1 | R2 | Reason |
|---|-----------|----|----|--------|
| 1 | Core loop fun | 4 | 4 | The ramp is now a learnable shot (33 ms left window, 21% of Competent balls) on top of the footprint gamble and the hub's Next Goal. It hasn't been tested with real players, so no 5. |
| 2 | Pitch fidelity | 4 | 4 | The ramp shows up in normal play (1-4 runs per seam game) and the valley now reads as haunted. The Index, shop, crown and Podium only appear after game 1 or with 2+ players, by the staged-onboarding design, so "everything within 2 min" isn't met. |
| 3 | Twist is mechanical | 5 | 5 | Unchanged, and the warm-flag leak is now closed: the tint is sent only within TintRange + slack, and tests prove it. |
| 4 | Visual cohesion | 3 | 4 | Navy sky, blue-slate cliffs, a green table that pops, bone and moon brightest. Ambient ghosts and red Rex eyes sell "ghost". The Skull Gate reads as a skull and the pads no longer compete. The ledge ghosts are small at hero distance. |
| 5 | Audio | 4 | 4 | The KickbackArmed ding is removed and late joiners during the Surge get the right music speed. Nothing else changed. |
| 6 | Onboarding | 3 | 4 | Game 1 no longer shows "BALL N OF 3", LAST BALL now appears at the switch, and the jackpot banner waits for the server ack. Refused beats re-prompt correctly. |
| 7 | Stability | 4 | 4 | All green on v53, 0 rejections and 0 strikes across 7 seam games after the bumper-cooldown fix, and new Models builder coverage. Still no real multi-client session. |
| 8 | Polish and juice | 4 | 4 | The full effect kit, plus a living backdrop and a real ramp payoff with the skull gate. |

**Average: 33 / 8 = 4.13** (the ship bar is ≥ 4.0). **BLOCKERs: none.** Shipping still needs the game-rater's build rating of ≥ 8.5.

## Fix list (only items still worth doing)

| ID | Sev | Owner | Issue | Fix |
|----|-----|-------|-------|-----|
| R2-01 | MINOR | art-director (Phase 7 store art) | The renders still show an empty table, and the default HeroCamera puts the landmark skull off-frame. The store art must sell "you ARE the pinball" in one glance. | Use custom `--shot`s per the pitch's Store art direction: an orb with an avatar on a flipper, one revealed tiered ghost, the Rex in the fog, and the landmark skull with its red eyes in frame. Check the icon and thumbnails at phone size. This replaces the HeroCamera nudge (art check item 5), which is dropped. |

**Not worth the tokens (accepted as is):** extra ball not announced in game 1 (QA, correct behaviour); a refused "Size" Echo
waits for the server fallback instead of re-prompting GROW (rare, under lag only, no softlock); right flipper can't
make the ramp (a left-flipper shot is standard pinball); outlane share 0.58-0.69 (accepted by the Producer); Tar Pit
face-on view unconfirmed (the edge reads; art-director closed it).
