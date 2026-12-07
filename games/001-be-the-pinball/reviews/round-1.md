# Round 1 review: creative-director (build v47)

Inputs: pitch (the pick), decisions, m1-gate, round-3-qa (v47, all green), round-1 art/design/story/audio reviews,
`reviews/renders/hero.png` and `model_gallery.png`, and a skim of `src/client` (Juice, Reveal, Tutorial, Audio, Rex).
The renders predate the art-director's night-palette Theme fix; I scored the world on what the Theme now specifies,
but a re-render is needed to confirm it (F08).

## Rubric

| # | Criterion | Score | Reason |
|---|-----------|-------|--------|
| 1 | Core loop fun | 4 | A tuned 2D sim (Competent ball life 85 s, perfect flips about 26%), a footprint gamble every few seconds and a results hub with a Next Goal give a real loop; the Spine Ramp is luck (8 ms), so one skill reward is missing. |
| 2 | Pitch fidelity | 4 | Every pitched system is built (Index, shop, Haunt Cycle, crown, Nest, Echo, 14 signs), but the Spine Ramp shows up on 5.5% of balls and the world at rest says "dinosaur valley", not "ghost". |
| 3 | Twist is mechanical | 5 | Ghost data reaches the client only after a reveal or inside a LANTERN, the tint and rumble bands give about 0.3 s to steer, and friends' balls reveal for you: every set of footprints is a decision. D3 (warm flag sent at any range) is an exploiter leak, not a play flaw. |
| 4 | Visual cohesion | 3 | The models are strong (tiered colours, the Rex reads instantly), but hero.png is one grey-green value, the Skull Gate is a box, empty pads compete with footprints and nothing ghostly is in view; the Theme fix should lift this once verified. |
| 5 | Audio | 4 | 20 original approved assets, music states for Surge and Rampage, voice caps and a game-1 filter; only two low wiring issues remain. |
| 6 | Onboarding | 3 | The scripted 5-beat game 1 and 4 s intro are good, but every new player sees "BALL 1 OF 3" for a 1-ball game and then a silent GAME OVER after the Echo, which reads as a bug at the exact moment we want "one more". |
| 7 | Stability | 4 | 61/61 headless tests green on v47, softlock backstops (kickback cap, no-score unlight, Echo fallback), game 1 bounded structurally; no real multi-client session has been run yet. |
| 8 | Polish and juice | 4 | Shake, FOV punch, slow-mo, flashes, edge glow, confetti, floating numbers and tiered reveal escalation; the at-rest world and the ramp's payoff moment are where it's thin. |

**Average: 31 / 8 = 3.88** (below the 4.0 ship bar).

