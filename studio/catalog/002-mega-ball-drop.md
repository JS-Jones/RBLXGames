# Catalog: 002-mega-ball-drop

**Mega Ball Drop**: Carry giant balls. Pour the storm.
Roll: Keep everyone happy / Under the ocean / Obby / Chalkboard / You can't stop moving / A museum of your achievements / King of the hill

Reuse tags: **Kit** (already in lib/Kit), **Adaptable** (copy and adjust), **Game-specific**.
Paths are relative to the game folder.

## Server systems

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/server/Game/Abilities.luau` | 98 | Game/Abilities: the 5 Ticket abilities, Kit Shop items of kind "ability" (owner: gameplay-engineer; contract §1.9, | ? |
| `src/server/Game/Balls.luau` | 1013 | Game/Balls rev 4: the pour scheduler, weighted representatives, caps, sim jobs, the Balls stream, slams and leaving | ? |
| `src/server/Game/Boards.luau` | 180 | Game/Boards: the all-time Highest Floor and Supersize top 10s (owner: gameplay-engineer; contract §1.12). Best Drop | ? |
| `src/server/Game/Ctx.luau` | 89 | Game/Ctx: shared server state and helpers for the Game systems (owner: gameplay-engineer). No logic of its own, | ? |
| `src/server/Game/Events.luau` | 244 | Game/Events rev 7: the co-op Hype Meter -> FEVER, Server FEVER, and the rotating server events (owner: | ? |
| `src/server/Game/Floors.luau` | 80 | Game/Floors rev 8: floors are BOUGHT with Tickets, in order, and kept forever (owner playtest #2; gdd rev 8 §4; | ? |
| `src/server/Game/Goals.luau` | 111 | Game/Goals: the NextGoal line and the Daily counters (owner: gameplay-engineer; contract §2, §4.2, gdd §10). | ? |
| `src/server/Game/Invites.luau` | 274 | Game/Invites rev 7: invite rewards (owner: gameplay-engineer; contract-monetization §5.11, gdd §18). | ? |
| `src/server/Game/KitConfig.luau` | 143 | Game/KitConfig rev 4: the Kit.Start config (owner: gameplay-engineer; contract §2-§3). | ? |
| `src/server/Game/Machine.luau` | 153 | Game/Machine rev 4: the shared machine clock (owner: gameplay-engineer; contract §1.2, §1.3, §1.5, §4.1). | ? |
| `src/server/Game/Milestones.luau` | 165 | Game/Milestones rev 9: the GOALS board data and claims (owner: gameplay-engineer; gdd rev 8 §13.1, contract §1.13). | ? |
| `src/server/Game/Players.luau` | 391 | Game/Players rev 4: per-player runtime records, characters, loading and save migration (owner: gameplay-engineer; | ? |
| `src/server/Game/Robux.luau` | 503 | Game/Robux rev 7: developer products, game passes, the receipt ledger and the durable save (owner: gameplay-engineer; | ? |
| `src/server/Game/Session.luau` | 183 | Game/Session: the headless pacing bot behind Test.session (owner: gameplay-engineer; contract §10, §11 test 12). | ? |
| `src/server/Game/Stations.luau` | 163 | Game/Stations rev 8: the AFK training stations (owner: gameplay-engineer; contract §1.8, gdd rev 8 §6). | ? |
| `src/server/Game/Stats.luau` | 114 | Game/Stats rev 4: the "Tickets", "Best Drop" and "Floor" leaderstats and Best Drop via Kit Score (owner: | ? |
| `src/server/Game/Supersize.luau` | 93 | Game/Supersize: prestige (owner: gameplay-engineer; contract §1.11, gdd §10). | ? |
| `src/server/Game/Tools.luau` | 173 | Game/Tools rev 7: the Flying Carpet and the Auto-Pour rule (owner: gameplay-engineer; contract-monetization §3-§5). | ? |
| `src/server/Game/Training.luau` | 91 | Game/Training rev 8: climb XP, Strength / Speed levels (owner: gameplay-engineer; gdd rev 8 §6, contract §1.6). | ? |
| `src/server/Game/Trips.luau` | 394 | Game/Trips rev 4: pick-up -> climb (either staircase) -> deck rail -> pour -> teleport home (owner: gameplay-engineer; | ? |
| `src/server/Game/Tutorial.luau` | 124 | Game/Tutorial rev 4 (owner: gameplay-engineer; contract §8, gdd §15). Trips 1-2 (saved `tutorial` 0 and 1) hold the | ? |
| `src/server/Game/Upgrades.luau` | 67 | Game/Upgrades rev 4: buying upgrades with Tickets (owner: gameplay-engineer; gdd §5.9, contract §3). The Upgrade remote. | ? |
| `src/server/Game/init.luau` | 838 | Game rev 4: the Mega Ball Drop server (owner: gameplay-engineer; contract §10). Built on Lib.Kit.Server. | ? |

## World and level

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/server/World/Backdrop.luau` | 29 | World/Backdrop: the height bands' part-built scenery (owner: world-builder; style.md "Height bands"). | ? |
| `src/server/World/Gym.luau` | 223 | World/Gym: the training yard, the Abilities stand and the plaza stands (owner: world-builder). | ? |
| `src/server/World/Machine.luau` | 74 | World/Machine rev 4: assembles workspace.World.Machine from the Models builders (owner: world-builder). | ? |
| `src/server/World/Plaza.luau` | 119 | World/Plaza: the sunny plaza (owner: world-builder). Reuses Kit.World.Lobby (contract §2): origin (0, 0, 10), | ? |
| `src/server/World/Scenery.luau` | 184 | World/Scenery: the park around the plaza (owner: world-builder). rev 8 adds TallTrees (crowns at y 40-70, beside | ? |
| `src/server/World/Sky.luau` | 64 | World/Sky: applies Theme.Lighting.Base (owner: world-builder; adapted from 001's World/Sky). | ? |
| `src/server/World/init.luau` | 118 | World rev 8: builds Mega Ball Drop's playable space (owner: world-builder). design/contract.md §5 anchors. | ? |

## Models

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/shared/Models/Anchors.luau` | 255 | Models/Anchors rev 4: the climb-loop anchors and the stair plan (owner: world-builder). Pure (needs only Config), | ? |
| `src/shared/Models/Backdrop.luau` | 197 | Models/Backdrop: the height scenery, sky -> clouds -> moon -> space (owner: world-builder; style.md "Height bands"). | ? |
| `src/shared/Models/Ball.luau` | 122 | Models/Ball: the carried Mega Ball and the carry stack (owner: world-builder). The CLIENT builds these. | ? |
| `src/shared/Models/Climb.luau` | 354 | Models/Climb rev 4: the trip-loop pieces (owner: world-builder). Built IN PLACE in world space from Models/Anchors. | ? |
| `src/shared/Models/Elements.luau` | 201 | Models/Elements rev 8: the board elements (owner: world-builder; style.md "Board elements", GDD rev 8 §8). | ? |
| `src/shared/Models/Geo.luau` | 85 | Models/Geo rev 4: the world geometry every model builder reads (owner: world-builder). Thin wrapper over the | ? |
| `src/shared/Models/Gym.luau` | 276 | Models/Gym rev 4: the training-yard stations and the Abilities stand (owner: world-builder). style.md model list. | ? |
| `src/shared/Models/Machine.luau` | 513 | Models/Machine rev 4: the 10-floor arcade tower and every piece on its board (owner: world-builder). | ? |
| `src/shared/Models/Mk.luau` | 135 | Models/Mk: tiny shared helpers for the model builders (internal; use Models/init). | ? |
| `src/shared/Models/Robux.luau` | 276 | Models/Robux: the Robux pass items and the Pass Stand (owner: world-builder). style.md model list, Theme.Tools, | ? |
| `src/shared/Models/Scenery.luau` | 169 | Models/Scenery: low-poly park pieces (owner: world-builder; adapted from 001's Models/Scenery seeded kit). | ? |
| `src/shared/Models/SlidePath.luau` | 127 | Models/SlidePath rev 4: the ONE shared slide every deck rides (owner: world-builder). Pure (needs Config and | ? |
| `src/shared/Models/init.luau` | 96 | Models rev 4: every model builder for Mega Ball Drop (owner: world-builder). Names follow design/contract.md §5 | ? |

## Shared logic, config and content

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/shared/AudioIds.luau` | 46 | Audio asset IDs for Mega Ball Drop (owner: audio-composer; design/audio.md). Group-owned, original synth audio. | ? |
| `src/shared/CarryPose.luau` | 40 | CarryPose: the two-arm overhead carry as Motor6D Transform CFrames (owner: gameplay-engineer; contract §1.2). Pure. | ? |
| `src/shared/Config.luau` | 426 | Config: every tunable number in Mega Ball Drop, rev 4 (owner: gameplay-engineer). Pure data; every agent reads it. | ? |
| `src/shared/Content.luau` | 566 | Content: every player-facing string in Mega Ball Drop (owner: game-designer). Rules: design/gdd.md. | ? |
| `src/shared/Formula.luau` | 254 | Formula rev 4: pure payout, cost and training maths (owner: gameplay-engineer; gdd §5-§13, contract §1, §10). | ? |
| `src/shared/ImageIds.luau` | 16 | Producer glue: uploaded product icons (group-owned Image assets). Generated from store/products/*.png. | ? |
| `src/shared/Layout.luau` | 382 | Layout rev 4: all machine and plaza geometry as data (owner: gameplay-engineer; contract §5-§6). Pure. | ? |
| `src/shared/Motion.luau` | 357 | Motion rev 4: pure time -> position functions shared by the server, every client and QA (owner: gameplay-engineer; | ? |
| `src/shared/Sim/Batch.luau` | 312 | Sim/Batch: pure batch measurements on the drop sim (owner: gameplay-engineer; contract §10-§11). No services. | ? |
| `src/shared/Sim/Collide.luau` | 217 | Sim/Collide: collision primitives and the broadphase for the 2D drop sim (adapted from 001's Sim/Collide: | ? |
| `src/shared/Sim/init.luau` | 617 | Sim rev 4: the pure, deterministic 2D drop sim (contract §1.1-§1.5; adapted from 001's Sim + Sim/Collide). | ? |
| `src/shared/StationPose.luau` | 112 | StationPose: the AFK station poses as Motor6D Transform CFrames (owner: ui-engineer, client-only visual; contract §1.8). | ? |
| `src/shared/Theme.luau` | 467 | Theme: every visual token for Mega Ball Drop (owner: art-director). Mirrors design/style.md. | ? |
| `src/shared/Wire.luau` | 211 | Wire rev 5: the `Balls` remote's buffer format (owner: gameplay-engineer; contract §4.3). Pure. Client and server | ? |

## Client and UI

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/client/Abilities.luau` | 376 | Abilities (client): the Kit UI Shop (skins, trails and the Abilities tab; contract §1.9, §2) plus the HUD ability | ? |
| `src/client/App.luau` | 221 | App: wires the Mega Ball Drop client (ui-engineer). Main.client.luau only calls App.Start(). | ? |
| `src/client/Carry.luau` | 368 | Carry: the two-arm overhead carry pose (Shared/CarryPose) and the client-side Mega Ball stack for EVERY | ? |
| `src/client/Cosmetics.luau` | 336 | Cosmetics (client): ball skins and trails for EVERY player's dropped balls (GDD §11; contract §4.3 Wire rev 5). | ? |
| `src/client/Ctx.luau` | 203 | Ctx: shared client context for Mega Ball Drop (ui-engineer). Every client module requires this. | ? |
| `src/client/DailyStrip.luau` | 260 | DailyStrip (client): the daily streak panel (GDD §10; Content.DailyStrip), replacing the kit's popup layout. | ? |
| `src/client/Elements.luau` | 492 | Elements (client): the 8 board elements (GDD rev 8 §8; style.md "Board elements"; contract §1.1, Wire rev 5). | ? |
| `src/client/Environment.luau` | 709 | Environment (client): the immersive climb (style.md "The immersive climb"; GDD rev 8 §4; owner playtest #2). | ? |
| `src/client/Events.luau` | 513 | Events (client): the server-wide co-op events (contract §1.10; GDD §10), all read from workspace attributes so a | ? |
| `src/client/Fall/Audio.luau` | 159 | Fall/Audio: every fall sound, through lib/Sfx by AudioIds.Sfx name. Silent-safe: a missing ID plays nothing. | ? |
| `src/client/Fall/Balls.luau` | 610 | Fall/Balls: replays EVERY player's balls from the server's path events (contract §1.1, §4.2, §8). | ? |
| `src/client/Fall/Camera.luau` | 238 | Fall/Camera: the Fall Cam (GDD §10). Driven by YOUR balls only. | ? |
| `src/client/Fall/Drop.luau` | 507 | Fall/Drop: the brain of YOUR fall. Listens to Fall/Balls signals and GameEvent "Slam", and drives the | ? |
| `src/client/Fall/Fx.luau` | 351 | Fall/Fx: the screen and world effects of YOUR fall (style.md "Fall visual effects", Theme.Fall). | ? |
| `src/client/Fall/Tally.luau` | 355 | Fall/Tally: the live tally (top centre, rolls like a ticket counter), the hits ticker under it, and the | ? |
| `src/client/FallMath.luau` | 155 | FallMath: PURE helpers for the fall feedback and HUD (no services, no Instances). QA can require it headlessly. | ? |
| `src/client/FloorBuy.luau` | 347 | FloorBuy (client): buying floors with Tickets (GDD rev 8 §4; owner playtest #2). The client only sends the intent; | ? |
| `src/client/Goals.luau` | 588 | Goals (client): the GOALS board, one clear place for every quest and milestone (GDD rev 8 §13.1; style.md "Goals | ? |
| `src/client/HeightMap.luau` | 403 | HeightMap (client): the tower at a glance on the right side of the screen (GDD rev 8 §9; style.md "Height map HUD"). | ? |
| `src/client/Home.luau` | 238 | Home (client): the trip back to the Ball Pile (contract §1.6). The server PivotTos your character to | ? |
| `src/client/Hud.luau` | 739 | Hud: the always-on HUD (mobile first; built on Kit Widgets/Feedback and lib/HudKit). | ? |
| `src/client/Invite.luau` | 139 | Invite (client): invite friends (GDD §18, contract-monetization §3, §6). | ? |
| `src/client/Machine.luau` | 514 | Machine (client): moves the shared Jackpot Bin from Motion.cupX every frame (drift in machine time + the jackpot | ? |
| `src/client/Main.client.luau` | 8 | Mega Ball Drop client bootstrap: everything lives in modules (App wires them, each Start under pcall). | ? |
| `src/client/Rail.luau` | 457 | Rail (client): drives YOUR character along the Drop Rail of your deck (both ends: the server starts you at the end you | ? |
| `src/client/Rings.luau` | 561 | Rings (client): renders the 10 moving gem rings from Shared/Motion every frame (contract §1.2-§1.3, style "Gem rings"). | ? |
| `src/client/Slide.luau` | 282 | Slide (client): the ride down the east-tower spiral after your drop (decisions.md, owner's slide note). | ? |
| `src/client/SpeedFeel.luau` | 113 | SpeedFeel (client): makes the Speed stat FEEL fast (GDD rev 8 §6; QA-30). Reads your Humanoid's WalkSpeed (set by | ? |
| `src/client/Stations.luau` | 288 | Stations (client): the AFK training yard (contract §1.8). The world's TrainPrompt (or the TRAIN button here) starts | ? |
| `src/client/Store.luau` | 690 | Store (client): the ROBUX store (contract-monetization §6, GDD §17). Separate from the Ticket SHOP. | ? |
| `src/client/Supersize.luau` | 256 | Supersize (client): the prestige panel (contract §1.11, GDD §10). Opens from the Supersize Pad prompt | ? |
| `src/client/Tags.luau` | 117 | Tags (client): one small overhead tag per player (build rating gap 4), drawn by every client for everyone. | ? |
| `src/client/Tools.luau` | 598 | Tools (client): the pass tools (contract-monetization §3, §4, §6; GDD §17). | ? |
| `src/client/Tooltip.luau` | 207 | Tooltip (client): hover (PC) and tap (mobile) descriptions that STAY until the pointer leaves or the player taps | ? |
| `src/client/Tutorial.luau` | 525 | Tutorial: the intro card, the always-visible objective line, floating world arrows and the DROP button's | ? |
| `src/client/Upgrades.luau` | 249 | Upgrades: the upgrade panel (Ball Value, Peg Bonus, Bin Power, Ring Reach). Opens from the HUD UPGRADES button or the Upgrade Booth prompt ( | ? |
| `src/client/WorldBoards.luau` | 189 | WorldBoards (client): the plaza leaderboard wall (build rating gap 4). Three all-time top 10 columns on the | ? |

## Server bootstrap

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/server/Main.server.luau` | 7 | Mega Ball Drop server bootstrap: build the world, then start the game (contract §7). | ? |

## Audio assets (group-owned, reusable by ID)

| Name | Asset ID |
|---|---|
| Main | 137744992984833 |
| Plink | 74800002678038 |
| Glug | 98474006082394 |
| Chime | 79314557151425 |
| Shimmer | 91027406033513 |
| Whoosh | 108235262990383 |
| Riser | 133132788635934 |
| BinSoft | 107268866554730 |
| BinTwo | 84171793413444 |
| BinTriad | 135083564070456 |
| BinBig | 80751400648361 |
| Sparkle | 110860467382996 |
| Slam | 94200610351678 |
| CoinRoll | 88743844504462 |
| Fanfare | 92851803759170 |
| Bell | 103438071991451 |
| Arpeggio | 117321629646992 |
| TicketRain | 134585106420283 |
| SlideWhistle | 81011452735640 |
| Whump | 126876934408197 |
| LevelUp | 140320537600067 |
| Unlock | 109202585661570 |
| Buy | 127273950766564 |
| Deny | 112606429071080 |
| Click | 137329164250190 |
| Now | 78282645290478 |
| Siren | 85752112226465 |
| RingPass | 128528933853601 |
| FloorUnlock | 89586449532942 |
| JumpPad | 85300075794000 |
| Treadmill | 120784592826658 |
| Lift | 71407231379675 |
| JumpingJack | 88775139893330 |
| AbilityActivate | 137226921688887 |
| FeverStart | 118901304895829 |
| GoldenHourStart | 101911481544661 |
| Supersize | 126883082698065 |

## Images assets (group-owned, reusable by ID)

| Name | Asset ID |
|---|---|
| dp_bucket | 103286317846459 |
| dp_crate | 117298378254038 |
| dp_handful | 81593250902879 |
| dp_serverfever | 77152754973086 |
| dp_vault | 130961070746829 |
| pass_autopour | 134809313988819 |
| pass_carpet | 100828080784417 |
| pass_jumpcoil | 93699973203131 |
| pass_speedcoil | 80029873629253 |
| pass_vip | 80013856233001 |
| pass_x2balls | 77615795301927 |
| pass_x2tickets | 123186500526708 |

## Tests

- `tests/10_ge_shared.luau`: 10_ge_shared (gameplay-engineer): 4B-1 step 1, the pure shared layer only (contract §11 tests 1 and 2; the twist is 11).
- `tests/11_ge_twist.luau`: 11_ge_twist (gameplay-engineer): rev 8b the twist on a rail that NEVER stops (owner): start the sweep over the HOME
- `tests/12_ge_arrive.luau`: 12_ge_arrive (gameplay-engineer): measures Config.Fall.Arrive (mean s from release to each ring, top ring first).
- `tests/13_ge_jackpot.luau`: 13_ge_jackpot (gameplay-engineer): 4B-1 step 4. The drop-open roll, the cup dash, weighted pay, fall bands, Ring Slow
- `tests/14_ge_tutorial.luau`: 14_ge_tutorial (gameplay-engineer): 4B-1 step 5, tutorial rev 4 (contract §8; §11 test 5). Trip 1 threads Golden into
- `tests/15_ge_dash.luau`: 15_ge_dash (gameplay-engineer): 4B-1 step 4 on the server. The cup dash, held jackpots, server roll rates, Ring Slow
- `tests/16_ge_4b2.luau`: 16_ge_4b2 (gameplay-engineer): 4B-2 server. Super Jump, AFK stations, the 5 abilities, Hype -> FEVER, the slide
- `tests/17_ge_4b3.luau`: 17_ge_4b3 (gameplay-engineer): 4B-3 server. Golden Hour (Kit Rounds, co-op), Supersize, Daily, NextGoal, boards,
- `tests/18_ge_rev5.luau`: 18_ge_rev5 (gameplay-engineer): GDD rev 5 + QA round 3 fixes. Slide XP (SKIP pays none), MILESTONE bonuses,
- `tests/19_wb_stair_walk.luau`: 19_wb_stair_walk (world-builder, owner playtest #2 "invisible wall at the stair corner"): walk every line up both
- `tests/20_ge_server.luau`: 20_ge_server (gameplay-engineer): 4B-1 step 3, the server loop with the jackpot at p = 0 (contract §11 tests 3, 7, 11, 13).
- `tests/21_ge_monet.luau`: 21_ge_monet (gameplay-engineer): rev 7 Robux store, tools, server events and invites (contract-monetization §7,
- `tests/22_ge_rev8_shared.luau`: 22_ge_rev8_shared (gameplay-engineer): rev 8 step 2, the shared layer offline (advisor #6). Dense shafts and the 8
- `tests/23_ge_rev8_server.luau`: 23_ge_rev8_server (gameplay-engineer): rev 8 steps 3-4 on the server. Splitter children (own allowance, the slam waits
- `tests/24_ge_rev9.luau`: 24_ge_rev9 (gameplay-engineer): rev 9 fix round (QA round 4). Invite anti-alt rule (QA-33: 10 min + 10 drops, reward
- `tests/50_qa_boot_world.luau`: 50_qa_boot_world (qa-playtester, round 4, rev 8): every module loads; World.Build gives every contract §5 anchor
- `tests/60_qa_state_tutorial.luau`: 60_qa_state_tutorial (qa-playtester, round 4, rev 8): player-visible state really changes on the server (Tickets,
- `tests/70_qa_exploits_flows.luau`: 70_qa_exploits_flows (qa-playtester, round 4, rev 8): remote spam and bad args (BuyFloor, ClaimMilestone included),
- `tests/75_qa_systems.luau`: 75_qa_systems (qa-playtester, round 4, rev 8): upgrades and abilities, the server-wide Ring Slow, ring speeds,
- `tests/80_qa_pacing.luau`: 80_qa_pacing (qa-playtester, round 4, rev 8b): MEASURE against GDD rev 8b §2. Bands are reported (a MISS is a MAJOR
- `tests/81_qa_aim.luau`: 81_qa_aim (qa-playtester, round 4, rev 9; Producer ruling): HOME RING sweep vs a random pour on every floor,
- `tests/85_qa_monet.luau`: 85_qa_monet (qa-playtester, round 4; rev 8: monetization is FROZEN, owner-managed, ids 0 = "Soon"; only regression

