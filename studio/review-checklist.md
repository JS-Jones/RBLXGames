# Combined review checklist (the creative-director runs it once per review round; QA runs the audio section)

Mark each line ✓, or list it as an issue: ID, severity (`studio/rubric.md`), owner, file:line and the fix.

## Mechanics (from `design/gdd.md` and `design/sheet.md`)
- The build plays the way the sheet says: core loop, twist, round, lives, scoring.
- The numbers match the balance table. The difficulty target was measured by QA and is inside the band.
- The twist changes decisions moment to moment (not flavour).
- Solo works. 2–12 players interact (PvP or co-op moments) and compete.
- Every action gets a response: hits score, with a sound and a number.
- Power-ups are rare and modest. The main threats are visible, present and can actually beat you.
- Hidden information is still readable: players can aim intentionally.

## The Standard Game Kit
- Round: a countdown is visible all the time, and the round ends on time or when everyone is out. Results with a winner, then back to the lobby.
- Lives (if used): visible, and they really decrease. OUT is clear.
- Currency is earned every round (a minimum payout) and saved. The shop sells skins, trails and abilities, and purchases persist.
- Collection and equip: the UI shows what you own, rarity is clear, and equipping is visible in the world.
- Leaderboards: the live round board and the all-time board update.

## Art (from `design/style.md`, with the renders)
- Palette discipline. Nothing is default grey. Materials match the guide.
- Silhouettes read at a distance. There's one clear landmark, and the goal is obvious.
- Nothing floats or clips. Edges are blocked or obviously deadly.
- Lighting and Atmosphere set the mood. The UI is consistent with the Theme tokens.
- "Aim here" targets are lit and signed (neon signs).
- The hero camera is a poster-quality thumbnail angle.

## Story and onboarding (from `Content.luau`)
- The intro explains the goal in 15 s or less. The HUD always shows the objective.
- Every `Content.*` key the code uses exists. Text is mobile-short: announcements ≤ 40 characters, signs ≤ 3 lines.
- The characters and signs the design promises appear in the world and UI. The tone is family friendly.

## Audio (QA runs this section)
- Every sound in `design/audio.md` is triggered at the right moment (grep `Sfx.Play` and `Sfx.PlayMusic`).
- The music follows the game state, and volumes are balanced. Missing IDs stay silent and safe.

## Genre
- Every item in `design/genre-checklist.md` is covered or justified as N/A.