**BLOCKERs: none open.** The art review's "no ghost in the world at rest" is reclassified MAJOR: the ghosts exist and
work (they're invisible by design), so no pitch element is missing. It is still **mandatory this round** (ruling below).
The art-director's palette BLOCKER is fixed in Theme; F08 verifies it.

## Fix list (priority order)

| ID | Sev | Owner | Issue | Fix |
|----|-----|-------|-------|-----|
| F01 | MAJOR | ui-engineer | Game 1 shows "BALL 1 OF 3" and then ends silently on the first drain after the Echo (S1, S2). Every new player hits this. | In game 1 skip `Banners.BallNumber` on `BallReady`. Right after the `RexEchoBonk` banner, and when `Balls` drops to 1 in game 1 by the server fallback, queue `Content.Banners.Game1LastBall` (key exists). |
| F02 | MAJOR | environment-artist | No ghost in the world at rest; the valley doesn't say "ghost" (art 1). | 2 RexEye Neon balls (1.6 studs) in the landmark skull sockets + PointLight (Brightness 1, Range 14). 3-4 ambient ghosts on cliff ledges facing the table using `Models.Ghost*` at Fog/Moss/Moon, body Transparency 0.7, Neon eyes, no Highlight, CanCollide false, outside the playfield, tagged `AmbientGhost`; hide the tag during Rampage. Add a slow bob (±0.5 stud, 3 s) from one client loop so they look alive. |
| F03 | MAJOR | gameplay-engineer WP-Table | The Spine Ramp is an 8 ms luck shot (L 2 of 145, R 0), so a marquee pitch element is almost never seen (QA-14, design rec 1). | Apply GDD 24.3 T4 now: `RampPostR` (−58,140) → (−54,140), funnel lip r 1 (−54,140) → (−58,156); left orbit untouched. Accept only if `Checks.rampWindow` L ≥ 6 steps, Competent bot ramp 8-25% of balls, 0 stuck/rescues, outlane share and meanLife still inside 24.3 bands. One retune attempt; if it still fails, revert to v47 geometry and report numbers. See ruling (a). |
| F04 | MAJOR | modeler | The Rex Skull Gate (top of the ramp) reads as a plain box (art 2); it is the ramp's payoff and sits in the hero shot. | Brow and snout as Blocks with 1.5-stud steps, 4 BoneShade Block teeth on the jaw edge, Tar Block eye sockets behind the Glow eyes; ≤ 40 parts. See ruling (b). |
| F05 | MAJOR | gameplay-engineer WP-Server | Daily `RAMP_3` is "Easy" but takes about 15 games (D1). | `MetaTuning.Challenges`: replace with `{ id = "RAMP_1", target = 1, diff = "Hard" }`, count on `RampRun` (`TableRules` ~387). Pools become Easy 4 / Medium 4 / Hard 4. Text in F13. |
| F06 | MAJOR | environment-artist | The Tar Pit reads as one emerald line, not a pool (art 3). | Raise `Pool` top to h −0.05; add a second `Glow` strip 0.3 thick at the pool's top edge (y 10); make sure `TarBubbles` emit at Rate 8. |
| F07 | MAJOR | environment-artist | Six pale empty potion pads compete with footprints (art 4). | Empty pad `Ring` uses `C.Tar`, Transparency 0.3; only filled pads glow. |
| F08 | MAJOR | art-director | Renders predate the Theme fix, and hero.png shows an empty table: no orb, no ghost, no Rex. The store art must sell "you ARE the pinball" in one glance. | After F02/F04/F06/F07 land, re-render hero/hero_alt and check the night palette (green table pops, bone and lime brightest). For store art, stage the shots per pitch "Store art direction": an orb with avatar on a flipper, one revealed tiered ghost, the Rex in the fog; review icon/thumbs at phone size. |
| F09 | MINOR | gameplay-engineer WP-Server | Refused tutorial beats leave stale prompts: a refused GROW keeps "GIANT! Now BONK..." up and the re-armed flask never re-prompts; a refused Catch doesn't re-prompt Footprints (S3). | In `Hunt/Tutorial.luau`, on `TutorialAck{ok=false}` for Grow: `promptDone("Giant")` and clear `Potion`, `Giant` from `S.promptShown`; for Catch clear `Footprints`. |
| F10 | MINOR | ui-engineer | Same refused-beat paths on the UI side, plus a refused Echo already showed "REX JACKPOT +25,000" (S3, S4). | `UI/Events`: clear `Potion`/`Giant`/`Footprints` from `shownPrompts` on the matching refused ack and fix the wrong comment; show the jackpot banner on `TutorialAck{step="Echo", ok=true}` only, keep shake/sound/stars on local `RexEchoBonk`. |
| F11 | MINOR | gameplay-engineer WP-Server | "+1 BALL!" from the Nest before the Echo is wiped by `endGame1Kickbacks` (S5). | Set `ballsLeft = 1 + run.extraBalls`. |
| F12 | MINOR | gameplay-engineer WP-Server | Solo players can't finish `FRIEND_GAME` (D2); the warm flag leaks at any range (D3). | D2: count any finished game with ≥ 2 non-AFK players (rename id `OTHERS_GAME`). D3: `Ghosts.samplesFor` sets `F.Warm` only within `TintRange + Validation.PosSlack` of the viewer's ball, or when revealed. |
| F13 | MINOR | narrative-designer | Text for F05 and F12. | `Content.Challenges`: `RAMP_1` "Ride the Spine Ramp" / "Late flip from the left!" (update if F03 lands: "Flip it up the bone spine!"); `OTHERS_GAME` "Play a game with others" / "Join a busy server, or bring a friend!". Remove `RAMP_3`, `FRIEND_GAME`. |
| F14 | MINOR | ui-engineer | Audio: `KickbackArmed` ding fires on invisible flag flips; a Surge late joiner hears Calm at normal speed. Hardcoded colours in `Podium:82`, `Reveal:146`, `Reveal:427`, `Kit:322` (old grey-green ViewportFrame Ambient). | Remove the `KickbackArmed` sound handler; in `Audio.Start`'s 3 s delay add the Surge check → `Sfx.SetMusic({ speed = 1.122, fade = 1.0 })`. Replace the literals with `Theme.UI`/`Theme.Colors`; ViewportFrame Ambient 150,160,180. |
| F15 | MINOR | environment-artist | HeroCamera crops the landmark skeleton (art 5). | Aim 12 studs higher or pull the eye back 15 studs so the arch and skull are whole. Do it with F02. |
| F16 | MINOR | game-designer | GDD l.1051 still says 3 balls of free play in game 1 (S6). | Sync to decision 18 / `endGame1Kickbacks` (first unsaved drain after the Echo ends game 1). |

**Dropped:** D4 (Fossil pacing, a post-launch telemetry check, no work now), D5 (no lunge chomp cue exists in the
client; nothing to change), art 6 and 8 (fixed by the Theme), S7 (fixed), QA-14 (covered by F03), QA-15 (closed).

**Count per owner:** WP-Server 4 (F05, F09, F11, F12), WP-Table 1 (F03), ui-engineer 3 (F01, F10, F14),
modeler 1 (F04), environment-artist 4 (F02, F06, F07, F15), art-director 1 (F08), narrative-designer 1 (F13),
game-designer 1 (F16). Total 16.

## Rulings
- **(a) Ramp T4: apply now (F03), behind its acceptance gate.** An 8 ms shot is below one frame at 60 fps, so the
  pitch's showpiece is a lottery nobody learns; we can't wait for telemetry on a game that must reach 10. T4 doesn't
  touch the left orbit (what broke the tilted channel), and if it misses 8-25% after one retune we revert to v47.
- **(b) Both the ambient ghosts (F02) and the Skull Gate rework (F04) go in this round.** They are cheap Parts work
  for two different owners, they run in parallel, and both sit in the hero shot that becomes the store art.

## Next round expectations
With F01-F08 in, I expect Onboarding 4 and Visual cohesion 4, which takes the average to about 4.1. Round 2 needs a
fresh render set (F08) and one QA pass covering F03's ramp numbers and the game-1 banners.
