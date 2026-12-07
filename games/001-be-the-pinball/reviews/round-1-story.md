# Round 1: story and onboarding review

Reviewer: narrative-designer. Build checked: current `src/` (check.sh: 0 errors, 0 parse errors).

**What passed:** every `Content.*` key the code uses exists (I checked all chained keys in `src/`, plus the aliased
`Boards` tables). No hardcoded player-facing English in `src/client/UI` or `Hunt/Tutorial.luau`; the only literal
`.Text` values are the `"x1"` placeholders, which get overwritten. The intro has 3 lines and 12 words, shows in 4 s, and
can be skipped at 3 s. All 14 signs from story.md are built (the Rim, the table ledges, the Nest Skull carving in
`Models/TableKit`, the Nest room, and the flask tags in `Hunt/Flasks`). Every game-1 rule is backed by code: no best, no
NEW BEST, a Shop Next Goal, and silent unlimited kickbacks until the bonk. The text is family friendly.

## Issues

| # | Severity | Owner | Issue | Fix |
|---|----------|-------|-------|-----|
| S1 | Medium | ui-engineer | After the Echo bonk, `TableRules.endGame1Kickbacks` sets Balls to 1, so the next drain ends game 1. Nothing tells the player. Until now every drain said "BALL SAVED!", so a sudden GAME OVER feels like a bug. | Right after the `RexEchoBonk` banner (and also when the Balls attribute drops to 1 in game 1 through the server fallback), queue the banner `Content.Banners.Game1LastBall` ("LAST BALL! Go for a HIGH score!"). The key is added. |
| S2 | Medium | ui-engineer | Game 1 always plays as one ball, but `BallReady` shows "BALL 1 OF 3" (`Events.luau` ~l.109). That promises 3 balls that never come. | In game 1 (`p.game1` or `g1()`), skip the `Banners.BallNumber` banner. The Launch prompt covers that moment. story.md's text policy is updated. |
| S3 | Medium | gameplay-engineer + ui-engineer | Refused GROW: `Tutorial.stepFlask` fires `promptDone("Potion")` and `prompt("Giant")` as soon as the ball touches the flask, before the ack. If the server refuses, "GIANT! Now BONK the Ghost Rex!" stays up for up to 6 s while the ball is normal size. The new flask gets no "Grab the GROW potion!", because both `S.promptShown` (Tutorial) and `shownPrompts` (Events) already hold `Potion`. | On a `TutorialAck {step="Grow", ok=false}`, call `promptDone("Giant")`, then clear `Potion` and `Giant` from both shown-sets so the re-armed beat prompts again. Fix the Events comment "its prompt stays up", which is wrong. A refused Catch should also clear `Footprints` so the re-armed Raptor prompts again (Low). |
| S4 | Medium | ui-engineer | Refused Echo bonk: the client's `RexEchoBonk` already showed "BONK! REX JACKPOT +25,000" with confetti. If the server refuses, the Echo comes back and no points are paid, so the text promised a reward that never came (it happens under lag). | Show the bonk banner on `TutorialAck {step="Echo", ok=true}`. Keep only the shake, sound and stars on the local `RexEchoBonk`. |
| S5 | Low | gameplay-engineer | "+1 BALL!" (an Egg Nest reward, shown in game 1) is wiped if it was earned before the Echo bonk, because `endGame1Kickbacks` sets `ballsLeft = 1`. The pop promised a ball the player never gets. | Clamp to `1 + run.extraBalls` instead of 1. Otherwise story.md has to hide the +1 BALL pop before the bonk. |
| S6 | Low | game-designer | GDD l.1051 still says "3 balls of free play bring game 1 to 3.5-5 min", but the code ends game 1 on the first drain after the bonk. | Sync the GDD timing text with decision 18 and `endGame1Kickbacks`. |
| S7 | Low (fixed) | narrative-designer | The challenge name "Light R-O-A-R twice in 1 ball" was 29 characters, over the 28 limit. "Bring a brolly." and "favourite" are UK words, which most Roblox kids won't expect. | Fixed in `Content.luau`: "R-O-A-R twice in one ball", "Bring an umbrella!", "favorite". |
