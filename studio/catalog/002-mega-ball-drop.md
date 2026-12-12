# Catalog: 002-mega-ball-drop

**Mega Ball Drop** (published v65): carry a giant ball stack up a 10-floor peg tower, pour it through moving rings, buy floors to reach the top. Co-op simulator.
Concept: owner idea (queued). Roll spice (mostly dropped): Keep everyone happy / Under the ocean / Obby / Chalkboard / You can't stop moving / A museum of your achievements / King of the hill

Kit v2 (2026-12-12) generalised the monetization, progression, social, events and HUD-layout systems: rows tagged
"Kit (v2: ...)" name the kit module to use instead.

Reuse tags: **Kit** (already in lib/Kit), **Adaptable** (copy and adjust), **Game-specific**.
Paths are relative to the game folder.

## Server systems

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/server/Game/Abilities.luau` | 98 | Ticket-bought timed abilities as Kit Shop items, with server-wide (co-op) buffs | Adaptable |
| `src/server/Game/Balls.luau` | 1013 | Pour scheduler: weighted representative balls (one sim ball stands for N), caps, sim jobs, path stream, slams, credit on leave | Adaptable |
| `src/server/Game/Boards.luau` | 180 | All-time top 10s (Highest Floor, Supersize, Best Drop) for world boards | Kit (v2: `Kit.Boards`) |
| `src/server/Game/Ctx.luau` | 89 | Shared server state and helpers for the Game systems | Game-specific |
| `src/server/Game/Events.luau` | 244 | Co-op Hype Meter → FEVER, plus 3 rotating 5-min server events (Golden Hour, Ball Rain, Ring Rush) on Kit Rounds | Kit (v2: `Kit.Events`; the 3 event effects are game-specific) |
| `src/server/Game/Floors.luau` | 80 | Buy-to-unlock floor ladder: ordered, funds-checked, idempotent, kept through prestige | Adaptable |
| `src/server/Game/Goals.luau` | 111 | NextGoal line sources and Daily counters | Kit |
| `src/server/Game/Invites.luau` | 274 | Invite rewards with anti-alt rule (stay 10 min + 10 drops) and a capped, avg-scaled payout | Kit (v2: `Kit.Invites`) |
| `src/server/Game/KitConfig.luau` | 143 | The Kit.Start config for this game | Game-specific |
| `src/server/Game/Machine.luau` | 153 | Shared machine clock (server time drives rings and cup for every client) | Adaptable |
| `src/server/Game/Milestones.luau` | 165 | GOALS data: stepped milestones with rewards and idempotent CLAIM | Kit (v2: `Kit.Milestones`) |
| `src/server/Game/Offers.luau` | 279 | Starter bundle (early-bird), Daily Deal, guardrailed can't-afford -> smallest pack | Kit (v2: `Kit.Offers`) |
| `src/server/Game/Players.luau` | 391 | Per-player records, characters, loading and versioned save migration | Adaptable |
| `src/server/Game/Robux.luau` | 503 | Developer products and passes with an idempotent ProcessReceipt ledger and durable save | Kit (v2: `Kit.Robux`) |
| `src/server/Game/Session.luau` | 183 | Headless pacing bot (Test.session) for QA time-to-X measurements | Adaptable |
| `src/server/Game/Stations.luau` | 163 | AFK training stations (treadmill / bench) with server-paced reps | Kit (v2: `Kit.Stations`) |
| `src/server/Game/Stats.luau` | 114 | Leaderstats (Tickets, Best Drop, Floor) via Kit Score | Kit |
| `src/server/Game/Supersize.luau` | 93 | Lean prestige: cost curve, reset/keep lists, permanent multiplier | Kit (v2: `Kit.Prestige`) |
| `src/server/Game/Tools.luau` | 173 | Pass tools (Flying Carpet) and the Auto-Pour rule | Game-specific |
| `src/server/Game/Training.luau` | 91 | Climb-distance XP into Strength / Speed levels; Speed sets WalkSpeed | Adaptable |
| `src/server/Game/Trips.luau` | 394 | Trip state machine: pick-up → climb (anti-teleport) → rail → pour → home | Game-specific |
| `src/server/Game/Tutorial.luau` | 124 | Scripted first trips with a guaranteed early jackpot | Adaptable |
| `src/server/Game/Upgrades.luau` | 67 | Leveled Ticket upgrades with BUY / BUY MAX | Adaptable |
| `src/server/Game/init.luau` | 838 | Server wiring on Lib.Kit.Server, remotes and Test hooks | Game-specific |

## World and level

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/server/World/Backdrop.luau` | 29 | Places the height-band scenery | Game-specific |
| `src/server/World/Gym.luau` | 223 | Training yard, Abilities stand, plaza stands | Game-specific |
| `src/server/World/Machine.luau` | 74 | Assembles the machine from Models builders | Game-specific |
| `src/server/World/Plaza.luau` | 119 | Plaza on Kit.World.Lobby | Kit |
| `src/server/World/Scenery.luau` | 184 | Low-poly park and tall trees around the plaza | Adaptable |
| `src/server/World/Sky.luau` | 64 | Applies Theme lighting (from 001) | Adaptable |
| `src/server/World/init.luau` | 118 | World.Build (idempotent) for this game | Game-specific |

