# Catalog: 005-rock-tycoon

**Rock Tycoon**: Mine. Smelt. Drop. Make $1 TRILLION.
Roll: Explore the whole map / A sewer system / Shop management / Marble and gold / You bounce off everything / A hidden mini-game in the lobby / Racing league with seasons

Reuse tags: **Kit** (already in lib/Kit), **Adaptable** (copy and adjust), **Game-specific**.
Paths are relative to the game folder.

## Server systems

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/server/Game/Abilities.luau` | 59 | Game/Abilities: the Shop abilities (owner: gameplay-engineer; GDD §9). Modest by design. | ? |
| `src/server/Game/AutoDrop.luau` | 69 | Game/AutoDrop: the Cliff Belt (owner: gameplay-engineer; GDD §6.6, contract §2.4). Late automation: mining and | ? |
| `src/server/Game/Balls.luau` | 491 | Game/Balls: the pour, weighted representatives, the Balls stream and the slam (owner: gameplay-engineer; contract | ? |
| `src/server/Game/Beacon.luau` | 109 | Game/Beacon: the client error beacon, server side (owner: gameplay-engineer; M1 gate must-fix 5, contract §3). | ? |
| `src/server/Game/Belt.luau` | 147 | Game/Belt: the conveyor in belt time, the multiplier gates and the hand-off to the platform (owner: gameplay-engineer; | ? |
| `src/server/Game/Board.luau` | 119 | Game/Board: the cliff board state, the world sync and the best lane (owner: gameplay-engineer; contract §2.3, §2.6). | ? |
| `src/server/Game/Carry.luau` | 82 | Game/Carry: the platform pick-up and the ledge zone (owner: gameplay-engineer; contract §2.4, §2.6). | ? |
| `src/server/Game/Ctx.luau` | 151 | Game/Ctx: shared server state and helpers (owner: gameplay-engineer; contract §5). No logic of its own, so systems | ? |
| `src/server/Game/Factory.luau` | 197 | Game/Factory: the tank (FIFO rocks) and the furnace, plus the elemental producers (owner: gameplay-engineer; | ? |
| `src/server/Game/Goals.luau` | 41 | Game/Goals: the next-goal line (owner: gameplay-engineer; GDD §11). M2 adds Milestones / Daily counters here. | ? |
| `src/server/Game/Guide.luau` | 158 | Game/Guide: the first-time arrow guide, DERIVED from state each time (owner: gameplay-engineer; contract §2.9). | ? |
| `src/server/Game/KitConfig.luau` | 171 | Game/KitConfig: the Kit.Start config (owner: gameplay-engineer; contract §1.1, §3). Data in Shared/Config; the | ? |
| `src/server/Game/Mining.luau` | 223 | Game/Mining: finite veins, server-paced swings, the backpack (owner: gameplay-engineer; contract §2.5). | ? |
| `src/server/Game/Pads.luau` | 279 | Game/Pads: the tycoon buttons (owner: gameplay-engineer; contract §2.1, §2.2). | ? |
| `src/server/Game/Players.luau` | 413 | Game/Players: the runtime record P, characters, the solo gate, saves and the leave path (owner: gameplay-engineer; | ? |
| `src/server/Game/Rebirth.luau` | 103 | Game/Rebirth: Kit Prestige's game side (owner: gameplay-engineer; GDD §8, contract §2.10, §6). | ? |
| `src/server/Game/SafetyNet.luau` | 101 | Game/SafetyNet: the LAST-RESORT refill (owner: gameplay-engineer; contract §2.8; owner rule). Every Every s, it fires | ? |
| `src/server/Game/Session.luau` | 273 | Game/Session: the headless pacing bot behind Test.session (owner: gameplay-engineer; contract §9). TESTS ONLY. | ? |
| `src/server/Game/Stats.luau` | 78 | Game/Stats: leaderstats (owner: gameplay-engineer; contract §1.1). StringValues Cash and Best Drop ("$1.2T"), | ? |
| `src/server/Game/init.luau` | 652 | Game: Rock Tycoon server wiring (owner: gameplay-engineer; contract §3, §5, §9). | ? |

## World and level

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/server/World/Areas.luau` | 241 | World/Areas: the mining areas, their gates, trails, zones and veins (owner: world-builder; contract §2.5, §2.7, §7). | ? |
| `src/server/World/Board.luau` | 299 | World/Board: the cliff board's pegs, kickers and bins (owner: world-builder; contract §2.3, §7). | ? |
| `src/server/World/Cfg.luau` | 105 | World/Cfg: read-only access to the gameplay-engineer's Shared/Config for the world builders, with the GDD numbers | ? |
| `src/server/World/Late.luau` | 189 | World/Late: the late-game and plaza pieces (owner: world-builder; contract §7 "M2" anchors). | ? |
| `src/server/World/Sky.luau` | 64 | World/Sky: applies Theme.Lighting.Base (owner: world-builder; copied from game 002). | ? |
| `src/server/World/init.luau` | 435 | World: builds Rock Tycoon's mountain under workspace.World (owner: world-builder; contract §5, §7). | ? |

