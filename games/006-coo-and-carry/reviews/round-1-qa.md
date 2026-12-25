# Round 1 QA: Coo & Carry, final QA before the owner's playtest (build v135, slot 5, live and Private)

QA and playtesting, 2026-12-25. Every number below comes from a run on a real headless Roblox server, place version **135**
(`luau_test.py 006-coo-and-carry --version 135 --slot 5`). I did not upload anything and did not change `src/`.
The existing suite (about 188 tests in 010-120, reported all passing) was **not re-run**, because the brief said not to repeat it.

## New tests (all run on v135)

| File | What it covers | Result |
|---|---|---|
| `tests/130_world_play.luau` | The full world with the meshes in. Headless servers skip the async dress tasks, so every dress step is run by hand. Then pads, sills, routes and pockets are checked against the real colliders: a swept sphere with r = RootSize / 2 in CollisionGroup "Birds". | **5 pass, 4 fail** (all MINOR, see Q1-Q4) |
| `tests/131_soak.luau` | 60 simulated minutes with 12 fakes (`Bots.session`), plus 60 minutes with 12 fakes all flying at once, one leaving and rejoining every minute | **2 / 2 pass** |
| `tests/132_abuse_text.luau` | Remote fuzzing, out-of-order calls, remotes before the profile loads, Content paths, text hygiene | **5 / 5 pass** |
| `tests/133_live_boot.luau` | The real `Game.Start()` path (not manual) for 8 s, failing on any warning or error. Run it **alone**. | **1 / 1 pass** |

```
130_world_play  PASS dress never drops a collider onto a pad / sill / plot perch / spawn (0 added, 110 removed = 55 fallback trees)
                PASS every pad (17) and sill (12): body clear of colliders, bot flies in (28 from the front, CaptainFlounder from above), inside the edge
                PASS real game: perches on all 17 pads (PerchAt) and delivers to all 12 recipients by flying in along the free path ("delivered" event)
                PASS crumb trails (10), thermals (8), washing ropes, intro spawn -> 3 rings -> Pip's sill: clear
                PASS no wedge pockets within 18 studs of any pad or sill (4 sides + roof closed within 2.5 studs): 0 found
                FAIL budget: 6,052 BaseParts after the dress (3,467 MeshParts), over 6,000 -> Q1
                FAIL ribbons: 6 hits, all on the Millwhistle<->Rindleford and Saucerton<->Rindleford lanes -> Q2
                FAIL NPC routes: 8 hits, all low (y 120) routes to and from Rindleford -> Q3
                FAIL fly-through big meshes: Saucerton Fountain + Bandstand, Rindleford CableHut, Gullhaven lighthouse Stairs -> Q4
                dress steps all true, 4.2-4.6 s by hand; World.Build 0.09 s (3,188 parts before the dress)
131_soak        60 min / 12 bots: cpu 14.2 s; heap 3.9-5.6 MB, flat; workspace 4,980-5,014 instances, flat; ReplicatedStorage 116;
                loose crates 0; game errors 0; Net errors 0; Guard flags 0; 7 Big Orders; saved blob 705-751 bytes.
                Busiest player attr: Diving, 0.01/s per player. Busiest workspace attr: Pile_Crusts, 0.08/s. Busiest send: GameEvent dive/diveEnd/cargo, < 0.3/s.
                Churn 60 min: 60 leaves + rejoins, 626 snatch tries, 1,272 hawk dives; heap 4.8-7.1 MB, no trend; handles 12 at the end;
                loose 0-3; errors 0
132_abuse_text  610 junk calls (nil, NaN, +-inf, -1, 0.5, 1e12, 5,000-char strings, tables, NaN Vector3, CFrame, extra args) into every
                game remote + 12 bogus Shop ids: 0 errors, state unchanged. Out of order (take off-board, return an empty tube, take twice,
                snatch yourself / a missing key, IntroDone twice, Buy off a stall, HOME in the intro, satchel3 before satchel2): all
                refused with a reason. 200 Dashes in one frame: 196 limited. Before the profile loads, every remote is refused "loading" and
                0 errors (ClientError allowed). All 155 Content paths used in src resolve (Content.Unstuck has a coded fallback, Q8).
                1,170 strings: 0 hygiene findings
133_live_boot   Game.Start() 0.08 s, 16 remotes, ticks 8 s, 0 warnings, 0 errors
Audio           all 64 AudioIds checked with upload_asset.py --status: 64 / 64 Approved
```

## Issues

**BLOCKER: none. MAJOR: none.** Nothing I ran or read would spoil a real player's session. Every pad and sill can be reached
and works in the full world. Remotes hold up against abuse. A long session doesn't grow or error.

