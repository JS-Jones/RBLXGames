# M1 core-game gate: Rock Tycoon (Saved v35, advisor, 2026-12-17)
**Verdict: PASS WITH MUST-FIXES.** The opening, the chain and the drop are right, and the code is robust. The owner's "challenging"
and "limited rocks" aren't felt yet. Fix items 1-3 before any stage-3+ prices are set.
## Judgement
1. **Opening = the owner's.** QA verified it on the real world: 3 starter balls on the dais, grab, ledge, first drop $78, then pickaxe, tank, furnace
   (the belt builds), a 3-rock Edge vein, pack 3, the tank feeds one rock at a time. One gap: spawn is 75 studs from the platform; the owner says "next to" it (item 7).
2. **The drop keeps 002's feel.** Fall/Audio is 002 minus RingPass. Tally changes only its position. Fx adds the Plunge streaks. Camera keeps the FOV 70->55
   ramp and dolly, retuned for the 250-stud cliff (lead-cluster window, Plunge ride). All 37 drop sound IDs are 002's. Caveat: M1 has only 3-8 peg rows
   on a 250-stud wall, so early pours get about a third of 002's plinks and rarely reach a combo rung. The Plunge stage carries the fall.
3. **Fun: yes. Challenging: no.** The cadence is excellent (19 s median pad gap, 14 pads by minute 5, first 3 pads in 29 s). But no bot ever comes
   close to running short. Bots use 20-27% of Quarry rocks by the Cave Door, the careless bot is only 7 min slower, and the safety net fires 0 times.
   Cause: the no-softlock proof (GDD §6.2) prices against stage-START multipliers. That is stricter than any real purchase order, so 70-80% of each
   area is dead reserve.
4. **Robustness: good.** The load guard clamps veins, and vein counts and the pack share one save blob (no dupes). Leave returns carry, belt and smelt balls
   to the platform, and flights are credited. The stale-read seq guard works. Remotes take no client values, and rate limits hold. Gaps: nothing sets
   MaxPlayers=1 (item 4). No human will ever run the client before players do (item 5). Trails were never walked physically (item 3).
## Must-fix (numbered, with owners)
1. **MAJOR, game-designer (+ gameplay-engineer for the bot).** Base the proof on the measured WORST-ORDER bot instead. That bot never aims and buys every
   non-income pad (pack, boots, pickaxe, tank, smelt, platform) before any income pad. It must reach each gate on that stage's rocks alone at >= 1.15x,
   with 0 nets. Cut each area's rocks until the model bot uses 50-70% of them by its gate (Quarry roughly 800 -> 400; Edge stays 45). This changes nothing
   for the model player's pacing; it only removes the dead reserve. Fewer rocks also push players onto the far terraces sooner, so the trek grows within a stage.
   Add the bot to tests/21 and re-run economy.py before pricing stages 3-6.
2. **MAJOR, ui-engineer + world-builder.** Make "finite" readable. Each progress-map area row shows "ROCKS LEFT n/N". Each trailhead arch sign shows the same
   count. A toast fires at 25% and at 10% left ("QUARRY: LAST 40 ROCKS"). A depleted vein's stump gets a dim "EMPTY" tag for 10 s.
3. **MAJOR, world-builder (gameplay-engineer writes the test).** Do a physical trail check. Run a PathfindingService path from the tank pad to every vein
   and back. It must succeed with no Jump waypoints (owner rule: never make players jump), and its length must be within 15% of the Anchors route `walk`.
   Session.luau then uses the path length for trek pacing. The trek is the challenge, so it must be real.
4. **BLOCKER at ship, do now: gameplay-engineer.** Create games/005-rock-tycoon/game.json with `"serverSize": 1` (store_page.py PATCHes it and reads it back).
   Without it, matchmaking fills the solo server and every joiner is kicked by Players.luau:215.
5. **MAJOR, gameplay-engineer + ui-engineer.** Add a client error beacon. Route ScriptContext.Error and every App.luau pcall failure through a remote
   (rate-limited to 5 per minute per player) into a server DataStore ring of the last 50 errors, readable through Open Cloud. Today a broken Fall/Hud
   module fails silently: pay still works, but the feel is gone.
6. **MINOR, world-builder.** On the 150-200 empty studs of M1 cliff, show the next unbought row as flush socket rings (0.2 thick, CanCollide false, never
   peg-shaped, so "every peg collides" still holds) with a small "ROW n $X" tag. Empty then reads as "to build". Do art-pass item 1 (light marble board)
   first in 4B; the near-black slab is the first thing a player sees.
7. **MINOR, world-builder.** Move Anchors.Spawn to about z -62, 22 studs from the dais and still facing south. Keep the rack where it is, then re-run tests/50 and 60.
8. **MINOR, gameplay-engineer.** Expose the BuyPrompt handler as `Pads.onPrompt(player, prompt)` and test it directly. No human will check M-3.
9. **MINOR, ui-engineer.** Until uploads land, Mine and RockBreak fall back to Click and Whump (the most repeated action is silent). The uploads belong to the audio-composer.
## What M2 must get right
- Price stages 3-6 from the rebased proof (item 1), with the measured Portal, Vortex and 15-bin cup values (> 15% off = re-derive).
- Each area must look different (cave interior, magma glow, diamond light; [USER] immersion), and treks must grow through about 60/90/120/150 s.
- Rebirth: Kit Prestige is linear, but the GDD needs ×2^n. Ship the `pow` curve, refill veins and have the bot measure run 2 (target 60-90 min).
- Keep elementals at stage 6 and the Cliff Belt at about $1B, unaimed, so they don't erase the finite-rock challenge. The Big Backpack and Auto Carry passes stay modest.
## Top risks for 4B
- **The client was never run** (no Gate C, and headless tests are server-only). Mitigation: item 5, plus pcall-guarded modules.
- **Parts and performance:** 1,343 parts now, plus the art pass, 3 areas, elementals and the Cliff Belt, plus 60 balls in flight. Measure the full build at
  4,500 parts or fewer, and keep the phone frame time within the 4 ms sim budget.
- **Publishing Public needs the owner's Maturity questionnaire** (all.md). Flag it to the owner early, and verify the field instead of trusting the PATCH.