## Models

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/shared/Models/Area.luau` | 290 | Models/Area: the mining areas, their gates and trails (owner: world-builder; style.md "Layout notes"). | ? |
| `src/shared/Models/AreaDeep.luau` | 257 | Models/AreaDeep: the two far areas north of the plot (owner: world-builder; style.md "Model list", "Layout notes"). | ? |
| `src/shared/Models/Ball.luau` | 152 | Models/Ball: dropped / belt balls, carried rock chunks and the overhead carry stack (owner: world-builder). | ? |
| `src/shared/Models/Bins.luau` | 145 | Models/Bins: the bin row at the foot of the cliff (owner: world-builder; style.md "Bins", contract §2.3). | ? |
| `src/shared/Models/Board.luau` | 188 | Models/Board: the cliff board and the Drop Ledge (owner: world-builder; contract §2.3, style.md "The drop"). | ? |
| `src/shared/Models/Elemental.luau` | 186 | Models/Elemental: the late-game ball producers on the elemental row (owner: world-builder; GDD §6.5). | ? |
| `src/shared/Models/Elements.luau` | 236 | Models/Elements: the peg types on the cliff board (owner: world-builder). Ported from game 002's Models/Elements, | ? |
| `src/shared/Models/Factory.luau` | 312 | Models/Factory: the machine on the core plot (owner: world-builder; style.md "Model list"). | ? |
| `src/shared/Models/Gear.luau` | 91 | Models/Gear: the tool rack, pickaxes and backpacks (owner: world-builder; style.md "Model list"). | ? |
| `src/shared/Models/Mine.luau` | 261 | Models/Mine: rock veins (owner: world-builder; style.md "Ores and rocks", "Vein depletion"). | ? |
| `src/shared/Models/Mk.luau` | 275 | Models/Mk: tiny shared helpers for the model builders (internal; use Models/init). Copied from game 002. | ? |
| `src/shared/Models/Pad.luau` | 110 | Models/Pad: the classic step-on tycoon button (owner: world-builder; style.md "Tycoon pads"). | ? |
| `src/shared/Models/Plot.luau` | 128 | Models/Plot: the core plot (owner: world-builder; style.md "Model list"). | ? |
| `src/shared/Models/Props.luau` | 86 | Models/Props: plot props for the late game (owner: world-builder; GDD §10, §18). | ? |
| `src/shared/Models/Scenery.luau` | 225 | Models/Scenery: the mountain and the valley (owner: world-builder; style.md "Mountain + valley"). | ? |
| `src/shared/Models/init.luau` | 45 | Models: every model builder for Rock Tycoon (owner: world-builder). Contract §7 names. M1 (Phase 4A) set. | ? |

## Shared logic, config and content

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/shared/Anchors.luau` | 302 | Anchors: every world spot as pure data (owner: world-builder; contract §7). Read by Shared/Layout, the server | ? |
| `src/shared/AudioIds.luau` | 73 | Audio asset IDs for Rock Tycoon (owner: audio-composer; plan in design/audio.md). | ? |
| `src/shared/CarryPose.luau` | 40 | CarryPose: the two-arm overhead carry as Motor6D Transform CFrames (owner: gameplay-engineer; contract §1.2). Pure. | ? |
| `src/shared/Config.luau` | 399 | Config: every tunable number in Rock Tycoon (owner: gameplay-engineer; design/gdd.md rev 2 + economy rev 3, design/contract.md). | ? |
| `src/shared/Content.luau` | 600 | Content: every player-facing string in Rock Tycoon (owner: game-designer). Rules: design/gdd.md, design/sheet.md. | ? |
| `src/shared/Formula.luau` | 325 | Formula: pure economy maths (owner: gameplay-engineer; contract §2, §5; GDD §5-§7). Numbers from Config. No services. | ? |
| `src/shared/Layout.luau` | 259 | Layout: the cliff board as data, built per board state (owner: gameplay-engineer; contract §2.3). Pure. | ? |
| `src/shared/Motion.luau` | 151 | Motion: pure time -> position functions shared by the server, the client and QA (owner: gameplay-engineer; | ? |
| `src/shared/Sim/Batch.luau` | 142 | Sim/Batch: pure batch measurements on the drop sim (owner: gameplay-engineer; contract §2.6, §9). No services. | ? |
| `src/shared/Sim/Collide.luau` | 217 | Sim/Collide: collision primitives and the broadphase for the 2D drop sim (game 002 copy, unchanged; adapted from 001's Sim/Collide: | ? |
| `src/shared/Sim/init.luau` | 504 | Sim (Rock Tycoon fork of game 002's Sim rev 4; owner: gameplay-engineer; contract §1.2, §2.3). The pure, | ? |
| `src/shared/Theme.luau` | 491 | Theme: every visual token for Rock Tycoon (owner: art-director). Mirrors design/style.md. | ? |
| `src/shared/Wire.luau` | 200 | Wire (Rock Tycoon rev 005-1): the `Balls` remote's buffer format (owner: gameplay-engineer; contract §4.3). Pure. | ? |

## Client and UI

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/client/Actions.luau` | 226 | Actions (client, Rock Tycoon M2): the two M2 action buttons; every key action has an on-screen button. | ? |
| `src/client/App.luau` | 192 | App: wires the Rock Tycoon client (ui-engineer). Main.client.luau only calls App.Start(). Forked from 002's App. | ? |
| `src/client/Backpack.luau` | 218 | Backpack (client, Rock Tycoon): the HUD backpack row (HudSlots "pack"). A bag icon, one slot per rock tinted by | ? |
| `src/client/Banner.luau` | 99 | Banner (client, Rock Tycoon): the full-width area unlock ribbon (style "Banner"; GDD §17: buying Cave Door plays | ? |
| `src/client/Beacon.luau` | 114 | Beacon (client, Rock Tycoon; M1 gate must-fix 5): the client error beacon. No human runs the client before players | ? |
| `src/client/Belt.luau` | 383 | Belt (client, Rock Tycoon): the furnace -> conveyor -> gates part of the factory, drawn from pure belt time | ? |
| `src/client/Carry.luau` | 341 | Carry (client, Rock Tycoon; forked from 002's Carry): what you carry, drawn client-side (nothing welded or | ? |
| `src/client/Ctx.luau` | 334 | Ctx: shared client context for Rock Tycoon (ui-engineer). Every client module requires this. Forked from 002's Ctx. | ? |
| `src/client/Elements.luau` | 431 | Elements (client, Rock Tycoon; forked from 002's Elements + Machine peg/bin code): the cliff board's live feedback. | ? |
| `src/client/Events.luau` | 294 | Events (client, Rock Tycoon): the solo events (Kit Events: Rich Rocks, Double Smelt, Gold Hour), the FEVER meter | ? |
| `src/client/Fall/Audio.luau` | 153 | Fall/Audio (Rock Tycoon, forked from 002): every fall sound, through lib/Sfx by AudioIds.Sfx name. Silent-safe: a missing ID plays nothing. | ? |
| `src/client/Fall/Balls.luau` | 592 | Fall/Balls (Rock Tycoon, forked from 002): replays the server's ball paths (Balls wire rev 005-1, contract §4.3). | ? |
| `src/client/Fall/Camera.luau` | 238 | Fall/Camera (Rock Tycoon, forked from 002's Fall Cam): driven by your balls, tuned for a 250-stud cliff. | ? |
| `src/client/Fall/Drop.luau` | 443 | Fall/Drop (Rock Tycoon, forked from 002): the brain of your drop. Listens to Fall/Balls signals and GameEvent | ? |
| `src/client/Fall/Fx.luau` | 421 | Fall/Fx (Rock Tycoon, forked from 002): the screen and world effects of YOUR fall (style.md "Fall visual effects", Theme.Fall). | ? |
| `src/client/Fall/Tally.luau` | 311 | Fall/Tally (Rock Tycoon, forked from 002): the live tally (top centre, rolls like a counter) and the hits ticker | ? |
| `src/client/FallMath.luau` | 188 | FallMath: PURE helpers for the fall feedback and HUD (no services, no Instances). QA can require it headlessly. | ? |
| `src/client/Guide.luau` | 380 | Guide (client, Rock Tycoon; forked from 002's Guide): the first-time arrow guide for the opening (GDD §4, §11; | ? |
| `src/client/Hud.luau` | 885 | Hud (client, Rock Tycoon): the always-on HUD. Every element is a Kit HudLayout slot (HudSlots, one table). | ? |
| `src/client/HudSlots.luau` | 46 | HudSlots: the ONE slot table of every always-on HUD element (Lib.Kit.UI.HudLayout). PURE data: QA runs | ? |
| `src/client/Ledge.luau` | 167 | Ledge (client, Rock Tycoon): the aim aid on the Drop Ledge (GDD §5.7 "readable hidden info"). | ? |
| `src/client/Main.client.luau` | 24 | Rock Tycoon client bootstrap (owner: ui-engineer): the error beacon first, then App wires every client module | ? |
| `src/client/Mining.luau` | 571 | Mining (client, Rock Tycoon): input and feedback for mining (contract §2.5; the server owns the swing clock). | ? |
| `src/client/Pads.luau` | 322 | Pads (client, Rock Tycoon): tycoon pad feedback (GDD §5.1; style "Tycoon pads"). The server spawns World.Pads.Pad_<id> | ? |
| `src/client/Panels.luau` | 481 | Panels (client, Rock Tycoon M2): the kit panels, wired rather than rebuilt (RULES: kit first). | ? |
| `src/client/Platform.luau` | 210 | Platform (client, Rock Tycoon): the balls waiting on the Ball Platform (World.Platform.Dais), drawn client-side. | ? |
| `src/client/Pointer.luau` | 211 | Pointer (client, Rock Tycoon; forked from 002 unchanged): the guide's on-screen "tap here" pointer (002 owner: "pointing out which buttons t | ? |
| `src/client/Tutorial.luau` | 178 | Tutorial (client, Rock Tycoon): the intro card (GDD §4 step 1: 3 lines, <= 6 s, tap anywhere / any key to skip). | ? |
| `src/client/WorldFx.luau` | 274 | WorldFx (client, Rock Tycoon M2): the world-builder's client-side motion, all read from the world (Models/*): | ? |
| `src/client/Zones.luau` | 299 | Zones (client, Rock Tycoon): area lighting transitions and the area you're in ([USER] immersion: each area looks | ? |

## Server bootstrap

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/server/Main.server.luau` | 7 | Rock Tycoon server bootstrap (contract §12): build the world when it exists, then start the game. | ? |

## Audio assets (group-owned, reusable by ID)

| Name | Asset ID |
|---|---|
| Main | 71136970034279 |
| Deep | 121820690534991 |
| Cave | 102355858036746 |
| Magma | 114882847309667 |
| Diamond | 74349371153970 |
| Mine | 79318487597954 |
| MineCrit | 85460474994637 |
| RockBreak | 92107014364394 |
| BackpackFull | 101852495605615 |
| TankLoad | 83497772965774 |
| Smelt | 115568538390985 |
| Gate | 73441725614524 |
| BeltHum | 80355056741133 |
| PadBuy | 120234201192665 |
| AreaUnlock | 77830124358044 |
| Rebirth | 130613912623528 |
| RichRocks | 111781855864735 |
| DoubleSmelt | 71245637300577 |
| GoldHour | 114696983611888 |
| ElemWater | 127419543817869 |
| ElemFire | 135525570323952 |
| ElemSpark | 127384246993228 |
| ElemVoid | 88642120089622 |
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

## Tests

- `tests/10_ge_golden.luau`: 10_ge_golden (gameplay-engineer, 4A step 1, contract §13): the forked Sim gives BYTE-IDENTICAL paths to game 002's
- `tests/11_ge_board_rows.luau`: 11_ge_board_rows (gameplay-engineer, 4A step 1): MEASURE pegs-only boards, rows 3..10 of 3..16 (split in 3 files for the
- `tests/12_ge_board_bins.luau`: 12_ge_board_bins (gameplay-engineer, 4A step 1): MEASURE the best lane (aimed) vs a uniform drop (unaimed) for every
- `tests/13_ge_board_types.luau`: 13_ge_board_types (gameplay-engineer, 4A step 1): MEASURE what each element type adds on 16 rows / 15 bins (uniform x,
- `tests/14_ge_board_rows_mid.luau`: 14_ge_board_rows_mid (gameplay-engineer, 4A step 1): MEASURE pegs-only boards, rows 11..13 of 3..16 (split in 3 files for the
- `tests/15_ge_board_rows_tall.luau`: 15_ge_board_rows_tall (gameplay-engineer, 4A step 1): MEASURE pegs-only boards, rows 14..16 of 3..16 (split in 3 files for the
- `tests/20_ge_core.luau`: 20_ge_core (gameplay-engineer, 4A step 2): the M1 server end to end on one fake player and the fake Clock
- `tests/21_ge_session.luau`: 21_ge_session (gameplay-engineer, 4A step 2): the pacing bot through the M1 stages (to the Cave Door, pad 28) on the
- `tests/22_ge_m2.luau`: 22_ge_m2 (gameplay-engineer, 4B) part 1: the client error beacon, the Buy prompt handler, Gold Portals / Vortex /
- `tests/23_ge_trails.luau`: 23_ge_trails (gameplay-engineer, 4B; M1 gate must-fix 3): a physical trail check on the REAL world. Every area gate
- `tests/24_ge_m2_late.luau`: 24_ge_m2_late (gameplay-engineer, 4B) part 2 of 22_ge_m2: the Cliff Belt (starts OFF, AUTO kept through a rebirth),
- `tests/25_ge_review1.luau`: 25_ge_review1 (gameplay-engineer, review round 1): F6 Config.Monetization.Enabled (off: never a can't-afford offer;
- `tests/50_qa_world.luau`: 50_qa_world (qa-playtester, round 1, M1): every module loads; World.Build gives every contract §7 anchor, stays
- `tests/60_qa_integration.luau`: 60_qa_integration (qa-playtester, round 1, M1): the server systems ON THE REAL WORLD (World.Build + Game hooks):
- `tests/70_qa_solid.luau`: 70_qa_solid (qa-playtester, round 1; owner rule "every peg collides", from game 002's 25_ge_solid): (1) every SHOWN peg /
- `tests/75_qa_exploits.luau`: 75_qa_exploits (qa-playtester, round 1, M1): every remote through Kit.Net (Kit.Test.remote) with bad args, spam,
- `tests/80_qa_pacing.luau`: 80_qa_pacing (qa-playtester, round 1, M1): the pacing bot (Game/Session, real sim, fake Clock) measured against GDD §2 /
- `tests/82_qa_m2_world.luau`: 82_qa_m2_world (qa-playtester, round 3, M2): stages 3-6 ON THE REAL WORLD. Every stage 3-6 pad spawns unobstructed
- `tests/84_qa_m2_systems.luau`: 84_qa_m2_systems (qa-playtester, round 3, M2): the late-game systems on the real world and one fake.
- `tests/85_qa_m2_late.luau`: 85_qa_m2_late (qa-playtester, round 3, M2): the late-game systems on the real world and one fake (part 2 of 84).
- `tests/86_qa_m2_money.luau`: 86_qa_m2_money (qa-playtester, round 3, M2): Shop buy / equip (trail on the wire, pickaxe skin), Robux with every
- `tests/88_qa_longrun.luau`: 88_qa_longrun (qa-playtester, round 3, M2): the model pacing bot toward $1B / $1T in wall-limited SEGMENTS.