### Q1 MINOR, world-builder: the part budget is over 6,000 once the meshes are in
- Evidence: 130 "World.Build and every dress step": 6,052 BaseParts after every dress step (3,467 MeshParts + 2,585 parts). This matches what a live
  server reaches after `Dress.async`, `North.async`, `Gullhaven.async`, `Edge.async` and `Sky.build`'s scenery task. Test 015 only counts the 3,188 parts before the dress.
- Steps: run 130. Equivalent on live: join and wait about 10 s.
- Fix: get under 6,000 with some margin. Either destroy the hidden part visuals the dress turns invisible and never uses as colliders,
  or merge small dressing meshes (bunting, lanterns, crops). The hill removal running now may already cover it, so re-run 130.

### Q2 MINOR, gameplay-engineer (`src/shared/Sky.luau:153-190`, `Sky.ribbons`): 2 ribbon pairs run through Cheese Mountain and a house
- Evidence (130 ribbons):
  - The lane floor (y 201) of Millwhistle<->Rindleford hits `CheeseMountain.Plateau` at (-691, 202, -630) and (-708, 202, -673). Saucerton<->Rindleford hits it at (-476, 202, -822) and (-493, 202, -791).
  - At y 240, Rindleford->Millwhistle starts inside `Towns.Rindleford.House` (Body, RoofL, RoofR) at (-708, 240, -673).
  - These two routes are the short ones (about 1,100 studs), so the 12.5 % trim leaves the lane ends over the plateau rim. Crumbsby and Gullhaven are clear.
- Steps: ride the Millwhistle -> Rindleford ribbon at its lower edge. The bird hits the plateau rim while the lane carries on into the rock.
- Fix: trim each lane end to at least the Safe Roof radius plus 20 for the plateau town, or raise those two lanes' y0 to 245. Then re-run 130.

### Q3 MINOR, gameplay-engineer (`src/server/Game/Npcs.luau:82-103`, `route` / `cruiseAt`): low Postbirds fly through Cheese Mountain
- Evidence (130 NPC routes): 8 hits, all at Npc.LowY 120.
  - Into Rindleford: Crumbsby, Millwhistle, Gullhaven and Saucerton -> Rindleford cut the plateau edge at y 176-179.
  - Out of Rindleford: all four routes dip through `Rindleford.Cover` / `Plaza` at y 230.
  - Cause: `cruiseAt(w, y)` throws away the Y that Layout raised on the rim waypoint (plateau + 60). The segment from the last foothill point then cuts the cliff.
- Steps: watch a Postbird on a low trip to Rindleford. It vanishes into the rock and pops out on the plateau.
- Fix: use `math.max(w.Y, cruiseAt(...))` for the waypoints. Add a climb point at plateau + 60 before the 330-stud obstacle ring, and the same on exit.
  Postbirds are kinematic, so this is a visual flaw only.

### Q4 MINOR, world-builder: 4 solid-looking meshes have no collider
- Evidence (130 big meshes): 223 big town meshes checked. Foliage, bunting, cranes and the windmill sails are fly-through on purpose and were left out. These 4 have no collider:
  - `Saucerton.Dressing.Fountain` (598, 6, -847)
  - `Saucerton.Dressing.Bandstand` (701, 11, -994), 21 tall
  - `Rindleford.Dressing.CableHut` (-489, 237, -820)
  - `Gullhaven.LighthouseMesh.Stairs` (1131, 14, 184)
- Steps: fly through the Saucerton bandstand.
- Fix: add one invisible box collider each (the pattern of `Gullhaven.collider`).

### Q5 MINOR, world-builder: 55 fallback trees are solid until the meshes load, then you can fly through them
- Evidence (130 dress): the dress removes 55 `Scenery.Crown` + 55 `Scenery.Trunk` colliders and adds none. A player who joins before the
  meshes load (the first about 5 s of a server) bumps into trees that later become pass-through. Nothing lands on a pad, sill, plot or the spawn.
- Fix: make the fallback crowns and trunks CanCollide false, the same as the mesh trees.

### Q6 MINOR, gameplay-engineer (`src/server/Game/init.luau:128-144`): a returning player can spawn in the intro basket, not at the roost
- Code read, not run (it needs a real DataStore and character timing): `spawnCF` uses `Sky.spawn()` (Windy Hill basket) while
  `Kit.Store.isLoaded` is false. When the data then loads, `onJoin` only calls `Intro.onReady`, which does nothing for a player who has finished the intro.
  No one moves the bird to its plot. This happens whenever the character arrives before the data: a slow DataStore, or the 15 s
  session-lock takeover after a crashed server.
  - Until the data loads, every remote is refused ("loading") and the HUD shows no coins or tower. Nothing tells the player that it's loading.
- Fix: in `onJoin`, if the character exists and the intro isn't pending, snap the bird to `Home.spawnCF(h)` (`Actors.setPos` + `snap` +
  `Guard.teleported`). Optionally show a small "Loading your satchel..." chip while `KitLoaded` is false.