## Models

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/shared/Models/Anchors.luau` | 255 | Climb-loop anchors and the stair plan as pure data | Game-specific |
| `src/shared/Models/Backdrop.luau` | 197 | Height scenery: sky → clouds → moon → space | Adaptable |
| `src/shared/Models/Ball.luau` | 122 | Carried giant ball and overhead stack (client-built) | Adaptable |
| `src/shared/Models/Climb.luau` | 354 | Continuous straight stairs with landings, no corner barriers, deck rails | Adaptable |
| `src/shared/Models/Elements.luau` | 201 | Board elements: bumper, spinner, bounce pad, gold peg, splitter, portal, comet, vortex | Adaptable |
| `src/shared/Models/Geo.luau` | 85 | World geometry wrapper the builders read | Game-specific |
| `src/shared/Models/Gym.luau` | 276 | Treadmill, weight bench and Abilities stand models | Adaptable (a generic station pad is `Kit.World.Booth.station` in v2) |
| `src/shared/Models/Machine.luau` | 513 | The 10-floor neon peg tower, bins, cup and decks | Adaptable |
| `src/shared/Models/Mk.luau` | 135 | Tiny part-builder helpers | Adaptable |
| `src/shared/Models/Robux.luau` | 276 | Pass items and the Pass Stand models | Adaptable (the Pass Stand is `Kit.World.Booth.stand` in v2; the coil and carpet models stay here) |
| `src/shared/Models/Scenery.luau` | 169 | Low-poly trees, rooftops and park pieces (seeded, from 001) | Adaptable |
| `src/shared/Models/SlidePath.luau` | 127 | One spiral slide path with an entry per deck | Adaptable |
| `src/shared/Models/init.luau` | 96 | Model builder index | Game-specific |

## Shared logic, config and content

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/shared/AudioIds.luau` | 46 | Audio asset IDs | Game-specific |
| `src/shared/CarryPose.luau` | 40 | Two-arm overhead carry pose as Motor6D transforms | Adaptable |
| `src/shared/Config.luau` | 426 | Every tunable number | Game-specific |
| `src/shared/Content.luau` | 566 | Every player-facing string | Game-specific |
| `src/shared/Formula.luau` | 254 | Pure payout, cost and training maths | Adaptable |
| `src/shared/ImageIds.luau` | 16 | Uploaded product icon IDs | Game-specific |
| `src/shared/Layout.luau` | 382 | Machine and plaza geometry as data | Game-specific |
| `src/shared/Motion.luau` | 357 | Pure time → position functions (rings, cup, rail) shared by server, clients and QA | Adaptable |
| `src/shared/Sim/Batch.luau` | 312 | Pure batch measurements on the drop sim (aim, jackpot, pacing) | Adaptable |
| `src/shared/Sim/Collide.luau` | 217 | 2D collision primitives and broadphase (from 001) | Adaptable |
| `src/shared/Sim/init.luau` | 617 | Deterministic 2D path-replay drop sim: server simulates, clients replay paths | Adaptable |
| `src/shared/StationPose.luau` | 112 | AFK station poses as Motor6D transforms | Adaptable |
| `src/shared/Theme.luau` | 467 | Every visual token | Game-specific |
| `src/shared/Wire.luau` | 211 | Compact buffer wire format for the ball path stream | Adaptable |

