# Ship rubric

The creative-director scores each line 1–5 in `reviews/round-N.md`, as part of the one combined review (`studio/review-checklist.md`), and justifies each score in one sentence.
**Ship when:** no open BLOCKERs, rubric average ≥ 4.0, and the game-rater's build rating ≥ 8.5. See `studio/PIPELINE.md` Phase 6 for round limits.
Aims for 5s; a 5 should still be rare and earned.

| # | Criterion | 1 = | 5 = |
|---|-----------|-----|-----|
| 1 | **Core loop fun** | Nothing to do after 30 s | Clear, repeatable loop with tension and reward; "one more round" |
| 2 | **Pitch fidelity** | The pitch's chosen elements are missing or only in text | Every element the approved pitch uses is obvious within the first 2 minutes |
| 3 | **Twist is mechanical** | Twist is flavour text | Twist changes decisions moment to moment |
| 4 | **Visual cohesion** | Random colours, default grey, floating parts | Strong silhouette and palette; follows the style guide; reads at a glance in the renders |
| 5 | **Audio** | Silent, or sounds that don't fit | Music loop fits the mood; key actions have sound effects |
| 6 | **Onboarding** | Player can't tell what to do | Intro, sign or tutorial explains the goal in ≤ 15 s; HUD always shows the objective |
| 7 | **Stability** | Errors, stuck rounds, softlocks | Tests pass; no known way to break the loop; works solo and with several players |
| 8 | **Polish and juice** | No feedback on actions | Tweens, particles, camera or UI feedback on every important event |

## Severity tags for issues
- **BLOCKER:** crashes, errors, the game can't be won or lost, an element of the approved pitch is missing, a content-rule problem, anything unfinished (placeholder, TODO, grey default parts).
- **MAJOR:** clearly hurts fun or clarity.
- **MINOR:** polish.