### Q7 MINOR, game-designer (`src/shared/Content.luau`): text that confuses a 9-year-old
- Line 72, `Hints.Upgrade` says "BUY UPGRADES AT ANY POST OFFICE". Towns only have a sign saying "POST BOARD", and the only "Post Office" sign is
  at Roost Row. Fix: "BUY UPGRADES AT ANY POST BOARD".
- Line 75, `Hints.Snatch` says "BEAK BUTTON = SNATCH...", but the button is labelled "SNATCH". Fix: "SNATCH BUTTON = GRAB THEIR TOP CRATE",
  with a keyboard variant ("PRESS SHIFT NEAR A SHIFTY EYE").
- Line 46, `Intro.Skip` says "Tap to skip" on PC and console too. Fix: add a SkipKeyboard variant, "Click to skip".
- Line 148, `Toasts.ArcDone` goes over the 40-character toast limit for 2 titles: "Story complete: The Sheep Who Wanted to Fly" is 43.
  Fix: "Story done: {title}" or "THE END: {title}".

### Q8 MINOR, ui-engineer + game-designer (`src/client/UI/Home.luau:195-205`): the Unstuck words are coded in the UI
- `Content.Unstuck` doesn't exist, so the toasts use English strings written in UI/Home ("Unstuck! Back on a perch", ...). It works,
  but it breaks the rule that all text lives in Content. Fix: the game-designer adds `Content.Unstuck` with the same keys. The fallback stays.

### Q9 MINOR, ui-engineer (`src/client/UI/Guide.luau:331-335`): tapping the intro card does nothing
- During the intro, a tap on the card is ignored on purpose ("the intro lines move on by themselves"). A child who taps to read faster
  gets no response, and the only thing that reacts is SKIP, which ends the whole intro. Fix: a tap moves to the next line (never skips the script).

### Q10 MINOR, gameplay-engineer + game-designer: washing lines are scenery only
- `gdd.md:65` [M1] says touching a washing line costs 6 speed for 1 s. No code in Game, Control, Flight or Rules reads `Layout.Washing`.
  The lines are poles, a Beam and CanCollide-false laundry (`World/Sky.luau:336-385`), so the low sky has no hazard. The low/high
  balance (decision 39) was measured without it, so the gameplay is consistent.
- Fix: record a decision "washing lines are decoration in M1" (the creative-director's call during the freeze), or add the bump later.

### Q11 MINOR, audio-composer (`design/audio.md`): the upload table is out of date
- 9 rows still say "Reviewing" (AmbTown, Coo, Yoink, OrderTick, 5 town themes). `upload_asset.py --status` returns Approved for all 64 ids.
  Fix: refresh the table. Nothing changes in the game.

## Play-through notes (code read as four players)
- **New 9-year-old on a phone:**
  - The basket intro, 3 rings and Pip's window all work end to end (130 intro path clear; Pip's sill reached from the front).
  - FLAP, DASH (hold to dive), HOME and SNATCH are slots that the HudLayout test (110) covers. Text is TextScaled with a minimum size of 10.
  - Hints are short; the longest is 36 characters.
  - The dead end is Q7: "Post Office" in a town.
- **Keyboard player:** Space, Shift (hold to dive), E and H all have their own hint variants. Only "Tap to skip" is wrong (Q7).
- **Two friends:**
  - Fledglings can't snatch each other for the first 10 min / until Satchel II. Pair cooldowns and Ruffled stop farming.
  - Snatching yourself is refused ("self").
  - The 12-bot soak shows no state leaks across 60 leaves and rejoins.
- **Coming back with cargo, letters and a half-finished story:**
  - Cargo and arcs come back (tests 030 and 040).
  - One-off letters are dropped at logout by design (gdd 7.3). The returning player gets no toast saying so, but test 040 covers the rule.
  - The spawn location can be wrong (Q6).
- **Abuse:** Kit Net validates every argument before the handlers run, and the handlers re-check (132). No remote trusts the client for coins, cargo or position.
- **Audio:**
  - All 64 ids are Approved.
  - Wiring, the music state and spam limits are already covered by test 120 ("real AudioIds, every name wired, loops made once, no spam, mutes").
  - I didn't listen to the mix (not possible here).

## Not testable here
- Real client physics: physics doesn't step in Luau execution sessions (a test part stayed at y 500). Flying in is a swept sphere
  against the real colliders plus the server's perch and delivery logic, not the Pilot's LinearVelocity.
- Streaming, pop-in, frame rate and triangle cost on a real phone.
- Real DataStore timing and session-lock takeover (Q6).
- Real network lag for the Guard and the Snatch (tests 011 and 070 only simulate it).
- Text sizes as actually rendered.
- The mix by ear.
- 12 *simultaneous* trading bots: `Bots.session` is round-robin, so its Big Order fill rate with 12 players (0 of 7 filled) is not evidence either way.
