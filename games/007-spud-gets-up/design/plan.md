# Game 007 plan: Spud Gets Up

Locked 2026-12-30. The owner waived all gates and gave us full control, so this is the record, not a request. The game itself is in `pitch.md`.

## The game in short
You're Spud, a potato who sat so long he rooted into his chair. You fork a few midnight cakes to your mouth. Then the last cake turns out to be mouldy, Mum's note says "I'VE GONE UP. FOLLOW ME", and you haul yourself, chair and all, up a house that never ends. It's very hard, falls are real, and there are no checkpoints. It looks cute; the higher you climb, the more you learn about what happened to the family. At the top you plant yourself beside Mum, and a new sprout takes the chair (rebirth).

## Build order
The fork comes first: it's the whole game, and the biggest risk.

| Milestone | What gets built | Done when |
|---|---|---|
| **M0: fork test** | The fork, chair and cake physics, all three control types, a small test course | Automated runs show no glitches, no falling through things, and a bot clears every obstacle; a Saved version is on slot 3 |
| **M1: core game** | The cake prologue, the turn, zones 1 and 2, position saving, a short test version of rebirth | You can play from the first cake to the test summit and rebirth; a bot can climb it; all tests pass |
| **M2: full game** | Zones 3-6, all the notes and lore, full rebirth, leaderboards, skins and Golden Crumbs | A bot can climb the whole house; falls land where planned; all tests pass |
| **M3: polish and ship** | Final art, music, sound, store page | No serious review issues; final tests pass; published with its store page |

## Who does what
- **Paper:** game designer (rules, notes), art director (look), gameplay engineer (technical plan), advisor (checks it)
- **M0:** gameplay engineer, UI engineer (controls, camera), QA
- **M1 and M2:** the same, plus the world builder; the advisor reviews the core at the end of M1
- **M3:** audio composer, art director, creative director (review), game rater, QA

**Reused:** the kit's saving, rebirth, leaderboards, shop, height map and phone layouts; game 001's physics structure and bot tests; our 3D model and sound tools.

## Testing
- Real Roblox servers run the rules, saving, rebirth and leaderboards.
- Bots run the climb to prove it's possible and to look for places to get stuck.
- **Our servers have no screen or touch, so nobody but a real player can judge how the fork feels.** The owner's notes on any Saved version go straight into the next build.

## Top 3 risks
1. **The fork feels bad, especially on phones.** Every feel number can be tuned live in Studio. If it's still bad, we simplify the controls before building more climb.
2. **Hard turns into unfair.** Clear materials, a camera that shows the next hold, no randomness, and a cap on how far a fall can take you.
3. **Fake leaderboard scores.** Movement runs on the player's device, so the server checks progress. That limits cheating but can't fully prevent it.

## What only the owner can do
- Fill in the Maturity & Compliance questionnaire for slot 3 in Creator Hub (until then Roblox keeps the game Private).
- Approve any Robux products. None are planned for launch.