## Client and UI

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/client/Abilities.luau` | 376 | Kit Shop tabs plus ability cards with descriptions and the HUD ability button | Adaptable |
| `src/client/App.luau` | 221 | Client wiring; each module Start under pcall | Adaptable |
| `src/client/Carry.luau` | 368 | Overhead carry pose and stack for every player | Adaptable |
| `src/client/Cosmetics.luau` | 336 | Skins and trails on every player's dropped balls | Adaptable |
| `src/client/Ctx.luau` | 203 | Shared client context | Game-specific |
| `src/client/DailyStrip.luau` | 260 | Daily streak panel | Adaptable |
| `src/client/Elements.luau` | 492 | Element hit animations and effects | Adaptable |
| `src/client/Environment.luau` | 709 | Environment by camera height: clouds, darkening sky, stars, moon (client-side) | Adaptable |
| `src/client/Events.luau` | 513 | Server-event chips, banners and countdowns from workspace attributes | Adaptable (server side is `Kit.Events`) |
| `src/client/Fall/Audio.luau` | 159 | Fall sounds: pitch-climbing plink chain, combo chimes, bin chords (silent-safe) | Adaptable |
| `src/client/Fall/Balls.luau` | 610 | Replays every player's balls from server path events; jackpot freeze | Adaptable |
| `src/client/Fall/Camera.luau` | 238 | Swarm-framing fall camera | Adaptable |
| `src/client/Fall/Drop.luau` | 507 | Fall director: rungs, last rows, slam, jackpot sequence | Adaptable |
| `src/client/Fall/Fx.luau` | 351 | Screen juice: vignette stages, flashes, sparks, shake, freeze, speed lines | Adaptable |
| `src/client/Fall/Tally.luau` | 355 | Live ticket-counter tally, hits ticker and slam card | Adaptable |
| `src/client/FallMath.luau` | 155 | Pure helpers for fall feedback (testable) | Adaptable |
| `src/client/FloorBuy.luau` | 347 | Floor gates and buy prompts | Adaptable |
| `src/client/Goals.luau` | 588 | GOALS panel: quests, streak, milestones with rewards and CLAIM | Kit (v2: `Kit.UI.Goals`) |
| `src/client/HeightMap.luau` | 403 | Right-edge progress map: floors, locks and costs, you and other players | Kit (v2: `Kit.UI.ProgressMap`) |
| `src/client/Home.luau` | 238 | Return-home flow and SKIP | Game-specific |
| `src/client/Hud.luau` | 739 | Always-on HUD on Kit Widgets / HudKit | Adaptable |
| `src/client/HudLayout.luau` | 343 | Pure HUD layout with overlap checks per device | Kit (v2: `Kit.UI.HudLayout`, generic anchored slots) |
| `src/client/Invite.luau` | 139 | Invite button (SocialService) and reward toasts | Kit (v2: `Kit.UI.Invite`) |
| `src/client/Machine.luau` | 514 | Moving jackpot cup, bin labels, dash siren | Game-specific |
| `src/client/Main.client.luau` | 8 | Client bootstrap | Game-specific |
| `src/client/Rail.luau` | 457 | Moving rail that never stops, sweep-band preview, home marker | Adaptable |
| `src/client/Rings.luau` | 561 | Moving gem rings and lane markers | Adaptable |
| `src/client/Slide.luau` | 282 | Slide ride down with speed lines | Adaptable |
| `src/client/SpeedFeel.luau` | 113 | Makes the Speed stat felt: dust, speed lines, FOV | Adaptable |
| `src/client/Stations.luau` | 288 | AFK station UI and poses | Adaptable (server side is `Kit.Stations`) |
| `src/client/Store.luau` | 690 | Robux store panel | Kit (v2: `Kit.UI.Robux`; upsell cards stay Adaptable) |
| `src/client/Supersize.luau` | 256 | Prestige panel | Adaptable (server side is `Kit.Prestige`) |
| `src/client/Tags.luau` | 117 | Overhead player tags | Kit (v2: `Kit.UI.Tags`) |
| `src/client/Tools.luau` | 598 | Pass tools client side (coils, carpet) | Adaptable |
| `src/client/Tooltip.luau` | 207 | Hover / tap tooltips that stay until dismissed | Kit (v2: `Kit.UI.Tooltip`) |
| `src/client/Tutorial.luau` | 525 | Intro card, objective line, world arrows | Adaptable |
| `src/client/Upgrades.luau` | 249 | Upgrade panel now → next, BUY MAX | Adaptable |
| `src/client/WorldBoards.luau` | 189 | Plaza leaderboard wall (3 top 10 columns) | Kit (v2: `Kit.UI.BoardWall`) |

## Server bootstrap

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/server/Main.server.luau` | 7 | Server bootstrap | Game-specific |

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
| JumpPad (unused) | 85300075794000 |
| Treadmill | 120784592826658 |
| Lift | 71407231379675 |
| JumpingJack (unused) | 88775139893330 |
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

