# Round 1 combined review: Mega Ball Drop (Saved v56, slot 2)

## Re-score (after F1-F10 and the rater-gap additions)
- Stability **3 → 4**: 128/128 tests green on the fixed build, client modules pcall-guarded, no known softlocks. Not 5: the rev 8 HUD still hasn't had a recorded real-client session.
- Twist 4 (F5's "Rings threaded / HOME / PERFECT SWEEP" makes the aiming payoff visible; it's still subtle in play). Fidelity 4 (the new store art shows the hook). Audio 4 (F6 pass). Onboarding 4. Polish 4. Core loop 4: jackpots are now in band (1 in 25-40), and unlimited Supersize plus the leaderboard walls help long-term pull.
- **Average: 32 / 8 = 4.00**, which meets the ship bar. **Open BLOCKERs: none.** Every fix F1-F10 is closed.
- Ruling: the 12 live Robux items are the owner's call (playtest #2, item 12), so this review doesn't score them.
- Before ship: a 5-minute live check of the HUD on v-ship (spawn, 3 trips, buy F2, GOALS, tooltips, height map) is still recommended. It's the one thing headless tests can't see.

Reviewer: creative-director. Sources: owner-notes.md (all sections, binding), sheet rev 8/9, gdd rev 9, style.md,
audio.md, decisions.md, genre-checklist.md, round-4-qa.md (v51) plus the v55 measurements in decisions.md, the renders
in `reviews/renders/` and `qa4/` (v51), and `src/` (Content, Fall/*, Rail, Abilities, Carry, SpeedFeel, Config).
No new renders: the v52-56 changes (GOALS board, home-ring halo, Best Drop title) are mostly text and SurfaceGuis,
and the renderer can't draw those.

## Rubric (1-5)

| # | Criterion | Score | Why |
|---|-----------|-------|-----|
| 1 | Core loop fun | 4 | The loop runs 18-42 s: pick up, climb, pour on the moving rail, fall, slam, slide or SKIP. It feeds 4 upgrade lines, 10 bought floors and a jackpot chase, and the owner called it "exactly what I was envisioning". Not a 5: the mid-floor jackpot rate (the main variable reward) hasn't been re-measured since rev 9 (F2). |
| 2 | Pitch fidelity | 4 | Every owner must-keep and every playtest #2 ask is in the build and was checked by QA: the giant ball carried overhead with both arms, Speed making you faster, floors bought with Tickets, solid rings at distinct speeds, the slide, the height map, the GOALS board, sticky tooltips, 3 co-op events and FEVER. Not a 5: Rooftop Rush is thinner than the other floors (QA-28), and the store art doesn't show the hook yet (F4). |
| 3 | Twist is mechanical | 4 | The rail never stops, even mid-pour, and the sweep band, ring markers and HOME ×3 lane make "when do I start pouring" a real decision every trip. Aiming pays 1.24-1.50× (gate passed per decisions.md). It's a payoff players sense rather than see, so F5 makes it louder. |
| 4 | Visual cohesion | 4 | The hero and hero_alt renders read in 2 s: a glowing neon cabinet on blue sky, continuous orange stairs on both sides (the owner's stair note is fixed), a pink spiral slide, readable gem rings per floor, no grey defaults. The tight palette follows style.md. Weak spots: the plaza at the base is busy and small next to the tower, and nothing in the hero shot shows balls or a player, the thing that sells the game (F4). |
| 5 | Audio | 4 | A complete C-major system: the pentatonic plink chain (15 steps), combo chimes, 4 tiers of bin chords, Riser, Siren, the jackpot Bell, Arpeggio and TicketRain, RingPass climbing a scale, a 60 s Main loop that ducks during your fall, and soft AFK ticks that resolve into LevelUp. QA round 3 passed it, but it hasn't been re-run since the rev 8 changes (F6). |
| 6 | Onboarding | 4 | A 3-line intro in 6 s, a scripted tutorial with a guaranteed jackpot on trip 2-3, a next-goal line, the height map with the next floor's cost, contextual tips (HomeRingTip, SweepTip), and the first upgrade in 0.4 min. The rev 8 UI (height map, GOALS, tooltips) has only been code-reviewed and never run on a real client (F3). |
| 7 | Stability | 3 | v51: 122/123, v55: 124/127 (3 stale tests). No v56 full green run is recorded yet. All 9 remotes are spam- and argument-safe, and leaving or dying in any phase doesn't softlock (strong). But "tests pass" isn't proven on the build we'd ship (F1), and the client UI is unverified (F3). |
| 8 | Polish and juice | 4 | The fall is the most finished part. A vignette goes through stages (Pour, Fall, Hot, Blazing), peg flashes and sparks fire, combo rungs pulse and shake, and the last rows tighten. Then come edge flashes on the bin reveal, the slam flash and shake, and a real jackpot freeze (the balls' render time is held, the world goes grey with a gold highlight, then a white flash). Speed feel (dust, speed lines, FOV) and the carried-stack trail are in. Not a 5 until it has been seen live (F3). |

**Average: 31 / 8 = 3.88.** That's under the 4.0 ship bar. F1 and F3 are the path to it (Stability 3 → 4); no redesign is needed.

## Checklist verdicts

**Mechanics:** ✓ the loop, twist, floors and scoring match the sheet.
- ✓ The numbers match Config: the HomeRing, Per 0.005 and Cap 0.06, and the invite cap of 1M are all in.
- Measured bands are covered by decisions.md: aim (mean ≥ 1.3, each floor ≥ 1.15), Supersize at 26.9 min, the 79.5 s gap. **I uphold all three.** Fast early floors and an early first prestige suit a simulator; another retune isn't worth a round.
- Open: the jackpot rate per trip after rev 9 (F2).
- ✓ Solo works. Co-op: shared balls, FEVER, events, co-op abilities, unlock toasts and jackpot fountains. Competition: N/A by owner ruling.
- ✓ Every hit scores, with a flash, a number and a plink.
- ✓ Abilities are priced 5K-50M.
- Threats, lives and danger: **N/A** (owner-notes overrides).
- ✓ Readable aim: the sweep band, ring markers and HOME ×3.

**Kit:**
- Round: replaced by the 5-minute rotating co-op events with a countdown chip. That's correct for a simulator, and the owner asked for it.
- Lives: N/A.
- ✓ Saved currency and a shop. Skins and trails are visible on everyone's dropped balls.
- Collection: none (pitch).
- ✓ Leaderboards: Best Drop and totals.

**Art:**
- ✓ Palette, landmark, Neon accents, rings solid again, stairs continuous (owner note), clouds, darkening sky and stars client-side by height.
- Issue F4: the hero and thumbnails have no player or balls.
- Issue F8: the play_pile shot has its camera inside a yellow sign; check the real camera at the Pile.
- Signs and bin labels are SurfaceGuis the renderer can't draw. They're verified in code only.

**Story and onboarding:**
- ✓ Intro ≤ 15 s, next goal always shown, mobile-short strings, family friendly.
- Issue F7: leftover Jump keys and dead Jump code.
- Content.Robux.Soon is missing, but the fallback text "SOON" works (QA-35, frozen).

**Audio:**
- ✓ Per audio.md and QA round 3.
- Issue F6: re-run the audio section on v56. Specifically check RingPass, Siren stop-at-catch, the event start stings and the 0.2 s pour Glug spacing.

**Genre (simulator):**
- ✓ All items covered, or N/A as justified (fail states).
- The genre checklist says jackpot ≤ 8% per drop, but Config is Cap 0.06 and 0.12 boosted. The doc needs syncing (F9).

## Rulings
- **Monetization stays as is** ("Soon", ids 0). The owner owns it (playtest #2, item 12). This overrides the "no coming soon" rule for this game.
- **decisions.md is upheld in full.** That includes the 0.2 s gap with the rail moving, which is the owner's call, and the aim gate. None of them hurts the game.
- **For the retrospective:** `src/` is about 26k lines, against a "5-10× smaller than 001" target. Most of it was driven by owner expansion, but the leftover Jump code (F7) shows dead weight is building up.

## Fix list

| ID | Sev | Owner | Issue | Fix |
|----|-----|-------|-------|-----|
| F1 | MAJOR | qa-playtester (+ gameplay-engineer) | No full green test run on v56. v55 was 124/127, with 3 stale tests and sign keys. | Update the 3 stale tests, run all of `tests/*.luau` on v56 (or the next Saved build), and append the result to `round-4-qa.md` or the next QA file. Ship gate: 100% green. |
| F2 | MAJOR | qa-playtester → game-designer | The jackpot rate per trip after rev 9 (Per 0.005 × the sum of rings, Cap 0.06) hasn't been re-measured. QA-26 had mid floors at 1 in 50-80+. | Measure ≥ 200 timed trips each on F3, F6 and F8. Target 1 in 15-40 for timed trips. If it's outside that, tune `Config.Jackpot.Per` only. |
| F3 | MAJOR | ui-engineer (Producer routes) | The rev 8 client UI (HeightMap, Goals panel and board, tooltips, FloorBuy, ability-card descriptions, SpeedFeel) has never run on a real client. A runtime error there would break the HUD. | Check every client module for nil-safe `WaitForChild` and pcall-guarded `Start()`, so one failing module can't stop the others (client Main bootstrap). Then the Producer asks the owner for a 5-minute v56 check: spawn, the first 3 trips, buy F2, open GOALS, the (i) tooltips, the height map. |
| F4 | MAJOR | Producer (store_art) + world-builder | The hero and thumbnails show an empty tower. The hook (a giant ball held overhead, a storm of balls, ×1,000) isn't in any image. | Use render_map's showcase hook to place a ball-totem avatar on a rail deck, a 16-ball gold-and-cyan storm mid-board threading a ring, and a lit ×1,000 bin. `store_art.py` overlays the title and "×1,000 JACKPOT" as text, because the renderer can't draw SurfaceGuis. Icon: one giant ball with a ×1,000 badge. |
| F5 | MINOR | ui-engineer | The aim payoff (1.24-1.5×) is felt but not shown. | On the slam card, add "Rings threaded: N" and "HOME ×3: n balls", plus a short "Perfect sweep!" banner when the sweep band was centred on HOME (reuse Content.HomeRing and the RingPass chime). |
| F6 | MINOR | qa-playtester | The audio section wasn't re-run after rev 8/9. | `grep Sfx.Play` on v56 against audio.md. Confirm Siren stops at the catch, the 3 event stings fire, and the Glug spacing works at 0.2 s. Remove the JumpPad and JumpingJack entries from AudioIds, or mark them unused. |
| F7 | MINOR | gameplay-engineer + game-designer | Dead Jump code: `Models/Climb.buildSuperJumpPad`, `Layout.Pads`, `Theme.Jump` (DEPRECATED), and `Content.JumpLocked` (the key name; its text is fine). | Delete the unused builders, anchors and theme entries. Rename the key to `FloorLocked` and update its callers. Run check.sh. |
| F8 | MINOR | world-builder | `qa4/play_pile.png`: the camera is inside a yellow sign by the Pile. | Check the default third-person camera at the Pile and Home spawn. If a sign blocks it, raise the sign or set `CanQuery` off so the camera doesn't pop. |
| F9 | MINOR | game-designer | Doc drift: genre-checklist says "≤ 8%" for the jackpot, but Config has Cap 0.06 (0.12 boosted). Also QA-28: Rooftop Rush has 19 element slots, against 28-38 on other floors. | Sync the genre checklist. Add Bumpers to the Rooftop band (`Config.Shaft.Low`) if the ring clearance allows, or record "accepted" in decisions.md. |
| F10 | MINOR (frozen) | game-designer | QA-35: `Content.Robux.Soon` and `CarpetRefused` are missing (the fallback works). | Add the 2 keys. No other monetization work. |

**Ship path:** F1-F4 done → re-score Stability and Onboarding → game-rater build rating (≥ 8.5).
