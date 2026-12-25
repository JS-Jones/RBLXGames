# Decisions: game 006 Coo & Carry (newest at the bottom; these override pitch.md)

## 2026-12-24, Producer, after the final idea rating (7.0; tries 6.5 -> 7.0, bar 8.5 missed, owner approved the concept)
1. **Parcel Letters (core, M1).** About a third of letters ask for goods ("Dear Bess, send 4 fish"): deliver the letter AND the goods at that window for x1.5 the best market price.
   Mail and trading are one loop, and letter income grows with the satchel. This replaces the separate Urgent x3 tip in M1 (Urgent may return in 4B if the economy bot shows room).
2. **Show the choice.** The compass shows two targets: the letter's window (red) and the best buyer (gold). The detour between them is the decision.
3. **One-off letters come from templates** (per sender and recipient personality, with swapped-in names, goods and places). Story arcs stay handwritten. M1: 5 arcs, 12 recipients.
4. **Snatch counterplay.** The target sees a 0.4 s glint; dashing in time makes the snatcher Dizzy and pops THEIR top crate. No Top Snatcher board; Best Catches instead.
5. **NPC Postbirds in M1** only trade and can be snatched from. They don't carry letters and don't snatch. They buy from the real piles, so no goods appear from nothing.
6. **Second Copy pays no postage** (tip and story progress only), so a pair can't be paid twice for one letter.
7. **Post Boards:** each player sees their own 3 offers. Nobody can hog the good letters, and story arcs are per player.
8. **First minute:** the player sees a hawk hit an NPC bird from a safe distance. Granny Pip's punchline must land through her reaction for kids who don't read.
9. M1 trims from the pitch's Producer review stand (Satchel, Wings and Roost only; Kit Daily, Boards, Milestones, skins and trails in 4B).
10. Gate B is waived by the owner. The studio decides, sends a short summary and builds.

## 2026-12-24, Producer, Phase 2 cross-check (gdd.md + style.md)
11. **Confirmed from the GDD:** upgrades sold at every town's Post Office counter; Post Rank scales letter pay; third tube at Satchel V; parcels are 50 % of capacity; Market Flash x2 on the first 20 weight; far buyers x1.35;
    hawks ignore birds without goods; the snatcher must carry 3+ weight; one-way pair cooldown; the shifty-eye warning.
12. **The high sky must be worth the risk.** The sim gives low = 86-91 % of high, without counting snatches. Target: low = 70-80 % of high for an average dodger, by making the high sky faster (ribbons), not by paying the low sky less.
13. **Danger is white** (ring, glint, edge arrow). Red is only the letter, gold only the best buyer.
14. The Robux table in GDD section 1 is a draft. Nothing is created without the owner's go-ahead.

## 2026-12-24, Producer, after the advisor's contract review (go with fixes; details in advice.md)
15. **All 12 must-fixes and the should-fixes in `advice.md` are accepted.** Where gdd.md, style.md or contract.md still differ, this list and `advice.md` win.
16. **World:** bounds ±1,450, ground ±1,500. The Giant Scarecrow is 200 studs tall. Ribbon lanes are 30 apart, x2.0. The "Post Office counter" in a town is its Post Board pad. Roost Row is a non-market place ("Roost") for mail.
17. **Hawks hunt in the whole high sky** outside Safe Roofs, not only near the Crag. No chase in M1: the hawk appears behind and above, then the telegraph.
18. **Snatch counter:** dashing at the glint always works, even while the dash is on cooldown (it still spends the dash).
19. **Moved to 4B (not cut):** stealing LETTERS, with the "different pigeon" sniff and the Second Copy; the Snatch in the Big Order approach lane; personal price impact (the shared cap stays); chimney smoke and thermals;
    the Nest Home Letter and Dovecote weathervane. M1 stealing takes crates only, so a bird with only letters can't be snatched from.
20. **Stays in M1:** washing lines (the low sky needs something to dodge, and the intro uses a gap), roost tiers and their Loft and Dovecote bonuses.
21. Server size is 12.

