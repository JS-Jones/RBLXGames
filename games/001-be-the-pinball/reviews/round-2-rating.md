# Round 2 build rating: Be the Pinball: Ghost Rex (build v53)

Rated by the game-rater, Phase 6, round 2, 2026-12-08. Scale: 10 is a front-page hit, and an average Roblox game is a 4 or 5.
The ship bar is **8.5**.

Inputs:
- `design/pitch.md` (try 3) and `design/idea-rating.md` (try 3: 7.5 / 8 / 8, overall 8);
- `reviews/round-2.md` (rubric 4.13, no BLOCKERs) and `reviews/round-4-qa.md` (v52/v53 numbers, all green);
- renders `hero.png`, `iso.png`, `top.png`, `model_gallery.png`, `model_rex.png`, `model_gate.png`;
- `src/shared/Content.luau`, `src/shared/Config/MetaTuning.luau`, the headers of `src/client/UI/Hud.luau` and `Hub.luau`;
- `design/audio.md` and `src/shared/AudioIds.luau`.

There was no round-1 build rating, so the comparison is with the idea rating (8) and the rubric (3.88 to 4.13).

## Scores

| Axis | Idea (try 3) | Build v53 | One-line evidence |
|------|--------------|-----------|-------------------|
| **Popularity potential** | 7.5 | **6.5** | The hook text is strong ("You ARE the pinball!") and the social levers are all built (Friend Boost, one-tap INVITE, crown, Podium). But the world at rest is a flat green slab under slate cliffs that sells "pinball table", not "haunted valley where I'm the ball", and no social feature has run in a real multi-client session. |
| **Addictiveness** | 8 | **7** | The full retention stack is built and tuned: graded reveals (7 tiers of juice, slow-mo from Epic), pity counters, the Next Goal, a 7-day streak, 3 dailies, medals every 5 minutes, Mastery stars and a 15-item shop priced 200 to 30,000. What holds it back is 58-69% of drains through outlanes (cheap-feeling losses), a 14-entry Index, cosmetic-only progression, and a first game that takes about 4.6 minutes before the first hub. |
| **Originality** | 8 | **8** | The twist is mechanical (rubric 5/5): every set of footprints is a graded gamble, and other players' balls reveal ghosts for you. Nothing else on Roblox plays like this. |
| **Overall** | 8 | **7.0** | 0.4 x 6.5 + 0.4 x 7 + 0.2 x 8 = 7.0. A solid, complete game that is above the Roblox average, but **1.5 below the 8.5 ship bar**. The gap is presentation and first-session pacing, not missing systems. |

### Sub-scores by area

| Area | Score | Evidence |
|------|-------|----------|
| World and models | 6 | The night palette works: a navy sky, a moon, blue-slate cliffs, a green table that pops, and bone flippers with lime glow. The dino models are the best asset in the game: chunky, readable, with 7 clearly tiered colours, and the Rex with red eyes and bone teeth reads instantly. But in `hero.png` the playfield is mostly empty green with 10 dark square pads and no inserts, lamps or lane art. The Skull Gate (`model_gate.png`) is slate on slate and disappears into the cliff, the landmark skull is cut off the top of the frame, and the 4 ledge ghosts are specks. |
| UI and onboarding | 7.5 | Game 1 has exactly 5 short prompts, each with the right input word for the device ("TAP to FLIP!"). The HUD is capped at 5 items, and the hub unlocks one or two systems per game, with INVITE and "come back tomorrow" from game 2. This is textbook. It loses points for the first hub arriving late (game-1 median 278 s) and for never being checked on a real phone. |
| Mechanics and loop | 7 | The sim numbers are healthy: Competent mean life 73 s, 25% perfect flips, a learnable 33 ms ramp shot on 21% of balls, and 0 stuck balls. The economy matches the idea rating's pacing asks: first Legendary in about 7 games, a pity system, the cheapest item at 200 after game 1's 160-180. But the outlane share is 0.58-0.69, and long-term progression is cosmetics only. |
| Audio | 8 | 20 original synth assets are uploaded and in `AudioIds`, all in D minor with a quotable hook. Music bends for the Surge and switches for Rampage, the reveal pitch climbs by tier, and Golden and Shadow get their own stings. It's wired to every key moment. Nothing here holds the score back. |

## Gaps holding it back (ranked by impact on the score)

1. **The world at rest doesn't sell the fantasy, and the first 10 seconds and the store art come from this view. (Popularity, about +0.5.)**
   - **Owner: environment-artist** (with the modeler for item c).
   - **Evidence:** `hero.png` is a flat green field with dark pads, and nothing on the table glows except the slingshots and the bumper bases.
   - **Fix:**
     - **(a) Add playfield inserts:** Neon chevron lamps (3 per lane, about 2 x 1 studs, lime, 0.1 above the table) pointing up the Spine Ramp entry, both orbits and the skull-eye tunnels. Add one client loop that chases them (0.15 s step) and makes them flash faster when the ramp is lit.
     - **(b) Show the twist at rest:** a faint footprint trail (about 6 Neon prints, Transparency 0.6) that drifts across the table from an ambient ghost every 8 s, so a new player sees "invisible things walk here" before they launch.
     - **(c) Owner modeler, Skull Gate:** recolour the skull body to `BoneShade` or `Bone`, with Tar only in the sockets and nostrils. Right now it's slate on slate and vanishes.
     - **(d) Ledge ghosts:** scale them 1.6x and add a soft PointLight (Range 10) so they read from the hero camera.
