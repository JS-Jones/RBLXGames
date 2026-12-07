# Ship rubric

The creative-director scores each line 1–5 in `reviews/round-N.md` and justifies each score in one sentence.
**Ship when:** there are no open blockers and the average is ≥ 3.5, or after round 3, listing the known issues.

| # | Criterion | 1 = | 5 = |
|---|-----------|-----|-----|
| 1 | **Core loop fun** | Nothing to do after 30 s | Clear, repeatable loop with tension and reward; "one more round" |
| 2 | **Roll fidelity** | Some of the six answers missing or only in text | All six answers obvious within the first 2 minutes of play |
| 3 | **Twist is mechanical** | Twist is flavour text | Twist changes decisions moment to moment |
| 4 | **Visual cohesion** | Random colours, default grey, floating parts | Strong silhouette and palette; follows the style guide; reads at a glance in the renders |
| 5 | **Audio** | Silent, or sounds that don't fit | Music loop fits the mood; key actions have sound effects |
| 6 | **Onboarding** | Player can't tell what to do | Intro, sign or tutorial explains the goal in ≤ 15 s; HUD always shows the objective |
| 7 | **Stability** | Errors, stuck rounds, softlocks | Tests pass; no known way to break the loop; works solo and with several players |
| 8 | **Polish and juice** | No feedback on actions | Tweens, particles, camera or UI feedback on every important event |

## Severity tags for issues
- **BLOCKER:** crashes, errors, the game can't be won or lost, a rolled answer is missing, a content-rule problem.
- **MAJOR:** clearly hurts fun or clarity.
- **MINOR:** polish.