## 2026-12-24, Producer, after the owner's note "It definitely needs to be higher poly and more detailed"
22. **The world is mesh-first.** Everything a player looks at is our own textured mesh (assets/, meshlib.py, mesh_glb.py, upload_asset.py), not raw parts: houses, landmarks, market pieces, people, trees, crops, props, the hawk, the postie gear.
    Parts stay for collision, invisible anchors, simple flat signs and fallbacks. This overrides every "Build: parts" row and part budget in style.md. "Chunky storybook" stays as the mood: rounded, bevelled, hand-made shapes, never flat boxes.
23. **What detailed means:** bevelled edges and rounded forms; modelled roof tiles, window frames, sills, shutters, doors, chimneys, beams, stonework; baked textures with wood grain, plaster, tile variation and soft shading (ambient occlusion); clutter that tells you who lives there.
24. **Budgets (phones first).** Triangles per asset: house 2-4k, landmark 8-18k over several nodes, person 3-6k, hawk up to 10k, tree 0.8-2k, prop 0.2-1.5k. No single mesh above 20k. Reuse the same meshes many times (tint, turn, scale) so they batch. RenderFidelity Automatic.
    Aim for at most 300k visible triangles in a town on a phone. Group assets into a few uploads per set, so the server loads quickly, and keep a simple fallback if an asset fails to load.
25. **Ground:** rolling, textured ground tiles as Persistent meshes (fields, paths, river banks painted in), matching Layout.groundY, with simple invisible collision below. No flat slabs.
26. **Crumbsby first.** One finished town plus its surrounding countryside is the quality sample. The owner sees it before the other four towns are built.
27. **No waiting (owner: "No need for my approval just build").** This replaces the last sentence of 26: Crumbsby is still built first as the quality sample, but the Producer checks it and the other towns follow at once.
28. **Starting coins: 30** (Config.Start.Coins), once per new profile, as in the pitch. The GDD section 6 Satchel VI chute figure is 429 in M1, because personal price impact is 4B.
29. **The kit Store session lock** is built before 4B ships (advice.md point 9).
30. **Hawks.Gap 18** (was 40). Measured 0.30-0.40 dives per high-sky trip against the 0.8-1.0 target, because ribbons shorten the exposed time to about 9.5 s. The target stays; re-measure with test 066.
31. **Snatch.CounterWindow 0.42** stays: it gives 57 % success against average reactions, inside the 40-60 % target. gdd.md section 2 wins over the 0.5 in section 10. The LagCaps (0.25 / 0.5 / 0.25) are accepted.

## 2026-12-25, Producer, after the owner's note "Make it better"
32. **Audio comes forward** from 4B to now: music, ambience and every key sound. A silent flight game can't feel good.
33. **A quality pass before any new 4B feature.** Once Crumbsby, G5 and the audio are in, the game-rater and the creative-director judge the real build and name the few changes that lift it most. Look, flight feel, the delivery moment and the sale payoff come first.
34. **The first ten minutes get the most polish.** Letter stealing (the "different pigeon" joke) is the first 4B feature after that, because it joins the game's two best parts, mail and stealing.
35. **Crumbsby v2 is the look standard** (reviews/renders/crumbsby_v2_*.png). Fix: beams crossing windows and doors, over-white cobbles, plain grass inside the town, regular house rings, stalls and boards showing their backs to arriving birds.
36. **Triangle budget per town scene: at most 300k in view from the plaza, countryside included** (Crumbsby v2 previews at 637k). Fewer, better-placed houses (about 35-40 per town), cheaper far-side variants, crops and hedges thinned. No loss of detail where players perch and deliver.
37. **Every town gets its own ground tiles** in the same system; the old quilt is replaced everywhere, so there's no hard edge between new and old ground.
38. **The Dive (new core move, M1).** Measured: a bird coming off a ribbon glides about 37 s to the ground, so the high sky pays less than the low sky (low = 125-144 % of high; target 70-80 %).
    Pressing DASH still dashes at once (dodging stays instant). Keep holding it and the pigeon tucks its wings and dives: a steep, fast drop that gains forward speed. Letting go pulls out in a swoop that keeps the extra speed for about a second.
    Diving needs no stamina and works while the dash is on cooldown. A full tower dives faster but turns wider. You can dive after a falling crate. Same control on phone, keyboard and gamepad; the hint says "HOLD DASH TO DIVE".
    Flight.Sink stays 6: long, calm glides are part of the feel. Tune the dive, then re-measure Hawks.Gap.