2. **Outlane drains are 58-69% of all drains. (Addictiveness, about +0.4.)**
   - **Owner: gameplay-engineer** (WP-Table).
   - **Why it matters:** a kid loses a ball down the side without touching a flipper, and that reads as "the game cheated me", not "one more try". A drain through the centre, between the flippers, is the near-miss that drives retries.
   - **Fix:**
     - Move each outlane post 1 stud outward, or add a 0.5 s "SAVE!" magnet in the inlane-outlane gap during the first 15 s of every ball (not just game 1).
     - Target an outlane share of 0.40-0.50 with Competent meanLife still in 40-120 s.
     - Re-run `12_sim_bot` across 3 seeds and assert the band.
     - This reverses the Producer's earlier acceptance, so it needs a Producer ruling.
3. **The first hub arrives too late. (Popularity and retention, about +0.3.)**
   - **Owner: gameplay-engineer** (WP-Server), with the game-designer for the number.
   - **Evidence:** game-1 durations are 242-326 s (median 278). The pitch promised about 3 minutes. The Index, the first companion and the Next Goal are the reasons to play game 2, and a player who leaves at minute 3 never sees them.
   - **Fix:**
     - Add `Config.Onboarding.Game1MaxTime = 180`. At 180 s, turn off kickbacks and ball save for that player and show `Game1LastBall`.
     - At 210 s, end the game on the next drain or force it with a "TIME!" banner.
     - Add a seam test that asserts every game-1 run ends by 240 s.
4. **The collection is too shallow for the pet-RNG audience. (Addictiveness, about +0.3.)**
   - **Owner: game-designer**, then the gameplay-engineer and the ui-engineer.
   - **Evidence:** the Index has 14 entries (2 species x 7 tiers), and a pet-sim kid expects 30 or more. The first 5 fill in about 2 games, and then the next new entry is 10-40 games away.
   - **Fix:** add a **"Glowing" variant flag**, rolled at 1 in 40 on any catch, using the same models plus a Highlight and a sparkle emitter. That makes 28 Index entries.
     - It's a counter and a flag on an event that already fires, so it's within the scope guard.
     - Show it in the Index as a second row per tier.
     - Give it its own nameplate prefix ("GLOWING!") and a reveal one tier louder.
5. **There's no number that grows except Fossils and cosmetics. (Addictiveness and session length, about +0.2.)**
   - **Owner: game-designer.**
   - **Fix:** turn the Mastery stars into a visible **"Hunter Level"**: total stars plus total catches / 25, shown on the orb's nameplate and the leaderboard.
     - Each level gives +1% points, capped at +15%, so it can't decide a Podium.
     - Show "Hunter Lv 7: 3 catches to Lv 8" as a Next Goal candidate.
     - It costs no new models, and it gives the show-off status that cosmetics alone don't.
6. **The social side is unproven. (Popularity, protects the score.)**
   - **Owners: gameplay-engineer** and the ui-engineer.
   - **Evidence:** the crown steal, the Podium avatars, Catch Assists and the Friend Boost have only run in headless single-process tests.
   - **Fix:**
     - Run one 2-player and one 4-player session after the first live upload, or before it with the test harness's multi-player hooks if they exist.
     - Confirm that the crown pillar and the arrow read, that the Podium builds both avatars, and that INVITE opens the prompt on mobile.
     - Write down what you saw in `reviews/`.
7. **The rarity words are non-standard. (Popularity, small.)**
   - **Owner: narrative-designer.**
   - **Evidence:** Fog, Moss, Bone, Moon, Ember, Golden and Shadow are flavour names, but kids scan for COMMON, RARE, EPIC, LEGENDARY and MYTHIC.
   - **Fix:**
     - Make sure the reveal nameplate (`Content.Reveal.Nameplate = "%s! %s"`) leads with the standard tier word ("LEGENDARY! Ember Raptor"), not the flavour word.
     - Give every Index card a small tier label in the tier colour.
   - If it already does this, close the item.
8. **The store art must stage what the renders don't show. (Popularity, Phase 7.)**
   - **Owner: art-director.**
   - **Fix:**
     - Follow R2-01: an orb with an avatar on a flipper, a revealed tiered ghost, the Rex in the fog, and the landmark skull whole.
     - Use the gallery's Rex and the Shadow and Golden raptors. They're the most clickable things in the game.
     - Check the icon at 150 px.

**Projected:** gaps 1-3 done well put the build at about **7.8**, gaps 1-5 at about **8.3**, and great store art plus a clean
multi-client check could reach **8.5**. Past that it's real-player feel and a trend window, which tuning can't buy.

## What moved it, compared with the idea
- **Delivered as promised:**
  - idea-rating items 2 (tiered reveal juice), 3 (graded companion reactions with SQUAD MATCH), 4 (one-tap INVITE), 5 (the economy table and pity), 6 (the three pitch fixes: 200 price, Ivory Orb, game 1 vs Rampage) and 7 (the "tomorrow" line);
  - audio is above the bar.
- **Lost against the idea:**
  - item 1 (table feel judged on a phone) was never done with real input;
  - the outlane rate and the game-1 length hurt the feel the idea assumed;
  - the world's look at rest is weaker than the pitch's "foggy haunted valley" (the fog probably exists in-game, since the Atmosphere density is 0.32, but the table itself is bare).

## Lessons
1. A finished retention stack doesn't raise a score if the first 10 seconds look plain. Budget the environment pass for **lit playfield detail and a visible hint of the twist at rest**, not more systems.
2. Measure **how the player loses**, not just how long they live. When most losses happen without player input (outlanes, random hits), the near-miss turns into a "cheated" feeling. Set a band for "uncontrollable loss share" in the GDD.
3. Cap the first session's length in Config (time to the first hub ≤ 3 minutes) and test it. Every unlock we design for game 2 is worth nothing if the player has left before game 1 ends.