39. **The Dive is accepted as measured:** low sky = 73 / 71 / 62 % of high at 25 / 50 / 75 % dodge. A skilled dodger earning more is a fair reward, so the 62 % stays. Hawks.Gap is 30 (0.85-0.93 dives per loaded high trip).
40. **Npc.BigOrderUnits 2** (was 4): solo Big Orders fill about 75 % instead of 96 %, without raising the need in multiplayer.
41. **Mail must pay for itself.** Measured on the server, mixed play earns the same as pure trading (277 against 281 coins/min; the plan was about 120 %). Raise letter pay (postage, tip or parcels, the smallest change) until
    mixed earns 110-125 % of a trader and letters-first 85-100 %, without changing the first ten minutes' pacing much.
42. **Full Delivery (replaces the targets in decision 41).** Deliver a letter in a town and sell goods that town wants on the same visit (either order, within 60 s, no leaving the Safe Roof in between), and that letter's postage and tip pay double, with a "FULL DELIVERY! x2" stamp.
    It's the one thing only a pigeon doing both jobs can earn, it's easy to explain, and the ON THE WAY + chip already points to it.
    New targets, 5 seeds: mixed at least 105 % of a trader, letters-first 100-125 %. Mail may beat pure trading: mail is the heart of the game. Trader pacing stays as measured.
43. **Full Delivery is accepted as measured** (x2: mixed 116 %, letters-first 112 % of a trader). Mixed bots fill 52 % of solo Big Orders because they choose letter routes; that's a fair player choice, so no change.
44. **Letter stealing starts now** (from 4B, decision 34), because the server is ready while the towns are being built. The quality pass (decision 33) still comes before the other 4B features.
45. **Save lock accepted.** A takeover after 15 s can lose at most the last minute of play on the old server; that's better than a stuck loading screen or duplicated cargo.

## 2026-12-25, Producer, after the advisor's core-game gate (advice.md)
46. **All must-fixes and should-fixes are accepted** and come before any other 4B work.
47. **Pulled forward from 4B:** the Snatch in the Big Order approach lane, crumb trails and thermals. Every trip needs something to collect, and every Big Order a dogfight.
48. **Pigeongrams (from M2 to 4B): mail between real players.** The owner's "person to person" between real people. At a Post Board you can send a pigeongram to a player on the server: preset phrases, a stamp, an optional coin or crate gift, no free text.
    Any other player can carry it and deliver it to that player's roost for good postage; the delivery scene plays there, and sender, carrier and receiver all get something. If nobody takes it for 60 s, a Postbird brings it. No self-dealing: caps per pair and per hour, gifts are never created from nothing.
49. **One rule for letters plus goods.** Full Delivery is the rule players learn. Parcel letters only appear after Satchel II, count as a Full Delivery by themselves, and their card never also says "Bring ... too". The ON THE WAY + chip goes; SAME TOWN: x2! stays.
50. **4B order after this:** skins and trails first (nothing changes how you look today), then boards, jobs, daily, store page.
51. **The world edge** gets hills, cliffs and haze; each route gets one set piece.
52. The owner is asked for an optional 5-minute phone test. Nothing waits for it.
53. **wave2.md is approved** (Pigeongrams, looks, jobs, daily, boards, tier tricks). Two phrases softened by the Producer. Pigeongrams fail closed: any error in `TextChatService:CanUsersChatAsync` means "can't send". No free text, ever.
54. **Build order for wave 2:** looks and tier visuals, then Pigeongrams, then jobs, boards and daily. The gate fixes come before all of it.

## 2026-12-25, Producer, after the owner's note "I want you to finish up and make a playable version"
55. **Feature freeze.** In: everything built up to now, the gate must-fixes, all five towns, the northern ground and a simple world edge. Out until the owner has played: wave 2 (Pigeongrams, looks, jobs, daily, boards, tier tricks) and the ten route set pieces.
56. **A live version on slot 5 that stays Private** (`publish.py --no-store`): the owner can play it in the Roblox app and on a phone, and nobody else can. Going Public waits for the review, the store page and the questionnaire.
57. **Washing lines are decoration** for now (QA Q10): bumping into them would change flight and the sky balance. Revisit after the owner has played.
